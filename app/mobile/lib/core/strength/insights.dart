/// Mensajes de motivación al terminar una sesión.
library;

import 'dart:math' as math;

import '../../l10n/l10n.dart';
import '../common/date.dart';
import '../common/numbers.dart';
import '../common/units.dart';
import 'calendar.dart';
import 'log_mode.dart';
import 'models.dart';
import 'stats.dart';

enum InsightKind { first, record, weight, reps, sets, volume, streak, week, milestone, fresh }

class Insight {
  const Insight({required this.kind, required this.text, this.exerciseId, required this.priority});

  final InsightKind kind;
  final String text;
  final String? exerciseId;

  /// Mayor = más relevante.
  final int priority;
}

const _milestones = [5, 10, 25, 50, 75, 100, 150, 200, 300, 500];

String formatKg(num n) => formatNumber(n, maxFractionDigits: 2);

/// "ayer", "la semana pasada", "hace 12 días"…
String sinceText(String from, String to) {
  final days = daysBetween(from, to);
  if (days <= 0) return l10n.strength.earlierToday;
  if (days == 1) return l10n.format.yesterday;
  if (days >= 6 && days <= 8) return l10n.strength.lastWeek;
  return l10n.format.daysAgo(days);
}

String _reps(double r) => plainNumber(r);

/// Peso guardado (kg) en la unidad en que se anotó el ejercicio: "60 kg", "135 lb".
String _w(double kg, WeightUnit unit) =>
    unit == WeightUnit.kg ? '${formatKg(kg)} kg' : '${formatNumber(fromKg(kg, unit), maxFractionDigits: 1)} ${unit.symbol}';

/// Lo que avanza en los ejercicios que no se anotan por peso: tiempo, distancia, placa o
/// menos ayuda. Solo se compara con las sesiones anotadas igual.
Insight? _otherModeInsight(String name, String id, ExerciseSession cur, List<ExerciseSession> all, WeightUnit unit) {
  final history = [for (final h in all) if (h.mode == cur.mode) h];
  final prev = history.lastOrNull;
  if (prev == null) return null;
  final t = l10n.strength;
  Insight? of(double Function(ExerciseSession s) value, String Function(double v) text, {bool lower = false}) {
    final now = value(cur), before = value(prev);
    if (now <= 0 && !lower) return null;
    final best = history.map(value).reduce(lower ? math.min : math.max);
    bool beats(double a, double b) => lower ? a < b - 0.05 : a > b + 0.05;
    if (beats(now, best)) return Insight(kind: InsightKind.record, priority: 100, exerciseId: id, text: t.newMark(name, text(now), text(best)));
    if (beats(now, before)) return Insight(kind: InsightKind.weight, priority: 80, exerciseId: id, text: t.betterMark(name, text(now), text(before)));
    return null;
  }

  return switch (cur.mode) {
    LogMode.time => of((s) => s.seconds, secondsText),
    LogMode.distance => of((s) => s.meters, (v) => '${plainNumber(v)} m'),
    LogMode.plates => of((s) => s.plates, (v) => l10n.gym.plateN(plainNumber(v)).toLowerCase()),
    LogMode.assisted when cur.assistKg != null && history.every((h) => h.assistKg != null) => of((s) => s.assistKg!, (v) => t.helpOf(_w(v, unit)), lower: true),
    _ => null,
  };
}

