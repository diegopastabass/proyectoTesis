/// Series por músculo y por parte del cuerpo (R18.2): cada serie cuenta 1 en el músculo
/// principal del ejercicio y media en los secundarios. No cuentan el calentamiento ni
/// las bajadas de peso de una serie descendente, que son parte de la serie anterior.
library;

import 'dart:math' as math;

import '../../l10n/l10n.dart';
import '../common/date.dart';
import '../common/normalize.dart';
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

/// Período que se mira en el mapa (R18.3).
enum MusclePeriod {
  week(7),
  month(30),
  quarter(90),
  year(365),
  all(null);

  const MusclePeriod(this.days);

  /// Días que abarca, con hoy; null = todo el historial.
  final int? days;

  String get label => l10n.muscles.period(this);

  /// El siguiente más largo (para un período sin datos); null si ya es todo.
  MusclePeriod? get wider => index + 1 < values.length ? values[index + 1] : null;
}

/// Partes del hombro que el dibujo muestra por separado (R23.8). El catálogo solo dice
/// "hombros": cuál trabaja cada ejercicio se deduce de su nombre y del músculo principal.
enum ShoulderHead { front, side, rear }

final _rear = RegExp(r'\brear\b|reverse (machine )?fly|bent over .*(raise|lateral)|face pull|pull apart|external rotation|row to neck|posterior|pajaro|back fly');
final _side = RegExp(r'lateral|side raise|upright|low pulley deltoid|power partials|iron cross|crucifix|al menton');
final _front = RegExp(r'front|frontal');

const _pullMuscles = {'lats', 'middle back', 'lower back', 'traps', 'biceps', 'forearms'};
const _pushMuscles = {'chest', 'shoulders', 'triceps'};

/// Cuánto cuenta una serie del ejercicio en cada parte del hombro; vacío si no lo trabaja.
Map<ShoulderHead, double> shoulderCredit(Exercise e) {
  final main = e.primary.contains('shoulders');
  if (!main && !e.secondary.contains('shoulders')) return const {};
  if (!main) {
    // Como apoyo: adelante en los empujes y atrás en los tirones.
    return {e.primary.any(_pullMuscles.contains) ? ShoulderHead.rear : ShoulderHead.front: secondaryCredit};
  }
  final name = normalize('${e.nameEn} ${e.name}');
  if (_rear.hasMatch(name)) return const {ShoulderHead.rear: primaryCredit};
  if (_side.hasMatch(name)) return const {ShoulderHead.side: primaryCredit};
  if (_front.hasMatch(name) && !name.contains('press')) return const {ShoulderHead.front: primaryCredit};
  return const {ShoulderHead.front: primaryCredit, ShoulderHead.side: secondaryCredit};
}

/// Cuánto cuenta una serie del ejercicio en cada músculo.
Map<String, double> muscleCredit(Exercise e) => {
      for (final m in e.secondary) m: secondaryCredit,
      for (final m in e.primary) m: primaryCredit,
    };

/// Cuánto cuenta en una parte del cuerpo: el mayor de sus músculos (una sola vez).
double partCredit(Map<String, double> credit, MuscleGroup g) => g.muscles.fold(0.0, (a, m) => math.max(a, credit[m] ?? 0));

/// Parte del cuerpo de un músculo; null para el cuello, que no tiene.
MuscleGroup? partOfMuscle(String muscle) => muscleGroups.where((g) => g.muscles.contains(muscle)).firstOrNull;

class MuscleSets {
  const MuscleSets({this.muscles = const {}, this.parts = const {}, this.heads = const {}, this.workouts = 0, this.weeks = 1, this.push = 0, this.pull = 0, this.upper = 0, this.lower = 0});

  /// Músculo del catálogo ("chest", "lats"…) → series.
  final Map<String, double> muscles;

  /// Parte del cuerpo ([muscleGroups]) → series. Una serie cuenta una sola vez por parte
  /// aunque trabaje dos de sus músculos.
  final Map<String, double> parts;

  /// Partes del hombro → series.
  final Map<ShoulderHead, double> heads;

  /// Sesiones del período.
  final int workouts;

  /// Semanas que abarca la suma: los tramos se miden por semana.
  final double weeks;

  /// Series de ejercicios de empuje y de tirón, del tren superior y del inferior (R19.5).
  final double push;
  final double pull;
  final double upper;
  final double lower;

  bool get isEmpty => muscles.isEmpty;

  double muscle(String id) => muscles[id] ?? 0;

  double part(String id) => parts[id] ?? 0;

  double head(ShoulderHead h) => heads[h] ?? 0;

  /// Promedio por semana.
  double weekly(String muscle) => this.muscle(muscle) / weeks;

  double partWeekly(String id) => part(id) / weeks;

