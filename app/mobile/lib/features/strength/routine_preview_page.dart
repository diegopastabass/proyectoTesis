/// Vista previa de una rutina (R22.1): qué trae, cuánto dura y cómo fue la última vez. Lo
/// que se cambia aquí vale solo por hoy, y el tiempo corre desde «Empezar».
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/awards_providers.dart';
import '../../app/navigation.dart';
import '../../app/plan_providers.dart';
import '../../app/providers.dart';
import '../../app/strength_providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/strength/models.dart';
import '../../core/strength/muscles.dart';
import '../../core/strength/preview.dart';
import '../../core/strength/session.dart';
import '../../core/strength/stats.dart';
import '../../core/training/recovery.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import '../muscles/session_muscles.dart';
import 'exercise_widgets.dart';
import 'gyms_pages.dart';
import 'start_workout.dart';

class RoutinePreviewPage extends ConsumerWidget {
  const RoutinePreviewPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        body: AsyncView(ref.watch(strengthDataProvider), builder: (data) {
          final routine = data.routines.where((r) => r.id == id).firstOrNull;
          if (routine == null) return LoadingView(text: l10n.strength.routineNotFound);
          return _Preview(key: ValueKey(id), routine: routine, data: data);
        }),
      );
}

class _Preview extends ConsumerStatefulWidget {
  const _Preview({super.key, required this.routine, required this.data});

  final Routine routine;
  final StrengthData data;

  @override
  ConsumerState<_Preview> createState() => _PreviewState();
}

class _PreviewState extends ConsumerState<_Preview> {
  /// Ejercicios que hoy no se hacen, y series que se suman o se quitan, por posición.
  final _skipped = <int>{};
  final _extra = <int, int>{};

  /// Se prefiere la rutina completa a la versión de hoy (más suave o con el volumen del plan).
  bool _full = false;

  /// La rutina de la que se parte.
  Routine get _base => _full ? widget.routine : ref.read(tunedRoutineProvider(widget.routine.id)) ?? widget.routine;

  bool get _changed => _skipped.isNotEmpty || _extra.values.any((n) => n != 0);

  /// Las series de hoy. Se suman y se quitan series de trabajo, desde la última: el calentamiento
  /// se queda, y una bajada de peso se va con la serie a la que pertenece.
  List<StrengthSet> _setsOf(int i) {
    final sets = _base.exercises[i].sets;
    final n = _extra[i] ?? 0;
    final work = [for (final (k, s) in sets.indexed) if (countsAsSet(s)) k];
    if (n >= 0) return [...sets, for (var k = 0; k < n; k++) sets.isEmpty ? const StrengthSet() : _plain(sets[work.lastOrNull ?? sets.length - 1])];
    // Siempre queda una, también al pasar a la versión más corta de la rutina.
    final keep = math.max(1, work.length + n);
    return keep >= work.length ? sets : sets.take(work[keep]).toList();
  }

  int _workSets(int i) => _setsOf(i).where(countsAsSet).length;

  StrengthSet _plain(StrengthSet s) => s.type == SetType.normal ? s : StrengthSet(kg: s.kg, reps: s.reps, repsMax: s.repsMax);

  Routine get _today => _base.copyWith(exercises: [
        for (final (i, e) in _base.exercises.indexed)
          if (!_skipped.contains(i)) e.withSets(_setsOf(i)),
      ]);

