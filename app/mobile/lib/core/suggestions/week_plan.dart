/// La semana en curso: el plan que se repite, con lo que la persona cambió solo en esta
/// (R29.1) y lo que ya cumplió (R29.2).
///
/// El plan (`WeeklyPlan`) dice qué toca cada semana. Al mover, cambiar o saltar algo, esa
/// semana guarda su propia copia y las demás siguen igual. Una sesión que quedó pendiente no
/// es una falla: se ofrece moverla o saltarla.
library;

import 'dart:math' as math;

import '../cardio/activity.dart';
import '../cardio/route_plan.dart';
import '../common/date.dart';
import '../strength/calendar.dart';
import '../strength/models.dart';
import '../strength/plan.dart';
import '../strength/stats.dart';
import 'weekly_plan.dart';

// ---------------------------------------------------------------------------
// La semana
// ---------------------------------------------------------------------------

/// Una sesión de una semana concreta.
class WeekSession {
  const WeekSession(this.session, {this.skipped = false, this.from, this.added = false});

  factory WeekSession.fromMap(Map<dynamic, dynamic> m) => WeekSession(
        PlannedSession.fromMap(m),
        skipped: m['skipped'] == true,
        from: (m['from'] as num?)?.toInt(),
        added: m['added'] == true,
      );

  final PlannedSession session;

  /// La persona decidió no hacerla esta semana.
  final bool skipped;

  /// Día que tenía en el plan, si se movió.
  final int? from;

  /// No es del plan: se agregó en esta semana.
  final bool added;

  String get id => session.id;

  int get weekday => session.weekday;

  WeekSession _with({PlannedSession? session, bool? skipped, int? from}) =>
      WeekSession(session ?? this.session, skipped: skipped ?? this.skipped, from: from ?? this.from, added: added);

  Map<String, dynamic> toMap() => {...session.toMap(), if (skipped) 'skipped': true, 'from': ?from, if (added) 'added': true};
}

/// Lo que pide una semana cuando no es la que se repite: la de un plan de carrera.
class WeekTemplate {
  const WeekTemplate(this.sessions, {this.light = false});

  final List<PlannedSession> sessions;

  /// Las salidas ya vienen más cortas: la fuerza también baja.
  final bool light;
}

/// Lo que pide cada semana (por su lunes); null si es la que se repite.
typedef WeekTemplates = WeekTemplate? Function(String monday);

class PlanWeek {
  const PlanWeek({required this.monday, required this.sessions, this.since, this.volume = 0, this.deload = false, this.light = false, this.edited = false});

  /// La semana de `monday`: su copia guardada, si se cambió algo, o lo que dice el plan.
  /// `template`: lo que pide un plan de carrera en esa semana.
  factory PlanWeek.of(WeeklyPlan plan, String monday, Map<String, dynamic> saved, {WeekTemplate? template}) {
    final own = saved[monday];
    final sessions = own is Map ? own['sessions'] : null;
    final asked = template?.sessions ?? plan.sessions;
    return PlanWeek(
      monday: monday,
      sessions: sessions is List ? _current([for (final s in sessions) if (s is Map) WeekSession.fromMap(s)], template) : [for (final s in asked) WeekSession(s)],
      since: plan.createdAt,
      volume: (own is Map ? (own['volume'] as num?)?.toInt() : null) ?? plan.volume,
      deload: own is Map && own['deload'] == true,
      light: template?.light ?? (own is Map && own['light'] == true),
      edited: sessions is List,
    );
  }

  /// Una semana con cambios propios guarda sus días, pero los kilómetros de la carrera son los de
  /// ahora: el plan los ajusta con lo que se va corriendo.
  static List<WeekSession> _current(List<WeekSession> own, WeekTemplate? template) {
    if (template == null) return own;
    final asked = {for (final s in template.sessions) if (s.race) s.id: s};
    final next = [
      for (final s in own)
        if (!s.session.race)
          s
        else if (asked[s.id] case final now?)
          s._with(session: now.copyWith(weekday: s.weekday, sharedDay: s.session.sharedDay)),
    ];
    final kept = {for (final s in own) s.id};
    return [...next, for (final s in asked.values) if (!kept.contains(s.id)) WeekSession(s)]..sort((a, b) => byWeekday(a.session, b.session));
  }

  final String monday;
  final List<WeekSession> sessions;

  /// Día en que empezó el plan: lo anterior no se esperaba.
  final String? since;

