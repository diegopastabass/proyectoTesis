/// Plan hacia una carrera (R34, CU-46): 5, 10, 21 o 42 km, con la fuerza en la misma semana.
///
/// Las reglas y sus fuentes están en `docs/plan-de-carrera.md`; aquí se aplican. En corto: parte
/// de lo que la persona ya corre, sube a lo más 10 % por semana, da un respiro cada cuatro y baja
/// la cantidad antes de la fecha.
///
/// No se guarda semana a semana: sale de la meta y de lo que se corrió. Por eso se ajusta al pasar
/// las semanas y siempre puede decir por qué.
library;

import 'dart:math' as math;

import '../cardio/activity.dart';
import '../cardio/route_plan.dart';
import '../common/date.dart';
import '../strength/calendar.dart';
import 'week_plan.dart';
import 'weekly_plan.dart';

// ---------------------------------------------------------------------------
// La meta
// ---------------------------------------------------------------------------

enum RaceDistance {
  k5(5000, minLong: 4, topLong: 8, minWeek: 10, topWeek: 25, taper: [0.6]),
  k10(10000, minLong: 8, topLong: 12, minWeek: 15, topWeek: 35, taper: [0.5]),
  half(21097, minLong: 15, topLong: 21, minWeek: 20, topWeek: 40, taper: [0.4, 0.7]),
  marathon(42195, minLong: 25, topLong: 30, minWeek: 40, topWeek: 60, taper: [0.35, 0.6, 0.8], minDays: 3);

  const RaceDistance(this.meters, {required this.minLong, required this.topLong, required this.minWeek, required this.topWeek, required this.taper, this.minDays = 2});

  final int meters;

  /// Salida larga (km) con la que se llega preparado y hasta la que sube el plan.
  final double minLong;
  final double topLong;

  /// Lo mismo, para los kilómetros de la semana.
  final double minWeek;
  final double topWeek;

  /// Parte del volumen que queda antes de la fecha, de la semana de la carrera hacia atrás.
  final List<double> taper;

  /// Días por semana con que se puede preparar.
  final int minDays;

  double get km => meters / 1000;

  static RaceDistance? from(Object? name) => values.where((d) => d.name == name).firstOrNull;
}

const maxRaceDays = 6;

/// Hasta cuándo se puede planificar.
const maxRaceWeeks = 52;

num? _number(Object? v) => v is num ? v : null;

String? _text(Object? v) => v is String ? v : null;

/// Lo que eligió la persona. El plan sale de aquí y de sus salidas.
class RaceGoal {
  const RaceGoal({
    required this.distance,
    required this.date,
    required this.days,
    required this.start,
    this.name = '',
    this.timeMin,
    this.baseKm,
    this.baseLong,
    this.step,
    this.fixed = const {},
    this.pausedAt,
  });

  /// null si no hay una carrera guardada.
  static RaceGoal? fromMap(Map<String, dynamic> m) {
    final distance = RaceDistance.from(m['distance']);
    final date = m['date'], start = m['start'], paused = m['pausedAt'];
    if (distance == null || date is! String || !isDateKey(date) || start is! String || !isDateKey(start)) return null;
    return RaceGoal(
      distance: distance,
      date: date,
      days: (_number(m['days'])?.toInt() ?? 3).clamp(distance.minDays, maxRaceDays),
      start: weekStart(start),
      name: _text(m['name']) ?? '',
      timeMin: _number(m['timeMin'])?.toInt(),
      baseKm: _number(m['baseKm'])?.toDouble(),
      baseLong: _number(m['baseLong'])?.toDouble(),
      step: _number(m['step'])?.toInt().clamp(0, runWalkSteps.length - 1),
      fixed: {
        if (m['fixed'] case final Map<dynamic, dynamic> f)
          for (final e in f.entries)
            if (e.value case final num day when day >= 1 && day <= 7) '${e.key}': day.toInt(),
      },
      pausedAt: paused is String && isDateKey(paused) ? paused : null,
    );
  }

  final RaceDistance distance;

  /// Día de la carrera (YYYY-MM-DD).
  final String date;

  /// Días por semana para correr.
  final int days;

  /// Lunes desde el que corre el plan. Al retomarlo o cambiarlo parte de nuevo.
  final String start;
  final String name;

  /// Hora de la salida, en minutos desde la medianoche.
  final int? timeMin;

  /// Lo que dijo que corre, si la app no lo tiene grabado: por semana y su salida más larga.
  final double? baseKm;
  final double? baseLong;

  /// Semana del trote y caminata en que sigue, si la meta cambió a mitad de ese comienzo.
  final int? step;

  /// Días que la persona fijó para una salida (su identificador → el día).
  final Map<String, int> fixed;

  /// Día en que lo detuvo; null si está en marcha.
  final String? pausedAt;

  int get weekday => fromDateKey(date).weekday;

  /// Lunes de la semana de la carrera.
  String get raceMonday => weekStart(date);

  RaceGoal copyWith({RaceDistance? distance, String? date, int? days, String? start, String? name, int? Function()? timeMin, double? Function()? baseKm, double? Function()? baseLong, int? Function()? step, Map<String, int>? fixed, String? Function()? pausedAt}) => RaceGoal(
        distance: distance ?? this.distance,
        date: date ?? this.date,
        days: days ?? this.days,
        start: start ?? this.start,
        name: name ?? this.name,
        timeMin: timeMin == null ? this.timeMin : timeMin(),
        baseKm: baseKm == null ? this.baseKm : baseKm(),
        baseLong: baseLong == null ? this.baseLong : baseLong(),
        step: step == null ? this.step : step(),
        fixed: fixed ?? this.fixed,
        pausedAt: pausedAt == null ? this.pausedAt : pausedAt(),
      );

  Map<String, dynamic> toMap() => {
        'distance': distance.name,
        'date': date,
        'days': days,
        'start': start,
        if (name.isNotEmpty) 'name': name,
        'timeMin': ?timeMin,
        'baseKm': ?baseKm,
        'baseLong': ?baseLong,
        'step': ?step,
        if (fixed.isNotEmpty) 'fixed': fixed,
        'pausedAt': ?pausedAt,
      };
}

