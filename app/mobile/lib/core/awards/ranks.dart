/// Rangos por parte del cuerpo y rango general (R20).
///
/// Cada parte suma hasta 100 puntos, en dos mitades que se ven por separado:
/// - **Constancia** (hasta 50): 1 punto por semana con 10 series o más y medio con 5 a 9.
///   Treinta series suman lo mismo que diez: hacer de más no sube el rango.
/// - **Fuerza** (hasta 50): el mejor 1RM estimado del último año en el ejercicio de
///   referencia, comparado con el peso corporal y el sexo. Se usa el peso corporal más
///   alto del último año, así bajar de peso no sube el rango.
///
/// El core no tiene ejercicio de referencia: su constancia vale el doble.
///
/// Desde la quinta semana seguida sin entrenar la parte se descuenta 1 punto por semana,
/// sin bajar de Bronce. Al volver se recuperan 2 por semana entrenada. Una pausa por
/// lesión o vacaciones detiene la baja.
///
/// Todo sale del historial: con las mismas sesiones y la misma fecha, el rango es el
/// mismo (RNF-21).
library;

import 'dart:math' as math;

import '../../l10n/l10n.dart';
import '../body/energy.dart';
import '../body/progress.dart';
import '../common/date.dart';
import '../strength/calendar.dart';
import '../strength/catalog.dart';
import '../strength/models.dart';
import '../strength/muscles.dart';
import '../strength/stats.dart';

enum Rank {
  none(0),
  bronze(1),
  silver(15),
  gold(30),
  platinum(50),
  diamond(70),
  elite(90);

  const Rank(this.from);

  /// Puntos desde los que se tiene.
  final double from;

  String get label => l10n.awards.rank(this);

  Rank? get next => index + 1 < values.length ? values[index + 1] : null;

  static Rank of(double score) => values.lastWhere((r) => score >= r.from);

  /// Los seis que se pueden obtener.
  static Iterable<Rank> get earned => values.skip(1);
}

const halfPoints = 50.0;

/// Semanas seguidas sin entrenar una parte antes de empezar a bajar.
const restWeeks = 4;

const _dropPerWeek = 1.0;
const _regainPerWeek = 2.0;

/// Ejercicio con que se mide la fuerza de una parte, y las veces el peso corporal que dan
/// los 50 puntos.
class ReferenceLift {
  const ReferenceLift(this.part, this.exerciseIds, {required this.male, required this.female, this.published = false});

  final String part;

  /// El primero da el nombre; los demás son variantes que se miden igual.
  final List<String> exerciseIds;
  final double male;
  final double female;

  /// El tope sale de resultados publicados de competencias; si no, es una estimación.
  final bool published;

  /// Sin sexo indicado, el promedio de los dos.
  double ceiling(Sex? sex) => switch (sex) {
        Sex.male => male,
        Sex.female => female,
        null => (male + female) / 2,
      };
}

/// Topes: el percentil 90 de quienes compiten sin equipo y con control de dopaje, de 18 a
/// 35 años (van den Hoek et al., 2024; 809.986 participaciones de OpenPowerlifting). El
/// press militar, el remo, el curl y el empuje de cadera no se compiten: sus topes se
/// estiman desde la banca y la sentadilla, y así se dice en pantalla.
const referenceLifts = [
  ReferenceLift('pecho', ['Barbell_Bench_Press_-_Medium_Grip', 'Wide-Grip_Barbell_Bench_Press', 'Bench_Press_-_Powerlifting'], male: 1.95, female: 1.35, published: true),
  ReferenceLift('espalda', ['Bent_Over_Barbell_Row', 'Reverse_Grip_Bent-Over_Rows', 'Bent_Over_Two-Arm_Long_Bar_Row'], male: 1.65, female: 1.15),
  ReferenceLift('hombros', ['Standing_Military_Press', 'Barbell_Shoulder_Press', 'Seated_Barbell_Military_Press'], male: 1.25, female: 0.85),
  ReferenceLift('brazos', ['Barbell_Curl', 'EZ-Bar_Curl', 'Wide-Grip_Standing_Barbell_Curl', 'Close-Grip_Standing_Barbell_Curl'], male: 0.85, female: 0.55),
  ReferenceLift('piernas', ['Barbell_Squat', 'Barbell_Full_Squat', 'Olympic_Squat', 'Wide_Stance_Barbell_Squat', 'Narrow_Stance_Squats'], male: 2.83, female: 2.26, published: true),
  ReferenceLift('gluteos', ['Barbell_Hip_Thrust', 'Barbell_Glute_Bridge'], male: 3, female: 2.6),
];