  /// Escalón de volumen del plan y si es una semana de descarga.
  final int volume;
  final bool deload;

  /// Más suave por el plan de carrera: un respiro o los días previos.
  final bool light;

  /// Tiene cambios propios.
  final bool edited;

  WeekSession? byId(String id) => sessions.where((s) => s.id == id).firstOrNull;

  /// Las que se harían, con su duración ya ajustada al volumen de la semana.
  List<PlannedSession> get planned => [for (final s in sessions) if (!s.skipped) tuned(s)];

  /// Las salidas de una semana que ya viene más suave no se acortan dos veces.
  PlannedSession tuned(WeekSession s) => tunedSession(s.session, volume: volume, light: deload && !(light && s.session.race) || light && s.session.kind == SessionKind.strength);

  String dateOf(WeekSession s) => addDays(monday, s.weekday - 1);

  PlanWeek _copy({List<WeekSession>? sessions, bool? deload, bool? edited}) =>
      PlanWeek(monday: monday, sessions: sessions ?? this.sessions, since: since, volume: volume, deload: deload ?? this.deload, light: light, edited: edited ?? this.edited);

  PlanWeek _put(List<WeekSession> next) {
    final shared = {for (final s in markShared([for (final s in next) if (!s.skipped) s.session])) s.id: s.sharedDay};
    return _copy(
      sessions: [for (final s in next) s._with(session: s.session.copyWith(sharedDay: shared[s.id] ?? false))]..sort((a, b) => byWeekday(a.session, b.session)),
      edited: true,
    );
  }

  PlanWeek move(String id, int weekday) => _put([
        for (final s in sessions) s.id == id ? s._with(session: s.session.copyWith(weekday: weekday), from: s.from ?? s.weekday, skipped: false) : s,
      ]);

  PlanWeek skip(String id, {bool skipped = true}) => _put([for (final s in sessions) s.id == id ? s._with(skipped: skipped) : s]);

  /// Cambia una sesión por otra, en el mismo día.
  PlanWeek replace(String id, PlannedSession other) => _put([
        for (final s in sessions) s.id == id ? s._with(session: other.copyWith(id: id, weekday: s.weekday), skipped: false) : s,
      ]);

  PlanWeek add(PlannedSession session) => _put([...sessions, WeekSession(session, added: true)]);

  PlanWeek remove(String id) => _put([for (final s in sessions) if (s.id != id) s]);

  PlanWeek withDeload(bool on) => _copy(deload: on);

  Map<String, dynamic> toMap() => {if (edited) 'sessions': [for (final s in sessions) s.toMap()], if (deload) 'deload': true, if (light) 'light': true};
}

/// Semanas guardadas que se conservan: las viejas ya no se muestran.
const keptWeeks = 12;

/// Lo que se guarda junto a una semana y no son sus sesiones: la respuesta al ajuste (ver
/// `volume.dart`) y el volumen con que se hizo, si el plan ya cambió.
const _weekNotes = ['answer', 'why', 'volume'];

/// El documento con una semana cambiada, sin las que ya pasaron hace mucho. `notes` agrega o
/// reemplaza sus anotaciones; con null se borran.
Map<String, dynamic> saveWeek(Map<String, dynamic> saved, PlanWeek week, {Map<String, dynamic> notes = const {}}) {
  final oldest = addDays(week.monday, -7 * keptWeeks);
  final before = saved[week.monday];
  final kept = {
    if (before is Map)
      for (final k in _weekNotes) k: before[k],
    ...notes,
  }..removeWhere((_, v) => v == null);
  return {
    for (final e in saved.entries)
      if (e.key.compareTo(oldest) >= 0 && e.key != week.monday) e.key: e.value,
    week.monday: {...week.toMap(), ...kept},
  };
}

/// Antes de cambiar el plan que se repite o el de carrera, las semanas que ya pasaron guardan
/// cómo eran: si no, se compararían con un plan que entonces no existía.
Map<String, dynamic> freezeWeeks(Map<String, dynamic> saved, WeeklyPlan plan, String today, {WeekTemplates? templates}) {
  final monday = weekStart(today);
  final since = plan.createdAt;
  final out = {...saved};
  for (var i = 1; i <= keptWeeks; i++) {
    final m = addDays(monday, -7 * i);
    if (since == null || addDays(m, 6).compareTo(since) < 0) break;
    final own = saved[m];
    if (own is Map && own['sessions'] is List) {
      if (own['volume'] == null) out[m] = {...own, 'volume': plan.volume};
      continue;
    }
    final template = templates?.call(m);
    out[m] = {
      if (own is Map) ...own,
      'sessions': [for (final s in template?.sessions ?? plan.sessions) s.toMap()],
      'volume': plan.volume,
      if (template?.light ?? false) 'light': true,
    };
  }
  return out;
}

