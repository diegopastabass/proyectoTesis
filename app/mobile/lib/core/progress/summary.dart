/// Resumen de un período: lo hecho en fuerza, cardio, cuerpo, comida y carga (R27.1, R27.3),
/// con sus marcas y una meta posible para lo que sigue.
///
/// Lo que no se registró se dice como «sin datos», nunca como un cero que parezca una falta.
library;

import 'dart:math' as math;

import '../activity/calendar.dart';
import '../awards/medals.dart';
import '../body/trend.dart';
import '../cardio/activity.dart';
import '../cardio/efforts.dart';
import '../common/date.dart';
import '../common/units.dart';
import '../strength/calendar.dart' show weekStart;
import '../strength/catalog.dart';
import '../strength/models.dart';
import '../strength/muscles.dart';
import '../strength/records.dart';
import '../strength/stats.dart';
import '../training/load.dart';
import 'period.dart';

/// Todo lo registrado, listo para resumirse.
class ProgressData {
  const ProgressData({this.workouts = const [], this.cardio = const [], this.days = const [], this.weights = const [], this.medals = const [], required this.exercise});

  final List<Workout> workouts;
  final List<CardioActivity> cardio;
  final List<LoggedDay> days;
  final List<WeightTrendPoint> weights;
  final List<Medal> medals;
  final Exercise? Function(String id) exercise;

  /// Primer día con algo registrado; null si no hay nada.
  String? get first {
    String? out;
    for (final d in [for (final w in workouts) w.date, for (final a in cardio) a.date, for (final d in days) if (d.entries > 0) d.date, for (final w in weights) w.date]) {
      if (out == null || d.compareTo(out) < 0) out = d;
    }
    return out;
  }

  MuscleSets muscles(Period p) => muscleSets(workouts, exercise, from: p.from, to: p.to, weeks: math.max(1, p.weeks));

  List<Medal> medalsIn(Period p) => [for (final m in medals) if (m.date case final d? when p.contains(d)) m]..sort((a, b) => a.date!.compareTo(b.date!));
}

/// Con qué días se promedia la comida: uno con un solo registro no dice cuánto se comió.
const _minKcalDays = 3;

class PeriodStats {
  const PeriodStats({
    this.workouts = 0,
    this.sets = 0,
    this.volumeKg = 0,
    this.strengthMinutes = 0,
    this.outings = 0,
    this.km = 0,
    this.cardioMinutes = 0,
    this.climbM = 0,
    this.trainedDays = 0,
    this.activeWeeks = 0,
    this.load = 0,
    this.loggedDays = 0,
    this.avgKcal,
    this.weight,
    this.weightChange,
  });

  factory PeriodStats.of(Period p, ProgressData data) {
    var workouts = 0, sets = 0, strengthMinutes = 0, outings = 0;
    var volume = 0.0, km = 0.0, cardioSeconds = 0.0, climb = 0.0, load = 0.0;
    final dates = <String>[];
    for (final w in data.workouts) {
      if (!p.contains(w.date)) continue;
      final t = workoutTotals(w);
      workouts++;
      sets += t.sets;
      volume += t.volume;
      strengthMinutes += math.min(maxStrengthMinutes, t.durationMin);
      load += strengthSessionLoad(w).load;
      dates.add(w.date);
    }
    for (final a in data.cardio) {
      if (!p.contains(a.date)) continue;
      outings++;
      km += a.stats.distanceM / 1000;
      cardioSeconds += a.stats.durationS;
      climb += a.stats.gainM;
      load += cardioSessionLoad(a).load;
      dates.add(a.date);
    }
    final perWeek = <String, int>{};
    for (final d in dates) {
      perWeek[weekStart(d)] = (perWeek[weekStart(d)] ?? 0) + 1;
    }
    final logged = [for (final d in data.days) if (d.entries > 0 && p.contains(d.date)) d];
    final kcalDays = [for (final d in logged) if (d.entries > 1) d.kcal];
    final inside = [for (final w in data.weights) if (p.contains(w.date)) w];
    final before = trendOn(data.weights, addDays(p.from, -1));
    final from = before ?? (inside.length > 1 && daysBetween(inside.first.date, inside.last.date) >= 7 ? inside.first.trend : null);
    return PeriodStats(
      workouts: workouts,
      sets: sets,
      volumeKg: volume,
      strengthMinutes: strengthMinutes,
      outings: outings,
      km: km,
      cardioMinutes: (cardioSeconds / 60).round(),
      climbM: climb,
      trainedDays: dates.toSet().length,
      activeWeeks: perWeek.values.where((n) => n >= activeWeekSessions).length,
      load: load,
      loggedDays: logged.length,
      avgKcal: kcalDays.length < _minKcalDays ? null : kcalDays.fold(0.0, (a, b) => a + b) / kcalDays.length,
      weight: inside.lastOrNull?.trend,
      weightChange: from == null || inside.isEmpty ? null : inside.last.trend - from,
    );
  }

