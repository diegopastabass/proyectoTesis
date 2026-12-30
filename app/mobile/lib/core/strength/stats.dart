import 'dart:math' as math;

import '../common/numbers.dart';
import '../common/units.dart';
import 'models.dart';

bool isEffective(StrengthSet s) => s.type != SetType.warmup;

/// Cuenta como una serie más: los drops son parte de la serie que bajan.
bool countsAsSet(StrengthSet s) => isEffective(s) && s.type != SetType.drop;

/// Kilos que se mueven en cada repetición: el peso anotado (las dos mancuernas, si son
/// dos) más la parte del cuerpo que se levanta, menos la ayuda de la banda o la máquina.
double repLoad(StrengthSet s, [WorkoutExercise? e]) => math.max(0, (e?.bodyKg ?? 0) + (s.kg ?? 0) * (e?.pair ?? false ? 2 : 1) - (s.assistKg ?? 0));

/// Volumen de una serie: kilos × repeticiones. 0 sin peso, por tiempo, por distancia o por
/// número de placa.
double setVolume(StrengthSet s, [WorkoutExercise? e]) => repLoad(s, e) * (s.reps ?? 0);

/// Volumen de un ejercicio sin contar el calentamiento.
double exerciseVolume(WorkoutExercise e) => e.sets.where(isEffective).fold(0, (sum, s) => sum + setVolume(s, e));

/// 1RM estimado de una serie. Con el peso del cuerpo se estima sobre el total y se
/// descuenta el cuerpo: queda el lastre con que se haría una repetición.
double setOneRepMax(StrengthSet s, [WorkoutExercise? e]) {
  if (s.reps == null || s.assistKg != null) return 0;
  final body = e?.mode == LogMode.bodyweight ? e?.bodyKg ?? 0 : 0.0;
  final total = estimate1RM(body + (s.kg ?? 0), s.reps!);
  return total <= 0 ? 0 : math.max(0, total - body);
}

/// Volumen total de la sesión (series efectivas).
double workoutVolume(NewWorkout w) => w.exercises.fold(0, (sum, e) => sum + exerciseVolume(e));

class WorkoutTotals {
  const WorkoutTotals({required this.volume, required this.sets, required this.reps, required this.exercises, required this.durationMin});

  final int volume;
  final int sets;
  final int reps;
  final int exercises;
  final int durationMin;
}

WorkoutTotals workoutTotals(NewWorkout w) {
  final effective = w.exercises.expand((e) => e.sets.where(isEffective)).toList();
  return WorkoutTotals(
    volume: jsRound(workoutVolume(w)),
    sets: effective.where(countsAsSet).length,
    reps: effective.fold<double>(0, (s, x) => s + (x.reps ?? 0)).round(),
    exercises: w.exercises.length,
    durationMin: math.max(0, jsRound((w.finishedAt - w.startedAt) / 60000)),
  );
}

/// Repeticiones hasta las que se estima el 1RM. Con más, la fórmula lo infla:
/// 70 kg × 25 parecería más fuerza que 100 kg × 5.
const maxRepsFor1RM = 10;

/// 1RM estimado con la fórmula de Epley: kg × (1 + reps / 30). Con 1 repetición es
/// el mismo peso. 0 = no se puede estimar (sin peso o con más de [maxRepsFor1RM]).
double estimate1RM(double kg, double reps) {
  if (kg <= 0 || reps <= 0 || reps > maxRepsFor1RM) return 0;
  return reps == 1 ? kg : kg * (1 + reps / 30);
}

/// Sesiones ordenadas de la más antigua a la más reciente.
List<Workout> sortWorkouts(Iterable<Workout> list) => [...list]..sort((a, b) => a.startedAt.compareTo(b.startedAt));

class ExerciseSession {
  const ExerciseSession({
    required this.workoutId,
    required this.date,
    required this.startedAt,
    required this.maxKg,
    required this.repsAtMax,
    required this.maxReps,
    required this.best1RM,
    required this.volume,
    required this.sets,
    this.mode = LogMode.weight,
    this.seconds = 0,
    this.meters = 0,
    this.plates = 0,
    this.repsAtPlates = 0,
    this.assistKg,
    this.repsAtAssist = 0,
  });

  final String workoutId;
  final String date;
  final int startedAt;

  /// Mayor peso en una serie efectiva.
  final double maxKg;

  /// Repeticiones hechas con ese mayor peso (la mejor serie).
  final double repsAtMax;
  final double maxReps;

  /// 0 si ninguna serie permite estimarlo (ver [estimate1RM]).
  final double best1RM;
  final double volume;
  final int sets;

  /// Cómo se anotó ese día.
  final LogMode mode;