/// Una carrera ya corrida.
class RaceResult {
  const RaceResult({required this.distance, required this.date, this.name = '', this.seconds, this.activityId});

  static RaceResult? fromMap(Object? data) {
    if (data is! Map) return null;
    final distance = RaceDistance.from(data['distance']);
    final date = data['date'];
    if (distance == null || date is! String || !isDateKey(date)) return null;
    return RaceResult(
      distance: distance,
      date: date,
      name: _text(data['name']) ?? '',
      seconds: _number(data['seconds'])?.toInt(),
      activityId: _text(data['activityId']),
    );
  }

  final RaceDistance distance;
  final String date;
  final String name;

  /// Tiempo en la distancia de la carrera.
  final int? seconds;
  final String? activityId;

  Map<String, dynamic> toMap() => {'distance': distance.name, 'date': date, if (name.isNotEmpty) 'name': name, 'seconds': ?seconds, 'activityId': ?activityId};
}

/// La salida con que corrió la carrera: ese día y con su distancia, salvo el error del GPS.
RaceResult? raceResult(RaceGoal goal, Iterable<CardioActivity> activities) {
  final d = goal.distance;
  final runs = [for (final a in activities) if (a.discipline == Discipline.running && a.date == goal.date && a.stats.distanceM >= d.meters * wholeRace) a]
    ..sort((a, b) => b.stats.distanceM.compareTo(a.stats.distanceM));
  final a = runs.firstOrNull;
  if (a == null) return null;
  return RaceResult(distance: d, date: goal.date, name: goal.name, seconds: a.efforts?[d.meters] ?? a.stats.durationS.round(), activityId: a.id);
}

/// La meta cambiada a mitad de camino: sigue desde lo que el plan ya había alcanzado. Al volver de
/// una pausa, en cambio, parte de lo que corre ahora.
RaceGoal continueRace(RaceGoal next, RacePlan? before) {
  if (before == null) return next;
  final paused = before.goal.pausedAt;
  final week = before.weekOf(paused == null ? next.start : weekStart(paused)) ?? before.weeks.last;
  if (paused != null) return next.copyWith(pausedAt: () => null, step: () => week.step == null ? null : math.max(0, week.step! - 1));
  if (week.step case final step?) return next.copyWith(step: () => step);
  return next.copyWith(baseKm: () => math.max(week.level.km, next.baseKm ?? 0), baseLong: () => math.max(week.level.long, next.baseLong ?? 0), step: () => null);
}

/// Lunes con que parte un plan nuevo: el de hoy si es lunes o la carrera ya está encima; si no,
/// el próximo. Así la semana en curso no cambia a mitad de camino.
String raceStart(String today, String raceDate) {
  final monday = weekStart(today);
  final next = addDays(monday, 7);
  return today == monday || raceDate.compareTo(addDays(next, 7)) < 0 ? monday : next;
}

// ---------------------------------------------------------------------------
// Lo que ya corre
// ---------------------------------------------------------------------------

/// Una salida corriendo.
class RunDay {
  const RunDay(this.date, this.km, this.minutes);

  final String date;
  final double km;
  final double minutes;

  /// Más larga y más rápida que cualquiera del trote y caminata: ya corre de una vez.
  bool get nonstop => km >= 6 && minutes <= km * 8;
}

List<RunDay> runDays(Iterable<CardioActivity> activities) => [
      for (final a in activities)
        if (a.discipline == Discipline.running) RunDay(a.date, a.stats.distanceM / 1000, a.stats.durationS / 60),
    ];

class RaceBase {
  const RaceBase({required this.km, required this.longKm, required this.pace, this.runs = 0, this.returning = false, this.step});

  /// Kilómetros por semana y salida más larga del último mes.
  final double km;
  final double longKm;

  /// Minutos por kilómetro de sus salidas de siempre.
  final double pace;

  /// Salidas por semana.
  final double runs;

  /// Vuelve de una pausa: parte con la mitad de lo que corría.
  final bool returning;

  /// Semana del comienzo (trote y caminata) en que entra; null si ya corre 4 km seguidos.
  final int? step;
}

/// Desde esta distancia seguida ya no hace falta alternar con caminata.
const _runsAlready = 4.0;

/// Kilómetros por semana con que parte quien ya corre 4 km seguidos.
const _leastWeek = 8.0;

const _usualPace = 7.0;

/// Lo que corre antes de `start`. `km` y `longKm`: lo que dijo, si sabe algo que la app no.
/// `at`: la semana del comienzo en que iba, que vale mientras no corra más que eso.
RaceBase raceBase(Iterable<RunDay> runs, String start, {double? km, double? longKm, int? at}) {
  final before = [for (final r in runs) if (r.date.compareTo(start) < 0) (run: r, ago: daysBetween(r.date, start))];
  double sum(int from, int to) => before.where((e) => e.ago >= from && e.ago <= to).fold(0, (a, e) => a + e.run.km);
  double longest(int from, int to) => before.where((e) => e.ago >= from && e.ago <= to).fold(0, (a, e) => math.max(a, e.run.km));

  final first = before.fold(0, (a, e) => math.max(a, e.ago));
  final weeks = (math.min(first, 28) / 7).ceil().clamp(2, 4);
  var week = sum(1, 28) / weeks;
  var long = longest(1, 30);

  // Los tres meses anteriores dicen si viene de una pausa.
  final usual = [for (var w = 4; w <= 9; w++) sum(w * 7 + 1, w * 7 + 28) / 4].reduce(math.max);
  final returning = usual >= 5 && week < usual / 2;
  if (returning) {
    week = math.max(week, usual / 2);
    long = math.max(longest(1, 28), math.min(5, longest(29, 91) / 2));
  }
  week = math.max(week, km ?? 0);
  long = math.max(long, longKm ?? 0);

  final paces = [for (final e in before) if (e.ago <= 56 && e.run.km >= 2 && e.run.minutes > 0) e.run.minutes / e.run.km]..sort();
  final pace = paces.isEmpty ? _usualPace : paces[paces.length ~/ 2].clamp(3.5, 12.0);
  final beyond = (longKm ?? 0) >= _runsAlready || before.any((e) => e.ago <= 30 && e.run.nonstop);
  final step = at != null && !beyond ? at : (long >= _runsAlready ? null : _entryStep(long * pace));
  return RaceBase(
    km: step == null ? math.max(week, _leastWeek) : week,
    longKm: long,
    pace: pace,
    runs: before.where((e) => e.ago <= 28).length / weeks,
    returning: returning,
    step: step,
  );
}

