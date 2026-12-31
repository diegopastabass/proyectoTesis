import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/strength_providers.dart';
import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../core/common/units.dart';
import '../../core/strength/alternatives.dart';
import '../../core/strength/insights.dart';
import '../../core/strength/models.dart';
import '../../core/strength/records.dart';
import '../../core/strength/session.dart';
import '../../core/strength/stats.dart';
import '../../ui/format.dart';
import '../../ui/trend_chart.dart';
import '../../ui/widgets.dart';
import '../muscles/session_muscles.dart';
import 'add_to_routine.dart';
import 'exercise_form.dart';
import 'exercise_note_sheet.dart';
import 'exercise_picker.dart';
import 'exercise_widgets.dart';
import 'log_sheets.dart';
import 'unit_history_widgets.dart';
import '../../data/ai/ai_service.dart';
import '../../l10n/l10n.dart';
import '../share/share_page.dart';

enum _Metric {
  e1rm,
  maxKg,
  volume,
  reps,
  seconds,
  meters,
  plates;

  String get label => l10n.strength.metric(name).$1;
  String get hint => l10n.strength.metric(name).$2;

  String unitLabel(WeightUnit unit) => switch (this) {
        _Metric.reps => 'reps',
        _Metric.seconds => 's',
        _Metric.meters => 'm',
        _Metric.plates => '',
        _ => unit.symbol,
      };

  /// Valor en la unidad del ejercicio (los pesos se guardan en kg). `factor`: 2 si el peso
  /// de las mancuernas se muestra sumado; el volumen ya cuenta las dos.
  double value(ExerciseSession s, WeightUnit unit, double factor) => switch (this) {
        _Metric.e1rm => round1(fromKg(s.best1RM * factor, unit)),
        _Metric.maxKg => fromKg(s.maxKg * factor, unit),
        _Metric.volume => fromKg(s.volume, unit),
        _Metric.reps => s.maxReps,
        _Metric.seconds => s.seconds,
        _Metric.meters => s.meters,
        _Metric.plates => s.plates,
      };
}

class ExerciseDetailPage extends ConsumerWidget {
  const ExerciseDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncView(ref.watch(strengthDataProvider), builder: (data) {
      final exercise = data.exercise(id);
      final fallback = data.workouts.expand((w) => w.exercises).where((e) => e.exerciseId == id).firstOrNull?.name;
      if (exercise == null && fallback == null) return LoadingView(text: l10n.strength.exerciseNotFound);
      return _ExerciseDetail(key: ValueKey(id), id: id, exercise: exercise, name: exercise?.name ?? fallback!, workouts: data.workouts);
    });
  }
}

class _ExerciseDetail extends ConsumerStatefulWidget {
  const _ExerciseDetail({super.key, required this.id, required this.exercise, required this.name, required this.workouts});

  final String id;
  final Exercise? exercise;
  final String name;
  final List<Workout> workouts;

  @override
  ConsumerState<_ExerciseDetail> createState() => _ExerciseDetailState();
}

class _ExerciseDetailState extends ConsumerState<_ExerciseDetail> {
  _Metric? _metric;

  Future<void> _edit(Exercise e) async {
    await showExerciseForm(context, exercise: e);
  }

