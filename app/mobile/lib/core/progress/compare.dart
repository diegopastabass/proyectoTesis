/// Dos sesiones de fuerza frente a frente (R27.5).
library;

import '../strength/models.dart';
import '../strength/stats.dart';

typedef ExercisePair = ({String id, String name, ExerciseSession? a, ExerciseSession? b});

/// Los ejercicios de las dos sesiones: primero los que están en ambas, después los de una sola.
List<ExercisePair> exercisePairs(Workout a, Workout b) {
  final names = <String, String>{for (final w in [a, b]) for (final e in w.exercises) e.exerciseId: e.name};
  ExerciseSession? of(Workout w, String id) => switch (exerciseInWorkout(w, id)) { final e? => summarizeExercise(w, e), null => null };
  final all = [for (final MapEntry(key: id, value: name) in names.entries) (id: id, name: name, a: of(a, id), b: of(b, id))];
  bool both(ExercisePair p) => p.a != null && p.b != null;
  return [...all.where(both), ...all.where((p) => !both(p) && (p.a != null || p.b != null))];
}