// ---------------------------------------------------------------------------
// Desde cero: trote y caminata
// ---------------------------------------------------------------------------

const _walk = StepTarget.seconds(300);

/// Nueve semanas, de 1 minuto de trote a 30 seguidos.
const runWalkSteps = [
  RoutePlan.intervals(reps: 8, work: StepTarget.seconds(60), rest: StepTarget.seconds(90), warmup: _walk, cooldown: _walk),
  RoutePlan.intervals(reps: 6, work: StepTarget.seconds(120), rest: StepTarget.seconds(90), warmup: _walk, cooldown: _walk),
  RoutePlan.intervals(reps: 5, work: StepTarget.seconds(180), rest: StepTarget.seconds(90), warmup: _walk, cooldown: _walk),
  RoutePlan.intervals(reps: 4, work: StepTarget.seconds(300), rest: StepTarget.seconds(120), warmup: _walk, cooldown: _walk),
  RoutePlan.intervals(reps: 3, work: StepTarget.seconds(480), rest: StepTarget.seconds(120), warmup: _walk, cooldown: _walk),
  RoutePlan.intervals(reps: 2, work: StepTarget.seconds(720), rest: StepTarget.seconds(120), warmup: _walk, cooldown: _walk),
  RoutePlan.intervals(reps: 1, work: StepTarget.seconds(1200), warmup: _walk, cooldown: _walk),
  RoutePlan.intervals(reps: 1, work: StepTarget.seconds(1500), warmup: _walk, cooldown: _walk),
  RoutePlan.intervals(reps: 1, work: StepTarget.seconds(1800), warmup: _walk, cooldown: _walk),
];

/// Semana en que entra quien ya corre algo: una antes de la que podría hacer, para no partir
/// justo en su límite.
int _entryStep(double minutes) {
  final can = runWalkSteps.lastIndexWhere((p) => p.work!.seconds! / 60 <= minutes);
  return math.max(0, can - 1);
}

/// Cuánto miden unos bloques, contando la calma y los descansos.
({double km, int minutes}) planSize(RoutePlan p, double pace, {bool runWalk = false}) {
  const walking = 12.0;
  var km = 0.0, minutes = 0.0;
  for (final s in p.steps) {
    // Lo exigente va algo más rápido que lo suave; el descanso, caminando.
    final speed = switch (s.kind) { LapKind.work => runWalk ? math.max(pace, 7.5) : pace * 0.85, LapKind.rest => walking, _ => runWalk ? walking : pace };
    if (s.target.meters case final m?) {
      km += m / 1000;
      minutes += m / 1000 * speed;
    } else {
      minutes += s.target.seconds! / 60;
      km += s.target.seconds! / 60 / speed;
    }
  }
  return (km: km, minutes: _round5(minutes));
}

// ---------------------------------------------------------------------------
// Cuánto pide cada semana
// ---------------------------------------------------------------------------

enum RacePhase {
  /// Trote y caminata.
  start,

  /// Sube de a poco.
  build,

  /// Un respiro, cada cuatro semanas.
  breather,

  /// La semana más alta.
  peak,

  /// Baja la cantidad antes de la fecha.
  taper,
  race;

  /// La fuerza también va más suave.
  bool get light => this == breather || this == taper || this == race;
}

/// Qué se decidió con lo que se corrió la semana anterior.
enum RaceNote {
  /// Cumplida: sigue.
  onTrack,

  /// A medias: repite el nivel.
  repeat,

  /// Menos de la mitad: baja un poco.
  back,

  /// Fue de descarga: vuelve al nivel de antes.
  afterDeload,

  /// Alternaba trote y caminata, y corrió bastante más: pasa a correr sin pausas.
  running,
}

class RaceChange {
  const RaceChange(this.note, {required this.done, required this.asked, this.inRuns = false});

  final RaceNote note;

  /// Kilómetros corridos y pedidos la semana anterior; en el trote y caminata, salidas. Con
  /// [RaceNote.running], los de esa salida.
  final double done;
  final double asked;
  final bool inRuns;
}

const _maxGrowth = 1.10;

/// Con pocos kilómetros, 10 % es menos que lo que se puede agendar: sube a lo más esto.
const _smallStep = 1.5;
const _breather = 0.75;

/// Lo más que mide la salida larga en la semana. Con más días hay más con quien repartir.
double _longShare(int days) => switch (days) { 2 => 0.6, 3 => 0.55, _ => 0.5 };
const _breatherEvery = 4;

/// Semanas de subida que tienen que pasar antes del primer respiro.
const _beforeBreather = 3;

/// Con esta parte de los kilómetros la semana está cumplida; con menos de la mitad, se perdió.
const _doneShare = 0.8;
const _halfShare = 0.5;

/// Desde estos kilómetros por semana hay una sesión exigente.
const _hardFrom = 15.0;

/// Una salida más corta no se agenda.
const _leastRun = 3.0;

/// Una suave mide a lo más esta parte de la larga.
const _easyShare = 0.8;

class _Ask {
  const _Ask(this.phase, this.km, this.long, {this.step, this.change, this.runs = const [], this.level = (km: 0, long: 0)});

  final RacePhase phase;

  /// Kilómetros de la semana y de su salida larga.
  final double km;
  final double long;

