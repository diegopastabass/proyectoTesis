/// Plan semanal sugerido (CU-12, R13, RNF-14): sesiones de fuerza y de cardio
/// ubicadas en la semana según las reglas del entrenamiento concurrente.
///
/// 1. El perfil se clasifica (nivel, orientación y cuántas sesiones de cada tipo).
/// 2. La fuerza sale de los programas de `strength/programs.dart`.
/// 3. El cardio se arma por intensidad: casi todo suave, a lo más una sesión
///    intensa (intervalos) y una larga.
/// 4. Las sesiones se ubican buscando, entre todas las semanas posibles, la que
///    menos reglas rompe (penalizaciones abajo). Son pocas combinaciones (hasta
///    unas cien mil), así que se revisan todas y el resultado siempre es el mismo.
library;

import '../../l10n/l10n.dart';
import '../cardio/activity.dart';
import '../cardio/route_plan.dart';
import '../common/numbers.dart';
import '../strength/programs.dart';
import 'profile.dart';
import 'reason.dart';

enum SessionKind { strength, cardio }

enum CardioIntensity {
  easy(3),
  long(4),
  intervals(7),

  /// La carrera para la que se prepara (ver `race.dart`): no se elige ni se mueve.
  race(9);

  const CardioIntensity(this.rpe);

  /// Las que se pueden elegir para una sesión.
  static const choices = [easy, long, intervals];

  /// Esfuerzo planificado (escala CR-10), para estimar la carga de la semana.
  final int rpe;

  String get label => l10n.terms.intensity(this);

  String get hint => l10n.terms.intensityHint(this);
}

class PlannedSession {
  const PlannedSession({
    this.id = '',
    required this.kind,
    required this.weekday,
    this._title = '',
    required this.minutes,
    required this.rpe,
    this.discipline,
    this.intensity,
    this.km,
    this.goal,
    this.race = false,
    this.routineIndex,
    this.routineId,
    this.legHeavy = false,
    this.sharedDay = false,
  });

  /// `fallbackId`: el de los planes guardados antes de que las sesiones llevaran uno.
  factory PlannedSession.fromMap(Object? data, {String fallbackId = ''}) {
    final m = data is Map ? data : const {};
    return PlannedSession(
      id: m['id'] as String? ?? fallbackId,
      kind: SessionKind.values.where((k) => k.name == m['kind']).firstOrNull ?? SessionKind.strength,
      weekday: ((m['weekday'] as num?)?.toInt() ?? 1).clamp(1, 7),
      title: m['title'] as String? ?? '',
      minutes: (m['minutes'] as num?)?.toInt() ?? 0,
      rpe: (m['rpe'] as num?)?.toInt() ?? 0,
      discipline: m['discipline'] == null ? null : Discipline.from(m['discipline']),
      intensity: CardioIntensity.values.where((i) => i.name == m['intensity']).firstOrNull,
      km: (m['km'] as num?)?.toDouble(),
      goal: RoutePlan.tryParse(m['goal']),
      race: m['race'] == true,
      routineId: m['routineId'] as String?,
      routineIndex: (m['routineIndex'] as num?)?.toInt(),
      legHeavy: m['legHeavy'] == true,
      sharedDay: m['sharedDay'] == true,
    );
  }

  /// La identifica dentro de su plan aunque cambie de día (ver `week_plan.dart`).
  final String id;
  final SessionKind kind;

  /// 1 = lunes … 7 = domingo.
  final int weekday;
  final String _title;
  final int minutes;

  /// Esfuerzo planificado (CR-10).
  final int rpe;
  final Discipline? discipline;
  final CardioIntensity? intensity;

  /// Distancia que pide un plan de carrera; null si la sesión se mide solo en minutos.
  final double? km;

  /// Sus bloques, si los trae el plan de carrera: intervalos o trote y caminata.
  final RoutePlan? goal;

  /// La puso el plan de carrera: sigue sus kilómetros y no el volumen del plan.
  final bool race;

  /// Rutina del programa (índice en `Program.routines`).
  final int? routineIndex;

