/// Lo que se ve al tocar un músculo del mapa (R18.5): sus series por semana, los últimos
/// ejercicios, su mejor marca, los días desde la última vez y qué se le puede agregar.
library;

import '../common/date.dart';
import '../common/units.dart';
import 'calendar.dart';
import 'models.dart';
import 'muscles.dart';
import 'stats.dart';

/// Un ejercicio hecho para el músculo.
class MuscleExercise {
  const MuscleExercise({required this.exerciseId, required this.name, required this.date, required this.workoutId, required this.sets, required this.main});

  final String exerciseId;
  final String name;

  /// La última vez, y las series de ese día.
  final String date;
  final String workoutId;
  final int sets;

  /// Es su músculo principal (si no, ayuda).
  final bool main;
}

/// La mejor marca en un ejercicio que lo trabaja como principal.
class MuscleBest {
  const MuscleBest({required this.exerciseId, required this.name, required this.kg, required this.reps, required this.e1rm, required this.date, required this.workoutId, required this.unit});

  final String exerciseId;
  final String name;
  final double kg;
  final double reps;

  /// 1RM estimado de esa serie (kg).
  final double e1rm;
  final String date;
  final String workoutId;
  final WeightUnit unit;
}

class MuscleDetail {
  const MuscleDetail({required this.muscle, required this.weeks, this.recent = const [], this.best, this.lastDate});

  final String muscle;

  /// Series por semana, de la más antigua a la actual: (lunes, series).
  final List<(String week, double sets)> weeks;

  /// Ejercicios distintos, del más reciente al más antiguo.
  final List<MuscleExercise> recent;
  final MuscleBest? best;

  /// Última vez que se trabajó como principal o de apoyo.
  final String? lastDate;

  /// Series de la semana en curso.
  double get thisWeek => weeks.last.$2;

  int? daysSince(String today) => lastDate == null ? null : daysBetween(lastDate!, today);
}

/// Semanas que muestra el gráfico de un músculo.
const detailWeeks = 12;

MuscleDetail muscleDetail(String muscle, Iterable<Workout> workouts, Exercise? Function(String id) exercise, String today) {
  final monday = weekStart(today);
  final weeks = {for (var i = detailWeeks - 1; i >= 0; i--) addDays(monday, -7 * i): 0.0};
  final recent = <String, MuscleExercise>{};
  MuscleBest? best;
  String? last;
  final sorted = [for (final w in workouts) if (w.date.compareTo(today) <= 0) w]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
  for (final w in sorted) {
    for (final we in w.exercises) {
      final e = exercise(we.exerciseId);
      final credit = e == null ? 0.0 : muscleCredit(e)[muscle] ?? 0;
      final sets = we.sets.where(countsAsSet).length;
      if (credit == 0 || sets == 0) continue;
      last ??= w.date;
      final week = weekStart(w.date);
      if (weeks.containsKey(week)) weeks[week] = weeks[week]! + credit * sets;
      final main = credit >= primaryCredit;
      recent.putIfAbsent(we.exerciseId, () => MuscleExercise(exerciseId: we.exerciseId, name: we.name, date: w.date, workoutId: w.id, sets: sets, main: main));
      if (!main) continue;
      for (final s in we.sets.where(isEffective)) {
        final kg = s.kg ?? 0, reps = s.reps ?? 0;
        final e1rm = estimate1RM(kg, reps);
        if (e1rm > (best?.e1rm ?? 0)) {
          best = MuscleBest(exerciseId: we.exerciseId, name: we.name, kg: kg, reps: reps, e1rm: e1rm, date: w.date, workoutId: w.id, unit: we.unit);
        }
      }
    }
  }
  return MuscleDetail(muscle: muscle, weeks: [for (final e in weeks.entries) (e.key, e.value)], recent: recent.values.toList(), best: best, lastDate: last);
}

/// Ejercicios para agregar: los más conocidos que lo trabajan como principal y que no se
/// hicieron hace poco, primero con el equipo que la persona ya usa.
List<Exercise> exercisesToAdd(String muscle, Iterable<Exercise> catalog, Iterable<Workout> workouts, {required String today, int limit = 6}) {
  final byId = {for (final e in catalog) e.id: e};
  final since = addDays(today, -30);
  final done = <String>{};
  final gear = <String?, int>{};
  for (final w in workouts) {
    for (final we in w.exercises) {
      final e = byId[we.exerciseId];
      if (e == null) continue;
      gear[e.equipment] = (gear[e.equipment] ?? 0) + 1;
      if (w.date.compareTo(since) >= 0) done.add(e.id);
    }
  }
  final list = [for (final e in catalog) if (e.primary.contains(muscle) && !done.contains(e.id) && e.category != 'stretching') e]
    ..sort((a, b) {
      final common = (b.common || b.custom ? 1 : 0).compareTo(a.common || a.custom ? 1 : 0);
      if (common != 0) return common;
      final used = (gear[b.equipment] ?? 0).compareTo(gear[a.equipment] ?? 0);
      return used != 0 ? used : a.name.compareTo(b.name);
    });
  return list.take(limit).toList();
}