  /// Semana del comienzo (desde 0).
  final int? step;
  final RaceChange? change;

  /// Sus salidas, todavía sin día. Las de la semana de la carrera se arman aparte.
  final List<PlannedSession> runs;

  /// Lo que ya corría al empezar la semana.
  final ({double km, double long}) level;

  /// Con sus salidas puestas, los kilómetros son los que suman: puede que no quepan todos.
  _Ask of(List<PlannedSession> runs, double pace, ({double km, double long}) level) =>
      _Ask(phase, runs.isEmpty ? km : runs.fold(0, (a, s) => a + runKm(s, pace)), long, step: step, change: change, runs: runs, level: level);
}

/// Lo que de verdad pasó en una semana ya terminada.
class _Real {
  const _Real({required this.km, required this.longest, required this.nonstop, required this.runs, required this.deload});

  final double km;
  final double longest;

  /// La más larga hecha de una vez (ver [RunDay.nonstop]); 0 si no hay.
  final double nonstop;

  /// Minutos de cada salida.
  final List<double> runs;
  final bool deload;
}

/// Recorre las semanas en orden: cada una depende de lo cumplido en las anteriores. `real` da las
/// que ya terminaron; las demás se suponen cumplidas. `longestBefore`: la salida más larga del mes
/// previo a una semana, con lo que piden las anteriores.
List<_Ask> _asks(RaceGoal goal, RaceBase base, int total, {required double Function(int week, List<_Ask> before) longestBefore, required _Real? Function(int week) real}) {
  final d = goal.distance;
  // Con la carrera a comienzos de semana, la anterior hace de última.
  final taper = [if (goal.weekday <= 3) 0.2, ...d.taper];
  final build = total - taper.length;
  final topKm = math.max(base.km, d.topWeek), topLong = math.max(base.longKm, d.topLong);
  final sessions = math.min(goal.days, 3);

  var km = base.km, long = base.longKm;
  double? step = base.step?.toDouble();
  // La primera semana normal no sube: es lo que ya corre.
  var first = -1;
  var misses = 0;
  var rested = false;
  // La semana más alta hasta ahora. Las salidas miden de a medio kilómetro y tres como mínimo: al
  // sumar una más, el total podría saltar.
  var most = base.km;
  // Tras una semana a medias, perdida o de descarga, la siguiente no sube: pide esto.
  ({double km, double long})? hold;
  RaceChange? change;
  final out = <_Ask>[];

  bool breather(int i) => (build - 1 - i) % _breatherEvery == _breatherEvery - 1;

  for (var i = 0; i < total; i++) {
    final left = total - 1 - i;
    final walking = step != null && step < runWalkSteps.length;
    var nextKm = km, nextLong = long;
    _Ask ask;
    late final ({double km, int minutes}) size;
    if (walking) {
      size = planSize(runWalkSteps[step.floor()], base.pace, runWalk: true);
      ask = _Ask(left == 0 ? RacePhase.race : RacePhase.start, size.km * sessions, size.km, step: step.floor(), change: change);
    } else if (left < taper.length) {
      ask = _Ask(left == 0 ? RacePhase.race : RacePhase.taper, km * taper[left], left == 0 ? 0 : long * (taper[left] - 0.15), change: change);
    } else if (first >= 0 && i - first >= _beforeBreather && breather(i) && !rested) {
      ask = _Ask(RacePhase.breather, km * _breather, math.min(long, km * _longShare(goal.days)) * _breather, change: change);
    } else {
      if (hold != null) {
        (km: nextKm, long: nextLong) = hold;
        hold = null;
        if (first < 0) first = i;
      } else if (first < 0) {
        first = i;
      } else {
        // Lo que falta se reparte entre las semanas que quedan para subir.
        final ups = [for (var j = i; j < build; j++) if (j == i || !breather(j)) j].length;
        nextKm = km * math.min(_maxGrowth, math.pow(topKm / km, 1 / ups).toDouble());
        nextLong = math.min(long * math.pow(topLong / long, 1 / ups), math.max(long * _maxGrowth, long + 0.5));
      }
      final recent = longestBefore(i, out);
      final cap = recent > 0 ? math.max(recent * _maxGrowth, recent + 0.5) : math.min(5.0, long / 2);
      ask = _Ask(i == build - 1 ? RacePhase.peak : RacePhase.build, nextKm, [nextLong, cap, nextKm * _longShare(goal.days)].reduce(math.min), change: change);
    }
    _Ask filled(_Ask a) => a.of(left == 0 ? const [] : _runsOf(a, goal, base, index: i, progress: i / math.max(1, build), usualLong: long), base.pace, (km: km, long: long));
    final limit = math.max(most * _maxGrowth, most + _smallStep);
    var full = filled(ask);
    for (var km = ask.km - 0.5; !walking && full.km > limit && km >= ask.long; km -= 0.5) {
      full = filled(_Ask(ask.phase, km, ask.long, change: ask.change));
    }
    ask = full;
    if (ask.phase == RacePhase.build || ask.phase == RacePhase.peak) most = math.max(most, ask.km);
    out.add(ask);

    // Lo que deja para la siguiente.
    final r = real(i);
    final share = r == null ? 1.0 : (ask.km <= 0 ? 1.0 : r.km / (ask.km * (r.deload ? lightShare : 1)));
    change = null;
    rested = r != null && (r.deload || share < _halfShare);
    if (walking) {
      final least = runWalkSteps[ask.step!].steps.fold(0, (a, s) => a + (s.target.seconds ?? 0)) / 60 * _enoughRuns;
      final done = r?.runs.where((m) => m >= least).length ?? sessions;
      final enough = done >= (sessions * _enoughRuns).ceil();
      if (enough) step += sessions / 3;
      if (r != null) change = RaceChange(enough ? RaceNote.onTrack : RaceNote.repeat, done: done.toDouble(), asked: sessions.toDouble(), inRuns: true);
      if (r != null && r.nonstop > 0) {
        step = runWalkSteps.length.toDouble();
        km = math.max(_leastWeek, r.km);
        long = r.nonstop;
        change = RaceChange(RaceNote.running, done: r.nonstop, asked: size.km);
      } else if (step >= runWalkSteps.length) {
        km = math.max(base.km, sessions * _runsAlready);
        long = _runsAlready;
      }
      if (step >= runWalkSteps.length) most = math.max(most, km);
      continue;
    }
    RaceNote? note;
    if (share < _halfShare) {
      misses++;
      final keep = misses == 1 ? 0.9 : 0.8;
      km *= keep;
      long *= keep;
      hold = (km: km, long: long);
      note = RaceNote.back;
    } else {
      misses = 0;
      final rising = ask.phase == RacePhase.build || ask.phase == RacePhase.peak;
      if (r != null && r.deload) {
        hold = (km: km, long: long);
        note = RaceNote.afterDeload;
      } else if (share < _doneShare) {
        if (rising || hold == null) hold = (km: nextKm, long: nextLong);
        note = RaceNote.repeat;
      } else {
        note = RaceNote.onTrack;
        if (rising) {
          km = nextKm;
          // Sin la salida larga, esa parte no avanza.
          if (r == null || r.longest >= ask.long * _doneShare) long = nextLong;
        }
      }
    }
    if (r != null) change = RaceChange(note, done: r.km, asked: ask.km * (r.deload ? lightShare : 1));
  }
  return out;
}

