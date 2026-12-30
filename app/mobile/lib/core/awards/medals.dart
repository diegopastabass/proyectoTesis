/// Medallas y logros (R20.5, R21.1). Se calculan del historial, así que también aparecen
/// las que se ganaron antes de que existieran, con su fecha y la sesión de origen.
///
/// Ninguna premia comer menos, bajar de peso ni entrenar con dolor (RNF-24).
library;

import '../../l10n/l10n.dart';
import '../activity/calendar.dart';
import '../body/energy.dart';
import '../body/progress.dart';
import '../cardio/activity.dart';
import '../strength/calendar.dart';
import '../strength/catalog.dart';
import '../strength/models.dart';
import '../strength/muscles.dart';
import '../strength/stats.dart';
import 'ranks.dart';

enum MedalGroup { body, strength, cardio, nutrition, constancy }

enum MedalKind {
  /// Rango de una parte del cuerpo, o el general.
  rank(MedalGroup.body),

  /// Las siete partes con 5 series o más en la misma semana.
  fullWeek(MedalGroup.body),

  /// Levantar un múltiplo del peso corporal.
  lift(MedalGroup.strength),
  records(MedalGroup.strength),
  sessions(MedalGroup.strength),
  tonnage(MedalGroup.strength),

  /// Primera carrera de 5, 10, 21 y 42 km.
  distance(MedalGroup.cardio),
  cardioKm(MedalGroup.cardio),
  climb(MedalGroup.cardio),
  loggedDays(MedalGroup.nutrition),

  /// Dos sesiones de fuerza y dos de cardio en la misma semana.
  hybridWeek(MedalGroup.constancy),
  activeWeeks(MedalGroup.constancy);

  const MedalKind(this.group);

  final MedalGroup group;
}

class Medal {
  const Medal({required this.kind, required this.level, required this.target, required this.value, this.key = '', this.date, this.workoutId, this.activityId});

  final MedalKind kind;

  /// Parte del cuerpo ([MedalKind.rank]) o ejercicio ([MedalKind.lift]).
  final String key;

  /// 1 = la primera de su familia.
  final int level;
  final double target;

  /// Lo que lleva la persona, en la misma medida que `target`.
  final double value;

  /// Día en que se ganó; null = todavía no.
  final String? date;
  final String? workoutId;
  final String? activityId;

  String get id => [kind.name, if (key.isNotEmpty) key, level].join('-');

  String get family => '${kind.name}-$key';

  bool get earned => date != null;

  double get progress => earned ? 1 : (value / target).clamp(0, 1).toDouble();

  /// Rango que representa, si es una medalla de rango.
  Rank get rank => kind == MedalKind.rank ? Rank.values[level] : Rank.none;

  String get title => l10n.awards.medalTitle(this);

  String get description => l10n.awards.medalText(this);
}

const _weekLevels = [1.0, 4.0, 12.0, 26.0];

/// Ejercicios de las medallas de peso corporal y sus múltiplos: se exige haber levantado
/// el peso, no un 1RM estimado.
const bodyweightLifts = {
  'pecho': ['Barbell_Bench_Press_-_Medium_Grip', 'Wide-Grip_Barbell_Bench_Press', 'Bench_Press_-_Powerlifting'],
  'piernas': ['Barbell_Squat', 'Barbell_Full_Squat', 'Olympic_Squat', 'Wide_Stance_Barbell_Squat', 'Narrow_Stance_Squats'],
  'espalda': ['Barbell_Deadlift', 'Sumo_Deadlift'],
};

/// Veces el peso corporal. Sin sexo indicado se usan los más altos, así completar el
/// perfil nunca quita una medalla.
List<double> liftMultiples(String key, Sex? sex) => sex == Sex.female
    ? switch (key) { 'pecho' => const [0.5, 0.75, 1], 'piernas' => const [0.75, 1.25, 1.75], _ => const [1, 1.5, 2] }
    : switch (key) { 'pecho' => const [0.75, 1, 1.5], 'piernas' => const [1, 1.5, 2], _ => const [1.25, 2, 2.5] };

/// Kilómetros de las carreras con nombre propio.
const raceKm = [5.0, 10.0, 21.0975, 42.195];