  /// La serie más larga (segundos) y la de más distancia (metros).
  final double seconds;
  final double meters;

  /// La placa más alta y las repeticiones con ella.
  final double plates;
  final double repsAtPlates;

  /// La menor ayuda usada (null si no se anotó con ayuda) y las repeticiones con ella.
  final double? assistKg;
  final double repsAtAssist;

  /// La mejor serie del día, tal como se anota en ese modo.
  StrengthSet get best => switch (mode) {
        LogMode.weight || LogMode.bodyweight => StrengthSet(kg: maxKg > 0 ? maxKg : null, reps: maxKg > 0 ? repsAtMax : maxReps),
        LogMode.assisted => StrengthSet(assistKg: assistKg, reps: repsAtAssist),
        LogMode.time => StrengthSet(kg: maxKg > 0 ? maxKg : null, seconds: seconds),
        LogMode.distance => StrengthSet(kg: maxKg > 0 ? maxKg : null, meters: meters),
        LogMode.plates => StrengthSet(plates: plates, reps: repsAtPlates),
      };
}

/// La mejor sesión de un ejercicio, entre las anotadas igual que la última.
ExerciseSession bestSession(List<ExerciseSession> history) {
  final mode = history.last.mode;
  int compare(ExerciseSession a, ExerciseSession b) => switch (mode) {
        LogMode.time => a.seconds.compareTo(b.seconds),
        LogMode.distance => a.meters.compareTo(b.meters),
        LogMode.plates => a.plates != b.plates ? a.plates.compareTo(b.plates) : a.repsAtPlates.compareTo(b.repsAtPlates),
        LogMode.assisted => a.assistKg != b.assistKg ? (b.assistKg ?? 999).compareTo(a.assistKg ?? 999) : a.repsAtAssist.compareTo(b.repsAtAssist),
        _ => a.maxKg != b.maxKg ? a.maxKg.compareTo(b.maxKg) : (a.maxKg > 0 ? a.repsAtMax.compareTo(b.repsAtMax) : a.maxReps.compareTo(b.maxReps)),
      };
  return history.where((h) => h.mode == mode).reduce((best, h) => compare(h, best) > 0 ? h : best);
}

ExerciseSession summarizeExercise(Workout w, WorkoutExercise e) {
  final eff = e.sets.where(isEffective).toList();
  var maxKg = 0.0;
  var repsAtMax = 0.0;
  var plates = 0.0;
  var repsAtPlates = 0.0;
  double? assist;
  var repsAtAssist = 0.0;
  for (final s in eff) {
    final kg = s.kg ?? 0;
    final reps = s.reps ?? 0;
    if (kg > maxKg || (kg == maxKg && reps > repsAtMax)) {
      maxKg = kg;
      repsAtMax = reps;
    }
    final plate = s.plates ?? 0;
    if (plate > plates || (plate > 0 && plate == plates && reps > repsAtPlates)) {
      plates = plate;
      repsAtPlates = reps;
    }
    if (s.assistKg case final help? when assist == null || help < assist || (help == assist && reps > repsAtAssist)) {
      assist = help;
      repsAtAssist = reps;
    }
  }
  return ExerciseSession(
    workoutId: w.id,
    date: w.date,
    startedAt: w.startedAt,
    maxKg: maxKg,
    repsAtMax: repsAtMax,
    maxReps: eff.fold(0.0, (m, s) => math.max(m, s.reps ?? 0)),
    best1RM: eff.fold(0.0, (m, s) => math.max(m, setOneRepMax(s, e))),
    volume: exerciseVolume(e),
    sets: eff.where(countsAsSet).length,
    mode: e.mode,
    seconds: eff.fold(0.0, (m, s) => math.max(m, s.seconds ?? 0)),
    meters: eff.fold(0.0, (m, s) => math.max(m, s.meters ?? 0)),
    plates: plates,
    repsAtPlates: repsAtPlates,
    assistKg: assist,
    repsAtAssist: repsAtAssist,
  );
}

/// El ejercicio dentro de una sesión, con todas sus series en orden aunque se haya
/// anotado en dos partes (al inicio y al final, por ejemplo). null si no tiene series.
WorkoutExercise? exerciseInWorkout(NewWorkout w, String exerciseId) {
  final blocks = [for (final e in w.exercises) if (e.exerciseId == exerciseId && e.sets.isNotEmpty) e];
  if (blocks.length < 2) return blocks.firstOrNull;
  return blocks.last.withSets([for (final b in blocks) ...b.sets]);
}