  final int workouts;
  final int sets;
  final double volumeKg;
  final int strengthMinutes;
  final int outings;
  final double km;
  final int cardioMinutes;
  final double climbM;

  /// Días distintos con fuerza o cardio.
  final int trainedDays;

  /// Semanas con dos sesiones o más.
  final int activeWeeks;

  /// Carga de todas las sesiones (UA).
  final double load;
  final int loggedDays;

  /// Promedio de los días con comida anotada; null si son muy pocos.
  final double? avgKcal;

  /// Tendencia del peso al terminar y cuánto cambió; null sin registros que comparar.
  final double? weight;
  final double? weightChange;

  int get sessions => workouts + outings;

  int get minutes => strengthMinutes + cardioMinutes;

  bool get trained => sessions > 0;

  bool get empty => !trained && loggedDays == 0 && weight == null;
}

/// Lo que se compara entre dos períodos.
enum ProgressMetric {
  sessions,
  trainedDays,
  minutes,
  sets,
  volume,
  km,
  climb,
  load,
  loggedDays,
  kcal,
  weight;

  double? of(PeriodStats s) => switch (this) {
        sessions => s.sessions.toDouble(),
        trainedDays => s.trainedDays.toDouble(),
        minutes => s.minutes.toDouble(),
        sets => s.sets.toDouble(),
        volume => s.volumeKg,
        km => s.km,
        climb => s.climbM,
        load => s.load,
        loggedDays => s.loggedDays.toDouble(),
        kcal => s.avgKcal,
        weight => s.weight,
      };

  /// Comer o pesar más no es mejor ni peor, y más carga tampoco: solo se muestra el cambio.
  bool get neutral => this == kcal || this == weight || this == load;
}

/// Cambio en % de `before` a `now`; null si antes no había nada con qué comparar.
int? percentChange(double? now, double? before) => now == null || before == null || before <= 0 ? null : ((now - before) / before * 100).round();

// ---------------------------------------------------------------------------
// Marcas del período
// ---------------------------------------------------------------------------

enum RecordKind {
  /// Kilos y repeticiones, repeticiones sin peso, segundos, metros, placas o menos ayuda.
  weight,
  reps,
  time,
  distance,
  plates,
  assist,

  /// El tiempo en una distancia conocida (cardio).
  effort,

  /// La salida más larga.
  outing,
}

/// Una marca del período que superó a la que había antes.
class PeriodRecord {
  const PeriodRecord({required this.kind, required this.name, required this.mark, required this.before, this.unit = WeightUnit.kg, this.meters = 0, this.discipline, this.exerciseId});

  final RecordKind kind;

  /// Nombre del ejercicio; vacío en cardio.
  final String name;
  final RecordMark mark;
  final RecordMark before;
  final WeightUnit unit;

  /// Distancia de la marca de tiempo.
  final int meters;
  final Discipline? discipline;
  final String? exerciseId;