  /// Rutina que eligió la persona para esta sesión; manda sobre la del programa.
  final String? routineId;

  /// Rutina con mucho trabajo de pierna.
  final bool legHeavy;

  /// Ese día también hay una sesión del otro tipo (van separadas al menos 6 h).
  final bool sharedDay;

  /// Alterna trote y caminata: el comienzo de quien parte de cero.
  bool get runWalk => race && goal != null && intensity == CardioIntensity.easy;

  /// La de fuerza lleva el nombre de su rutina, tal como se guardó; la de cardio se nombra
  /// en el idioma de la app.
  String get title => switch ((discipline, intensity)) {
        (_, CardioIntensity.race) => l10n.race.event(km ?? 0),
        (final d?, final i?) => runWalk ? l10n.race.runWalk : l10n.plan.cardioTitle(d, i),
        _ => _title,
      };

  /// Carga planificada en UA (RPE × minutos), la misma escala que la carga registrada.
  int get load => rpe * minutes;

  /// Exigente para las piernas al día siguiente: pierna pesada, sesión larga o intervalos.
  bool get demanding => kind == SessionKind.cardio && intensity != CardioIntensity.easy;

  PlannedSession copyWith({String? id, int? weekday, int? minutes, int? rpe, CardioIntensity? intensity, double? km, bool? sharedDay, bool dropGoal = false}) => PlannedSession(
        id: id ?? this.id,
        kind: kind,
        weekday: weekday ?? this.weekday,
        title: _title,
        minutes: minutes ?? this.minutes,
        rpe: rpe ?? this.rpe,
        discipline: discipline,
        intensity: intensity ?? this.intensity,
        km: km ?? this.km,
        goal: dropGoal ? null : goal,
        race: race,
        routineIndex: routineIndex,
        routineId: routineId,
        legHeavy: legHeavy,
        sharedDay: sharedDay ?? this.sharedDay,
      );

  Map<String, dynamic> toMap() => {
        if (id.isNotEmpty) 'id': id,
        'kind': kind.name,
        'weekday': weekday,
        'title': title,
        'minutes': minutes,
        'rpe': rpe,
        'discipline': ?discipline?.name,
        'intensity': ?intensity?.name,
        'km': ?km,
        'goal': ?goal?.toMap(),
        if (race) 'race': true,
        'routineId': ?routineId,
        'routineIndex': ?routineIndex,
        if (legHeavy) 'legHeavy': true,
        if (sharedDay) 'sharedDay': true,
      };

  @override
  String toString() => '$weekday $title';
}

class WeeklyPlan {
  const WeeklyPlan({
    required this.level,
    required this.orientation,
    required this.sessions,
    required this.why,
    this.programId,
    this.routineOffset = 0,
    this.volume = 0,
    this.edited = false,
    this.forRace = false,
    this.createdAt,
  });

  static WeeklyPlan? fromMap(Object? data) {
    if (data is! Map) return null;
    return WeeklyPlan(
      level: Level.values.where((l) => l.name == data['level']).firstOrNull ?? Level.beginner,
      orientation: Orientation.values.where((o) => o.name == data['orientation']).firstOrNull ?? Orientation.balanced,
      programId: data['programId'] as String?,
      routineOffset: (data['routineOffset'] as num?)?.toInt() ?? 0,
      sessions: [for (final (i, s) in (data['sessions'] as List? ?? const []).indexed) PlannedSession.fromMap(s, fallbackId: 's$i')]..sort(byWeekday),
      volume: (data['volume'] as num?)?.toInt() ?? 0,
      edited: data['edited'] == true,
      forRace: data['forRace'] == true,
      why: [for (final r in data['why'] as List? ?? const []) Reason.fromMap(r)],
      createdAt: data['createdAt'] as String?,
    );
  }

  final Level level;
  final Orientation orientation;

  /// Programa de fuerza del plan.
  final String? programId;

  /// Rutina del programa con que parte la semana (la rotación sigue desde ahí).
  final int routineOffset;

