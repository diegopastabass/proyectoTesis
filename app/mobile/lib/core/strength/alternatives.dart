/// Alternativas para reemplazar un ejercicio (R22.4, R23.6).
library;

import 'models.dart';
import 'stats.dart';

/// Equipo que se puede suponer en cualquier parte.
const _anywhere = {null, 'body only'};

class Alternative {
  const Alternative(this.exercise, {required this.shared, this.sessions = 0, this.lastAt = 0});

  final Exercise exercise;

  /// Parte de los músculos que coinciden con los del original (0 a 1).
  final double shared;

  /// Sesiones en que ya se hizo y cuándo fue la última (ms).
  final int sessions;
  final int lastAt;
}

double _overlap(Exercise a, Exercise b) {
  double weight(Exercise e, String m) => e.primary.contains(m) ? 1 : (e.secondary.contains(m) ? 0.4 : 0);
  final muscles = {...a.primary, ...a.secondary, ...b.primary, ...b.secondary};
  var same = 0.0, total = 0.0;
  for (final m in muscles) {
    final x = weight(a, m), y = weight(b, m);
    same += x < y ? x : y;
    total += x > y ? x : y;
  }
  return total == 0 ? 0 : same / total;
}

/// Ejercicios que trabajan el mismo músculo principal, del que más se parece al que menos.
/// Primero los que ya hizo la persona y después los más comunes. Con `equipment`, solo los
/// que se pueden hacer con ese equipo (los de peso corporal, siempre).
List<Alternative> alternativesFor(
  Exercise exercise,
  Iterable<Exercise> catalog, {
  List<Workout> workouts = const [],
  Set<String>? equipment,
  Set<String> exclude = const {},
  Set<String> favorites = const {},
  int limit = 12,
}) {
  final used = {for (final f in exerciseFrequency(workouts)) f.exerciseId: f};
  final out = <(Alternative, double)>[];
  for (final e in catalog) {
    if (e.id == exercise.id || exclude.contains(e.id) || !e.primary.any(exercise.primary.contains)) continue;
    // Los de salto o levantamiento olímpico no reemplazan a un ejercicio de fuerza común.
    if (e.category != exercise.category && !e.custom && !used.containsKey(e.id) && e.category != 'strength') continue;
    if (equipment != null && !_anywhere.contains(e.equipment) && !equipment.contains(e.equipment)) continue;
    final f = used[e.id];
    final shared = _overlap(exercise, e);
    final score = shared * 10 + (f == null ? 0 : 3 + f.sessions.clamp(0, 10) * 0.2) + (favorites.contains(e.id) ? 2 : 0) + (e.common || e.custom ? 2 : 0);
    out.add((Alternative(e, shared: shared, sessions: f?.sessions ?? 0, lastAt: f?.lastAt ?? 0), score));
  }
  out.sort((a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : a.$1.exercise.name.compareTo(b.$1.exercise.name));
  return [for (final (a, _) in out.take(limit)) a];
}