  bool get lessIsBetter => kind == RecordKind.effort || kind == RecordKind.assist;

  /// Cuánto mejoró, como parte de lo anterior.
  double get gain {
    // Con el mismo peso y más repeticiones, lo que sube es el 1RM estimado.
    final (now, old) = kind == RecordKind.weight ? (_strength(mark), _strength(before)) : (mark.value, before.value);
    if (old <= 0) return 0;
    return (lessIsBetter ? old - now : now - old) / old;
  }

  static double _strength(RecordMark m) => math.max(m.kg, estimate1RM(m.kg, m.reps));
}

/// La marca que manda en un ejercicio según cómo se anota.
(RecordKind, RecordMark?) mainMark(ExerciseRecords r) => switch (r.mode) {
      LogMode.weight => (RecordKind.weight, r.weight),
      LogMode.bodyweight => r.weight != null ? (RecordKind.weight, r.weight) : (RecordKind.reps, r.reps),
      LogMode.time => (RecordKind.time, r.time),
      LogMode.distance => (RecordKind.distance, r.distance),
      LogMode.plates => (RecordKind.plates, r.plates),
      LogMode.assisted => (RecordKind.assist, r.assist),
    };

const _noMark = RecordMark(value: 0, date: '', sourceId: '');

/// La mejor marca de un ejercicio, con la que superó ese día; null si no tiene.
PeriodRecord? bestRecord(String exerciseId, ProgressData data) {
  final r = strengthRecords(data.workouts).where((r) => r.exerciseId == exerciseId).firstOrNull;
  final (kind, mark) = r == null ? (RecordKind.weight, null) : mainMark(r);
  if (r == null || mark == null) return null;
  final beaten = periodRecords(Period(PeriodKind.week, mark.date, mark.date), data).where((x) => x.exerciseId == exerciseId && x.kind == kind).firstOrNull;
  return PeriodRecord(kind: kind, name: r.name, mark: mark, before: beaten?.before ?? _noMark, unit: r.unit, exerciseId: exerciseId);
}

/// El mejor tiempo en una distancia, con el que había antes; null si no hay.
PeriodRecord? bestEffortRecord(Discipline d, int meters, ProgressData data) {
  EffortMark? best(Iterable<CardioActivity> list) => effortRecords(d, list).where((m) => m.meters == meters).firstOrNull;
  final mark = best(data.cardio);
  if (mark == null) return null;
  final before = best(data.cardio.where((a) => a.date.compareTo(mark.date) < 0));
  RecordMark of(EffortMark m) => RecordMark(value: m.seconds.toDouble(), date: m.date, sourceId: m.activityId);
  return PeriodRecord(kind: RecordKind.effort, name: '', mark: of(mark), before: before == null ? _noMark : of(before), meters: meters, discipline: d);
}

