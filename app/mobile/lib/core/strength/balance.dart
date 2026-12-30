/// Equilibrio entre partes del cuerpo (R19.5) y la que quedó sin entrenar (R19.6).
library;

import '../common/date.dart';
import 'calendar.dart';
import 'catalog.dart';
import 'models.dart';
import 'muscles.dart';
import 'stats.dart';

/// Días sin series desde los que una parte se menciona.
const gapDays = 10;

/// Sesiones de las últimas dos semanas desde las que tiene sentido decirlo: quien recién
/// empieza o volvió de una pausa no necesita que le digan qué falta.
const _minSessions = 3;

class PartGap {
  const PartGap({required this.part, required this.days, required this.week});

  /// Id de la parte ([muscleGroups]).
  final String part;

  /// Días desde la última vez; null si nunca se entrenó.
  final int? days;

  /// Lunes de la semana en que se avisa: una vez por semana, y si se cierra, no vuelve
  /// hasta la siguiente.
  final String week;
}

/// La parte que lleva más tiempo sin series; null si ninguna pasa de [gapDays]. Los días
/// se cuentan desde la primera sesión, para no hablar de lo que aún no podía entrenarse.
PartGap? untrainedPart(Iterable<Workout> workouts, Exercise? Function(String id) exercise, String today) {
  final last = <String, String>{};
  String? first;
  var recent = 0;
  final from = addDays(today, -13);
  for (final w in workouts) {
    if (w.date.compareTo(today) > 0) continue;
    if (first == null || w.date.compareTo(first) < 0) first = w.date;
    if (w.date.compareTo(from) >= 0) recent++;
    for (final we in w.exercises) {
      final e = exercise(we.exerciseId);
      if (e == null || !we.sets.any(countsAsSet)) continue;
      final credit = muscleCredit(e);
      for (final g in muscleGroups) {
        if (partCredit(credit, g) > 0 && w.date.compareTo(last[g.id] ?? '') > 0) last[g.id] = w.date;
      }
    }
  }
  if (first == null || recent < _minSessions) return null;
  PartGap? worst;
  var most = gapDays - 1;
  for (final g in muscleGroups) {
    final days = daysBetween(last[g.id] ?? first, today);
    if (days > most) {
      most = days;
      worst = PartGap(part: g.id, days: last[g.id] == null ? null : days, week: weekStart(today));
    }
  }
  return worst;
}