  /// Ordenadas por día (la fuerza antes que el cardio en un mismo día).
  final List<PlannedSession> sessions;
  final List<Reason> why;

  /// Escalones de volumen sobre el plan original: lo suben o bajan los ajustes semanales que
  /// la persona acepta (ver `volume.dart`).
  final int volume;

  /// La persona cambió sus sesiones para todas las semanas.
  final bool edited;

  /// Lo creó un plan de carrera porque no había uno: se va con ella (ver `race.dart`).
  final bool forRace;

  /// Cuándo se aceptó (YYYY-MM-DD).
  final String? createdAt;

  List<PlannedSession> on(int weekday) => [for (final s in sessions) if (s.weekday == weekday) s];

  Iterable<PlannedSession> get strength => sessions.where((s) => s.kind == SessionKind.strength);

  Iterable<PlannedSession> get cardio => sessions.where((s) => s.kind == SessionKind.cardio);

  /// Días con fuerza (para los recordatorios y la rotación del programa).
  Set<int> get strengthWeekdays => {for (final s in strength) s.weekday};

  Set<int> get trainingWeekdays => {for (final s in sessions) s.weekday};

  /// Carga planificada de la semana (UA).
  int get plannedLoad => sessions.fold(0, (a, s) => a + s.load);

  WeeklyPlan accepted(String date) => _with(createdAt: date);

  /// El mismo plan con otras sesiones (R29.1) u otro volumen (R29.3).
  WeeklyPlan withSessions(Iterable<PlannedSession> sessions) => _with(sessions: markShared(sessions), edited: true);

  WeeklyPlan withVolume(int volume) => _with(volume: volume);

  /// Sin sus sesiones: solo queda el de carrera, que se va con ella.
  WeeklyPlan onlyRace(Reason why) => WeeklyPlan(level: level, orientation: Orientation.endurance, sessions: const [], why: [why], forRace: true, createdAt: createdAt);

  WeeklyPlan _with({List<PlannedSession>? sessions, int? volume, bool? edited, String? createdAt}) => WeeklyPlan(
        level: level,
        orientation: orientation,
        sessions: sessions ?? this.sessions,
        why: why,
        programId: programId,
        routineOffset: routineOffset,
        volume: volume ?? this.volume,
        edited: edited ?? this.edited,
        forRace: forRace,
        createdAt: createdAt ?? this.createdAt,
      );

  Map<String, dynamic> toMap() => {
        'level': level.name,
        'orientation': orientation.name,
        'programId': programId,
        'routineOffset': routineOffset,
        'sessions': [for (final s in sessions) s.toMap()],
        'why': [for (final r in why) r.toMap()],
        if (volume != 0) 'volume': volume,
        if (edited) 'edited': true,
        if (forRace) 'forRace': true,
        'createdAt': ?createdAt,
      };
}

/// Por día y, en un mismo día, la fuerza antes que el cardio.
int byWeekday(PlannedSession a, PlannedSession b) {
  final d = a.weekday.compareTo(b.weekday);
  return d != 0 ? d : a.kind.index.compareTo(b.kind.index);
}

/// Ordena las sesiones y marca las que comparten día con una del otro tipo.
List<PlannedSession> markShared(Iterable<PlannedSession> sessions) {
  final list = sessions.toList();
  return [
    for (final s in list) s.copyWith(sharedDay: list.any((o) => o.weekday == s.weekday && o.kind != s.kind)),
  ]..sort(byWeekday);
}

// ---------------------------------------------------------------------------
// Fuerza: programa y rutinas con mucha pierna
// ---------------------------------------------------------------------------

const _legWords = ['squat', 'deadlift', 'leg_press', 'lunge', 'leg_curl', 'leg_extension', 'calf', 'hip_thrust', 'glute', 'box_jump'];

bool _isLegExercise(String id) {
  final s = id.toLowerCase();
  return _legWords.any(s.contains);
}