ReferenceLift? referenceFor(String part) => referenceLifts.where((r) => r.part == part).firstOrNull;

/// La marca que da los puntos de fuerza de una parte.
class LiftMark {
  const LiftMark({required this.exerciseId, required this.kg, required this.reps, required this.e1rm, required this.date, required this.workoutId, required this.bodyKg});

  final String exerciseId;
  final double kg;
  final double reps;
  final double e1rm;
  final String date;
  final String workoutId;

  /// Peso corporal con que se comparó.
  final double bodyKg;

  double get ratio => e1rm / bodyKg;
}

/// Cuándo se llegó a un rango y con qué sesión.
class RankDate {
  const RankDate(this.date, this.workoutId);

  final String date;
  final String? workoutId;
}

/// Una sesión que sostiene el rango.
class RankSession {
  const RankSession({required this.workoutId, required this.name, required this.date, required this.sets});

  final String workoutId;
  final String name;
  final String date;
  final double sets;
}

class PartRank {
  const PartRank({
    required this.part,
    this.constancy = 0,
    this.strength = 0,
    this.drop = 0,
    this.idleWeeks = 0,
    this.weekSets = 0,
    this.lift,
    this.reached = const {},
    this.sessions = const [],
  });

  final String part;
  final double constancy;
  final double strength;

  /// Puntos descontados por las semanas sin entrenarla.
  final double drop;

  /// Semanas completas seguidas sin series.
  final int idleWeeks;

  /// Series de la semana en curso.
  final double weekSets;
  final LiftMark? lift;

  /// Primera vez que se alcanzó cada rango: la medalla se conserva aunque el rango baje.
  final Map<Rank, RankDate> reached;

  /// Las últimas sesiones que sumaron.
  final List<RankSession> sessions;

  bool get hasLift => referenceFor(part) != null;

  /// Tope de la constancia: el doble en la parte sin ejercicio de referencia.
  double get constancyCap => hasLift ? halfPoints : 2 * halfPoints;

  double get score => _score(constancy + strength, drop);

  Rank get rank => Rank.of(score);

  /// Puntos que faltan para el rango que sigue; null en Élite.
  double? get missing => switch (rank.next) { final next? => next.from - score, null => null };

  /// Semanas con 10 series o más para llegar al siguiente sin mejorar la fuerza; null si
  /// la constancia no alcanza.
  int? get weeksToNext {
    final next = rank.next;
    if (next == null) return null;
    final gain = hasLift ? 1.0 : 2.0;
    var c = constancy;
    var d = drop;
    for (var w = 1; w <= 120; w++) {
      c = math.min(constancyCap, c + gain);
      d = math.max(0, d - _regainPerWeek);
      if (_score(c + strength, d) >= next.from) return w;
    }
    return null;
  }
}

/// La baja no pasa de Bronce.
double _score(double points, double drop) => points < Rank.bronze.from ? points : math.max(Rank.bronze.from, points - drop);

class Ranks {
  const Ranks({this.parts = const [], this.reached = const {}, this.sessions = 0});

  /// En el orden de [muscleGroups]; vacío sin historial.
  final List<PartRank> parts;

  /// Primera vez que se alcanzó cada rango general.
  final Map<Rank, RankDate> reached;

  /// Sesiones con que se calcularon.
  final int sessions;

  bool get isEmpty => sessions == 0;

  /// Promedio de las siete partes.
  double get score => parts.isEmpty ? 0 : parts.fold(0.0, (a, p) => a + p.score) / parts.length;

  Rank get general => Rank.of(score);

  PartRank part(String id) => parts.firstWhere((p) => p.part == id, orElse: () => PartRank(part: id));