  /// Une un ejercicio propio con otro del catálogo: dos nombres para lo mismo parten el
  /// progreso en dos.
  Future<void> _merge(Exercise e) async {
    final to = await pickExercise(context, title: l10n.gym.mergeTitle, selected: [e.id]);
    if (to == null || to.id == e.id || !mounted) return;
    final sessions = widget.workouts.where((w) => w.exercises.any((x) => x.exerciseId == e.id)).length;
    if (!await confirm(context, l10n.gym.mergeAsk(e.name, to.name, sessions), accept: l10n.gym.merge) || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final colors = context.colors;
    Future<void> Function()? undo;
    final actions = ref.read(strengthActionsProvider);
    if (!await runGuarded(context, () async => undo = await actions.mergeExercise(e, to))) return;
    showUndoOn(messenger, colors, l10n.gym.merged(to.name), () => undo?.call().ignore(), icon: Icons.merge);
    if (mounted) context.pushReplacement('/fuerza/ejercicios/${Uri.encodeComponent(to.id)}');
  }

  Future<void> _delete(Exercise e) async {
    final used = (ref.read(routinesProvider).value ?? const <Routine>[]).where((r) => r.exercises.any((x) => x.exerciseId == e.id)).length;
    if (used > 0) {
      showToast(context, l10n.gym.usedInRoutines(used), error: true);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final colors = context.colors;
    final actions = ref.read(strengthActionsProvider);
    if (!await runGuarded(context, () => actions.deleteCustomExercise(e.id))) return;
    showUndoOn(messenger, colors, l10n.gym.exerciseDeleted(e.name), () => actions.saveCustomExercise(e).ignore());
    if (mounted) context.canPop() ? context.pop() : context.go('/fuerza/ejercicios');
  }

  Future<void> _logMode() async {
    final setup = ref.read(setupForProvider)(widget.id);
    final choice = await chooseLogMode(context, exerciseId: widget.id, name: widget.name, exercise: widget.exercise, current: LogChoice(setup.mode, pair: setup.pair, sum: setup.sum));
    if (choice == null || !mounted) return;
    final actions = ref.read(gymActionsProvider);
    await runGuarded(context, () async {
      await actions.setMode(widget.id, choice.mode, pair: choice.pair == setup.pair ? null : choice.pair);
      if (choice.pair && choice.sum != setup.sum) await actions.setSumDumbbells(choice.sum);
    });
  }

  Widget _menu(Exercise e) {
    final c = context.colors;
    final t = l10n.gym;
    PopupMenuItem<VoidCallback> item(IconData icon, String text, VoidCallback onTap, {Color? color}) => PopupMenuItem(
          value: onTap,
          child: Row(children: [
            Icon(icon, size: 20, color: color ?? c.muted),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: TextStyle(color: color))),
          ]),
        );
    return PopupMenuButton<VoidCallback>(
      tooltip: t.exerciseOptions,
      icon: Icon(Icons.more_vert, color: c.muted),
      onSelected: (run) => run(),
      itemBuilder: (_) => [
        item(Icons.tune, t.howToLog, _logMode),
        if (exerciseHistory(widget.workouts, widget.id).isNotEmpty) item(Icons.ios_share, l10n.progress.shareRecord, () => context.push(sharePath(ShareKind.marca, widget.id))),
        if (e.custom) ...[
          item(Icons.edit_outlined, t.editExercise, () => _edit(e)),
          item(Icons.merge, t.mergeExercise, () => _merge(e)),
          item(Icons.delete_outline, t.deleteExercise, () => _delete(e), color: c.danger),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final all = exerciseHistory(widget.workouts, widget.id);
    // La curva y las mejores marcas comparan solo lo anotado igual que la última vez.
    final mode = all.isEmpty ? LogMode.weight : all.last.mode;
    final history = [for (final h in all) if (h.mode == mode) h];
    final factor = ref.watch(loadFactorProvider(widget.id));
    final weighted = history.any((h) => h.maxKg > 0);
    // Solo con series largas no hay 1RM que estimar.
    final hasE1rm = history.any((h) => h.best1RM > 0);
    final metrics = switch (mode) {
      LogMode.time => [_Metric.seconds, if (weighted) _Metric.maxKg],
      LogMode.distance => [_Metric.meters, if (weighted) _Metric.maxKg],
      LogMode.plates => [_Metric.plates, _Metric.reps],
      _ => [if (hasE1rm) _Metric.e1rm, if (weighted) _Metric.maxKg, if (history.any((h) => h.volume > 0)) _Metric.volume, _Metric.reps],
    };
    final metric = metrics.contains(_metric) ? _metric! : metrics.first;
    final points = [
      for (final h in history)
        if (metric != _Metric.e1rm || h.best1RM > 0) h,
    ];
    final exercise = widget.exercise;
    // La unidad en que se anotó la última vez (la de la máquina) o la preferida.
    final unit = unitForExercise(widget.id, widget.workouts, fallback: ref.watch(weightUnitProvider));

    String set(ExerciseSession h) => formatStrengthSet(h.best, unit: unit, mode: h.mode, factor: factor);
    final best = history.isEmpty ? null : bestSession(history);
    final best1RM = history.fold(0.0, (m, h) => math.max(m, h.best1RM));
    final bestReps = history.fold(0.0, (m, h) => math.max(m, h.maxReps));
    final bestVolume = history.fold(0.0, (m, h) => math.max(m, h.volume));
    final records = strengthRecords([for (final w in widget.workouts) if (w.exercises.any((e) => e.exerciseId == widget.id)) w]).where((r) => r.exerciseId == widget.id).firstOrNull;

    return PageBody(children: [
      PageHeader(
        title: widget.name,
        onBack: () => context.canPop() ? context.pop() : context.go('/fuerza/ejercicios'),
        actions: [if (exercise != null) ...[FavoriteButton(exercise), _menu(exercise)]],
      ),
      UnitIssuesBanner(exerciseId: widget.id),
      () {
        final note = ref.watch(exerciseNotesProvider).value?[widget.id] ?? '';
        return AppCard(
          onTap: () => editExerciseNote(context, ref, exerciseId: widget.id, name: widget.name),
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Icon(Icons.sticky_note_2_outlined, size: 18, color: note.isEmpty ? c.muted : c.warning),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                note.isEmpty ? l10n.strength.addNoteLong : note,
                style: TextStyle(fontSize: 13, color: note.isEmpty ? c.muted : c.fgStrong, height: 1.3),
              ),
            ),
            Icon(Icons.edit_outlined, size: 16, color: c.faint),
          ]),
        );
      }(),
      if (exercise != null)
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!exercise.custom) ...[ExerciseAnimation(exercise), const SizedBox(height: 10)],
          Semantics(
            container: true,
            child: AppCard(
              padding: const EdgeInsets.all(12),
              child: largeText(context)
                  ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Center(child: ExerciseMuscles(exercise)), const SizedBox(height: 10), MuscleChips(exercise)])
                  : Row(children: [ExerciseMuscles(exercise), const SizedBox(width: 14), Expanded(child: MuscleChips(exercise))]),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.tonalIcon(onPressed: () => addToRoutine(context, ref, exercise), icon: const Icon(Icons.playlist_add), label: Text(l10n.muscles.addToRoutine)),
          if (!exercise.custom) ...[const SizedBox(height: 10), _Instructions(exercise.id)],
        ]),
      if (history.isEmpty)
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Icon(Icons.fitness_center, color: c.primary),
            const SizedBox(height: 6),
            Text(l10n.strength.noExerciseHistory,
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.muted)),
          ]),
        )
      else ...[
        TileGrid(children: [
          if (best != null) StatTile(icon: Icons.emoji_events_outlined, label: l10n.strength.bestSet, value: set(best)),
          if (hasE1rm) StatTile(icon: Icons.scale_outlined, label: l10n.strength.estimatedOneRm, value: formatWeight(round1(best1RM) * factor, unit)),
          if (mode.countsReps) StatTile(icon: Icons.repeat, label: l10n.strength.mostReps, value: plainNumber(bestReps)),
          if (bestVolume > 0) StatTile(icon: Icons.scale_outlined, label: l10n.strength.mostVolume, value: formatVolume(bestVolume, unit)),
        ]),
        AppCard(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(l10n.nav.progress, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
            const SizedBox(height: 8),
            if (metrics.length > 1) ChoicePills<_Metric>(
              scrollable: true,
              options: metrics,
              selected: metric,
              onSelected: (m) => setState(() => _metric = m),
              label: (m) => m.label,
            ),
            const SizedBox(height: 8),
            TrendChart<ExerciseSession>(
              key: ValueKey(metric),
              points: [for (final h in points) TrendPoint(date: h.date, value: metric.value(h, unit, factor), data: h)],
              unit: metric.unitLabel(unit),
              label: l10n.strength.metricOf(metric.label, widget.name),
              format: metric == _Metric.volume ? (n) => formatNumber(jsRound(n), maxFractionDigits: 0) : formatKg,
              axisFormat: metric == _Metric.volume ? compactNumber : formatKg,
              minPad: switch (metric) {
                _Metric.volume => 50,
                _Metric.reps || _Metric.plates => 1,
                _Metric.seconds || _Metric.meters => 5,
                _ => unit == WeightUnit.kg ? 2.5 : 5,
              },
              compareLabel: l10n.common.vsLast,
              detail: (s) => l10n.strength.bestSetLine(set(s), s.sets),
              onSelect: (s) => context.openDetail('/fuerza/historial/${s.workoutId}'),
            ),
            if (points.length == 1)
              Text(l10n.strength.needSecondSession, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: c.faint)),
            Text('${metric.hint}.', style: TextStyle(fontSize: 11, color: c.faint)),
          ]),
        ),
        if (records != null && records.byReps.isNotEmpty) _RecordsTable(records: records, unit: unit, factor: factor),
        CardList(header: CardHeader(l10n.nav.history), children: [
          for (final h in all.reversed)
            InkWell(
              onTap: () => context.openDetail('/fuerza/historial/${h.workoutId}'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(children: [
                  Expanded(child: Text(capitalize(longDate(h.date)), style: TextStyle(fontSize: 14, color: c.muted))),
                  Text(l10n.strength.nSets(h.sets), style: TextStyle(fontSize: 12, color: c.faint)),
                  SizedBox(
                    width: 100,
                    child: Text(
                      set(h),
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong, fontFeatures: tabular),
                    ),
                  ),
                  Icon(Icons.chevron_right, color: c.faint),
                ]),
              ),
            ),
        ]),
      ],
      if (exercise != null) _Alternatives(exercise),
    ]);
  }
}