/// Parte de las series efectivas de la rutina que son de pierna (0 a 1).
double legShare(ProgramDay day) {
  var leg = 0;
  var total = 0;
  for (final e in day.exercises) {
    total += e.sets;
    if (_isLegExercise(e.exerciseId)) leg += e.sets;
  }
  return total == 0 ? 0 : leg / total;
}

/// Desde un tercio de las series de pierna, la rutina deja las piernas cansadas al día siguiente.
bool isLegHeavy(ProgramDay day) => legShare(day) >= 0.3;

CardioType _cardioType(Set<Discipline> d) =>
    d.contains(Discipline.cycling) && !d.contains(Discipline.running) ? CardioType.cycling : CardioType.running;

bool _fits(Equipment program, Equipment available) => switch (program) {
      Equipment.gym => available == Equipment.gym,
      Equipment.dumbbells => available != Equipment.bodyweight,
      Equipment.bodyweight => true,
    };

/// Lo que el cuestionario de programas preguntaría, respondido con el perfil (R23.10).
ProgramAnswers programAnswersFor(AthleteProfile p, Classification c) => ProgramAnswers(
      days: c.strengthSessions < 2 ? 2 : c.strengthSessions,
      experience: p.experience,
      goal: trainingGoalFor(p.goal),
      minutes: p.minutes,
      equipment: p.equipment,
      cardioDays: c.cardioSessions,
      cardio: _cardioType(p.disciplines),
    );

/// Programa de fuerza para el perfil: el mejor de `recommendPrograms` (si hay uno
/// casi igual de bueno hecho para el equipo que tienes, ese) o, si ninguno calza
/// con los días, el más cercano que se pueda hacer con el equipo.
Program programFor(AthleteProfile p, Classification c) {
  final matches = recommendPrograms(programAnswersFor(p, c), limit: 5);
  if (matches.isNotEmpty) {
    final top = matches.first;
    // Con gimnasio completo, un programa de gimnasio antes que uno "en casa" si casi empatan.
    final own = matches.where((m) => m.program.equipment == p.equipment && m.score >= top.score - 2 && m.program.minutes <= p.minutes + 15).firstOrNull;
    return (own ?? top).program;
  }
  final usable = programs.where((x) => _fits(x.equipment, p.equipment)).toList()
    ..sort((a, b) => (a.days - c.strengthSessions).abs().compareTo((b.days - c.strengthSessions).abs()));
  return usable.first;
}

// ---------------------------------------------------------------------------
// Cardio: intensidades, disciplinas y duraciones
// ---------------------------------------------------------------------------

/// Intensidades de la semana: casi todo suave, a lo más una sesión intensa y una larga.
/// Quien recién empieza no hace intervalos.
List<CardioIntensity> cardioIntensities(int count, Level level) {
  if (count <= 0) return const [];
  if (level == Level.beginner) {
    return count == 1 ? const [CardioIntensity.easy] : [for (var i = 0; i < count - 1; i++) CardioIntensity.easy, CardioIntensity.long];
  }
  return switch (count) {
    1 => const [CardioIntensity.long],
    2 => const [CardioIntensity.intervals, CardioIntensity.long],
    _ => [for (var i = 0; i < count - 2; i++) CardioIntensity.easy, CardioIntensity.intervals, CardioIntensity.long],
  };
}

Discipline _disciplineFor(CardioIntensity i, List<Discipline> ds, int n) {
  switch (i) {
    case CardioIntensity.long:
      // El trekking es una salida larga por naturaleza; si no, la bici y después la carrera.
      for (final d in const [Discipline.trekking, Discipline.cycling, Discipline.running]) {
        if (ds.contains(d)) return d;
      }
    case CardioIntensity.intervals:
      for (final d in const [Discipline.running, Discipline.cycling]) {
        if (ds.contains(d)) return d;
      }
    case CardioIntensity.easy || CardioIntensity.race:
      break;
  }
  return ds[n % ds.length];
}

