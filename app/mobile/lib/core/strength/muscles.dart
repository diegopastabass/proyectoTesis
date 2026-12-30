/// Series por músculo y por parte del cuerpo (R18.2): cada serie cuenta 1 en el músculo
/// principal del ejercicio y media en los secundarios. No cuentan el calentamiento ni
/// las bajadas de peso de una serie descendente, que son parte de la serie anterior.
library;

import '../common/date.dart';
import 'catalog.dart';
import 'models.dart';
import 'stats.dart';

const primaryCredit = 1.0;
const secondaryCredit = 0.5;

/// Tramos de series por semana. Son una referencia, no una obligación (R18.6).
enum SetBand {
  none,

  /// Menos de 5.
  low,

  /// De 5 a 9.
  medium,

  /// 10 o más.
  high;

  static SetBand of(double sets) => sets <= 0
      ? none
      : sets < 5
          ? low
          : sets < 10
              ? medium
              : high;
}

class MuscleSets {
  const MuscleSets({this.muscles = const {}, this.parts = const {}, this.workouts = 0});

  /// Músculo del catálogo ("chest", "lats"…) → series.
  final Map<String, double> muscles;

  /// Parte del cuerpo ([muscleGroups]) → series. Una serie cuenta una sola vez por parte
  /// aunque trabaje dos de sus músculos.
  final Map<String, double> parts;

  /// Sesiones del período.
  final int workouts;

  bool get isEmpty => muscles.isEmpty;

  double muscle(String id) => muscles[id] ?? 0;

  double part(String id) => parts[id] ?? 0;
}

/// Suma las series de las sesiones entre `from` y `to` (fechas incluidas; null = sin límite).
MuscleSets muscleSets(Iterable<NewWorkout> workouts, Exercise? Function(String id) exercise, {String? from, String? to}) {
  final muscles = <String, double>{};
  final parts = <String, double>{};
  var n = 0;
  for (final w in workouts) {
    if (from != null && w.date.compareTo(from) < 0) continue;
    if (to != null && w.date.compareTo(to) > 0) continue;
    n++;
    for (final we in w.exercises) {
      final sets = we.sets.where(countsAsSet).length;
      final e = exercise(we.exerciseId);
      if (sets == 0 || e == null) continue;
      final credit = {
        for (final m in e.secondary) m: secondaryCredit,
        for (final m in e.primary) m: primaryCredit,
      };
      credit.forEach((m, v) => muscles[m] = (muscles[m] ?? 0) + v * sets);
      for (final g in muscleGroups) {
        final best = g.muscles.fold(0.0, (a, m) => (credit[m] ?? 0) > a ? credit[m]! : a);
        if (best > 0) parts[g.id] = (parts[g.id] ?? 0) + best * sets;
      }
    }
  }
  return MuscleSets(muscles: muscles, parts: parts, workouts: n);
}

/// Series de los últimos 7 días, con hoy.
MuscleSets weekMuscleSets(Iterable<NewWorkout> workouts, Exercise? Function(String id) exercise, String today) =>
    muscleSets(workouts, exercise, from: addDays(today, -6), to: today);