/// El mayor peso para cada cantidad de repeticiones (R23.6). Las filas que no dicen nada
/// nuevo (el mismo peso para más repeticiones) se omiten.
class _RecordsTable extends StatelessWidget {
  const _RecordsTable({required this.records, required this.unit, required this.factor});

  final ExerciseRecords records;
  final WeightUnit unit;
  final double factor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final all = records.byReps.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    final rows = [
      for (final (i, e) in all.indexed)
        if (i + 1 == all.length || all[i + 1].value.value < e.value.value) e,
    ];
    return CardList(header: CardHeader(l10n.gym.records, icon: Icons.emoji_events_outlined), children: [
      for (final e in rows)
        InkWell(
          onTap: () => context.openDetail('/fuerza/historial/${e.value.sourceId}'),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: SideBySide(
                gap: 8,
                Text(l10n.gym.atLeast(e.key), style: TextStyle(fontSize: 14, color: c.fg)),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(relativeDay(e.value.date), style: TextStyle(fontSize: 12, color: c.faint)),
                  const SizedBox(width: 10),
                  Text(formatWeight(e.value.value * factor, unit), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.fgStrong, fontFeatures: tabular)),
                ]),
              ),
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
        child: Text(l10n.gym.recordsHint, style: TextStyle(fontSize: 11.5, height: 1.3, color: c.faint)),
      ),
    ]);
  }
}