/// Duración de la sesión larga según la disciplina y el nivel, sin pasar del doble
/// del tiempo que indicaste por sesión.
int _longMinutes(Discipline d, Level l, int minutes) {
  final base = switch (d) {
    Discipline.running || Discipline.other => const [50, 75, 90],
    Discipline.cycling => const [90, 120, 150],
    Discipline.trekking => const [120, 180, 240],
  }[l.index];
  final cap = minutes * 2 < minutes + 30 ? minutes + 30 : minutes * 2;
  return base < cap ? base : cap;
}

class _Cardio {
  const _Cardio(this.intensity, this.discipline, this.minutes);

  final CardioIntensity intensity;
  final Discipline discipline;
  final int minutes;
}

// ---------------------------------------------------------------------------
// Ubicación en la semana
// ---------------------------------------------------------------------------

/// Penalizaciones (más bajo es mejor). Los valores ordenan las reglas por importancia.
abstract final class PlanPenalty {
  /// Pierna pesada el día antes de la sesión larga o de intervalos.
  static const legsBeforeDemanding = 6;

  /// Pierna pesada el mismo día que la sesión larga o los intervalos.
  static const legsSameDayDemanding = 5;

  /// Pierna pesada dos días seguidos.
  static const legsBackToBack = 3;

  /// Intervalos pegados a la sesión larga.
  static const intervalsNextToLong = 3;

  /// Fuerza y cardio el mismo día (se pueden, separados 6 h, pero mejor en días distintos).
  static const sharedDay = 4;

  /// Pierna pesada el día después de los intervalos.
  static const legsAfterIntervals = 2;

  /// La sesión larga fuera del fin de semana.
  static const longOnWeekday = 2;

  /// Cada día de entrenamiento después del tercero seguido (del segundo, si recién empiezas).
  static const longStreak = 1;
}

int _next(int day) => day % 7 + 1;

int _prev(int day) => day == 1 ? 7 : day - 1;

class _Week {
  _Week(this.strengthDay, this.legs, this.cardioDay, this.cardio);

  /// Día → rutina de fuerza (pierna pesada o no) y día → sesión de cardio.
  final Map<int, int> strengthDay; // día → índice de rutina
  final Map<int, bool> legs; // día → pierna pesada
  final Map<int, int> cardioDay; // día → índice en la lista de cardio
  final List<_Cardio> cardio;

  CardioIntensity? intensityOn(int day) => cardioDay[day] == null ? null : cardio[cardioDay[day]!].intensity;

  bool demandingOn(int day) {
    final i = intensityOn(day);
    return i == CardioIntensity.long || i == CardioIntensity.intervals;
  }
}

int _score(_Week w, Level level) {
  var score = 0;
  for (var day = 1; day <= 7; day++) {
    final legs = w.legs[day] ?? false;
    if (w.strengthDay.containsKey(day) && w.cardioDay.containsKey(day)) score += PlanPenalty.sharedDay;
    if (legs) {
      if (w.demandingOn(_next(day))) score += PlanPenalty.legsBeforeDemanding;
      if (w.demandingOn(day)) score += PlanPenalty.legsSameDayDemanding;
      if (w.legs[_next(day)] ?? false) score += PlanPenalty.legsBackToBack;
      if (w.intensityOn(_prev(day)) == CardioIntensity.intervals) score += PlanPenalty.legsAfterIntervals;
    }
    final i = w.intensityOn(day);
    if (i == CardioIntensity.long && day < 6) score += PlanPenalty.longOnWeekday;
    if (i == CardioIntensity.intervals && (w.intensityOn(_next(day)) == CardioIntensity.long || w.intensityOn(_prev(day)) == CardioIntensity.long)) {
      score += PlanPenalty.intervalsNextToLong;
    }
  }
  // Rachas de días seguidos entrenando (la semana se repite: el domingo sigue al lunes).
  final trains = [for (var day = 1; day <= 7; day++) w.strengthDay.containsKey(day) || w.cardioDay.containsKey(day)];
  if (trains.any((t) => !t)) {
    final limit = level == Level.beginner ? 2 : 3;
    final start = trains.indexOf(false);
    var run = 0;
    for (var k = 1; k <= 7; k++) {
      if (trains[(start + k) % 7]) {
        run++;
        if (run > limit) score += PlanPenalty.longStreak;
      } else {
        run = 0;
      }
    }
  }
  return score;
}

