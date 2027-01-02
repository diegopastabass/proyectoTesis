import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/strength_providers.dart';
import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../core/common/units.dart';
import '../../core/strength/gyms.dart';
import '../../core/strength/log_mode.dart';
import '../../core/strength/models.dart';
import '../../core/strength/session.dart';
import '../../core/strength/session_tools.dart';
import '../../core/strength/stats.dart';
import '../../core/strength/unit_check.dart';
import '../../core/strength/unit_history.dart';
import '../../core/strength/weights.dart';
import '../../l10n/l10n.dart';
import '../../platform/capability.dart';
import '../../platform/platform_providers.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'active_workout_pill.dart';
import 'exercise_block.dart';
import 'exercise_note_sheet.dart';
import 'exercise_picker.dart';
import 'finish_sheet.dart';
import 'gyms_pages.dart';
import 'log_sheets.dart';
import 'set_options.dart';
import 'unit_sheets.dart';

/// Sesión en curso: marcar series, agregar ejercicios y terminar.
class WorkoutPage extends ConsumerStatefulWidget {
  const WorkoutPage({super.key});

  @override
  ConsumerState<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends ConsumerState<WorkoutPage> {
  late final TextEditingController _name;
  bool _saving = false;

  // Aquí y no al declararlo: sin una sesión en curso se usaría por primera vez en `dispose`, donde
  // ya no se puede leer `ref`.
  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: ref.read(activeWorkoutProvider)?.name ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  ActiveWorkoutController get _ctrl => ref.read(activeWorkoutProvider.notifier);

  void _updateExercise(String key, DraftExercise Function(DraftExercise) fn) =>
      _ctrl.update((w) => w.copyWith(exercises: [for (final e in w.exercises) e.key == key ? fn(e) : e]));

  Future<void> _startRest(int seconds) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    _ctrl.update((w) => w.withRest(RestTimer(endsAt: now + seconds * 1000, seconds: seconds)));
    // La primera vez se pide permiso: de alarmas en iOS 26+ (isla dinámica, pantalla
    // bloqueada y alarma al terminar) o de notificaciones en versiones anteriores.
    final timer = ref.read(restTimerServiceProvider);
    var status = await timer.status();
    if (status == CapabilityStatus.notDetermined) {
      status = await timer.requestAccess();
      if (!await timer.systemTimer) ref.invalidate(notificationStatusProvider);
      // Con el permiso recién dado, se envía el descanso que ya corre.
      if (status == CapabilityStatus.granted) await _ctrl.resyncRest();
    }
    // Sin permiso de alarmas, el fin del descanso se avisa con una notificación.
    if (status == CapabilityStatus.denied && await timer.systemTimer && await ref.read(notificationStatusProvider.future) == CapabilityStatus.notDetermined) {
      if (await requestNotifications(ref) == CapabilityStatus.granted) await _ctrl.resyncRest();
    }
  }

  /// Avisa en el momento si la serie recién marcada es un récord del ejercicio.
  void _checkRecord(DraftExercise ex, DraftSet set, int index, List<Workout> history) {
    final record = liveRecordFor(
      ex.mode,
      ex.read(set),
      history: exerciseHistory(history, ex.exerciseId),
      doneToday: [
        for (var k = 0; k < ex.sets.length; k++)
          if (k != index && ex.sets[k].done) ex.read(ex.sets[k]),
      ],
    );
    if (record == null) return;
    HapticFeedback.heavyImpact();
    final name = ref.read(strengthDataProvider).value?.nameOf(ex.exerciseId) ?? l10n.strength.thisExercise;
    final factor = ex.sum ? 2.0 : 1.0;
    String text(double v) => switch (record.kind) {
          RecordKind.weight || RecordKind.oneRepMax => formatWeight(round1(v) * factor, ex.unit),
          RecordKind.assist => formatWeight(v, ex.unit),
          RecordKind.reps => l10n.common.reps(plainNumber(v)),
          RecordKind.time => secondsText(v),
          RecordKind.distance => '${plainNumber(v)} m',
          RecordKind.plates => l10n.gym.plateN(plainNumber(v)).toLowerCase(),
        };
    showToast(context, l10n.gym.recordToast(record.kind, name, text(record.kg), text(record.previousKg)), icon: Icons.emoji_events);
  }