/// Mejor mensaje para un ejercicio comparado con su historial previo.
Insight? _exerciseInsight(String name, String id, ExerciseSession cur, List<ExerciseSession> history, {WeightUnit unit = WeightUnit.kg}) {
  final prev = history.lastOrNull;
  if (prev == null) return null;
  if (_otherModeInsight(name, id, cur, history, unit) case final better?) return better;
  final bestKg = history.map((h) => h.maxKg).reduce(math.max);
  final best1RM = history.map((h) => h.best1RM).reduce(math.max);
  final since = sinceText(prev.date, cur.date);

  if (cur.maxKg > 0 && cur.maxKg > bestKg) {
    return Insight(
      kind: InsightKind.record,
      priority: 100,
      exerciseId: id,
      text: l10n.strength.newRecord(name, _w(cur.maxKg, unit), _reps(cur.repsAtMax)),
    );
  }
  if (cur.maxKg > prev.maxKg) {
    return Insight(
      kind: InsightKind.weight,
      priority: 80,
      exerciseId: id,
      text: l10n.strength.moreWeight(name, _w(cur.maxKg, unit), _w(prev.maxKg, unit)),
    );
  }
  if (cur.maxKg > 0 && cur.maxKg == prev.maxKg && cur.repsAtMax > prev.repsAtMax) {
    return Insight(
      kind: InsightKind.reps,
      priority: 70,
      exerciseId: id,
      text: l10n.strength.moreRepsAt(name, _w(cur.maxKg, unit), _reps(cur.repsAtMax), _reps(prev.repsAtMax)),
    );
  }
  if (cur.maxKg == 0 && prev.maxKg == 0 && cur.maxReps > prev.maxReps) {
    return Insight(
      kind: InsightKind.reps,
      priority: 70,
      exerciseId: id,
      text: l10n.strength.moreReps(name, _reps(cur.maxReps), _reps(prev.maxReps)),
    );
  }
  // Sin una estimación anterior no hay con qué comparar.
  if (best1RM > 0 && cur.best1RM > best1RM + 0.05) {
    return Insight(
      kind: InsightKind.record,
      priority: 90,
      exerciseId: id,
      text: l10n.strength.bestOneRepMax(name, _w(round1(cur.best1RM), unit)),
    );
  }
  if (cur.sets > prev.sets) {
    final n = cur.sets - prev.sets;
    return Insight(
      kind: InsightKind.sets,
      priority: 60,
      exerciseId: id,
      text: l10n.strength.moreSets(n, name, since),
    );
  }
  if (prev.volume > 0 && cur.volume >= prev.volume * 1.05) {
    final pct = jsRound((cur.volume / prev.volume - 1) * 100);
    return Insight(kind: InsightKind.volume, priority: 40, exerciseId: id, text: l10n.strength.moreVolume(pct, name));
  }
  return null;
}

/// Mensajes de motivación de una sesión, comparándola solo con las sesiones
/// anteriores a ella. Solo destaca avances: lo que bajó se ve en el resumen.
List<Insight> workoutInsights(Workout current, List<Workout> all, {int limit = 6}) {
  final before = all.where((w) => w.id != current.id && w.startedAt < current.startedAt).toList()
    ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  if (before.isEmpty) {
    return [
      Insight(kind: InsightKind.first, priority: 100, text: l10n.strength.firstWorkout),
    ];
  }

  final out = <Insight>[];
  final fresh = <String>[];

  for (final id in {for (final e in current.exercises) e.exerciseId}) {
    // Un mensaje por ejercicio, con todas sus series aunque estén en dos partes.
    final e = exerciseInWorkout(current, id);
    if (e == null) continue;
    final history = exerciseHistory(before, id);
    if (history.isEmpty) {
      fresh.add(e.name);
      continue;
    }
    final insight = _exerciseInsight(e.name, e.exerciseId, summarizeExercise(current, e), history, unit: e.unit);
    if (insight != null) out.add(insight);
  }

  if (fresh.isNotEmpty) {
    out.add(Insight(
      kind: InsightKind.fresh,
      priority: 30,
      text: fresh.length == 1
          ? l10n.strength.firstTimeLogging(fresh.first)
          : l10n.strength.newExercises(fresh.length, fresh.join(', ')),
    ));
  }

  // Volumen contra la última vez que se hizo la misma rutina (o una sesión parecida).
  final same = comparableWorkout(current, before);
  if (same != null) {
    final cur = workoutVolume(current);
    final prev = workoutVolume(same);
    if (prev > 0 && cur > prev) {
      final pct = jsRound((cur / prev - 1) * 100);
      if (pct >= 1) {
        out.add(Insight(
          kind: InsightKind.volume,
          priority: 85,
          text: l10n.strength.totalVolumeUp(pct, current.name, sinceText(same.date, current.date)),
        ));
      }
    }
  }

  final dates = [...before.map((w) => w.date), current.date];
  final thisWeek = weekStart(current.date);
  final lastWeek = addDays(thisWeek, -7);
  final inThis = dates.where((d) => weekStart(d) == thisWeek).length;
  final inLast = dates.where((d) => weekStart(d) == lastWeek).length;
  if (inLast > 0 && inThis > inLast) {
    out.add(Insight(
      kind: InsightKind.week,
      priority: 50,
      text: l10n.strength.moreThanLastWeek(inThis, inLast),
    ));
  }

  final total = before.length + 1;
  if (_milestones.contains(total)) {
    out.add(Insight(kind: InsightKind.milestone, priority: 65, text: l10n.strength.workoutNumber(total)));
  }

  out.sort((a, b) => b.priority.compareTo(a.priority));
  return out.take(limit).toList();
}