/// Historial de un ejercicio, de la sesión más antigua a la más reciente: un punto por sesión.
List<ExerciseSession> exerciseHistory(List<Workout> workouts, String exerciseId) => [
      for (final w in sortWorkouts(workouts))
        if (exerciseInWorkout(w, exerciseId) case final e?) summarizeExercise(w, e),
    ];

/// Sesión anterior con la que tiene sentido comparar el volumen: la misma rutina o,
/// si fue libre, la última que comparta la mayoría de los ejercicios (el nombre no
/// basta: dos «Entrenamiento libre» pueden no tener nada en común).
Workout? comparableWorkout(Workout w, List<Workout> workouts) {
  final own = {for (final e in w.exercises) e.exerciseId};
  bool similar(Workout x) {
    if (w.routineId != null) return x.routineId == w.routineId;
    final other = {for (final e in x.exercises) e.exerciseId};
    return own.intersection(other).length * 2 > math.max(own.length, other.length);
  }

  Workout? best;
  for (final x in workouts) {
    if (x.id != w.id && x.startedAt < w.startedAt && (best == null || x.startedAt > best.startedAt) && similar(x)) best = x;
  }
  return best;
}

/// Las series de la sesión más reciente (antes de `before`, si se indica) que incluyó
/// el ejercicio, juntas aunque se hayan anotado en dos partes.
List<StrengthSet>? lastSetsFor(List<Workout> workouts, String exerciseId, {int? before}) {
  int? bestAt;
  List<StrengthSet>? best;
  for (final w in workouts) {
    if (before != null && w.startedAt >= before || bestAt != null && w.startedAt <= bestAt) continue;
    if (exerciseInWorkout(w, exerciseId) case final e?) {
      bestAt = w.startedAt;
      best = e.sets;
    }
  }
  return best;
}

int _group(SetType t) => switch (t) {
      SetType.warmup => 0,
      SetType.drop => 1,
      SetType.normal || SetType.failure => 2,
    };

/// Serie "anterior" para la columna ANTERIOR: la que ocupó la misma posición entre
/// las del mismo grupo (calentamiento con calentamiento, drops con drops, efectivas
/// con efectivas).
StrengthSet? matchPrevious(List<StrengthSet>? previous, List<SetType> types, int index) {
  if (previous == null) return null;
  final group = _group(types[index]);
  final position = types.take(index).where((t) => _group(t) == group).length;
  final same = previous.where((s) => _group(s.type) == group).toList();
  return position < same.length ? same[position] : null;
}

/// Descanso usado la última vez con el ejercicio (null si nunca se registró).
int? lastRestFor(List<Workout> workouts, String exerciseId) {
  int? bestAt;
  int? rest;
  for (final w in workouts) {
    final e = w.exercises.where((x) => x.exerciseId == exerciseId && x.restSec != null).firstOrNull;
    if (e != null && (bestAt == null || w.startedAt > bestAt)) {
      bestAt = w.startedAt;
      rest = e.restSec;
    }
  }
  return rest;
}

/// Unidad en que se anotó el ejercicio la última vez (null si nunca se registró).
/// Sirve para recordar que una máquina está en libras.
WeightUnit? lastUnitFor(List<Workout> workouts, String exerciseId, {int? before}) {
  int? bestAt;
  WeightUnit? unit;
  for (final w in workouts) {
    if (before != null && w.startedAt >= before) continue;
    final e = w.exercises.where((x) => x.exerciseId == exerciseId && x.sets.isNotEmpty).firstOrNull;
    if (e != null && (bestAt == null || w.startedAt > bestAt)) {
      bestAt = w.startedAt;
      unit = e.unit;
    }
  }
  return unit;
}

class ExerciseFrequency {
  ExerciseFrequency({required this.exerciseId, required this.name});

  final String exerciseId;
  String name;
  int sessions = 0;
  int lastAt = 0;
}

/// Ejercicios ordenados por cuántas sesiones los incluyen.
List<ExerciseFrequency> exerciseFrequency(List<Workout> workouts) {
  final map = <String, ExerciseFrequency>{};
  for (final w in workouts) {
    // Una vez por sesión, aunque el ejercicio esté en dos partes.
    final once = {for (final e in w.exercises) e.exerciseId: e};
    for (final e in once.values) {
      final cur = map[e.exerciseId] ??= ExerciseFrequency(exerciseId: e.exerciseId, name: e.name);
      cur.sessions++;
      if (w.startedAt >= cur.lastAt) {
        cur.lastAt = w.startedAt;
        cur.name = e.name;
      }
    }
  }
  return map.values.toList()
    ..sort((a, b) {
      final bySessions = b.sessions.compareTo(a.sessions);
      return bySessions != 0 ? bySessions : b.lastAt.compareTo(a.lastAt);
    });
}
