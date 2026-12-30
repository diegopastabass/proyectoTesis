import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../core/common/units.dart';
import '../../core/strength/insights.dart';
import '../../core/strength/models.dart';
import '../../core/strength/session.dart';
import '../../core/strength/stats.dart';
import '../../ui/format.dart';
import '../../ui/trend_chart.dart';
import '../../ui/widgets.dart';
import 'exercise_widgets.dart';
import 'exercise_note_sheet.dart';
import 'unit_history_widgets.dart';
import '../../data/ai/ai_service.dart';

enum _Metric {
  e1rm('1RM est.', 'Fuerza máxima estimada con tus series de hasta 10 repeticiones (fórmula de Epley)'),
  maxKg('Peso máx.', 'Mayor peso de la sesión'),
  volume('Volumen', 'Peso × repeticiones de las series efectivas'),
  reps('Reps máx.', 'Más repeticiones en una serie');

  const _Metric(this.label, this.hint);

  final String label;
  final String hint;

  String unitLabel(WeightUnit unit) => this == _Metric.reps ? 'reps' : unit.symbol;

  /// Valor en la unidad del ejercicio (los pesos se guardan en kg).
  double value(ExerciseSession s, WeightUnit unit) => switch (this) {
        _Metric.e1rm => round1(fromKg(s.best1RM, unit)),
        _Metric.maxKg => fromKg(s.maxKg, unit),
        _Metric.volume => fromKg(s.volume, unit),
        _Metric.reps => s.maxReps,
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
      if (exercise == null && fallback == null) return const LoadingView(text: 'Ejercicio no encontrado.');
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

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final history = exerciseHistory(widget.workouts, widget.id);
    final weighted = history.any((h) => h.maxKg > 0);
    // Solo con series largas no hay 1RM que estimar.
    final hasE1rm = history.any((h) => h.best1RM > 0);
    final metric = _metric ?? (hasE1rm ? _Metric.e1rm : (weighted ? _Metric.maxKg : _Metric.reps));
    final points = [
      for (final h in history)
        if (metric != _Metric.e1rm || h.best1RM > 0) h,
    ];
    final exercise = widget.exercise;
    // La unidad en que se anotó la última vez (la de la máquina) o la preferida.
    final unit = unitForExercise(widget.id, widget.workouts, fallback: ref.watch(weightUnitProvider));

    ExerciseSession? bestKg;
    for (final h in history) {
      if (bestKg == null || h.maxKg > bestKg.maxKg || (h.maxKg == bestKg.maxKg && h.repsAtMax > bestKg.repsAtMax)) bestKg = h;
    }
    final best1RM = history.fold(0.0, (m, h) => math.max(m, h.best1RM));
    final bestReps = history.fold(0.0, (m, h) => math.max(m, h.maxReps));
    final bestVolume = history.fold(0.0, (m, h) => math.max(m, h.volume));

    return PageBody(children: [
      PageHeader(title: widget.name, onBack: () => context.canPop() ? context.pop() : context.go('/fuerza/ejercicios')),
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
                note.isEmpty ? 'Agregar una nota (ajuste de la máquina, agarre…)' : note,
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
          MuscleChips(exercise),
          if (!exercise.custom) ...[const SizedBox(height: 10), _Instructions(exercise.id)],
        ]),
      if (history.isEmpty)
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Icon(Icons.fitness_center, color: c.primary),
            const SizedBox(height: 6),
            Text('Aún no registras este ejercicio. Agrégalo a una rutina o a un entrenamiento para ver tu progreso.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.muted)),
          ]),
        )
      else ...[
        TileGrid(children: [
          if (weighted && bestKg != null)
            StatTile(icon: Icons.emoji_events_outlined, label: 'Mejor serie', value: formatSet(kg: bestKg.maxKg, reps: bestKg.repsAtMax, unit: unit)),
          if (hasE1rm) StatTile(icon: Icons.scale_outlined, label: '1RM estimado', value: formatWeight(round1(best1RM), unit)),
          StatTile(icon: Icons.repeat, label: 'Más repeticiones', value: plainEs(bestReps)),
          if (weighted) StatTile(icon: Icons.scale_outlined, label: 'Mayor volumen', value: formatVolume(bestVolume, unit)),
        ]),
        AppCard(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Progreso', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
            const SizedBox(height: 8),
            ChoicePills<_Metric>(
              scrollable: true,
              options: _Metric.values.where((m) => m == _Metric.reps || (m == _Metric.e1rm ? hasE1rm : weighted)).toList(),
              selected: metric,
              onSelected: (m) => setState(() => _metric = m),
              label: (m) => m.label,
            ),
            const SizedBox(height: 8),
            TrendChart<ExerciseSession>(
              key: ValueKey(metric),
              points: [for (final h in points) TrendPoint(date: h.date, value: metric.value(h, unit), data: h)],
              unit: metric.unitLabel(unit),
              label: '${metric.label} de ${widget.name}',
              format: metric == _Metric.volume ? (n) => formatNumber(jsRound(n), maxFractionDigits: 0) : formatKg,
              axisFormat: metric == _Metric.volume ? compactNumber : formatKg,
              minPad: switch (metric) {
                _Metric.volume => 50,
                _Metric.reps => 1,
                _ => unit == WeightUnit.kg ? 2.5 : 5,
              },
              compareLabel: 'vs. sesión anterior',
              detail: (s) => 'Mejor serie ${formatSet(kg: s.maxKg, reps: s.repsAtMax, unit: unit)} · ${s.sets} series',
              onSelect: (s) => context.push('/fuerza/historial/${s.workoutId}'),
            ),
            if (points.length == 1)
              Text('Con una segunda sesión verás la curva.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: c.faint)),
            Text('${metric.hint}.', style: TextStyle(fontSize: 11, color: c.faint)),
          ]),
        ),
        CardList(header: const CardHeader('Historial'), children: [
          for (final h in history.reversed)
            InkWell(
              onTap: () => context.push('/fuerza/historial/${h.workoutId}'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(children: [
                  Expanded(child: Text(capitalize(longDate(h.date)), style: TextStyle(fontSize: 14, color: c.muted))),
                  Text('${h.sets} series', style: TextStyle(fontSize: 12, color: c.faint)),
                  SizedBox(
                    width: 100,
                    child: Text(
                      formatSet(kg: h.maxKg, reps: h.maxKg > 0 ? h.repsAtMax : h.maxReps, unit: unit),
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

  /// Traducción al español (null mientras no se pide o si no hay asistente).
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
      _spanish = ai.mode == AiMode.off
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
          label: const Text('Instrucciones'),
        ),
      );
    }
    return FutureBuilder<List<String>>(
      future: _steps,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const LoadingView();
        if (snap.hasError) {
          return Row(children: [
            Text('No se pudieron cargar. Revisa tu conexión.', style: TextStyle(fontSize: 12, color: c.danger)),
            TextButton(
              onPressed: _load,
              child: const Text('Reintentar'),
            ),
          ]);
        }
        final original = snap.data ?? const [];
        Widget card(List<String> steps, String title, {Widget? footer}) => AppCard(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.muted)),
                const SizedBox(height: 6),
                if (steps.isEmpty) Text('Sin instrucciones.', style: TextStyle(fontSize: 12, color: c.faint)),
                for (var i = 0; i < steps.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('${i + 1}. ${steps[i]}', style: TextStyle(fontSize: 12, color: c.fg, height: 1.45)),
                  ),
                ?footer,
              ]),
            );
        final spanish = _spanish;
        if (spanish == null || original.isEmpty) return card(original, 'Instrucciones (en inglés)');
        return FutureBuilder<List<String>>(
          future: spanish,
          builder: (context, es) {
            if (es.connectionState != ConnectionState.done) {
              return card(original, 'Instrucciones (en inglés)', footer: Text('Traduciendo al español…', style: TextStyle(fontSize: 11, color: c.muted)));
            }
            if (es.hasError || _showOriginal) {
              return card(
                original,
                'Instrucciones (en inglés)',
                footer: es.hasError
                    ? Text('No se pudieron traducir. ${es.error is AiException ? (es.error! as AiException).message : ''}', style: TextStyle(fontSize: 11, color: c.faint))
                    : TextButton(onPressed: () => setState(() => _showOriginal = false), child: const Text('Ver en español')),
              );
            }
            return card(
              es.data ?? original,
              'Instrucciones',
              footer: Row(children: [
                Expanded(child: Text('Traducidas por el asistente', style: TextStyle(fontSize: 11, color: c.faint))),
                TextButton(onPressed: () => setState(() => _showOriginal = true), child: const Text('Ver original')),
              ]),
            );
          },
        );
      },
    );
  }
}