  /// Rango de cada parte y el general, para comparar y para recordar lo ya celebrado.
  Map<String, int> get snapshot => {for (final p in parts) p.part: p.rank.index, generalKey: general.index};
}

const generalKey = 'general';

/// Pausa por lesión o vacaciones. `to` null = sigue en pausa.
class RankPause {
  const RankPause({required this.from, this.to});

  static RankPause? fromMap(Object? data) {
    if (data is! Map || !isDateKey(data['from'] as String?)) return null;
    final to = data['to'] as String?;
    return RankPause(from: data['from'] as String, to: isDateKey(to) ? to : null);
  }

  final String from;
  final String? to;

  bool overlaps(String start, String end) => from.compareTo(end) <= 0 && (to == null || to!.compareTo(start) >= 0);

  Map<String, dynamic> toMap() => {'from': from, 'to': ?to};
}

class _Part {
  _Part(this.group) : reference = referenceFor(group.id);

  final MuscleGroup group;
  final ReferenceLift? reference;
  double constancy = 0;
  double drop = 0;
  int idle = 0;
  final sets = <String, double>{};
  final lifts = <LiftMark>[];
  final reached = <Rank, RankDate>{};

  /// Sesiones con series de la parte, de la más antigua a la más reciente.
  final sessions = <RankSession>[];

  double get cap => reference == null ? 2 * halfPoints : halfPoints;
}

/// Recorre el historial semana a semana y devuelve los rangos de hoy.
Ranks computeRanks({
  required Iterable<Workout> workouts,
  required Exercise? Function(String id) exercise,
  required String today,
  List<WeightEntry> weights = const [],
  Sex? sex,
  List<RankPause> pauses = const [],
}) {
  final sorted = [for (final w in workouts) if (isDateKey(w.date) && w.date.compareTo(today) <= 0) w]..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  if (sorted.isEmpty) return const Ranks();

  final parts = [for (final g in muscleGroups) _Part(g)];
  final byLift = {
    for (final p in parts)
      if (p.reference case final r?)
        for (final id in r.exerciseIds) id: p,
  };
  final lastOfWeek = <String, Workout>{};
  var firstDate = sorted.first.date;
  for (final w in sorted) {
    if (w.date.compareTo(firstDate) < 0) firstDate = w.date;
    final week = weekStart(w.date);
    lastOfWeek[week] = w;
    final setsOf = muscleSets([w], exercise);
    for (final p in parts) {
      final n = setsOf.part(p.group.id);
      if (n <= 0) continue;
      p.sets[week] = (p.sets[week] ?? 0) + n;
      p.sessions.add(RankSession(workoutId: w.id, name: w.name, date: w.date, sets: n));
    }
    for (final we in w.exercises) {
      final p = byLift[we.exerciseId];
      if (p == null) continue;
      for (final s in we.sets.where(isEffective)) {
        final e1rm = estimate1RM(s.kg ?? 0, s.reps ?? 0);
        if (e1rm > 0) p.lifts.add(LiftMark(exerciseId: we.exerciseId, kg: s.kg!, reps: s.reps!, e1rm: e1rm, date: w.date, workoutId: w.id, bodyKg: 0));
      }
    }
  }

  final body = [...weights]..sort((a, b) => a.date.compareTo(b.date));
  final current = weekStart(today);
  final general = <Rank, RankDate>{};
  final marks = <_Part, LiftMark?>{};
  for (var week = weekStart(firstDate); week.compareTo(current) <= 0; week = addDays(week, 7)) {
    final end = addDays(week, 6);
    final at = end.compareTo(today) > 0 ? today : end;
    final paused = pauses.any((p) => p.overlaps(week, at));
    final bodyKg = topBodyWeight(body, at);
    var sum = 0.0;
    for (final p in parts) {
      final sets = p.sets[week] ?? 0;
      final gain = sets >= 10 ? 1.0 : sets >= 5 ? 0.5 : 0.0;
      p.constancy = math.min(p.cap, p.constancy + gain * (p.reference == null ? 2 : 1));
      if (sets > 0) {
        p.idle = 0;
        p.drop = math.max(0, p.drop - _regainPerWeek);
      } else if (!paused && week.compareTo(current) < 0) {
        // La semana en curso aún no termina: no cuenta como semana sin entrenar.
        p.idle++;
        final points = p.constancy + _strength(p, marks[p], sex);
        if (p.idle > restWeeks) p.drop = math.min(math.max(0, points - Rank.bronze.from), p.drop + _dropPerWeek);
      }
      marks[p] = bodyKg == null ? null : _bestLift(p.lifts, at, bodyKg);
      final score = _score(p.constancy + _strength(p, marks[p], sex), p.drop);
      sum += score;
      final rank = Rank.of(score);
      if (rank != Rank.none && !p.reached.containsKey(rank)) {
        // La última sesión de la parte hasta ese día es la que lo consiguió.
        final source = p.sessions.lastWhere((s) => s.date.compareTo(at) <= 0, orElse: () => p.sessions.first);
        final when = RankDate(source.date.compareTo(week) >= 0 ? source.date : at, source.workoutId);
        for (final r in Rank.earned) {
          if (r.index <= rank.index) p.reached.putIfAbsent(r, () => when);
        }
      }
    }
    final rank = Rank.of(sum / parts.length);
    if (rank != Rank.none && !general.containsKey(rank)) {
      final source = lastOfWeek[week];
      final when = RankDate(source?.date ?? at, source?.id);
      for (final r in Rank.earned) {
        if (r.index <= rank.index) general.putIfAbsent(r, () => when);
      }
    }
  }

  return Ranks(
    sessions: sorted.length,
    reached: general,
    parts: [
      for (final p in parts)
        PartRank(
          part: p.group.id,
          constancy: p.constancy,
          strength: _strength(p, marks[p], sex),
          drop: p.drop,
          idleWeeks: p.idle,
          weekSets: p.sets[current] ?? 0,
          lift: marks[p],
          reached: p.reached,
          sessions: p.sessions.reversed.take(4).toList(),
        ),
    ],
  );
}

