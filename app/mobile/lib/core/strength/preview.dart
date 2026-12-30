/// Vista previa de una rutina antes de empezar (R22.1): cuánto dura y cómo fue la última vez.
library;

import 'dart:math' as math;

import 'models.dart';
import 'stats.dart';

/// Segundos que toma una serie, y lo que se tarda en pasar de un ejercicio a otro.
const _setSeconds = 40;
const _changeSeconds = 90;

class RoutineEstimate {
  const RoutineEstimate(this.minutes, {required this.fromHistory});

  final int minutes;

  /// Sale de lo que ha durado; si no, de sumar series y descansos.
  final bool fromHistory;
}

/// Lo que suele tomar una rutina: la mediana de sus últimas cinco sesiones, si se hizo
/// completa; si no, la suma de series, descansos y cambios de ejercicio.
RoutineEstimate estimateRoutine(Iterable<RoutineExercise> exercises, {String? routineId, List<Workout> workouts = const []}) {
  final past = [
    if (routineId != null)
      for (final w in workouts)
        if (w.routineId == routineId) (w.finishedAt - w.startedAt) / 60000,
  ].where((m) => m >= 10 && m <= 240).take(5).toList()
    ..sort();
  if (past.length >= 2) return RoutineEstimate(_round(past[past.length ~/ 2]), fromHistory: true);
  return RoutineEstimate(_round(plannedSeconds(exercises) / 60), fromHistory: false);
}

int _round(double minutes) => math.max(5, (minutes / 5).round() * 5);

/// Segundos de series, descansos y cambios de ejercicio.
int plannedSeconds(Iterable<RoutineExercise> exercises) {
  var total = 0.0;
  for (final e in exercises) {
    final rest = e.restSec ?? defaultRestSec;
    for (final s in e.sets) {
      // Un drop va pegado a la serie anterior: no lleva descanso.
      total += (s.seconds ?? _setSeconds) + (s.type == SetType.drop ? 0 : rest);
    }
    total += _changeSeconds;
  }
  return total.round();
}

/// La última vez que se hizo la rutina.
Workout? lastOfRoutine(String routineId, List<Workout> workouts) {
  Workout? last;
  for (final w in workouts) {
    if (w.routineId == routineId && (last == null || w.startedAt > last.startedAt)) last = w;
  }
  return last;
}

/// La mejor serie de un ejercicio en una sesión, para comparar de un vistazo.
StrengthSet? bestSetIn(Workout w, String exerciseId) => switch (exerciseInWorkout(w, exerciseId)) {
      final e? when e.sets.any(isEffective) => summarizeExercise(w, e).best,
      _ => null,
    };

/// Lo que cambió entre una rutina y lo que se hizo con ella (R22.11).
class RoutineDiff {
  const RoutineDiff({this.added = const [], this.missing = const [], this.sets = const [], this.reordered = false});

  /// Ids de los ejercicios agregados y de los que no se hicieron.
  final List<String> added;
  final List<String> missing;

  /// Ejercicio, series de la rutina y series hechas.
  final List<(String, int, int)> sets;
  final bool reordered;

  bool get isEmpty => added.isEmpty && missing.isEmpty && sets.isEmpty && !reordered;
}

RoutineDiff routineDiff(Routine routine, List<WorkoutExercise> done) {
  int count(Iterable<StrengthSet> sets) => sets.where(countsAsSet).length;
  final before = <String, int>{}, after = <String, int>{};
  for (final e in routine.exercises) {
    before[e.exerciseId] = (before[e.exerciseId] ?? 0) + count(e.sets);
  }
  for (final e in done) {
    after[e.exerciseId] = (after[e.exerciseId] ?? 0) + count(e.sets);
  }
  final kept = [for (final id in before.keys) if (after.containsKey(id)) id];
  final order = [for (final id in after.keys) if (before.containsKey(id)) id];
  return RoutineDiff(
    added: [for (final id in after.keys) if (!before.containsKey(id)) id],
    missing: [for (final id in before.keys) if (!after.containsKey(id)) id],
    sets: [for (final id in kept) if (before[id] != after[id]) (id, before[id]!, after[id]!)],
    reordered: kept.join('|') != order.join('|'),
  );
}