/// En el comienzo: la parte de las salidas con que se pasa a la semana siguiente, y la parte de sus
/// minutos con que cuenta cada una.
const _enoughRuns = 0.6;

// ---------------------------------------------------------------------------
// Las salidas de cada semana
// ---------------------------------------------------------------------------

abstract final class RaceRun {
  static const long = 'race-long';
  static const hard = 'race-hard';
  static const event = 'race-event';

  static String easy(int n) => 'race-easy$n';

  /// Es una salida del plan de carrera.
  static bool owns(String id) => id.startsWith('race-');
}

double _half(double km) => (km * 2).round() / 2;

int _round5(double minutes) => (minutes / 5).round() * 5;

/// Los bloques de la sesión exigente: cortos en la primera mitad del plan, alternando 400 y 800 m,
/// y largos después. `short`: antes de la carrera, menos repeticiones y la misma intensidad.
RoutePlan _hardPlan(RaceDistance d, double weekKm, {required double progress, int index = 0, bool short = false}) {
  final (meters, share, least, most, rest) = progress < 0.5
      ? (index.isEven ? (400, 0.12, 4, 10, 90) : (800, 0.13, 3, 6, 120))
      : d.meters <= 10000
          ? (1000, 0.14, 3, 6, 120)
          : (2000, 0.15, 2, 4, 120);
  final reps = (weekKm * share * 1000 / meters).round().clamp(least, most);
  return RoutePlan.intervals(
    reps: short ? math.max(2, (reps * 0.6).round()) : reps,
    work: StepTarget.meters(meters),
    rest: StepTarget.seconds(rest),
    warmup: const StepTarget.seconds(600),
    cooldown: const StepTarget.seconds(300),
  );
}

PlannedSession _run(String id, CardioIntensity intensity, double km, double pace) => PlannedSession(
      id: id,
      kind: SessionKind.cardio,
      weekday: 1,
      minutes: math.max(15, _round5(km * pace)),
      rpe: intensity.rpe,
      discipline: Discipline.running,
      intensity: intensity,
      km: km,
      race: true,
    );

PlannedSession _blocks(String id, CardioIntensity intensity, RoutePlan plan, double pace) => PlannedSession(
      id: id,
      kind: SessionKind.cardio,
      weekday: 1,
      minutes: planSize(plan, pace, runWalk: intensity == CardioIntensity.easy).minutes,
      rpe: intensity.rpe,
      discipline: Discipline.running,
      intensity: intensity,
      goal: plan,
      race: true,
    );

/// Las salidas de una semana normal, todavía sin día.
List<PlannedSession> _runsOf(_Ask ask, RaceGoal goal, RaceBase base, {required int index, required double progress, required double usualLong}) {
  final sessions = math.min(goal.days, 3);
  if (ask.step case final step?) {
    // Trote y caminata: tres salidas iguales, en los días de la larga, la exigente y una suave.
    return [
      for (final id in [RaceRun.long, if (goal.days >= 3) RaceRun.hard, RaceRun.easy(1)].take(sessions)) _blocks(id, CardioIntensity.easy, runWalkSteps[step], base.pace),
    ];
  }
  final long = _half(ask.long);
  final out = <PlannedSession>[if (long >= _leastRun) _run(RaceRun.long, CardioIntensity.long, long, base.pace)];
  var rest = ask.km - (long >= _leastRun ? long : 0);
  var free = goal.days - out.length;

  if (ask.phase != RacePhase.breather && ask.km >= _hardFrom * (ask.phase == RacePhase.taper ? 0.6 : 1) && (goal.days >= 3 || index.isOdd)) {
    final plan = _hardPlan(goal.distance, ask.km, progress: progress, index: index, short: ask.phase == RacePhase.taper);
    final size = planSize(plan, base.pace).km;
    if (rest >= size - 0.5) {
      out.add(_blocks(RaceRun.hard, CardioIntensity.intervals, plan, base.pace));
      rest -= size;
      free--;
    }
  }
  // Sin sesión exigente, su día queda para una suave.
  final hard = out.any((s) => s.id == RaceRun.hard);
  final ids = [for (var n = 1; n <= math.max(1, goal.days - 2); n++) RaceRun.easy(n), if (!hard && goal.days >= 3) RaceRun.hard];
  final easy = math.min(math.min(free, ids.length), math.max(0, ((rest + 0.25) / _leastRun).floor()));
  // Una suave no compite con la larga: lo que no cabe en los días elegidos queda fuera.
  final most = math.max(_leastRun, _half((long >= _leastRun ? long : usualLong) * _easyShare));
  for (final id in ids.take(easy)) {
    out.add(_run(id, CardioIntensity.easy, _half(rest / easy).clamp(_leastRun, most), base.pace));
  }
  return out;
}