/// Otros ejercicios que trabajan lo mismo con el equipo disponible.
class _Alternatives extends ConsumerWidget {
  const _Alternatives(this.exercise);

  final Exercise exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = alternativesFor(
      exercise,
      ref.watch(exercisesProvider).value?.exercises ?? const [],
      workouts: ref.watch(workoutsProvider).value ?? const [],
      equipment: equipmentOf(ref.watch(athleteProfileProvider).value?.equipment),
      favorites: ref.watch(exercisePrefsProvider).favorites,
      limit: 5,
    );
    if (list.isEmpty) return const SizedBox.shrink();
    return CardList(header: CardHeader(l10n.gym.alternatives, icon: Icons.swap_horiz), children: [
      for (final a in list) AlternativeTile(a, onTap: () => context.openDetail('/fuerza/ejercicios/${Uri.encodeComponent(a.exercise.id)}')),
    ]);
  }
}

/// Instrucciones del catálogo original (en inglés), pedidas solo si el usuario las quiere ver.
class _Instructions extends ConsumerStatefulWidget {
  const _Instructions(this.id);

  final String id;

  @override
  ConsumerState<_Instructions> createState() => _InstructionsState();
}

class _InstructionsState extends ConsumerState<_Instructions> {
  Future<List<String>>? _steps;

