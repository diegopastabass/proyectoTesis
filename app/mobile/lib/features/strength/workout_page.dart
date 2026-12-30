import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../core/common/units.dart';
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
import '../../ui/rpe.dart';
import '../../ui/widgets.dart';
import 'active_workout_pill.dart';
import 'exercise_block.dart';
import 'exercise_note_sheet.dart';
import 'exercise_widgets.dart';
import 'set_options.dart';
import 'unit_sheets.dart';

/// La sesión quedó abierta: ¿terminó con la última serie o recién ahora? Si quedó
/// olvidada ([forgotten]), "ahora" no es una respuesta posible y se puede elegir la
/// hora. Devuelve la hora de término (ms), o null si se cierra sin elegir.
Future<int?> askEndTime(BuildContext context, {required int startedAt, required int? lastSet, required int now, bool forgotten = false}) async {
  final c = context.colors;
  final start = DateTime.fromMillisecondsSinceEpoch(startedAt);
  // Sin series con hora (una sesión de una versión anterior), se propone una hora de entrenamiento.
  final proposed = lastSet ?? startedAt + 3600000;
  String took(int end) => formatDuration(((end - startedAt) / 60000).round());
  final chosen = await showModalBottomSheet<int>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    builder: (sheet) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l10n.common.whenDidYouFinish, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
        const SizedBox(height: 4),
        Text(
          '${forgotten || lastSet == null ? l10n.strength.startedAt(relativeDay(toDateKey(start)), clockAt(startedAt)) : l10n.strength.lastSetAgo(formatDuration(((now - lastSet) / 60000).round()))} '
          '${l10n.strength.durationMatters}',
          style: TextStyle(fontSize: 13, color: c.muted, height: 1.35),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => Navigator.pop(sheet, proposed),
          child: Text(lastSet == null ? l10n.strength.aboutAnHour : l10n.strength.atLastSet(clockAt(lastSet), took(lastSet))),
        ),
        const SizedBox(height: 8),
        if (forgotten)
          OutlinedButton(onPressed: () => Navigator.pop(sheet, _pickEnd), child: Text(l10n.strength.pickTime))
        else
          OutlinedButton(onPressed: () => Navigator.pop(sheet, now), child: Text(l10n.strength.atNow(clockAt(now), took(now)))),
      ]),
    ),
  );
  if (chosen != _pickEnd || !context.mounted) return chosen == _pickEnd ? null : chosen;
  final at = DateTime.fromMillisecondsSinceEpoch(proposed);
  final minutes = await pickTime(context, minutes: at.hour * 60 + at.minute, title: l10n.common.whenDidYouFinish);
  if (minutes == null) return null;
  // Una hora anterior a la de inicio es del día siguiente: la sesión pasó la medianoche.
  final sameDay = DateTime(start.year, start.month, start.day, 0, minutes);
  return (sameDay.isBefore(start) ? DateTime(start.year, start.month, start.day + 1, 0, minutes) : sameDay).millisecondsSinceEpoch;
}

/// Respuesta de [askEndTime] que pide elegir la hora (no es una hora posible).
const _pickEnd = -1;

/// Sesión en curso: marcar series, agregar ejercicios y terminar.
class WorkoutPage extends ConsumerStatefulWidget {
  const WorkoutPage({super.key});