/// Lo más que mide una salida suave en la semana de la carrera.
double _lastEasy(RaceDistance d) => switch (d) { RaceDistance.k5 => 4, RaceDistance.k10 => 5, RaceDistance.half => 6, RaceDistance.marathon => 8 };

/// La semana de la carrera: algo corto y rápido, algo suave y descanso el día anterior.
List<PlannedSession> _raceWeek(_Ask ask, RaceGoal goal, RaceBase base, Map<String, int> days) {
  final last = goal.weekday - 2;
  final out = <PlannedSession>[];
  final used = <int>{};
  void put(PlannedSession s, int day) {
    if (used.add(day)) out.add(s.copyWith(weekday: day));
  }

  if (ask.step case final step?) {
    final plan = runWalkSteps[step];
    for (final (n, day) in [for (var d = last; d >= 1; d -= 2) d].take(math.max(1, goal.days - 1)).indexed) {
      put(_blocks(n == 0 ? RaceRun.easy(1) : RaceRun.hard, CardioIntensity.easy, plan, base.pace), day);
    }
  } else if (last >= 1) {
    var rest = ask.km;
    final usual = days[RaceRun.hard];
    final hardDay = usual != null && usual <= last - 1 ? usual : last - 2;
    if (goal.days >= 3 && hardDay >= 1 && ask.km >= _hardFrom * goal.distance.taper.first) {
      final plan = _hardPlan(goal.distance, ask.km * 2, progress: 0, short: true);
      put(_blocks(RaceRun.hard, CardioIntensity.intervals, plan, base.pace), hardDay);
      rest -= planSize(plan, base.pace).km;
    }
    final open = [
      for (final e in days.entries)
        if (e.key.startsWith('race-easy') && e.value <= last) e.value,
      last,
      last - 2,
    ].where((d) => d >= 1 && !used.contains(d)).toSet().toList();
    final easy = math.min(math.min(open.length, math.max(1, goal.days - 1 - out.length)), math.max(1, (rest / _leastRun).floor()));
    for (var n = 1; n <= easy; n++) {
      put(_run(RaceRun.easy(n), CardioIntensity.easy, _half(rest / easy).clamp(_leastRun, _lastEasy(goal.distance)), base.pace), open[n - 1]);
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// En qué día va cada una
// ---------------------------------------------------------------------------

/// Una sesión de fuerza que cambia de día para no topar con la salida exigente.
class MovedStrength {
  const MovedStrength(this.session, this.from, this.to);

  final PlannedSession session;
  final int from;
  final int to;
}

/// Días seguidos de entrenamiento que no cuestan.
const _streak = 3;

/// Lo que cuesta de más dejar la pierna pesada junto a lo exigente: separarlas es la regla.
const _clash = 6;

/// La salida larga fuera del fin de semana: son una a tres horas.
const _longOnWeekday = 5;

/// Cambiar de día la fuerza que la persona ya tenía ordenada.
const _swap = 2;

/// Días entre las dos sesiones de pierna más cercanas.
int _legsGap(List<PlannedSession> strength) {
  final days = [for (final s in strength) if (s.legHeavy) s.weekday]..sort();
  if (days.length < 2) return 7;
  return [for (final (i, d) in days.indexed) i == 0 ? d + 7 - days.last : d - days[i - 1]].reduce(math.min);
}

/// Pierna pesada ese día o el anterior.
bool _legsClash(int day, List<PlannedSession> strength) => strength.any((s) => s.legHeavy && (s.weekday == day || s.weekday % 7 + 1 == day));

int _weekCost(Map<String, int> days, List<PlannedSession> strength) {
  final runs = [
    for (final e in days.entries)
      PlannedSession(
        id: e.key,
        kind: SessionKind.cardio,
        weekday: e.value,
        minutes: 0,
        rpe: 0,
        discipline: Discipline.running,
        // Con dos días, el de la suave también recibe la exigente.
        intensity: e.key == RaceRun.long ? CardioIntensity.long : (e.key == RaceRun.hard || days.length == 2 ? CardioIntensity.intervals : CardioIntensity.easy),
      ),
  ];
  var cost = 0;
  for (final (i, r) in runs.indexed) {
    cost += conflictsOn(r, r.weekday, [...strength, ...runs.skip(i + 1)]).fold(0, (a, c) => a + c.kind.cost);
    if (r.id == RaceRun.long && r.weekday < 6) cost += _longOnWeekday;
    if (r.demanding && _legsClash(r.weekday, strength)) cost += _clash;
    // Un día de por medio entre salidas, si se puede.
    if (runs.any((o) => o.weekday == r.weekday % 7 + 1)) cost += 1;
  }
  final busy = {for (final s in strength) s.weekday, ...days.values};
  if (busy.length < 7) {
    final free = [for (var d = 1; d <= 7; d++) if (!busy.contains(d)) d].first;
    var run = 0;
    for (var k = 1; k <= 7; k++) {
      run = busy.contains((free - 1 + k) % 7 + 1) ? run + 1 : 0;
      if (run > _streak) cost += PlanPenalty.longStreak;
    }
  } else {
    cost += 7 - _streak;
  }
  return cost;
}

/// El día de cada salida, igual en todo el plan: la larga, la exigente y las suaves. Respeta los
/// que la persona fijó. Si la pierna pesada choca con lo exigente, o deja la larga fuera del fin de
/// semana, cambia de día con otra de fuerza.
({Map<String, int> days, List<PlannedSession> strength, List<MovedStrength> moved}) placeRuns(List<PlannedSession> strength, int runs, {Map<String, int> fixed = const {}}) {
  final ids = [RaceRun.long, if (runs >= 3) RaceRun.hard, for (var n = 1; n <= runs - (runs >= 3 ? 2 : 1); n++) RaceRun.easy(n)];
  Map<String, int>? best;
  var bestCost = 1 << 30;
  List<PlannedSession> bestStrength = strength;

  void search(List<PlannedSession> week, int extra) {
    final days = <String, int>{};
    void next(int i) {
      if (i == ids.length) {
        final cost = _weekCost(days, week) + extra;
        if (cost < bestCost) {
          bestCost = cost;
          best = {...days};
          bestStrength = week;
        }
        return;
      }
      final id = ids[i];
      final own = fixed[id];
      // Las suaves son iguales entre sí: basta con probarlas en orden.
      final before = id.startsWith('race-easy') && i > 0 && ids[i - 1].startsWith('race-easy') ? days[ids[i - 1]]! : 0;
      for (var d = own ?? before + 1; d <= (own ?? 7); d++) {
        if (days.containsValue(d)) continue;
        days[id] = d;
        next(i + 1);
        days.remove(id);
      }
    }

    next(0);
  }

  search(strength, 0);
  // Dos salidas fijadas el mismo día no se pueden cumplir: se vuelve a buscar sin eso.
  if (best == null) return placeRuns(strength, runs);
  final clash = [RaceRun.long, RaceRun.hard, if (runs == 2) RaceRun.easy(1)].any((id) => best![id] != null && _legsClash(best![id]!, strength));
  // También si por la pierna la larga quedó fuera del fin de semana.
  if (clash || best![RaceRun.long]! < 6 && fixed[RaceRun.long] == null) {
    for (final (i, a) in strength.indexed) {
      if (!a.legHeavy) continue;
      for (final (j, b) in strength.indexed) {
        if (b.legHeavy || b.weekday == a.weekday) continue;
        final week = [
          for (final (k, s) in strength.indexed) k == i ? s.copyWith(weekday: b.weekday) : (k == j ? s.copyWith(weekday: a.weekday) : s),
        ];
        search(week, _legsGap(week) < math.min(3, _legsGap(strength)) ? 2 * _swap + 1 : _swap);
      }
    }
  }
  final moved = [
    for (final (i, s) in strength.indexed)
      if (bestStrength[i].weekday != s.weekday) MovedStrength(s, s.weekday, bestStrength[i].weekday),
  ];
  return (days: best!, strength: bestStrength, moved: moved);
}

// ---------------------------------------------------------------------------
// El plan
// ---------------------------------------------------------------------------

class RaceWeek {
  const RaceWeek({required this.monday, required this.number, required this.phase, required this.sessions, required this.level, this.step, this.done, this.change});

  final String monday;

  /// Desde 1.
  final int number;
  final RacePhase phase;

  /// La fuerza y las salidas de la semana, ya en su día.
  final List<PlannedSession> sessions;

  /// Kilómetros corridos; null si no ha terminado.
  final double? done;

  /// Qué se decidió con la semana anterior.
  final RaceChange? change;

  /// Lo que ya corría al empezarla y, en el comienzo, la semana del trote y caminata: de aquí sigue
  /// si la meta cambia.
  final ({double km, double long}) level;
  final int? step;

  Iterable<PlannedSession> get runs => sessions.where((s) => s.race && s.intensity != CardioIntensity.race);

  /// Kilómetros que pide, sin contar la carrera.
  double kmAt(double pace) => runs.fold(0, (a, s) => a + runKm(s, pace));

  double get longKm => runs.where((s) => s.intensity == CardioIntensity.long).fold(0, (a, s) => math.max(a, s.km ?? 0));
}

/// Kilómetros de una salida del plan; los de unos bloques se estiman.
double runKm(PlannedSession s, double pace) => s.km ?? (s.goal == null ? s.minutes / pace : planSize(s.goal!, pace, runWalk: s.runWalk).km);

/// Si el tiempo alcanza y, si no, qué sí cabe.
class RaceOutlook {
  const RaceOutlook({required this.enough, required this.peakKm, required this.peakLong, this.onlyStart = false, this.laterDate, this.shorter});

  final bool enough;

  /// Con cuánto llega: la semana más alta y la salida más larga, contando lo que ya corría.
  final double peakKm;
  final double peakLong;

  /// Todo el plan es el comienzo: de caminar a trotar 30 minutos seguidos.
  final bool onlyStart;

  /// Primera fecha, el mismo día de la semana, en que sí se llega preparado.
  final String? laterDate;

  /// La mayor distancia para la que alcanza el tiempo.
  final RaceDistance? shorter;
}

class RacePlan {
  const RacePlan({required this.goal, required this.base, required this.weeks, required this.outlook, required this.moved, required this.strength});

  final RaceGoal goal;
  final RaceBase base;

  /// Desde la primera semana hasta la de la carrera.
  final List<RaceWeek> weeks;
  final RaceOutlook outlook;
  final List<MovedStrength> moved;

  /// La fuerza de cada semana, con sus cambios de día.
  final List<PlannedSession> strength;

  RaceWeek? weekOf(String monday) => weeks.where((w) => w.monday == monday).firstOrNull;

  /// Kilómetros que pide una semana.
  double kmOf(RaceWeek w) => w.kmAt(base.pace);

  /// La semana más alta y la salida más larga que pide.
  ({double km, double long}) get top => (km: weeks.map(kmOf).reduce(math.max), long: weeks.map((w) => w.longKm).reduce(math.max));

  /// Lo que reemplaza al plan semanal en esa semana; null si la carrera no la toca.
  WeekTemplate? template(String monday) {
    final paused = goal.pausedAt;
    if (paused != null && monday.compareTo(weekStart(paused)) >= 0) return WeekTemplate(strength);
    final w = weekOf(monday);
    return w == null ? null : WeekTemplate(w.sessions, light: w.phase.light);
  }
}

/// La salida más larga de los 30 días anteriores a la larga de una semana.
const _longestWindow = 24;

/// El plan completo. `runs`: todas las salidas corriendo. `strength`: las sesiones de fuerza de la
/// semana que se repite. `deloads`: lunes de las semanas en que aceptó una descarga.
/// `eventMinutes`: cuánto se espera que dure la carrera, si hay cómo estimarlo.
RacePlan racePlan(
  RaceGoal goal, {
  required List<RunDay> runs,
  required Iterable<PlannedSession> strength,
  required String today,
  Set<String> deloads = const {},
  int? eventMinutes,
}) {
  // Si aún no parte, se cuenta hasta hoy: la semana en curso está a medias.
  final tomorrow = addDays(today, 1);
  final base = raceBase(runs, goal.start.compareTo(tomorrow) < 0 ? goal.start : tomorrow, km: goal.baseKm, longKm: goal.baseLong, at: goal.step);
  final total = math.max(1, daysBetween(goal.start, goal.raceMonday) ~/ 7 + 1);
  String mondayOf(int i) => addDays(goal.start, 7 * i);

  final ended = <int, _Real>{
    for (var i = 0; i < total && addDays(mondayOf(i), 6).compareTo(today) < 0; i++)
      i: () {
        final from = mondayOf(i), to = addDays(from, 6);
        final week = [for (final r in runs) if (r.date.compareTo(from) >= 0 && r.date.compareTo(to) <= 0) r];
        return _Real(
          km: week.fold(0, (a, r) => a + r.km),
          longest: week.fold(0, (a, r) => math.max(a, r.km)),
          nonstop: week.where((r) => r.nonstop).fold(0, (a, r) => math.max(a, r.km)),
          runs: [for (final r in week) r.minutes],
          deload: deloads.contains(from),
        );
      }(),
  };

  double longestBefore(int i, List<_Ask> before) {
    final to = mondayOf(i), from = addDays(to, -_longestWindow);
    var best = i < 4 ? base.longKm : 0.0;
    for (final r in runs) {
      if (r.date.compareTo(from) >= 0 && r.date.compareTo(to) < 0) best = math.max(best, r.km);
    }
    // De las que aún no terminan se cuenta lo que piden.
    for (var j = math.max(0, i - 4); j < i; j++) {
      if (!ended.containsKey(j)) best = math.max(best, before[j].long);
    }
    return best;
  }

  List<_Ask> simulate(RaceGoal g, int total) => _asks(g, base, total, longestBefore: longestBefore, real: (i) => ended[i]);

  ({bool enough, double km, double long}) reach(RaceGoal g, List<_Ask> asks) {
    final walking = asks.any((a) => a.step != null);
    final normal = asks.where((a) => a.step == null && a.phase != RacePhase.race);
    final km = normal.fold(walking ? 0.0 : base.km, (a, w) => math.max(a, w.km));
    final long = normal.fold(walking ? 0.0 : base.longKm, (a, w) => math.max(a, w.long));
    // Terminar las ocho primeras semanas del comienzo ya deja listo para 5 km.
    final started = g.distance == RaceDistance.k5 && walking && (asks.last.step ?? runWalkSteps.length) >= runWalkSteps.length - 1;
    return (enough: started || (long >= g.distance.minLong - 0.25 && km >= g.distance.minWeek - 0.5), km: km, long: long);
  }

  final asks = simulate(goal, total);
  final reached = reach(goal, asks);
  String? later;
  RaceDistance? shorter;
  if (!reached.enough) {
    for (var n = total + 1; n <= total + maxRaceWeeks * 2; n++) {
      if (reach(goal, simulate(goal, n)).enough) {
        later = addDays(goal.date, 7 * (n - total));
        break;
      }
    }
    for (final d in RaceDistance.values.reversed) {
      if (d.meters >= goal.distance.meters) continue;
      final g = goal.copyWith(distance: d);
      if (reach(g, simulate(g, total)).enough) {
        shorter = d;
        break;
      }
    }
  }

  final placed = placeRuns([...strength], goal.days, fixed: goal.fixed);
  final weeks = <RaceWeek>[
    for (final (i, ask) in asks.indexed)
      () {
        final monday = mondayOf(i);
        final last = i == total - 1;
        final sessions = last ? _raceWeek(ask, goal, base, placed.days) : [
            for (final s in ask.runs)
              // Con dos días por semana, la exigente va en el de la suave.
              if (placed.days[s.id] ?? placed.days[RaceRun.easy(1)] ?? 1 case final day when daysBetween(addDays(monday, day - 1), goal.date) > 1) s.copyWith(weekday: day),
          ];
        return RaceWeek(
          monday: monday,
          number: i + 1,
          phase: ask.phase,
          done: ended[i]?.km,
          change: ask.change,
          level: ask.level,
          step: ask.step,
          sessions: markShared([
            for (final s in placed.strength)
              if (_keepsStrength(s, daysBetween(addDays(monday, s.weekday - 1), goal.date))) s,
            ...sessions,
            if (last)
              PlannedSession(
                id: RaceRun.event,
                kind: SessionKind.cardio,
                weekday: goal.weekday,
                minutes: eventMinutes ?? _round5(goal.distance.km * base.pace),
                rpe: CardioIntensity.race.rpe,
                discipline: Discipline.running,
                intensity: CardioIntensity.race,
                km: goal.distance.km,
                race: true,
              ),
          ]),
        );
      }(),
  ];
  return RacePlan(
    goal: goal,
    base: base,
    weeks: weeks,
    outlook: RaceOutlook(
      enough: reached.enough,
      peakKm: reached.km,
      peakLong: reached.long,
      onlyStart: asks.take(math.max(1, total - 1)).every((a) => a.step != null),
      laterDate: later,
      shorter: shorter,
    ),
    moved: placed.moved,
    strength: placed.strength,
  );
}

/// La fuerza que sigue a `days` días de la carrera: sin pierna pesada en los cuatro previos ni en
/// lo que queda de esa semana, y nada el día anterior ni el mismo día.
bool _keepsStrength(PlannedSession s, int days) {
  if (days == 0 || days == 1) return false;
  return !s.legHeavy || days > 4 || days < -6;
}