Iterable<List<int>> _combinations(List<int> items, int k, [int start = 0]) sync* {
  if (k == 0) {
    yield const [];
    return;
  }
  for (var i = start; i <= items.length - k; i++) {
    for (final rest in _combinations(items, k - 1, i + 1)) {
      yield [items[i], ...rest];
    }
  }
}

/// Asignaciones de `k` sesiones distintas a días distintos (variaciones sin repetición).
Iterable<List<int>> _arrangements(List<int> days, int k) sync* {
  if (k == 0) {
    yield const [];
    return;
  }
  for (final d in days) {
    for (final rest in _arrangements([for (final x in days) if (x != d) x], k - 1)) {
      yield [d, ...rest];
    }
  }
}

const _allDays = [1, 2, 3, 4, 5, 6, 7];

/// Resultado del ordenamiento: la mejor semana y su puntaje.
class _Placement {
  _Placement(this.week, this.score, this.offset);

  final _Week week;
  final int score;
  final int offset;
}

_Placement _place({required int strength, required List<bool> routineLegs, required List<_Cardio> cardio, required int maxDays, required Level level}) {
  _Placement? best;
  final offsets = routineLegs.isEmpty ? 1 : routineLegs.length;
  // Cardio idéntico (misma intensidad y disciplina) es intercambiable: se recorre una sola vez.
  for (final sDays in _combinations(_allDays, strength)) {
    for (var offset = 0; offset < offsets; offset++) {
      final strengthDay = <int, int>{};
      final legs = <int, bool>{};
      for (var i = 0; i < sDays.length; i++) {
        final r = routineLegs.isEmpty ? 0 : (offset + i) % routineLegs.length;
        strengthDay[sDays[i]] = r;
        legs[sDays[i]] = routineLegs.isNotEmpty && routineLegs[r];
      }
      for (final cDays in _arrangements(_allDays, cardio.length)) {
        if (!_canonical(cDays, cardio)) continue;
        final used = {...sDays, ...cDays};
        if (used.length > maxDays) continue;
        final week = _Week(strengthDay, legs, {for (var i = 0; i < cDays.length; i++) cDays[i]: i}, cardio);
        final score = _score(week, level);
        if (best == null || score < best.score) best = _Placement(week, score, offset);
      }
    }
  }
  return best!;
}

/// Entre sesiones de cardio iguales, solo el orden creciente de días (evita repetir semanas idénticas).
bool _canonical(List<int> days, List<_Cardio> cardio) {
  for (var i = 1; i < days.length; i++) {
    final a = cardio[i - 1];
    final b = cardio[i];
    if (a.intensity == b.intensity && a.discipline == b.discipline && days[i - 1] > days[i]) return false;
  }
  return true;
}

/// Texto corto de la sesión: "45 min · zona cómoda, puedes conversar". Las de un plan de carrera
/// parten por su distancia o sus bloques.
String sessionDetail(PlannedSession s) {
  final t = l10n.plan;
  final what = s.kind == SessionKind.strength
      ? (s.legHeavy ? t.withLegs : t.noHeavyLegs)
      : s.runWalk
          ? l10n.race.runWalkHint
          : s.intensity!.hint;
  return [?sessionSize(s), formatDuration(s.minutes), what, if (s.sharedDay) t.apart].join(' · ');
}

/// "8 km" o "6 × 400 m"; null si la sesión se mide solo en minutos.
String? sessionSize(PlannedSession s) => switch (s) {
      PlannedSession(intensity: CardioIntensity.race) => null,
      PlannedSession(:final goal?) => goal.summary(s.discipline ?? Discipline.running),
      PlannedSession(:final km?) => l10n.race.km(km),
      _ => null,
    };