  @override
  ConsumerState<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends ConsumerState<WorkoutPage> {
  late final TextEditingController _name = TextEditingController(text: ref.read(activeWorkoutProvider)?.name ?? '');
  bool _saving = false;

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
    if (set.type == SetType.warmup) return;
    final kg = parseAmount(set.kg);
    final reps = parseAmount(set.reps);
    if (kg == null || reps == null) return;
    final record = liveRecord(
      kg: toKg(kg, ex.unit),
      reps: reps,
      history: exerciseHistory(history, ex.exerciseId),
      doneToday: [
        for (var k = 0; k < ex.sets.length; k++)
          if (k != index && ex.sets[k].done && ex.sets[k].type != SetType.warmup)
            StrengthSet(type: ex.sets[k].type, kg: switch (parseAmount(ex.sets[k].kg)) { final v? => toKg(v, ex.unit), null => null }, reps: parseAmount(ex.sets[k].reps)),
      ],
    );
    if (record == null) return;
    HapticFeedback.heavyImpact();
    final name = ref.read(strengthDataProvider).value?.nameOf(ex.exerciseId) ?? l10n.strength.thisExercise;
    showToast(
      context,
      record.kind == RecordKind.weight
          ? l10n.strength.weightRecordToast(name, formatWeight(record.kg, ex.unit), formatWeight(record.previousKg, ex.unit))
          : l10n.strength.e1rmRecordToast(name, formatWeight(round1(record.kg), ex.unit), formatWeight(round1(record.previousKg), ex.unit)),
      icon: Icons.emoji_events,
    );
  }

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
  }

  Future<void> _finish(ActiveWorkout active, StrengthData data) async {
    if (doneSets(active) == 0) {
      showToast(context, l10n.strength.markOneSet, error: true);
      return;
    }
    final pending = pendingSets(active);
    if (pending > 0 &&
        !await confirm(context, l10n.strength.finishAnyway(pending),
            accept: l10n.common.finish)) {
      return;
    }
    // La hora de término es la de tocar Terminar, no la de responder el esfuerzo. Si la
    // sesión quedó abierta, se propone la de la última serie.
    var end = DateTime.now().millisecondsSinceEpoch;
    if (!mounted) return;
    final last = suggestedEnd(active, end);
    final forgotten = isForgotten(active, end);
    if (last != null || forgotten) {
      final chosen = await askEndTime(context, startedAt: active.startedAt, lastSet: last, now: end, forgotten: forgotten);
      if (chosen == null || !mounted) return;
      end = chosen;
    }
    // ¿Algún peso parece anotado en la otra unidad (kg en una máquina en libras)?
    final suspicions = suspectUnits(active, withUnitFixes(data.workouts, ref.read(unitIssuesProvider)));
    if (suspicions.isNotEmpty) {
      final fixes = await reviewUnits(context, suspicions, data.nameOf);
      if (fixes == null || !mounted) return;
      if (fixes.isNotEmpty) {
        active = applyUnitFixes(active, fixes);
        _ctrl.set(active);
      }
    }
    if (!mounted) return;
    final answer = await askSessionRpe(context, title: l10n.strength.howHardWorkout);
    if (answer == null || !mounted) return;
    setState(() => _saving = true);
    // Se leen antes de esperar: si la pantalla se cierra mientras se guarda, la
    // sesión igual debe quedar cerrada.
    final ctrl = _ctrl;
    final actions = ref.read(strengthActionsProvider);
    try {
      final id = await actions.saveWorkout(finishWorkout(active, end, data.nameOf, rpe: answer.rpe));
      ctrl.set(null);
      if (!mounted) return;
      context.go('/fuerza/historial/$id?nuevo=1');
    } on Object catch (e) {
      if (!mounted) return;
      showToast(context, errorMessage(e), error: true);
      setState(() => _saving = false);
    }
  }

  void _discard() {
    // El aviso puede tocarse con esta pantalla ya cerrada: se usa el contenedor, no `ref`.
    final container = ProviderScope.containerOf(context, listen: false);
    final before = container.read(activeWorkoutProvider);
    _ctrl.set(null);
    if (before != null) {
      showUndo(context, l10n.strength.workoutDiscarded, () {
        // Solo si mientras tanto no se empezó otro.
        if (container.read(activeWorkoutProvider) == null) container.read(activeWorkoutProvider.notifier).set(before);
      });
    }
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
      final volume = activeVolume(active);
      final done = doneSets(active);
      final rest = active.rest;
      return Stack(children: [
        Positioned.fill(child: _body(active, data, volume, done, resting: rest != null)),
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
      ]);
    }));
  }

  Widget _body(ActiveWorkout active, StrengthData data, double volume, int done, {required bool resting}) {
    final c = context.colors;
    // La última sesión de cada ejercicio, sin arrastrar registros en la unidad equivocada.
    final history = withUnitFixes(data.workouts, ref.watch(unitIssuesProvider));
    // Sin ícono: ese ancho lo aprovecha el nombre de la sesión.
    final finish = FilledButton(onPressed: _saving ? null : () => _finish(active, data), child: Text(l10n.common.finish));
    Widget stat(IconData icon, Widget text) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 15, color: c.primary), const SizedBox(width: 4), text]);
    // Con el descanso a la vista, el final de la lista queda sobre la barra.
    return PageBody(gap: 12, bottomPadding: resting ? 130 : 48, children: [
      AppCard(
        padding: const EdgeInsets.fromLTRB(4, 12, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            IconButton(
              tooltip: l10n.strength.minimize,
              onPressed: () => context.canPop() ? context.pop() : context.go('/fuerza'),
              icon: const Icon(Icons.keyboard_arrow_down),
            ),
            Expanded(
              child: TextField(
                controller: _name,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.fgStrong),
                decoration: const InputDecoration(filled: false, border: InputBorder.none, enabledBorder: InputBorder.none, isDense: true),
                onChanged: (v) => _ctrl.update((w) => w.copyWith(name: v)),
              ),
            ),
            IconButton(tooltip: l10n.strength.discardWorkout, onPressed: _discard, icon: Icon(Icons.delete_outline, color: c.danger)),
            if (!largeText(context)) finish,
          ]),
          if (largeText(context)) ...[const SizedBox(height: 4), finish],
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Wrap(spacing: 16, runSpacing: 4, children: [
            stat(Icons.timer_outlined, SessionClock(active, style: TextStyle(fontSize: 12, color: c.muted))),
            Tooltip(
              message: l10n.strength.volumeDoneHint,
              child: stat(
                Icons.scale_outlined,
                Text(formatVolume(volume, ref.watch(weightUnitProvider)), style: TextStyle(fontSize: 12, color: c.muted, fontFeatures: tabular)),
              ),
            ),
            stat(Icons.check, Text(l10n.strength.setsDone(done), style: TextStyle(fontSize: 12, color: c.muted))),
            ]),
          ),
        ]),
      ),
      if (active.exercises.isEmpty)
        AppCard(
          child: EmptyState(icon: Icons.fitness_center, title: l10n.strength.addFirstExercise, message: l10n.strength.addFirstExerciseHint),
        ),
      for (var i = 0; i < active.exercises.length; i++)
        () {
          final ex = active.exercises[i];
          final labels = groupLabels([for (final e in active.exercises) e.group]);
          final prev = previousFor(ex, history, active.startedAt, earlier: earlierSetsOf(active, i));
          final progress = progressionKg(ex, prev, step: progressionStepIn(data.exercise(ex.exerciseId), ex.unit));
          final range = ex.sets.where((s) => s.type != SetType.warmup && s.targetRepsMax != null).firstOrNull;
          return ExerciseBlock(
            note: range == null ? null : l10n.strength.targetReps(repsRangeLabel(range.targetReps, range.targetRepsMax)),
            highlight: progress == null
                ? null
                : l10n.strength.progressTip(formatWeight(progress, ex.unit), plainNumber(range?.targetReps)),
            key: ValueKey(ex.key),
            index: i,
            total: active.exercises.length,
            exercise: data.exercise(ex.exerciseId),
            name: data.nameOf(ex.exerciseId),
            previous: prev,
            unit: ex.unit,
            onUnitChange: (to) => _switchUnit(ex, to),
            rows: [
              for (var j = 0; j < ex.sets.length; j++)
                () {
                  final s = ex.sets[j];
                  final hint = suggestion(s, prev[j], progressKg: progress);
                  return SetRow(key: s.key, type: s.type, kg: s.kg, reps: s.reps, done: s.done, hintKg: hint.kg, hintReps: hint.reps);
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
            onAddDrop: (j) => _updateExercise(ex.key, (e) => e.withSets(insertDrop(e.sets, j, fromKg: suggestion(e.sets[j], prev[j], progressKg: progress).kg, unit: e.unit))),
            restSec: ex.restSec,
            onRestChange: (sec) => _updateExercise(ex.key, (e) => e.withRest(sec)),
            onToggleDone: (j) {
              final now = DateTime.now().millisecondsSinceEpoch;
              // Al desmarcar la serie que lo empezó, el descanso se detiene.
              final stopRest = restBelongsTo(active, ex.sets[j]);
              final next = toggleDone(ex.sets[j], prev[j], progressKg: progress, unit: ex.unit, now: now);
              if (next == null) {
                showToast(context, l10n.strength.enterReps, error: true);
                return;
              }
              if (next.done) HapticFeedback.lightImpact();
              _updateExercise(ex.key, (e) => e.withSets([for (var k = 0; k < e.sets.length; k++) k == j ? next : e.sets[k]]));
              if (stopRest) _ctrl.update((w) => w.withRest(null));
              if (next.done) _checkRecord(ex, next, j, history);
              // En una superserie el descanso va al terminar la vuelta.
              final after = ref.read(activeWorkoutProvider)?.exercises ?? const <DraftExercise>[];
              final at = after.indexWhere((e) => e.key == ex.key);
              final rest = next.done && at >= 0 ? restAfterInWorkout(after, at, j) : null;
              if (rest != null) unawaited(_startRest(rest));
            },
            userNote: ref.watch(exerciseNotesProvider).value?[ex.exerciseId],
            onEditNote: () => editExerciseNote(context, ref, exerciseId: ex.exerciseId, name: data.nameOf(ex.exerciseId)),
            onAddWarmup: () {
              final work = workWeight(ex, prev, progressKg: progress);
              if (work == null) {
                showToast(context, l10n.strength.enterFirstWeight, error: true);
                return;
              }
              final updated = withWarmups(ex, work, barbell: usesPlates(data.exercise(ex.exerciseId)?.equipment));
              final added = updated.sets.where((s) => s.type == SetType.warmup && !s.done).length;
              if (added == 0) {
                showToast(context, l10n.strength.noWarmupNeeded(plainNumber(work), ex.unit.symbol));
                return;
              }
              HapticFeedback.selectionClick();
              _updateExercise(ex.key, (_) => updated);
              showToast(context, l10n.strength.warmupAdded(added, plainNumber(work), ex.unit.symbol));
            },
            groupLabel: labels[i],
            onJoinNext: () => _ctrl.update((w) => w.copyWith(exercises: joinWithNext(w.exercises, i))),
            onLeaveGroup: () => _ctrl.update((w) => w.copyWith(exercises: leaveGroup(w.exercises, i))),
            onMove: (d) => _ctrl.update((w) {
              final list = [...w.exercises];
              final item = list.removeAt(i);
              list.insert(i + d, item);
              return w.copyWith(exercises: list);
            }),
            onRemove: () => _removeWithUndo(
                  l10n.strength.exerciseRemoved(data.nameOf(ex.exerciseId)),
                  (w) => w.copyWith(exercises: w.exercises.where((e) => e.key != ex.key).toList()),
                ),
          );
        }(),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
        onPressed: () async {
          final exercise = await pickExercise(context, selected: active.exercises.map((e) => e.exerciseId).toList());
          if (exercise == null) return;
          _ctrl.update((w) => w.copyWith(exercises: [
                ...w.exercises,
                DraftExercise(
                  key: newKey(),
                  exerciseId: exercise.id,
                  sets: setsForNewExercise(exercise.id, data.workouts),
                  restSec: restForNewExercise(exercise.id, data.workouts),
                  unit: unitForExercise(exercise.id, data.workouts, fallback: ref.read(weightUnitProvider)),
                ),
              ]));
        },
        icon: const Icon(Icons.add),
        label: Text(l10n.strength.addExercise),
      ),
      // Al final de la lista, donde se llega tras la última serie.
      if (active.exercises.isNotEmpty) ...[
        const SizedBox(height: 4),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          onPressed: _saving ? null : () => _finish(active, data),
          icon: const Icon(Icons.check),
          label: Text(l10n.strength.finishWorkout),
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: c.danger),
          onPressed: _discard,
          child: Text(l10n.strength.discardWorkout),
        ),
      ],
    ]);
  }
}