  void _change(int i, int delta) {
    if (_workSets(i) + delta < 1) return;
    HapticFeedback.selectionClick();
    setState(() => _extra[i] = (_extra[i] ?? 0) + delta);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.gym;
    final data = widget.data;
    final r = widget.routine;
    final tuning = ref.watch(tuningProvider);
    final tuned = ref.watch(tunedRoutineProvider(r.id)) ?? r;
    int count(Routine x) => x.exercises.fold(0, (n, e) => n + e.sets.where(countsAsSet).length);
    final difference = count(tuned) - count(r);
    final today = _today;
    final estimate = _changed || !identical(_base.exercises, r.exercises) ? estimateRoutine(today.exercises) : estimateRoutine(r.exercises, routineId: r.id, workouts: data.workouts);
    final last = lastOfRoutine(r.id, data.workouts);
    final reason = routineReadiness(r, data.exercise, ref.watch(recoveryProvider)).reason(todayKey());
    final sets = count(today);
    return Column(children: [
      Expanded(
        child: PageBody(gap: 12, children: [
          PageHeader(
            title: r.name,
            subtitle: r.folder.isEmpty ? t.preview : r.folder,
            onBack: () => context.backOr('/fuerza'),
            actions: [
              IconButton(
                tooltip: l10n.strength.editRoutine,
                onPressed: () {
                  // Se toma antes de cerrar: después, esta pantalla ya no está en el árbol.
                  final router = GoRouter.of(context);
                  if (router.canPop()) router.pop();
                  router.push('/fuerza/rutinas/${r.id}');
                },
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          TileGrid(columns: 3, children: [
            StatTile(icon: Icons.timer_outlined, label: t.duration, value: '~${formatDuration(estimate.minutes)}', tooltip: estimate.fromHistory ? t.durationFromHistory : t.durationFromSets),
            StatTile(icon: Icons.layers_outlined, label: l10n.common.sets, value: '$sets'),
            StatTile(
              icon: Icons.history,
              label: t.lastTime,
              value: last == null ? t.never : shortDate(last.date),
              onTap: last == null ? null : () => context.openDetail('/fuerza/historial/${last.id}'),
            ),
          ]),
          if (difference != 0)
            AppCard(
              child: SwitchListTile.adaptive(
                value: !_full,
                onChanged: (on) => setState(() => _full = !on),
                secondary: Icon(difference < 0 ? Icons.spa_outlined : Icons.trending_up, color: c.primary),
                title: Text(tuning.easier || tuning.deload ? l10n.adapt.lighterRoutine : l10n.adapt.volumeTag(tuning.volume), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
                subtitle: Text(
                  tuning.easier || tuning.deload ? l10n.adapt.lighterRoutineHint(-difference) : l10n.adapt.volumeHint(difference),
                  style: TextStyle(fontSize: 13, height: 1.35, color: c.muted),
                ),
              ),
            ),
          if (r.note.isNotEmpty)
            AppCard(
              padding: const EdgeInsets.all(12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.sticky_note_2_outlined, size: 18, color: c.warning),
                const SizedBox(width: 10),
                Expanded(child: Text(r.note, style: TextStyle(fontSize: 13, height: 1.35, color: c.fgStrong))),
              ]),
            ),
          if (reason != null)
            AppCard(
              padding: const EdgeInsets.all(12),
              onTap: () => context.openDetail('/progreso/musculos?capa=recovery'),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.battery_charging_full, size: 18, color: c.warning),
                const SizedBox(width: 10),
                Expanded(child: Text(reason, style: TextStyle(fontSize: 13, height: 1.35, color: c.fg))),
              ]),
            ),
          const GymPicker(),
          CardList(header: CardHeader(l10n.nav.exercises, trailing: _changed ? Text(t.onlyToday, style: TextStyle(fontSize: 12, color: c.primary)) : null), children: [
            for (final (i, e) in r.exercises.indexed)
              _ExerciseRow(
                exercise: data.exercise(e.exerciseId),
                name: data.nameOf(e.exerciseId),
                line: _line(e, i, last),
                sets: _workSets(i),
                skipped: _skipped.contains(i),
                onSkip: () {
                  HapticFeedback.selectionClick();
                  setState(() => _skipped.contains(i) ? _skipped.remove(i) : _skipped.add(i));
                },
                onChange: (d) => _change(i, d),
              ),
          ]),
          SessionMuscles(title: l10n.muscles.works, sets: routineMuscleSets(today.exercises, data.exercise)),
        ]),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: today.exercises.isEmpty ? null : () => startWorkout(context, ref, routine: today, replace: true),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(l10n.common.start),
          ),
        ),
      ),
    ]);
  }

  /// "8–12 reps · última vez 60 kg × 10".
  String _line(RoutineExercise e, int i, Workout? last) {
    final setup = ref.watch(setupForProvider)(e.exerciseId, unit: e.unit, mode: e.mode);
    final target = e.sets.where((s) => s.type != SetType.warmup).firstOrNull;
    final best = [
      for (final w in [?last, ...widget.data.workouts])
        if (bestSetIn(w, e.exerciseId) case final s?) (w, s),
    ].firstOrNull;
    final factor = ref.watch(loadFactorProvider(e.exerciseId));
    final warmups = e.sets.where((s) => s.type == SetType.warmup).length;
    return [
      if (target?.reps != null) l10n.common.reps(repsRangeLabel(target!.reps, target.repsMax)),
      if (best != null) l10n.gym.lastSet(formatStrengthSet(best.$2, unit: setup.unit, mode: setup.mode, factor: factor)),
      if (warmups > 0) l10n.gym.plusWarmups(warmups),
    ].join(' · ');
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({required this.exercise, required this.name, required this.line, required this.sets, required this.skipped, required this.onSkip, required this.onChange});

  final Exercise? exercise;
  final String name;
  final String line;
  final int sets;
  final bool skipped;
  final VoidCallback onSkip;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.gym;
    Widget step(IconData icon, String tooltip, VoidCallback? onTap) => IconButton(
          tooltip: tooltip,
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          padding: EdgeInsets.zero,
          onPressed: onTap,
          icon: Icon(icon, size: 20),
        );
    final info = Row(children: [
      ExerciseThumb(exercise),
      const SizedBox(width: 10),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ShortText(
            name,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: skipped ? c.faint : c.fgStrong, decoration: skipped ? TextDecoration.lineThrough : null),
          ),
          Text(skipped ? t.skippedToday : line, style: TextStyle(fontSize: 12, height: 1.3, color: skipped ? c.warning : c.muted)),
        ]),
      ),
    ]);
    final controls = Row(mainAxisSize: MainAxisSize.min, children: [
      if (!skipped) ...[
        step(Icons.remove, t.lessSets(name), sets > 1 ? () => onChange(-1) : null),
        Text(l10n.strength.setCount(sets), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.fg, fontFeatures: tabular)),
        step(Icons.add, t.moreSets(name), () => onChange(1)),
      ],
      step(skipped ? Icons.undo : Icons.close, skipped ? t.bringBack(name) : t.skipToday(name), onSkip),
    ]);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TapArea(onTap: exercise == null ? null : () => showExerciseInfo(context, exercise!), child: info),
        Align(alignment: Alignment.centerRight, child: controls),
      ]),
    );
  }
}