  Exercise? _exercise(String id) => ref.read(exercisesProvider).value?.byId[id];

  /// Cambia kg ↔ lb. Si ya hay pesos escritos, pregunta si convertirlos o mantenerlos.
  Future<void> _switchUnit(DraftExercise ex, WeightUnit to) async {
    var convert = false;
    if (ex.sets.any((s) => parseAmount(s.kg) != null)) {
      final answer = await askUnitSwitch(context, to: to);
      if (answer == null) return;
      convert = answer;
    }
    HapticFeedback.selectionClick();
    _updateExercise(ex.key, (e) => switchUnit(e, to, convert: convert));
    // La máquina queda con su unidad en el gimnasio de hoy (R22.15).
    ref.read(gymActionsProvider).rememberUnit(ex.exerciseId, _exercise(ex.exerciseId), to).ignore();
  }

  /// Modo del ejercicio y mancuernas. La suma vale para todos los que usan dos.
  Future<void> _logMode(DraftExercise ex, String name) async {
    final choice = await chooseLogMode(
      context,
      exerciseId: ex.exerciseId,
      name: name,
      exercise: _exercise(ex.exerciseId),
      current: LogChoice(ex.mode, pair: ex.pair, sum: ex.sum),
    );
    if (choice == null || !mounted) return;
    final sum = choice.pair ? choice.sum : ref.read(exercisePrefsProvider).sumDumbbells;
    _ctrl.update((w) => w.copyWith(exercises: [
          for (final e in w.exercises)
            if (e.key == ex.key) e.withMode(choice.mode).withPair(pair: choice.pair, sum: sum) else if (e.pair) e.withPair(pair: true, sum: sum) else e,
        ]));
    final actions = ref.read(gymActionsProvider);
    await runGuarded(context, () async {
      if (choice.mode != ex.mode || choice.pair != ex.pair) await actions.setMode(ex.exerciseId, choice.mode, pair: choice.pair == ex.pair ? null : choice.pair);
      if (choice.pair && sum != ref.read(exercisePrefsProvider).sumDumbbells) await actions.setSumDumbbells(sum);
    });
  }