  double headWeekly(ShoulderHead h) => head(h) / weeks;
}

/// Suma las series de las sesiones entre `from` y `to` (fechas incluidas; null = sin límite).
MuscleSets muscleSets(Iterable<NewWorkout> workouts, Exercise? Function(String id) exercise, {String? from, String? to, double weeks = 1}) {
  final inside = [for (final w in workouts) if ((from == null || w.date.compareTo(from) >= 0) && (to == null || w.date.compareTo(to) <= 0)) w];
  return sumMuscleSets([for (final w in inside) for (final we in w.exercises) (we.exerciseId, we.sets.where(countsAsSet).length)], exercise, workouts: inside.length, weeks: weeks);
}

/// Series de una rutina, como si se hiciera completa.
MuscleSets routineMuscleSets(Iterable<RoutineExercise> exercises, Exercise? Function(String id) exercise) =>
    sumMuscleSets([for (final e in exercises) (e.exerciseId, e.sets.where(countsAsSet).length)], exercise, workouts: 1);

/// Reparte entre los músculos las series de cada ejercicio.
MuscleSets sumMuscleSets(Iterable<(String, int)> items, Exercise? Function(String id) exercise, {int workouts = 0, double weeks = 1}) {
  final muscles = <String, double>{};
  final parts = <String, double>{};
  final heads = <ShoulderHead, double>{};
  var push = 0.0, pull = 0.0, upper = 0.0, lower = 0.0;
  // El crédito de un ejercicio no cambia: se calcula una vez aunque esté en mil sesiones.
  final cache = <String, _Credit?>{};
  for (final (id, sets) in items) {
    if (sets == 0) continue;
    final c = cache.putIfAbsent(id, () => switch (exercise(id)) { final e? => _Credit(e), null => null });
    if (c == null) continue;
    c.muscles.forEach((m, v) => muscles[m] = (muscles[m] ?? 0) + v * sets);
    c.parts.forEach((p, v) => parts[p] = (parts[p] ?? 0) + v * sets);
    c.heads.forEach((h, v) => heads[h] = (heads[h] ?? 0) + v * sets);
    if (c.push) push += sets;
    if (c.pull) pull += sets;
    if (c.upper) upper += sets;
    if (c.lower) lower += sets;
  }
  return MuscleSets(muscles: muscles, parts: parts, heads: heads, workouts: workouts, weeks: weeks, push: push, pull: pull, upper: upper, lower: lower);
}

class _Credit {
  _Credit(Exercise e)
      : muscles = muscleCredit(e),
        heads = shoulderCredit(e),
        // El hombro posterior se trabaja tirando.
        pull = e.primary.any(_pullMuscles.contains) && !e.primary.any(_pushMuscles.contains) || (shoulderCredit(e)[ShoulderHead.rear] ?? 0) >= 1,
        push = e.primary.any(_pushMuscles.contains) && (shoulderCredit(e)[ShoulderHead.rear] ?? 0) < 1,
        upper = e.primary.any((m) => _upperParts.contains(partOfMuscle(m)?.id)),
        lower = e.primary.any((m) => _lowerParts.contains(partOfMuscle(m)?.id)) {
    for (final g in muscleGroups) {
      final c = partCredit(muscles, g);
      if (c > 0) parts[g.id] = c;
    }
  }

  static const _upperParts = {'pecho', 'espalda', 'hombros', 'brazos'};
  static const _lowerParts = {'piernas', 'gluteos'};

  final Map<String, double> muscles;
  final parts = <String, double>{};
  final Map<ShoulderHead, double> heads;
  final bool push;
  final bool pull;
  final bool upper;
  final bool lower;
}

/// Series de los últimos 7 días, con hoy.
MuscleSets weekMuscleSets(Iterable<NewWorkout> workouts, Exercise? Function(String id) exercise, String today) =>
    periodMuscleSets(workouts, exercise, MusclePeriod.week, today);

/// Series de un período, con las semanas que de verdad abarca: quien empezó hace dos
/// semanas no promedia sus series entre los tres meses que pidió ver.
MuscleSets periodMuscleSets(Iterable<NewWorkout> workouts, Exercise? Function(String id) exercise, MusclePeriod period, String today) {
  final days = period.days;
  final from = days == null ? null : addDays(today, 1 - days);
  final first = workouts.map((w) => w.date).where((d) => d.compareTo(today) <= 0).fold<String?>(null, (a, d) => a == null || d.compareTo(a) < 0 ? d : a);
  final start = [?from, ?first].fold<String?>(null, (a, d) => a == null || d.compareTo(a) > 0 ? d : a);
  final span = start == null ? 7 : daysBetween(start, today) + 1;
  return muscleSets(workouts, exercise, from: from, to: today, weeks: math.max(7, span) / 7);
}
