/// Orden de las rutinas según qué tan probable es hacerlas hoy (lógica pura).
///
/// La mayoría entrena con un patrón semanal ("los lunes pecho"), así que la señal
/// principal es el día de la semana: cuántos de los últimos lunes se hizo cada
/// rutina, con más peso a los recientes y un extra por semanas seguidas. Para
/// quien rota (A, B, C) sin día fijo, también cuenta qué rutina suele seguir a la
/// última que hizo. Lo ya hecho hoy baja al final.
///
/// Es explicable a propósito: cada rutina trae el motivo de su lugar ("Los lunes:
/// las últimas 3 semanas"), que se muestra en la lista.
library;

import 'dart:math' as math;

import '../common/date.dart';
import 'models.dart';

/// Semanas hacia atrás que se miran para el día de la semana.
const rankWeeks = 8;

/// Cuánto pesa cada semana más antigua respecto de la anterior.
const _weekDecay = 0.8;

const _dayNames = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábados', 'domingos'];

class RoutineRank {
  const RoutineRank({required this.routine, required this.score, this.reason, this.doneToday = false, this.likely = false});

  final Routine routine;
  final double score;

  /// Por qué está en este lugar (null si no hay señal).
  final String? reason;
  final bool doneToday;

  /// Señal fuerte de que toca hoy (se destaca en la lista).
  final bool likely;
}

/// Rutinas de la más probable a la menos. `workouts` en cualquier orden.
/// `programNext`: la rutina que toca según el programa que sigue, si sigue uno.
List<RoutineRank> rankRoutines(List<Routine> routines, List<Workout> workouts, String today, {String? programNext}) {
  final weekday = fromDateKey(today).weekday;
  final from = addDays(today, -rankWeeks * 7);
  final recent = [for (final w in workouts) if (w.routineId != null && w.date.compareTo(from) >= 0) w]..sort((a, b) => a.startedAt.compareTo(b.startedAt));

  // Rutinas hechas cada día (un día puede tener más de una).
  final byDate = <String, Set<String>>{};
  for (final w in recent) {
    byDate.putIfAbsent(w.date, () => {}).add(w.routineId!);
  }
  final doneToday = byDate[today] ?? const <String>{};

  // Qué suele venir después de cada rutina (sin contar lo de hoy).
  final before = [for (final w in recent) if (w.date.compareTo(today) < 0) w.routineId!];
  final last = before.lastOrNull;
  final after = <String, int>{};
  var afterTotal = 0;
  if (last != null) {
    for (var i = 0; i + 1 < before.length; i++) {
      if (before[i] == last && before[i + 1] != last) {
        after[before[i + 1]] = (after[before[i + 1]] ?? 0) + 1;
        afterTotal++;
      }
    }
  }
  final lastDate = <String, String>{};
  for (final w in recent) {
    if (w.date.compareTo(today) < 0) lastDate[w.routineId!] = w.date;
  }

  final ranks = <RoutineRank>[];
  for (final (index, r) in routines.indexed) {
    // Mismo día de la semana en las semanas anteriores.
    var weekdayScore = 0.0;
    var hits = 0;
    var streak = 0;
    var streakOpen = true;
    for (var k = 1; k <= rankWeeks; k++) {
      final done = byDate[addDays(today, -7 * k)];
      final hit = done?.contains(r.id) ?? false;
      if (hit) {
        weekdayScore += math.pow(_weekDecay, k - 1);
        hits++;
      }
      // Un lunes sin entrenar no corta la racha; uno con otra rutina, sí.
      if (streakOpen && done != null) {
        if (hit) {
          streak++;
        } else {
          streakOpen = false;
        }
      }
    }

    final follows = afterTotal == 0 ? 0.0 : (after[r.id] ?? 0) / afterTotal;
    final frequency = recent.where((w) => w.routineId == r.id).length;
    final daysSince = lastDate[r.id] == null ? null : daysBetween(lastDate[r.id]!, today);
    final isNext = programNext == r.id;
    final isDoneToday = doneToday.contains(r.id);

    var score = 3 * weekdayScore + (streak >= 2 ? 1.5 * streak : 0) + 2 * follows + (isNext ? 2.5 : 0) + 0.05 * frequency;
    // La de ayer difícilmente se repite hoy.
    if (daysSince == 1) score -= 1;
    // Desempate estable: el orden en que estaban.
    score -= index * 1e-4;
    if (isDoneToday) score -= 100;

    final day = _dayNames[weekday - 1];
    final String? reason;
    if (isDoneToday) {
      reason = 'Hecha hoy';
    } else if (streak >= 2) {
      reason = 'Los $day: las últimas $streak semanas';
    } else if (hits >= 2) {
      reason = 'Sueles hacerla los $day';
    } else if (isNext) {
      reason = 'Toca en tu programa';
    } else if (follows >= 0.5 && last != null) {
      reason = 'Suele venir después de la anterior';
    } else {
      reason = null;
    }
    ranks.add(RoutineRank(
      routine: r,
      score: score,
      reason: reason,
      doneToday: isDoneToday,
      likely: !isDoneToday && (streak >= 2 || hits >= 2 || isNext),
    ));
  }
  ranks.sort((a, b) => b.score.compareTo(a.score));
  return ranks;
}