/// Un plan nuevo parte de cero: las semanas guardadas desde la actual eran del anterior.
Map<String, dynamic> forgetWeeks(Map<String, dynamic> saved, String today) => {
      for (final e in saved.entries)
        if (e.key.compareTo(weekStart(today)) < 0) e.key: e.value,
    };

/// Las sesiones de las semanas con cambios propios desde `monday`, cambiadas por `change`.
Map<String, dynamic> _changeFrom(Map<String, dynamic> saved, String monday, List<WeekSession> Function(List<WeekSession> own) change) => {
      for (final e in saved.entries)
        e.key: switch (e.value) {
          {'sessions': final List<dynamic> own} when e.key.compareTo(monday) >= 0 => {
              ...(e.value as Map),
              'sessions': [for (final s in change([for (final s in own) if (s is Map) WeekSession.fromMap(s)])) s.toMap()],
            }..remove('light'),
          _ => e.value,
        },
    };

/// Al empezar una carrera, sus salidas toman el lugar del cardio del plan. Lo demás que la persona
/// había cambiado sigue igual, también lo que agregó.
Map<String, dynamic> joinRace(Map<String, dynamic> saved, String monday) =>
    _changeFrom(saved, monday, (own) => [for (final s in own) if (s.session.kind == SessionKind.strength || s.added && !s.session.race) s]);

/// Al dejarla, vuelve el cardio del plan.
Map<String, dynamic> leaveRace(Map<String, dynamic> saved, WeeklyPlan plan, String monday) => _changeFrom(saved, monday, (own) {
      final rest = [for (final s in own) if (!s.session.race) s];
      final ids = {for (final s in rest) s.id};
      return [...rest, for (final s in plan.cardio) if (!ids.contains(s.id)) WeekSession(s)]..sort((a, b) => byWeekday(a.session, b.session));
    });

// ---------------------------------------------------------------------------
// Qué rutina va en cada sesión
// ---------------------------------------------------------------------------