/// Plan sugerido para el perfil. `program` permite fijar otro programa de fuerza.
WeeklyPlan buildWeeklyPlan(AthleteProfile p, {Program? program}) {
  final c = classify(p);
  final prog = program ?? programFor(p, c);
  final routineLegs = [for (final r in prog.routines) isLegHeavy(r)];
  final disciplines = [for (final d in Discipline.values) if (p.disciplines.contains(d)) d];

  final intensities = disciplines.isEmpty ? const <CardioIntensity>[] : cardioIntensities(c.cardioSessions, c.level);
  final easyMinutes = p.minutes.clamp(30, c.level == Level.beginner ? 40 : 60);
  var easyCount = 0;
  final cardio = <_Cardio>[
    for (final i in intensities)
      () {
        final d = _disciplineFor(i, disciplines, i == CardioIntensity.easy ? easyCount++ : 0);
        final minutes = switch (i) {
          CardioIntensity.easy || CardioIntensity.race => easyMinutes,
          CardioIntensity.intervals => 45,
          CardioIntensity.long => _longMinutes(d, c.level, p.minutes),
        };
        return _Cardio(i, d, minutes);
      }(),
  ];

  final placement = _place(strength: c.strengthSessions, routineLegs: routineLegs, cardio: cardio, maxDays: p.days, level: c.level);
  final w = placement.week;
  final strengthMinutes = prog.minutes < p.minutes ? prog.minutes : p.minutes;
  final strengthRpe = c.level == Level.beginner ? 6 : 7;

  final sessions = <PlannedSession>[
    for (final MapEntry(key: day, value: r) in w.strengthDay.entries)
      PlannedSession(
        kind: SessionKind.strength,
        weekday: day,
        title: prog.routines[r].name,
        minutes: strengthMinutes,
        rpe: strengthRpe,
        routineIndex: r,
        legHeavy: routineLegs[r],
        sharedDay: w.cardioDay.containsKey(day),
      ),
    for (final MapEntry(key: day, value: i) in w.cardioDay.entries)
      PlannedSession(
        kind: SessionKind.cardio,
        weekday: day,
        minutes: w.cardio[i].minutes,
        rpe: w.cardio[i].intensity.rpe,
        discipline: w.cardio[i].discipline,
        intensity: w.cardio[i].intensity,
        sharedDay: w.strengthDay.containsKey(day),
      ),
  ]..sort(byWeekday);

  final why = <Reason>[
    ...c.why,
    Reason(l10n.plan.whyProgram(prog.name, prog.forWhom)),
    if (cardio.isNotEmpty)
      Reason(l10n.plan.whyEasyCardio, source: Sources.design),
    if (cardio.isNotEmpty)
      Reason(l10n.plan.whyApart, source: Sources.concurrent),
    if (cardio.any((x) => x.intensity != CardioIntensity.easy) && routineLegs.any((l) => l))
      _legsReason(w),
    if (cardio.any((x) => x.intensity == CardioIntensity.long))
      _longReason(w),
  ];
  return WeeklyPlan(
    level: c.level,
    orientation: c.orientation,
    sessions: [for (final (i, s) in sessions.indexed) s.copyWith(id: 's$i')],
    why: why,
    programId: prog.id,
    routineOffset: placement.offset,
  );
}

Reason _legsReason(_Week w) {
  final broken = [
    for (var day = 1; day <= 7; day++)
      if ((w.legs[day] ?? false) && (w.demandingOn(_next(day)) || w.demandingOn(day))) day,
  ];
  return broken.isEmpty
      ? Reason(l10n.plan.whyLegs, source: Sources.concurrent)
      : Reason(
          l10n.plan.whyLegsClose(l10n.format.list([for (final d in broken) l10n.format.weekdays[d - 1]])),
          source: Sources.concurrent,
        );
}

Reason _longReason(_Week w) {
  final day = w.cardioDay.entries.firstWhere((e) => w.cardio[e.value].intensity == CardioIntensity.long).key;
  return day >= 6
      ? Reason(l10n.plan.whyLongWeekend, source: Sources.design)
      : Reason(l10n.plan.whyLongWeekday(day), source: Sources.design);
}