/// Las marcas que se superaron en el período, de la que más mejoró a la que menos. La primera
/// vez de un ejercicio no cuenta: no había nada que superar.
List<PeriodRecord> periodRecords(Period p, ProgressData data) {
  final until = strengthRecords(data.workouts.where((w) => w.date.compareTo(p.to) <= 0));
  final old = {for (final r in strengthRecords(data.workouts.where((w) => w.date.compareTo(p.from) < 0))) r.exerciseId: r};
  final out = <PeriodRecord>[];
  for (final r in until) {
    final b = old[r.exerciseId];
    if (b == null || b.mode != r.mode) continue;
    // Con peso, más kilos; si son los mismos, más repeticiones (sube el 1RM estimado).
    final heavier = (r.weight?.value ?? 0) > (b.weight?.value ?? 0);
    final (kind, now, before) = switch (r.mode) {
      LogMode.weight when !heavier => (RecordKind.weight, r.oneRepMax, b.oneRepMax),
      LogMode.weight => (RecordKind.weight, r.weight, b.weight),
      LogMode.bodyweight when heavier && b.weight != null => (RecordKind.weight, r.weight, b.weight),
      LogMode.bodyweight => (RecordKind.reps, r.reps, b.reps),
      _ => (mainMark(r).$1, mainMark(r).$2, mainMark(b).$2),
    };
    if (now == null || before == null) continue;
    if (kind == RecordKind.assist ? now.value < before.value : now.value > before.value) {
      out.add(PeriodRecord(kind: kind, name: r.name, mark: now, before: before, unit: r.unit, exerciseId: r.exerciseId));
    }
  }

  final now = data.cardio.where((a) => a.date.compareTo(p.to) <= 0), before = data.cardio.where((a) => a.date.compareTo(p.from) < 0);
  for (final d in Discipline.routes) {
    final marks = {for (final m in effortRecords(d, before)) m.meters: m};
    for (final m in effortRecords(d, now)) {
      final b = marks[m.meters];
      if (b == null || m.seconds >= b.seconds) continue;
      out.add(PeriodRecord(
        kind: RecordKind.effort,
        name: '',
        mark: RecordMark(value: m.seconds.toDouble(), date: m.date, sourceId: m.activityId),
        before: RecordMark(value: b.seconds.toDouble(), date: b.date, sourceId: b.activityId),
        meters: m.meters,
        discipline: d,
      ));
    }
    final longest = cardioRecords(now).where((r) => r.discipline == d).firstOrNull?.distance;
    final longestBefore = cardioRecords(before).where((r) => r.discipline == d).firstOrNull?.distance;
    if (longest != null && longestBefore != null && longest.value >= longestBefore.value * 1.02) {
      out.add(PeriodRecord(kind: RecordKind.outing, name: '', mark: longest, before: longestBefore, discipline: d));
    }
  }
  return out..sort((a, b) => b.gain.compareTo(a.gain));
}

// ---------------------------------------------------------------------------
// Una meta posible
// ---------------------------------------------------------------------------

enum NextGoalKind {
  /// Sesiones por semana.
  sessions,

  /// Series por semana de la parte del cuerpo que quedó atrás.
  part,

  /// Días por semana con comida anotada.
  loggedDays,

  /// Seguir como va.
  keep,
}

class NextGoal {
  const NextGoal(this.kind, this.target, {this.part});

  final NextGoalKind kind;
  final int target;
  final MuscleGroup? part;
}

/// La parte del cuerpo con más series; null si no hubo fuerza.
String? topPart(MuscleSets sets) {
  final parts = [for (final g in muscleGroups) if (sets.part(g.id) > 0) g.id];
  return parts.isEmpty ? null : parts.reduce((a, b) => sets.part(b) > sets.part(a) ? b : a);
}

/// Desde cuántas series por semana una parte se da por trabajada.
const _partSets = 5;

/// Un paso alcanzable desde lo que se hizo: una sesión más, la parte que quedó atrás o más días
/// anotados. Nunca habla de comer menos ni de pesar menos (RNF-24).
NextGoal nextGoal(PeriodStats s, MuscleSets muscles, {required double weeks, int? planned}) {
  final w = math.max(1.0, weeks);
  final sessions = s.sessions / w;
  final goal = planned ?? 3;
  if (sessions < goal) return NextGoal(NextGoalKind.sessions, math.min(goal, sessions.floor() + 1));
  if (s.workouts / w >= 2) {
    final behind = [for (final g in muscleGroups) if (muscles.part(g.id) / w < _partSets) g]..sort((a, b) => muscles.part(a.id).compareTo(muscles.part(b.id)));
    if (behind.isNotEmpty) return NextGoal(NextGoalKind.part, _partSets, part: behind.first);
  }
  final logged = s.loggedDays / w;
  if (logged > 0 && logged < 4) return NextGoal(NextGoalKind.loggedDays, math.min(7, logged.floor() + 2));
  return NextGoal(NextGoalKind.keep, sessions.round());
}