/// Rutina de cada sesión de fuerza de `sessions`, que vienen en el orden en que se harán.
///
/// Si el plan tiene un día para cada rutina del programa, cada día conserva la suya aunque se
/// salte otra. Si no (tres días y dos rutinas), se sigue la rotación desde la que toca (`turns`:
/// las sesiones que van antes de estas). La que eligió la persona manda siempre.
///
/// `rotate: false` deja fuera las que dependen de la rotación.
Map<String, String> sessionRoutines(
  Iterable<PlannedSession> sessions, {
  required WeeklyPlan plan,
  required TrainingPlan training,
  List<Workout> workouts = const [],
  bool rotate = true,
  int turns = 0,
}) {
  final ids = training.routineIds;
  final own = training.programId == plan.programId ? ids : const <String>[];
  final indexes = [for (final s in plan.strength) ?s.routineIndex];
  final fixed = own.isNotEmpty && indexes.length == own.length && indexes.toSet().length == own.length;
  final out = <String, String>{};
  var turn = ids.isEmpty || !rotate ? -1 : ids.indexOf(nextRoutineId(training, workouts) ?? ids.first) + turns;
  for (final s in sessions) {
    if (s.kind != SessionKind.strength) continue;
    if (s.routineId case final id?) {
      out[s.id] = id;
    } else if (fixed && s.routineIndex != null) {
      // Las rutinas del programa se guardan partiendo por la de `routineOffset`.
      out[s.id] = own[(s.routineIndex! - plan.routineOffset) % own.length];
    } else if (turn >= 0) {
      out[s.id] = ids[turn % ids.length];
      turn++;
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Volumen
// ---------------------------------------------------------------------------

/// Minutos que cambia cada escalón de volumen en el cardio.
const _volumeStep = 0.1;

/// Parte del volumen que queda en una semana de descarga o en una sesión más suave.
const lightShare = 0.7;

int _round5(double minutes) => (minutes / 5).round() * 5;

/// La sesión con el volumen de la semana. `light`: más suave, sin intervalos. Las de un plan de
/// carrera siguen sus propios kilómetros: el volumen no las toca, y la carrera misma no cambia.
PlannedSession tunedSession(PlannedSession s, {int volume = 0, bool light = false}) {
  if (s.kind == SessionKind.strength) return light ? s.copyWith(minutes: _round5(s.minutes * 0.8), rpe: math.max(4, s.rpe - 2)) : s;
  if (!light && (volume == 0 || s.race) || s.intensity == CardioIntensity.race || s.runWalk) return s;
  final factor = light ? lightShare : 1 + _volumeStep * volume;
  final km = s.km;
  return s.copyWith(
    minutes: math.max(math.min(20, s.minutes), _round5(s.minutes * factor)),
    km: km == null ? null : (km * factor * 2).round() / 2,
    intensity: light && s.intensity == CardioIntensity.intervals ? CardioIntensity.easy : null,
    dropGoal: light,
    rpe: light ? CardioIntensity.easy.rpe : null,
  );
}

/// Los ejercicios de una rutina con ese volumen.
///
/// - Más suave: un tercio menos de series efectivas por ejercicio y ningún drop set. Los kilos
///   quedan igual; lo que baja es el trabajo total.
/// - Cada escalón hacia arriba suma una serie a dos ejercicios, empezando por los primeros,
///   que suelen ser los principales. Hacia abajo, quita una a los que tienen tres o más.
List<RoutineExercise> tunedExercises(List<RoutineExercise> exercises, {int volume = 0, bool light = false}) {
  if (!light && volume == 0) return exercises;
  return [
    for (final (i, e) in exercises.indexed)
      () {
        final counted = [for (final s in e.sets) if (countsAsSet(s)) s];
        if (counted.isEmpty) return e;
        if (light) return e.withSets(_keep([for (final s in e.sets) if (s.type != SetType.drop) s], math.max(1, (counted.length * 2 / 3).round())));
        if (volume < 0) return counted.length < 3 ? e : e.withSets(_keep(e.sets, counted.length - 1));
        // La serie que se suma copia a la última, sin llevarla al fallo.
        final last = counted.last;
        final extra = last.type == SetType.failure ? last.copyWith(type: SetType.normal) : last;
        return i < volume * 2 ? e.withSets([...e.sets, extra]) : e;
      }(),
  ];
}

/// La rutina completa con ese volumen; la misma si no cambia nada.
Routine tunedRoutine(Routine r, {int volume = 0, bool light = false}) => !light && volume == 0 ? r : r.copyWith(exercises: tunedExercises(r.exercises, volume: volume, light: light));

/// Deja las primeras `count` series efectivas, con sus calentamientos y sus drop sets.
List<StrengthSet> _keep(List<StrengthSet> sets, int count) {
  final out = <StrengthSet>[];
  var n = 0;
  for (final s in sets) {
    if (countsAsSet(s)) n++;
    if (n <= count) out.add(s);
  }
  return out;
}

/// La meta con que se graba una sesión de cardio: sus bloques, su distancia, su tiempo o unos
/// intervalos de siempre.
RoutePlan outingGoal(PlannedSession s) {
  if (s.goal case final goal?) return goal;
  if (s.intensity == CardioIntensity.intervals) return intervalPresets(s.discipline ?? Discipline.running).first;
  final km = s.km;
  return km == null ? RoutePlan.time(s.minutes * 60) : RoutePlan.distance((km * 1000).round());
}

// ---------------------------------------------------------------------------
// Cargas exigentes juntas
// ---------------------------------------------------------------------------

/// Por qué un día no conviene para una sesión.
enum PlanConflict {
  /// Ya hay una sesión del mismo tipo.
  sameKind(9),
  legsBeforeHard(PlanPenalty.legsBeforeDemanding),
  legsWithHard(PlanPenalty.legsSameDayDemanding),
  sharedDay(PlanPenalty.sharedDay),
  legsBackToBack(PlanPenalty.legsBackToBack),
  hardBackToBack(PlanPenalty.intervalsNextToLong),
  legsAfterIntervals(PlanPenalty.legsAfterIntervals);

  const PlanConflict(this.cost);

  /// Cuánto pesa al buscar un día mejor (la misma escala con que se arma el plan).
  final int cost;

  /// Junta cargas exigentes: se avisa antes de mover. Compartir el día no lo es, si las
  /// sesiones van separadas.
  bool get warns => this != sharedDay && this != legsAfterIntervals;
}

int _nextDay(int d) => d % 7 + 1;

int _prevDay(int d) => d == 1 ? 7 : d - 1;

/// Qué se juntaría al poner `s` en `day`, con las demás sesiones de la semana. Lo más
/// importante primero.
List<({PlanConflict kind, PlannedSession other})> conflictsOn(PlannedSession s, int day, Iterable<PlannedSession> others) {
  final out = <({PlanConflict kind, PlannedSession other})>[];
  for (final o in others) {
    if (o.id == s.id) continue;
    final same = o.weekday == day, before = o.weekday == _prevDay(day), after = o.weekday == _nextDay(day);
    if (!same && !before && !after) continue;
    void found(PlanConflict kind) => out.add((kind: kind, other: o));
    if (same) {
      if (o.kind == s.kind) {
        found(PlanConflict.sameKind);
      } else {
        found((s.legHeavy && o.demanding) || (o.legHeavy && s.demanding) ? PlanConflict.legsWithHard : PlanConflict.sharedDay);
      }
      continue;
    }
    if (s.legHeavy && o.legHeavy) found(PlanConflict.legsBackToBack);
    if (s.demanding && o.demanding) found(PlanConflict.hardBackToBack);
    // Pierna pesada un día y cardio exigente al siguiente, sea cual sea la que se mueve.
    if ((s.legHeavy && o.demanding && after) || (o.legHeavy && s.demanding && before)) found(PlanConflict.legsBeforeHard);
    if ((s.legHeavy && o.intensity == CardioIntensity.intervals && before) || (o.legHeavy && s.intensity == CardioIntensity.intervals && after)) {
      found(PlanConflict.legsAfterIntervals);
    }
  }
  return out..sort((a, b) => b.kind.cost.compareTo(a.kind.cost));
}

/// El día que menos cargas junta para una sesión, desde `from`. Entre iguales, el más cercano
/// a su día. null si no queda ninguno.
int? bestDay(PlannedSession s, Iterable<PlannedSession> others, {int from = 1, Set<int> except = const {}}) {
  int cost(int day) => conflictsOn(s, day, others).fold(0, (a, c) => a + c.kind.cost);
  final days = [for (var d = from; d <= 7; d++) if (!except.contains(d)) d]
    ..sort((a, b) {
      final byCost = cost(a).compareTo(cost(b));
      if (byCost != 0) return byCost;
      final near = (a - s.weekday).abs().compareTo((b - s.weekday).abs());
      return near != 0 ? near : a.compareTo(b);
    });
  return days.firstOrNull;
}

// ---------------------------------------------------------------------------
// Lo cumplido
// ---------------------------------------------------------------------------

enum SessionStatus {
  done,

  /// Toca hoy o más adelante.
  pending,

  /// Su día ya pasó: se puede mover o saltar.
  late,
  skipped,

  /// Era de antes de empezar el plan: no se esperaba.
  before,
}

/// Lo registrado que cumplió una sesión.
class DoneBy {
  const DoneBy({required this.id, required this.kind, required this.date, required this.name});

  final String id;
  final SessionKind kind;
  final String date;
  final String name;
}

class WeekProgress {
  const WeekProgress({required this.week, required this.today, required this.done, required this.extra});

  final PlanWeek week;
  final String today;

  /// Sesión → lo que la cumplió.
  final Map<String, DoneBy> done;

  /// Entrenamientos de la semana que no estaban en el plan.
  final List<DoneBy> extra;

  SessionStatus statusOf(WeekSession s) {
    if (done.containsKey(s.id)) return SessionStatus.done;
    if (s.skipped) return SessionStatus.skipped;
    final date = week.dateOf(s);
    if (week.since case final since? when date.compareTo(since) < 0) return SessionStatus.before;
    return date.compareTo(today) < 0 ? SessionStatus.late : SessionStatus.pending;
  }

  int get doneCount => done.length;

  /// Las que se esperaban: saltar una es una decisión y no cuenta en contra.
  int get expected => week.sessions.where((s) => switch (statusOf(s)) { SessionStatus.skipped || SessionStatus.before => false, _ => true }).length;

  /// Parte cumplida (0 a 1); null si no había nada planificado.
  double? get adherence => expected == 0 ? null : doneCount / expected;

  List<WeekSession> get late => [for (final s in week.sessions) if (statusOf(s) == SessionStatus.late) s];
}

/// Parte de los minutos planificados desde la que una actividad cumple la sesión: un trote de
/// diez minutos no es la salida larga.
const _enoughShare = 0.6;

/// Lo mismo para las que se miden en kilómetros. La carrera hay que terminarla, con el margen de
/// error del GPS.
const _enoughKm = 0.7;
const wholeRace = 0.95;

bool _longEnough(PlannedSession s, CardioActivity a) {
  final km = s.km;
  if (km == null) return a.stats.durationS / 60 >= s.minutes * _enoughShare;
  return a.stats.distanceM / 1000 >= km * (s.intensity == CardioIntensity.race ? wholeRace : _enoughKm);
}

/// Compara lo registrado con la semana (R29.2). Cada entrenamiento cumple a lo más una sesión,
/// la que mejor calza: primero el mismo día y la misma rutina o deporte y, si no, otra de la
/// misma semana del mismo tipo.
///
/// `routines`: la rutina de cada sesión de fuerza, si es fija.
WeekProgress weekProgress(PlanWeek week, {required Iterable<Workout> workouts, required Iterable<CardioActivity> cardio, required String today, Map<String, String> routines = const {}}) {
  final sunday = addDays(week.monday, 6);
  bool inWeek(String d) => d.compareTo(week.monday) >= 0 && d.compareTo(sunday) <= 0;
  final logged = <(DoneBy, int? Function(PlannedSession s) cost)>[
    for (final w in workouts)
      if (inWeek(w.date))
        (
          DoneBy(id: w.id, kind: SessionKind.strength, date: w.date, name: w.name),
          (s) => s.kind != SessionKind.strength ? null : (routines[s.id] == null || routines[s.id] == w.routineId ? 0 : 1),
        ),
    for (final a in cardio)
      if (inWeek(a.date))
        (
          DoneBy(id: a.id, kind: SessionKind.cardio, date: a.date, name: a.title.isEmpty ? a.sportLabel : a.title),
          (s) {
            if (s.kind != SessionKind.cardio || !_longEnough(s, a)) return null;
            if (s.discipline == a.discipline) return 0;
            // Una sesión suave se cumple con cualquier deporte; la larga, los intervalos y las de
            // una carrera, no.
            return s.intensity == CardioIntensity.easy && !s.race ? 1 : null;
          },
        ),
  ];
  final pairs = <({WeekSession session, DoneBy by, int cost})>[];
  for (final s in week.sessions) {
    final date = week.dateOf(s);
    for (final (by, fit) in logged) {
      final base = fit(week.tuned(s));
      if (base == null) continue;
      final off = daysBetween(date, by.date).abs();
      pairs.add((session: s, by: by, cost: base * 2 + (off == 0 ? 0 : 3 + off) + (s.skipped ? 10 : 0)));
    }
  }
  pairs.sort((a, b) => a.cost != b.cost ? a.cost.compareTo(b.cost) : a.session.weekday.compareTo(b.session.weekday));
  final done = <String, DoneBy>{};
  final used = <String>{};
  for (final p in pairs) {
    if (done.containsKey(p.session.id) || !used.add(p.by.id)) continue;
    done[p.session.id] = p.by;
  }
  return WeekProgress(week: week, today: today, done: done, extra: [for (final (by, _) in logged) if (!used.contains(by.id)) by]);
}

/// Lo que queda por hacer en los próximos siete días, como un plan: de hoy al domingo sale de
/// esta semana y el resto, de la próxima. Lo cumplido y lo saltado no están.
WeeklyPlan upcomingPlan(WeeklyPlan plan, {required WeekProgress current, required PlanWeek next}) {
  final weekday = fromDateKey(current.today).weekday;
  return plan.withSessions([
    for (final s in current.week.sessions)
      if (s.weekday >= weekday && current.statusOf(s) == SessionStatus.pending) current.week.tuned(s),
    // Las dos semanas usan los mismos identificadores: las de la próxima llevan una marca.
    for (final s in next.planned)
      if (s.weekday < weekday) s.copyWith(id: '+${s.id}'),
  ]);
}

/// Las sesiones de un plan en el orden en que vienen, partiendo por el día `weekday`.
List<PlannedSession> inOrderFrom(Iterable<PlannedSession> sessions, int weekday) =>
    sessions.toList()..sort((a, b) {
      final d = ((a.weekday - weekday) % 7).compareTo((b.weekday - weekday) % 7);
      return d != 0 ? d : a.kind.index.compareTo(b.kind.index);
    });
