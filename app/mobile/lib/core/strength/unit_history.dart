/// Registros antiguos anotados con la unidad equivocada (lógica pura).
///
/// El caso típico: una máquina en libras marca 100, y antes de que la app
/// guardara la unidad (o por olvido) se anotó "100 kg". Desde entonces se anota
/// bien, 100 lb = 45,4 kg, y las curvas muestran una caída de 100 a 45 kg que no
/// existió. El aviso al terminar la sesión ([checkExerciseUnit]) solo mira la
/// sesión anterior y llega tarde para lo ya guardado: aquí se revisa todo el
/// historial de cada ejercicio.
///
/// Cómo se detecta: se recorre cada ejercicio desde la sesión más reciente hacia
/// atrás. La más reciente es la referencia: su unidad la eligió el usuario y pasó
/// por el aviso al terminar. Una sesión anterior es sospechosa si su peso queda
/// lejos de sus vecinas más recientes (2,2 veces más o menos, el cambio de
/// unidad) y, leyendo sus números en la otra unidad, calza con ellas. Que calce
/// así es la huella de haber anotado el mismo número de la máquina en la unidad
/// equivocada; una bajada o subida real no tiene por qué calzar justo con 2,2.
///
/// Nunca se cambia nada solo: la app muestra lo encontrado y el usuario decide.
library;

import '../common/numbers.dart';
import '../common/units.dart';
import 'models.dart';
import 'stats.dart';

/// Desde qué razón el peso se considera "lejos" de sus vecinas (el cambio de
/// unidad es 2,2; una progresión de una sesión a otra nunca se acerca a 1,7).
const unitJumpRatio = 1.7;

/// Margen para que la lectura en la otra unidad "calce" con las vecinas (±25 %:
/// cubre la progresión o la bajada entre sesiones además del redondeo).
const unitFitTolerance = 0.25;

/// Cuántas sesiones vecinas (las más cercanas ya revisadas) forman la referencia.
const _neighbors = 3;

/// Un ejercicio de una sesión guardada que parece anotado en la otra unidad.
class HistoricUnitIssue {
  const HistoricUnitIssue({
    required this.workoutId,
    required this.exerciseIndex,
    required this.exerciseId,
    required this.name,
    required this.date,
    required this.recorded,
    required this.typical,
    required this.referenceKg,
  });

  final String workoutId;

  /// Posición del ejercicio en la sesión (un ejercicio puede repetirse).
  final int exerciseIndex;
  final String exerciseId;

  /// Nombre guardado en la sesión.
  final String name;

  /// Fecha de la sesión (YYYY-MM-DD).
  final String date;

  /// Unidad con la que quedó guardado.
  final WeightUnit recorded;

  /// Número típico que se anotó (mediana de las series con peso, en [recorded]).
  final double typical;

  /// Peso típico de las sesiones vecinas, en kg.
  final double referenceKg;

  /// Unidad que probablemente tenía la máquina.
  WeightUnit get likely => recorded.other;

  /// Peso típico guardado hoy (en kg).
  double get recordedKg => toKg(typical, recorded);

  /// Peso típico si se corrige (en kg).
  double get correctedKg => toKg(typical, likely);

  /// Identificador estable (para recordar las que el usuario dio por buenas).
  String get id => '$workoutId:$exerciseIndex';
}

double? _median(Iterable<double> values) {
  final list = values.where((v) => v > 0).toList()..sort();
  if (list.isEmpty) return null;
  final mid = list.length ~/ 2;
  return list.length.isOdd ? list[mid] : (list[mid - 1] + list[mid]) / 2;
}

/// Número típico anotado en un ejercicio (en su unidad), o null si no tiene peso.
double? typicalEntered(WorkoutExercise e) => _median([
      for (final s in e.sets)
        if (isEffective(s)) fromKg(s.kg ?? 0, e.unit),
    ]);

/// Busca en todo el historial los ejercicios que parecen anotados en la otra unidad.
/// Ordenados de la sesión más reciente a la más antigua.
List<HistoricUnitIssue> findHistoricUnitIssues(List<Workout> workouts) {
  final byExercise = <String, List<(Workout, int, WorkoutExercise, double)>>{};
  for (final w in sortWorkouts(workouts)) {
    for (var i = 0; i < w.exercises.length; i++) {
      final e = w.exercises[i];
      final typed = typicalEntered(e);
      if (typed != null) byExercise.putIfAbsent(e.exerciseId, () => []).add((w, i, e, typed));
    }
  }
  final issues = <HistoricUnitIssue>[];
  for (final list in byExercise.values) {
    if (list.length < 2) continue;
    // Pesos (kg) ya revisados, del más cercano al más lejano en el tiempo.
    final accepted = <double>[toKg(list.last.$4, list.last.$3.unit)];
    for (var i = list.length - 2; i >= 0; i--) {
      final (w, index, e, typed) = list[i];
      final reference = _median(accepted.take(_neighbors))!;
      final kg = toKg(typed, e.unit);
      final ratio = kg / reference;
      final corrected = toKg(typed, e.unit.other);
      final far = ratio >= unitJumpRatio || ratio <= 1 / unitJumpRatio;
      final fits = (corrected / reference - 1).abs() <= unitFitTolerance;
      if (far && fits) {
        issues.add(HistoricUnitIssue(
          workoutId: w.id,
          exerciseIndex: index,
          exerciseId: e.exerciseId,
          name: e.name,
          date: w.date,
          recorded: e.unit,
          typical: typed,
          referenceKg: reference,
        ));
        accepted.insert(0, corrected);
      } else {
        accepted.insert(0, kg);
      }
    }
  }
  return issues..sort((a, b) => b.date.compareTo(a.date));
}

/// El ejercicio leído en otra unidad: los números anotados se mantienen (eran los
/// de la máquina) y cambian los kg guardados. "100 kg" pasa a "100 lb" (45,4 kg).
WorkoutExercise reinterpretUnit(WorkoutExercise e, WeightUnit to) {
  if (e.unit == to) return e;
  return WorkoutExercise(
    exerciseId: e.exerciseId,
    name: e.name,
    restSec: e.restSec,
    unit: to,
    group: e.group,
    sets: [
      for (final s in e.sets)
        StrengthSet(
          type: s.type,
          // Se redondea lo anotado a 2 decimales para no arrastrar ruido de la conversión.
          kg: s.kg == null ? null : toKg(round2(fromKg(s.kg!, e.unit)), to),
          reps: s.reps,
          repsMax: s.repsMax,
        ),
    ],
  );
}

/// El historial leído con las correcciones pendientes aplicadas, sin guardarlas.
/// Para lo que se apoya en la última sesión (la columna ANTERIOR, el peso
/// sugerido, el aviso al terminar): un registro mal anotado no debe arrastrarse.
List<Workout> withUnitFixes(List<Workout> workouts, Iterable<HistoricUnitIssue> issues) {
  final byWorkout = <String, Map<int, WeightUnit>>{};
  for (final i in issues) {
    byWorkout.putIfAbsent(i.workoutId, () => {})[i.exerciseIndex] = i.likely;
  }
  if (byWorkout.isEmpty) return workouts;
  return [for (final w in workouts) byWorkout[w.id] == null ? w : w.withExercises(fixedExercises(w, byWorkout[w.id]!))];
}

/// Ejercicios de una sesión con las correcciones aplicadas (índice → unidad nueva).
List<WorkoutExercise> fixedExercises(Workout w, Map<int, WeightUnit> units) => [
      for (var i = 0; i < w.exercises.length; i++) units[i] == null ? w.exercises[i] : reinterpretUnit(w.exercises[i], units[i]!),
    ];