/// El GPS se queda corto en las curvas: media centésima menos también vale.
const _raceTolerance = 0.995;

/// Sesiones con las que una semana es activa.
const activeWeekSessions = 2;

class _Source {
  const _Source(this.date, {this.workoutId, this.activityId});

  final String date;
  final String? workoutId;
  final String? activityId;
}

/// Todas las medallas, obtenidas o no, en el orden de la vitrina.
List<Medal> buildMedals({
  required Ranks ranks,
  required Iterable<Workout> workouts,
  required Iterable<CardioActivity> cardio,
  required Iterable<LoggedDay> days,
  required Exercise? Function(String id) exercise,
  required String today,
  List<WeightEntry> weights = const [],
  Sex? sex,
}) {
  final strength = [for (final w in workouts) if (w.date.compareTo(today) <= 0) w]..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  final activities = [for (final a in cardio) if (a.date.compareTo(today) <= 0) a]..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  final out = <Medal>[];

  /// Una familia cuyo valor solo crece: `events` son los momentos en que sube.
  void add(MedalKind kind, List<double> levels, List<(double total, _Source source)> events, {String key = ''}) {
    final value = events.isEmpty ? 0.0 : events.last.$1;
    for (final (i, target) in levels.indexed) {
      final hit = events.where((e) => e.$1 >= target).firstOrNull?.$2;
      out.add(Medal(kind: kind, key: key, level: i + 1, target: target, value: value, date: hit?.date, workoutId: hit?.workoutId, activityId: hit?.activityId));
    }
  }

  // Rangos: siete partes y el general.
  for (final key in [generalKey, for (final g in muscleGroups) g.id]) {
    final part = key == generalKey ? null : ranks.part(key);
    final reached = part?.reached ?? ranks.reached;
    for (final r in Rank.earned) {
      out.add(Medal(kind: MedalKind.rank, key: key, level: r.index, target: r.from, value: part?.score ?? ranks.score, date: reached[r]?.date, workoutId: reached[r]?.workoutId));
    }
  }

  // Semanas completas: cuándo quedó lista cada una.
  final fullWeeks = <(double, _Source)>[];
  final hybrid = <(double, _Source)>[];
  final active = <(double, _Source)>[];
  final partsOfWeek = <String, Map<String, double>>{};
  final byWeek = <String, List<_Source>>{};
  final complete = <String>{};
  for (final w in strength) {
    final week = weekStart(w.date);
    byWeek.putIfAbsent(week, () => []).add(_Source(w.date, workoutId: w.id));
    final sets = partsOfWeek.putIfAbsent(week, () => {});
    muscleSets([w], exercise).parts.forEach((p, n) => sets[p] = (sets[p] ?? 0) + n);
    if (!complete.contains(week) && muscleGroups.every((g) => (sets[g.id] ?? 0) >= 5)) {
      complete.add(week);
      fullWeeks.add((complete.length.toDouble(), _Source(w.date, workoutId: w.id)));
    }
  }
  add(MedalKind.fullWeek, _weekLevels, fullWeeks);

  // Levantar el peso corporal.
  final body = [...weights]..sort((a, b) => a.date.compareTo(b.date));
  for (final MapEntry(key: key, value: ids) in bodyweightLifts.entries) {
    final events = <(double, _Source)>[];
    for (final w in strength) {
      for (final we in w.exercises.where((e) => ids.contains(e.exerciseId))) {
        final kg = we.sets.where((s) => isEffective(s) && (s.reps ?? 0) >= 1).fold(0.0, (a, s) => (s.kg ?? 0) > a ? s.kg! : a);
        final own = kg <= 0 ? null : topBodyWeight(body, w.date);
        if (own != null && kg / own > (events.lastOrNull?.$1 ?? 0)) events.add((kg / own, _Source(w.date, workoutId: w.id)));
      }
    }
    add(MedalKind.lift, liftMultiples(key, sex), events, key: key);
  }

  // Marcas superadas: más peso que nunca en un ejercicio que ya se había hecho.
  final best = <String, double>{};
  final records = <(double, _Source)>[];
  var tons = 0.0;
  final tonnage = <(double, _Source)>[];
  for (final w in strength) {
    for (final we in w.exercises) {
      final top = we.sets.where(isEffective).fold(0.0, (a, s) => (s.reps ?? 0) >= 1 && (s.kg ?? 0) > a ? s.kg! : a);
      final before = best[we.exerciseId];
      if (before != null && top > before) records.add((records.length + 1, _Source(w.date, workoutId: w.id)));
      if (top > (before ?? -1)) best[we.exerciseId] = top;
    }
    tons += workoutVolume(w) / 1000;
    tonnage.add((tons, _Source(w.date, workoutId: w.id)));
  }
  add(MedalKind.records, const [1, 10, 25, 50, 100], records);
  add(MedalKind.sessions, const [1, 10, 25, 50, 100, 200], [for (final (i, w) in strength.indexed) (i + 1, _Source(w.date, workoutId: w.id))]);
  add(MedalKind.tonnage, const [10, 50, 100, 250, 500, 1000], tonnage);

  // Cardio.
  var longest = 0.0, km = 0.0, climb = 0.0;
  final runs = <(double, _Source)>[];
  final kms = <(double, _Source)>[];
  final climbs = <(double, _Source)>[];
  for (final a in activities) {
    final source = _Source(a.date, activityId: a.id);
    final own = a.stats.distanceM / 1000;
    if (a.discipline == Discipline.running && own > longest) runs.add((longest = own, source));
    kms.add((km += own, source));
    climbs.add((climb += a.stats.gainM, source));
    byWeek.putIfAbsent(weekStart(a.date), () => []).add(source);
  }
  for (final (i, target) in raceKm.indexed) {
    final hit = runs.where((e) => e.$1 >= target * _raceTolerance).firstOrNull?.$2;
    out.add(Medal(kind: MedalKind.distance, level: i + 1, target: target, value: longest, date: hit?.date, activityId: hit?.activityId));
  }
  add(MedalKind.cardioKm, const [10, 50, 100, 250, 500, 1000], kms);
  add(MedalKind.climb, const [500, 1000, 2500, 5000, 8849], climbs);

  // Nutrición: solo días registrados, sin mirar cuánto se comió.
  final logged = [for (final d in days) if (d.entries > 0 && d.date.compareTo(today) <= 0) d.date]..sort();
  add(MedalKind.loggedDays, const [7, 30, 100, 200, 365], [for (final (i, d) in logged.indexed) (i + 1, _Source(d))]);

  // Constancia: semanas híbridas y activas.
  for (final week in byWeek.keys.toList()..sort()) {
    final list = byWeek[week]!..sort((a, b) => a.date.compareTo(b.date));
    final lifts = list.where((s) => s.workoutId != null).toList();
    final routes = list.where((s) => s.activityId != null).toList();
    if (lifts.length >= 2 && routes.length >= 2) {
      final last = lifts[1].date.compareTo(routes[1].date) >= 0 ? lifts[1] : routes[1];
      hybrid.add((hybrid.length + 1, last));
    }
    if (list.length >= activeWeekSessions) active.add((active.length + 1, list[activeWeekSessions - 1]));
  }
  add(MedalKind.hybridWeek, _weekLevels, hybrid);
  add(MedalKind.activeWeeks, const [4, 12, 26, 52], active);
  return out;
}

/// La vitrina (R20.6): obtenidas (de la más reciente a la más antigua), en curso (la que
/// sigue en cada familia ya empezada) y por descubrir.
class Showcase {
  const Showcase({this.earned = const [], this.inProgress = const [], this.toDiscover = const []});

  factory Showcase.of(List<Medal> medals) {
    final next = <String>{};
    final earned = <Medal>[];
    final progress = <Medal>[];
    final hidden = <Medal>[];
    for (final m in medals) {
      if (m.earned) {
        earned.add(m);
      } else if (next.add(m.family) && m.value > 0) {
        progress.add(m);
      } else {
        hidden.add(m);
      }
    }
    // El mismo día, la de más nivel primero.
    earned.sort((a, b) => a.date != b.date ? b.date!.compareTo(a.date!) : b.level.compareTo(a.level));
    progress.sort((a, b) => b.progress.compareTo(a.progress));
    return Showcase(earned: earned, inProgress: progress, toDiscover: hidden);
  }

  final List<Medal> earned;
  final List<Medal> inProgress;
  final List<Medal> toDiscover;
}