double _strength(_Part p, LiftMark? mark, Sex? sex) => mark == null ? 0 : halfPoints * math.min(1, mark.ratio / p.reference!.ceiling(sex));

/// El peso corporal más alto del último año hasta `at`, con los registros en orden. Si se
/// empezó a anotar después de la sesión, el primero que haya; null si no hay ninguno.
double? topBodyWeight(List<WeightEntry> sorted, String at) {
  if (sorted.isEmpty) return null;
  final from = addDays(at, -365);
  double? top;
  double? before;
  for (final w in sorted) {
    if (w.kg <= 0) continue;
    if (w.date.compareTo(at) > 0) break;
    before = w.kg;
    if (w.date.compareTo(from) >= 0 && w.kg > (top ?? 0)) top = w.kg;
  }
  return top ?? before ?? sorted.where((w) => w.kg > 0).firstOrNull?.kg;
}

LiftMark? _bestLift(List<LiftMark> lifts, String at, double bodyKg) {
  final from = addDays(at, -365);
  LiftMark? best;
  for (final l in lifts) {
    if (l.date.compareTo(from) < 0 || l.date.compareTo(at) > 0) continue;
    if (l.e1rm > (best?.e1rm ?? 0)) best = l;
  }
  return best == null ? null : LiftMark(exerciseId: best.exerciseId, kg: best.kg, reps: best.reps, e1rm: best.e1rm, date: best.date, workoutId: best.workoutId, bodyKg: bodyKg);
}

/// Un rango nuevo por celebrar.
class NewRank {
  const NewRank(this.key, this.rank);

  /// Parte del cuerpo o [generalKey].
  final String key;
  final Rank rank;
}

/// Los rangos que superan lo ya celebrado, el general primero.
List<NewRank> newRanks(Map<String, int> now, Map<String, int> seen) => [
      for (final key in [generalKey, for (final g in muscleGroups) g.id])
        if ((now[key] ?? 0) > (seen[key] ?? 0)) NewRank(key, Rank.values[now[key]!]),
    ];

/// Puntos que sumó cada parte con una sesión: los de ahora menos los que habría sin ella.
Map<String, double> pointsEarned(Ranks after, Ranks before) => {
      for (final p in after.parts)
        if (p.score - before.part(p.part).score case final gain when gain >= 0.05) p.part: gain,
    };