  /// Traducción al español (null mientras no se pide, si no hay asistente o si la app está
  /// en inglés, que es como vienen).
  Future<List<String>>? _spanish;
  bool _showOriginal = false;

  /// Carga las instrucciones (en inglés) y, si hay asistente, su traducción: la
  /// guardada en el teléfono o una nueva.
  void _load() {
    final steps = ref.read(lookupProvider).exerciseInstructions(widget.id);
    final ai = ref.read(aiServiceProvider);
    final store = ref.read(localStoreProvider);
    // Se lee antes de esperar: tras la descarga la pantalla puede estar cerrada.
    final nameEn = ref.read(exercisesProvider).value?.byId[widget.id]?.nameEn;
    setState(() {
      _steps = steps;
      _spanish = ai.mode == AiMode.off || l10n.language == AppLanguage.en
          ? null
          : steps.then((en) async {
              if (en.isEmpty) return en;
              final cached = store.translatedSteps(widget.id);
              if (cached != null) return cached;
              final name = nameEn ?? widget.id.replaceAll('_', ' ');
              final es = await ai.translateSteps(name, en);
              // El ejemplo del modo demostración no se guarda como traducción.
              if (ai.mode == AiMode.gemini) await store.setTranslatedSteps(widget.id, es);
              return es;
            });
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_steps == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.menu_book_outlined, size: 18),
          label: Text(l10n.strength.instructions),
        ),
      );
    }
    return FutureBuilder<List<String>>(
      future: _steps,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const LoadingView();
        if (snap.hasError) {
          return Row(children: [
            Text(l10n.strength.instructionsFailed, style: TextStyle(fontSize: 12, color: c.danger)),
            TextButton(
              onPressed: _load,
              child: Text(l10n.common.retry),
            ),
          ]);
        }
        final original = snap.data ?? const [];
        Widget card(List<String> steps, String title, {Widget? footer}) => AppCard(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.muted)),
                const SizedBox(height: 6),
                if (steps.isEmpty) Text(l10n.strength.noInstructions, style: TextStyle(fontSize: 12, color: c.faint)),
                for (var i = 0; i < steps.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('${i + 1}. ${steps[i]}', style: TextStyle(fontSize: 12, color: c.fg, height: 1.45)),
                  ),
                ?footer,
              ]),
            );
        final spanish = _spanish;
        if (spanish == null || original.isEmpty) return card(original, l10n.strength.instructionsInEnglish);
        return FutureBuilder<List<String>>(
          future: spanish,
          builder: (context, es) {
            if (es.connectionState != ConnectionState.done) {
              return card(original, l10n.strength.instructionsInEnglish, footer: Text(l10n.strength.translating, style: TextStyle(fontSize: 11, color: c.muted)));
            }
            if (es.hasError || _showOriginal) {
              return card(
                original,
                l10n.strength.instructionsInEnglish,
                footer: es.hasError
                    ? Text(l10n.strength.translationFailed(es.error is AiException ? (es.error! as AiException).message : ''), style: TextStyle(fontSize: 11, color: c.faint))
                    : TextButton(onPressed: () => setState(() => _showOriginal = false), child: Text(l10n.strength.seeTranslated)),
              );
            }
            return card(
              es.data ?? original,
              l10n.strength.instructions,
              footer: Row(children: [
                Expanded(child: Text(l10n.strength.translatedByAssistant, style: TextStyle(fontSize: 11, color: c.faint))),
                TextButton(onPressed: () => setState(() => _showOriginal = true), child: Text(l10n.strength.seeOriginal)),
              ]),
            );
          },
        );
      },
    );
  }
}