  Future<void> _replace(ActiveWorkout active, int index, StrengthData data) async {
    final ex = active.exercises[index];
    final from = data.exercise(ex.exerciseId);
    final others = {for (final e in active.exercises) e.exerciseId};
    final to = from == null ? await pickExercise(context, selected: others.toList(), title: l10n.gym.replaceTitle) : await pickReplacement(context, ref, from, exclude: others);
    if (to == null || !mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final before = container.read(activeWorkoutProvider);
    final at = before?.exercises.indexWhere((e) => e.key == ex.key) ?? -1;
    if (before == null || at < 0) return;
    final how = ref.read(setupForProvider)(to.id);
    final done = before.exercises[at].sets.where((s) => s.done).length;
    _ctrl.set(before.copyWith(exercises: replaceExercise(before.exercises, at, (pending) => newDraftExercise(to.id, data.workouts, how).withSets(pending).withRest(ex.restSec))));
    HapticFeedback.selectionClick();
    final name = data.nameOf(ex.exerciseId);
    showUndo(context, done == 0 ? l10n.gym.replaced(name, to.name) : l10n.gym.replacedKeeping(name, to.name, done), () {
      final now = container.read(activeWorkoutProvider);
      if (now != null && now.startedAt == before.startedAt) container.read(activeWorkoutProvider.notifier).set(now.copyWith(exercises: before.exercises));
    }, icon: Icons.swap_horiz);
  }

  Future<void> _reorder(ActiveWorkout active, StrengthData data) async {
    final labels = groupLabels([for (final e in active.exercises) e.group]);
    final keys = await reorderExercises(context, [
      for (final (i, e) in active.exercises.indexed)
        OrderItem(
          key: e.key,
          name: data.nameOf(e.exerciseId),
          exercise: data.exercise(e.exerciseId),
          detail: l10n.strength.setsOf(e.sets.where((s) => s.done).length, e.sets.length),
          group: labels[i],
        ),
    ]);
    if (keys == null) return;
    _ctrl.update((w) {
      final byKey = {for (final e in w.exercises) e.key: e};
      return w.copyWith(exercises: tidyGroups([for (final k in keys) ?byKey.remove(k), ...byKey.values]));
    });
  }

  Future<void> _addExercises(ActiveWorkout active, StrengthData data) async {
    final chosen = await pickExercises(context, selected: [for (final e in active.exercises) e.exerciseId]);
    if (chosen == null || chosen.isEmpty || !mounted) return;
    final setup = ref.read(setupForProvider);
    _ctrl.update((w) => w.copyWith(exercises: [...w.exercises, for (final e in chosen) newDraftExercise(e.id, data.workouts, setup(e.id))]));
  }

  /// Al cambiar de gimnasio, lo que aún no tiene pesos toma la unidad de ese lugar.
  Future<void> _chooseGym() async {
    final before = ref.read(gymsProvider).active?.id;
    if (ref.read(gymsProvider).list.isEmpty) {
      unawaited(context.push('/ajustes/gimnasios'));
      return;
    }
    await chooseGym(context, ref);
    if (!mounted || ref.read(gymsProvider).active?.id == before) return;
    final setup = ref.read(setupForProvider);
    _ctrl.update((w) => w.copyWith(exercises: [
          for (final e in w.exercises)
            if (e.sets.any((s) => s.kg.trim().isNotEmpty)) e else e.withUnit(setup(e.exerciseId).unit).withMode(setup(e.exerciseId, mode: e.mode == LogMode.plates ? null : e.mode).mode),
        ]));
  }

  Future<void> _finish(ActiveWorkout active, StrengthData data) async {
    if (doneSets(active) == 0) {
      showToast(context, l10n.strength.markOneSet, error: true);
      return;
    }
    // La hora de término es la de tocar Terminar, no la de cerrar la hoja.
    final now = DateTime.now().millisecondsSinceEpoch;
    final history = withUnitFixes(data.workouts, ref.read(unitIssuesProvider));
    final bodyKg = ref.read(bodyKgProvider);
    final routine = active.routineId == null ? null : data.routines.where((r) => r.id == active.routineId).firstOrNull;
    ActiveWorkout closed(ActiveWorkout w, {required bool pending}) => pending ? markPendingSets(w, history, now: now, exerciseOf: data.exercise) : w;
    final answer = await showFinishSheet(
      context,
      active: active,
      now: now,
      volume: activeVolume(active, bodyKg: bodyKg),
      // ¿Algún peso parece anotado en la otra unidad (kg en una máquina en libras)?
      suspicions: suspectUnits(active, history),
      routine: routine,
      done: ({required pending}) => finishWorkout(closed(active, pending: pending), now, data.nameOf).exercises,
      nameOf: data.nameOf,
      onNote: (v) => _ctrl.update((w) => w.copyWith(note: v)),
    );
    if (answer == null || !mounted) return;
    setState(() => _saving = true);
    // Se leen antes de esperar: si la pantalla se cierra mientras se guarda, la
    // sesión igual debe quedar cerrada.
    final ctrl = _ctrl;
    final actions = ref.read(strengthActionsProvider);
    try {
      var w = active.copyWith(note: answer.note);
      if (answer.fixes.isNotEmpty) w = applyUnitFixes(w, answer.fixes);
      final done = finishWorkout(closed(w, pending: answer.markPending), now, data.nameOf, rpe: answer.rpe, bodyKg: bodyKg, end: answer.end);
      final id = await actions.saveWorkout(done);
      ctrl.set(null);
      // La sesión ya está a salvo: si la rutina no se puede guardar, se avisa y nada más.
      try {
        if (answer.updateRoutine && routine != null) await actions.saveRoutine(id: routine.id, name: routine.name, exercises: routineExercisesFrom(done, routine));
        if (answer.saveAsRoutine) await actions.saveRoutine(name: done.name, exercises: routineExercisesFrom(done));
      } on Object {
        if (mounted) showToast(context, l10n.gym.savedButRoutine, error: true);
      }
      if (!mounted) return;
      context.go('/fuerza/historial/$id?nuevo=1');
    } on Object catch (e) {
      if (!mounted) return;
      showToast(context, errorMessage(e), error: true);
      setState(() => _saving = false);
    }
  }

  Future<void> _discard() async {
    // El aviso puede tocarse con esta pantalla ya cerrada: se usa el contenedor, no `ref`.
    final container = ProviderScope.containerOf(context, listen: false);
    final before = container.read(activeWorkoutProvider);
    if (before == null || !await confirm(context, l10n.gym.discardAsk(doneSets(before)), accept: l10n.gym.discard, destructive: true) || !mounted) return;
    _ctrl.set(null);
    showUndo(context, l10n.strength.workoutDiscarded, () {
      // Solo si mientras tanto no se empezó otro.
      if (container.read(activeWorkoutProvider) == null) container.read(activeWorkoutProvider.notifier).set(before);
    });
    context.go('/fuerza');
  }

  /// Quita algo de la sesión con "Deshacer": se vuelve a la sesión como estaba.
  void _removeWithUndo(String message, ActiveWorkout Function(ActiveWorkout w) fn) {
    final container = ProviderScope.containerOf(context, listen: false);
    final before = container.read(activeWorkoutProvider);
    if (before == null) return;
    _ctrl.set(fn(before));
    showUndo(context, message, () {
      final now = container.read(activeWorkoutProvider);
      // Se recupera lo quitado sin perder lo que se marcó después (descanso incluido).
      if (now != null && now.startedAt == before.startedAt) container.read(activeWorkoutProvider.notifier).set(now.copyWith(exercises: before.exercises));
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(restTimerIssueProvider, (_, issue) {
      if (issue == null) return;
      showToast(context, issue, error: true);
      ref.read(restTimerIssueProvider.notifier).clear();
    });
    final active = ref.watch(activeWorkoutProvider);
    if (active == null) {
      return Scaffold(
        body: PageBody(children: [
          AppCard(child: EmptyState(icon: Icons.fitness_center, title: l10n.strength.noWorkoutOpen)),
          FilledButton(onPressed: () => context.go('/fuerza'), child: Text(l10n.common.back)),
        ]),
      );
    }

    return Scaffold(body: AsyncView(ref.watch(strengthDataProvider), builder: (data) {
      final volume = activeVolume(active, bodyKg: ref.watch(bodyKgProvider));
      final rest = active.rest;
      final large = largeText(context);
      final stats = _Stats(active: active, volume: volume);
      return Column(children: [
        _bar(active, data, large ? null : stats),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: Stack(children: [
              Positioned.fill(child: _body(active, data, resting: rest != null, top: large ? [_nameField(), stats] : const [])),
              if (rest != null)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12 + MediaQuery.paddingOf(context).bottom,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: RestBar(
                        key: ValueKey(rest.endsAt),
                        rest: rest,
                        onAdjust: (d) => _ctrl.update((w) => w.rest == null ? w : w.withRest(adjustRest(w.rest!, d, DateTime.now().millisecondsSinceEpoch))),
                        onDone: () => _ctrl.update((w) => w.withRest(null)),
                        onPause: () => _ctrl.update((w) {
                          final r = w.rest;
                          if (r == null) return w;
                          final now = DateTime.now().millisecondsSinceEpoch;
                          return w.withRest(r.paused ? r.resume(now) : r.pause(now));
                        }),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ]);
    }));
  }

  Widget _nameField() => Semantics(
        container: true,
        label: l10n.gym.workoutName,
        child: TextField(
          controller: _name,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: context.colors.fgStrong),
          decoration: const InputDecoration(filled: false, border: InputBorder.none, enabledBorder: InputBorder.none, isDense: true),
          onChanged: (v) => _ctrl.update((w) => w.copyWith(name: v)),
        ),
      );

  /// Barra fija: minimizar, nombre, opciones y «Terminar». «Descartar» va en el menú, lejos
  /// del botón que se usa siempre (R22.3).
  Widget _bar(ActiveWorkout active, StrengthData data, Widget? stats) {
    final c = context.colors;
    final gym = ref.watch(gymsProvider).active;
    PopupMenuItem<VoidCallback> item(IconData icon, String text, VoidCallback onTap, {Color? color}) => PopupMenuItem(
          value: onTap,
          child: Row(children: [
            Icon(icon, size: 20, color: color ?? c.muted),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: TextStyle(color: color))),
          ]),
        );
    return Material(
      color: c.canvas,
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border))),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 12, 8),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                IconButton(
                  tooltip: l10n.strength.minimize,
                  onPressed: () => context.backOr('/fuerza'),
                  icon: const Icon(Icons.keyboard_arrow_down),
                ),
                if (stats == null) const Spacer() else Expanded(child: _nameField()),
                PopupMenuButton<VoidCallback>(
                  tooltip: l10n.gym.sessionOptions,
                  icon: Icon(Icons.more_vert, color: c.muted),
                  onSelected: (run) => run(),
                  itemBuilder: (_) => [
                    if (active.exercises.length > 1) item(Icons.swap_vert, l10n.gym.reorder, () => _reorder(active, data)),
                    item(Icons.location_on_outlined, gym == null ? l10n.gym.noGymChosen : l10n.gym.gymChosen(gym.name), _chooseGym),
                    item(Icons.album_outlined, l10n.strength.plateCalculator, () => showPlateCalculator(context, unit: gym?.unit ?? ref.read(weightUnitProvider), gym: gym)),
                    const PopupMenuDivider(),
                    item(Icons.delete_outline, l10n.strength.discardWorkout, _discard, color: c.danger),
                  ],
                ),
                const SizedBox(width: 4),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
                  onPressed: _saving ? null : () => _finish(active, data),
                  child: Text(l10n.common.finish),
                ),
              ]),
              ?stats,
            ]),
          ),
        ),
      ),
    );
  }

  Widget _body(ActiveWorkout active, StrengthData data, {required bool resting, List<Widget> top = const []}) {
    // La última sesión de cada ejercicio, sin arrastrar registros en la unidad equivocada.
    final history = withUnitFixes(data.workouts, ref.watch(unitIssuesProvider));
    final labels = groupLabels([for (final e in active.exercises) e.group]);
    final prefs = ref.watch(exercisePrefsProvider);
    final gym = ref.watch(gymsProvider).active;
    // Con el descanso a la vista, el final de la lista queda sobre la barra.
    return PageBody(gap: 12, bottomPadding: resting ? 130 : 48, children: [
      ...top,
      if (active.exercises.isEmpty)
        AppCard(
          child: EmptyState(icon: Icons.fitness_center, title: l10n.strength.addFirstExercise, message: l10n.strength.addFirstExerciseHint),
        ),
      for (var i = 0; i < active.exercises.length; i++)
        KeyedSubtree(
          key: ValueKey(active.exercises[i].key),
          child: _block(active, i, data, history, label: labels[i], askReserve: prefs.askReserve, gym: gym),
        ),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
        onPressed: () => _addExercises(active, data),
        icon: const Icon(Icons.add),
        label: Text(l10n.gym.addExercises),
      ),
      // Al final de la lista, donde se llega tras la última serie.
      if (active.exercises.isNotEmpty)
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          onPressed: _saving ? null : () => _finish(active, data),
          icon: const Icon(Icons.check),
          label: Text(l10n.strength.finishWorkout),
        ),
    ]);
  }

  Widget _block(ActiveWorkout active, int i, StrengthData data, List<Workout> history, {required String? label, required bool askReserve, required Gym? gym}) {
    final ex = active.exercises[i];
    final exercise = data.exercise(ex.exerciseId);
    final name = data.nameOf(ex.exerciseId);
    final prev = previousFor(ex, history, active.startedAt, earlier: earlierSetsOf(active, i));
    final progress = progressionKg(ex, prev, step: progressionStepIn(exercise, ex.unit));
    final range = ex.sets.where((s) => s.type != SetType.warmup && s.targetRepsMax != null).firstOrNull;
    final factor = ex.sum ? 2.0 : 1.0;
    String weight(double kg) => formatWeight(kg * factor, ex.unit);

    // El ajuste de la serie que sigue, según cómo salió la anterior (R22.10).
    SetAdvice? advice;
    var adviceAt = -1;
    for (var j = 1; j < ex.sets.length && advice == null; j++) {
      advice = setAdvice(ex, j, prev, progressKg: progress, exercise: exercise);
      adviceAt = j;
    }
    ({double? kg, double? reps}) hintOf(int j) {
      final hint = suggestion(ex.sets[j], prev[j], progressKg: progress, mode: ex.mode);
      return advice != null && j == adviceAt ? (kg: advice.kg, reps: hint.reps) : hint;
    }

    final asked = askReserve ? reserveQuestionAt(ex) : null;
    final answered = ex.sets.lastIndexWhere((s) => s.done && s.reserve != null);

    return ExerciseBlock(
      note: range == null ? null : l10n.strength.targetReps(repsRangeLabel(range.targetReps, range.targetRepsMax)),
      highlight: progress == null ? null : l10n.strength.progressTip(weight(progress), plainNumber(range?.targetReps)),
      index: i,
      total: active.exercises.length,
      exercise: exercise,
      name: name,
      previous: [
        for (final p in prev)
          switch (p) {
            final p? when p.first(ex.mode) != null || p.second(ex.mode) != null => PreviousSet(
                formatStrengthSet(p, unit: ex.unit, mode: ex.mode, factor: factor),
                kg: switch (p.first(ex.mode)) { final v? => ex.showFirst(v), null => '' },
                reps: switch (p.second(ex.mode)) { final v? => ex.showSecond(v), null => '' },
              ),
            _ => null,
          },
      ],
      unit: ex.unit,
      onUnitChange: (to) => _switchUnit(ex, to),
      mode: ex.mode,
      pair: ex.pair,
      sum: ex.sum,
      onMode: () => _logMode(ex, name),
      adviceAt: advice == null ? null : adviceAt,
      advice: switch (advice) {
        null => null,
        SetAdvice(kind: AdviceKind.lower, :final kg, :final reps, :final goal) => l10n.gym.adviceLower(plainNumber(reps), plainNumber(goal), weight(kg)),
        SetAdvice(kind: AdviceKind.raise, :final kg, :final reps, :final goal, :final reserve) =>
          (reserve ?? 0) >= maxReserve || goal == null ? l10n.gym.adviceSpare(weight(kg)) : l10n.gym.adviceRaise(plainNumber(reps), plainNumber(goal), weight(kg)),
        SetAdvice(:final kg) => l10n.gym.adviceFollow(weight(kg)),
      },
      reserveAt: asked ?? (answered < 0 ? null : answered),
      onReserve: (j, v) => _updateExercise(ex.key, (e) => e.withSets([for (var k = 0; k < e.sets.length; k++) k == j ? e.sets[k].copyWith(reserve: v) : e.sets[k]])),
      onStopReserve: () async {
        if (await runGuarded(context, () => ref.read(gymActionsProvider).setAskReserve(false)) && mounted) showToast(context, l10n.gym.reserveStopped);
      },
      onPlates: () => showPlateCalculator(context, unit: ex.unit, initial: workWeight(ex, prev, progressKg: progress), gym: gym),
      rows: [
        for (var j = 0; j < ex.sets.length; j++)
          () {
            final s = ex.sets[j];
            final hint = hintOf(j);
            return SetRow(
              key: s.key,
              type: s.type,
              kg: s.kg,
              reps: s.reps,
              done: s.done,
              hintKg: hint.kg == null ? null : ex.showFirst(hint.kg!),
              hintReps: hint.reps == null ? null : ex.showSecond(hint.reps!),
              reserve: s.reserve,
            );
          }(),
      ],
      onChange: (j, p) => _updateExercise(ex.key, (e) => e.withSets([
            for (var k = 0; k < e.sets.length; k++) k == j ? e.sets[k].copyWith(type: p.type, kg: p.kg, reps: p.reps) : e.sets[k],
          ])),
      onRemoveSet: (j) => _removeWithUndo(
        l10n.strength.setRemoved,
        (w) => w.copyWith(exercises: [for (final e in w.exercises) e.key == ex.key ? e.withSets([...e.sets]..removeAt(j)) : e]),
      ),
      onAddSet: () => _updateExercise(ex.key, (e) => e.withSets(appendSet(e.sets))),
      onAddDrop: (j) => _updateExercise(ex.key, (e) => e.withSets(insertDrop(e.sets, j, fromKg: hintOf(j).kg, unit: e.unit, factor: factor))),
      restSec: ex.restSec,
      onRestChange: (sec) => _updateExercise(ex.key, (e) => e.withRest(sec)),
      onToggleDone: (j) {
        final now = DateTime.now().millisecondsSinceEpoch;
        // Con el cronómetro, el tiempo se escribe justo antes de marcar: se lee lo último.
        final current = ref.read(activeWorkoutProvider)?.exercises.where((e) => e.key == ex.key).firstOrNull ?? ex;
        final set = current.sets[j];
        // Al desmarcar la serie que lo empezó, el descanso se detiene.
        final stopRest = restBelongsTo(active, set);
        final hint = hintOf(j);
        final typed = advice != null && j == adviceAt && set.kg.trim().isEmpty && !set.done && hint.kg != null ? set.copyWith(kg: ex.showFirst(hint.kg!)) : set;
        final next = toggleDone(typed, prev[j], progressKg: progress, now: now, exercise: current);
        if (next == null) {
          showToast(context, l10n.strength.enterReps, error: true);
          return;
        }
        if (next.done) HapticFeedback.lightImpact();
        _updateExercise(ex.key, (e) => e.withSets([for (var k = 0; k < e.sets.length; k++) k == j ? next : e.sets[k]]));
        if (stopRest) _ctrl.update((w) => w.withRest(null));
        if (next.done) _checkRecord(current, next, j, history);
        // En una superserie el descanso va al terminar la vuelta.
        final after = ref.read(activeWorkoutProvider)?.exercises ?? const <DraftExercise>[];
        final at = after.indexWhere((e) => e.key == ex.key);
        final rest = next.done && at >= 0 ? restAfterInWorkout(after, at, j) : null;
        if (rest != null) unawaited(_startRest(rest));
      },
      userNote: ref.watch(exerciseNotesProvider).value?[ex.exerciseId],
      onEditNote: () => editExerciseNote(context, ref, exerciseId: ex.exerciseId, name: name),
      onAddWarmup: () {
        final work = workWeight(ex, prev, progressKg: progress);
        if (work == null) {
          showToast(context, l10n.strength.enterFirstWeight, error: true);
          return;
        }
        final updated = withWarmups(ex, work, barbell: usesPlates(exercise?.equipment));
        final added = updated.sets.where((s) => s.type == SetType.warmup && !s.done).length;
        if (added == 0) {
          showToast(context, l10n.strength.noWarmupNeeded(plainNumber(work), ex.unit.symbol));
          return;
        }
        HapticFeedback.selectionClick();
        _updateExercise(ex.key, (_) => updated);
        showToast(context, l10n.strength.warmupAdded(added, plainNumber(work), ex.unit.symbol));
      },
      groupLabel: label,
      onJoinNext: () => _ctrl.update((w) => w.copyWith(exercises: joinWithNext(w.exercises, i))),
      onLeaveGroup: () => _ctrl.update((w) => w.copyWith(exercises: leaveGroup(w.exercises, i))),
      onReplace: () => _replace(active, i, data),
      onReorder: () => _reorder(active, data),
      onRemove: () => _removeWithUndo(
        l10n.strength.exerciseRemoved(name),
        (w) => w.copyWith(exercises: w.exercises.where((e) => e.key != ex.key).toList()),
      ),
    );
  }
}

/// Cuánto va de la sesión: tiempo, volumen y series.
class _Stats extends ConsumerWidget {
  const _Stats({required this.active, required this.volume});

  final ActiveWorkout active;
  final double volume;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final style = TextStyle(fontSize: 12, color: c.muted, fontFeatures: tabular);
    Widget stat(IconData icon, Widget text) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 15, color: c.primary), const SizedBox(width: 4), text]);
    return Padding(
      padding: const EdgeInsets.only(left: 12),
      child: Wrap(spacing: 16, runSpacing: 4, children: [
        stat(Icons.timer_outlined, SessionClock(active, style: style)),
        Tooltip(message: l10n.strength.volumeDoneHint, child: stat(Icons.scale_outlined, Text(formatVolume(volume, ref.watch(weightUnitProvider)), style: style))),
        stat(Icons.check, Text(l10n.strength.setsDone(doneSets(active)), style: style)),
      ]),
    );
  }
}
