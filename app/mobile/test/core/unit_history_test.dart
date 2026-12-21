import 'package:asistente_deportivo/core/common/trend.dart';
import 'package:asistente_deportivo/core/common/units.dart';
import 'package:asistente_deportivo/core/strength/models.dart';
import 'package:asistente_deportivo/core/strength/stats.dart';
import 'package:asistente_deportivo/core/strength/unit_history.dart';
import 'package:flutter_test/flutter_test.dart';

const _day = 86400000;

/// Sesión con un ejercicio: `typed` son los números anotados en `unit` (lo que marcaba la máquina).
Workout session(String id, int day, List<double> typed, {WeightUnit unit = WeightUnit.kg, String exercise = 'press'}) => Workout(
      id: id,
      routineId: null,
      name: 'Pecho',
      date: '2026-01-${(day + 1).toString().padLeft(2, '0')}',
      startedAt: day * _day,
      finishedAt: day * _day + 3600000,
      exercises: [
        WorkoutExercise(
          exerciseId: exercise,
          name: 'Press banca',
          unit: unit,
          sets: [
            const StrengthSet(type: SetType.warmup, kg: 20, reps: 10),
            for (final v in typed) StrengthSet(kg: toKg(v, unit), reps: 8),
          ],
        ),
      ],
    );

void main() {
  group('registros antiguos en la otra unidad', () {
    test('100 "kg" antiguos en una máquina en libras: se detectan todos', () {
      // Antes se anotaba "100" como kg; desde el día 5 se anota bien en libras.
      final workouts = [
        session('a', 0, [100, 100, 100]),
        session('b', 1, [100, 105, 105]),
        session('c', 2, [105, 105, 110]),
        session('d', 5, [105, 110, 110], unit: WeightUnit.lb),
        session('e', 7, [110, 110, 115], unit: WeightUnit.lb),
      ];
      final issues = findHistoricUnitIssues(workouts);
      expect(issues.map((i) => i.workoutId).toSet(), {'a', 'b', 'c'});
      final c = issues.firstWhere((i) => i.workoutId == 'c');
      expect((c.recorded, c.likely, c.typical), (WeightUnit.kg, WeightUnit.lb, 105.0));
      expect(c.correctedKg, closeTo(105 * kgPerLb, 1e-9));
    });

    test('una sesión suelta mal anotada entre sesiones bien anotadas', () {
      final workouts = [
        session('a', 0, [45, 45, 47.5]),
        session('b', 2, [100, 100, 105]), // eran libras
        session('c', 4, [47.5, 47.5, 50]),
        session('d', 6, [50, 50, 50]),
      ];
      expect(findHistoricUnitIssues(workouts).map((i) => i.workoutId), ['b']);
    });

    test('al revés: anotado en libras con la máquina en kg', () {
      final workouts = [
        session('a', 0, [60, 60, 60], unit: WeightUnit.lb), // eran kg (60 lb = 27 kg)
        session('b', 3, [60, 62.5, 62.5]),
        session('c', 6, [62.5, 62.5, 65]),
      ];
      final issues = findHistoricUnitIssues(workouts);
      expect(issues.single.workoutId, 'a');
      expect(issues.single.likely, WeightUnit.kg);
    });

    test('progresiones, descargas y ejercicios sin peso no se marcan', () {
      expect(
        findHistoricUnitIssues([
          session('a', 0, [60, 60, 60]),
          session('b', 7, [70, 70, 72.5]),
          session('c', 14, [50, 50, 50]), // descarga real: no calza con 2,2
          session('d', 21, [80, 80, 80]),
        ]),
        isEmpty,
      );
      final bodyweight = Workout(
        id: 'x',
        routineId: null,
        name: 'Dominadas',
        date: '2026-01-01',
        startedAt: 0,
        finishedAt: 1,
        exercises: const [WorkoutExercise(exerciseId: 'press', name: 'Dominadas', sets: [StrengthSet(reps: 10)])],
      );
      expect(findHistoricUnitIssues([bodyweight, session('a', 3, [100])]), isEmpty);
    });

    test('cada ejercicio se revisa por separado', () {
      final workouts = [
        session('a', 0, [100], exercise: 'press'),
        session('b', 2, [100], unit: WeightUnit.lb, exercise: 'press'),
        session('c', 0, [100], exercise: 'remo'),
        session('d', 2, [100], exercise: 'remo'),
      ];
      expect(findHistoricUnitIssues(workouts).map((i) => (i.workoutId, i.exerciseId)), [('a', 'press')]);
    });
  });

  group('corregir', () {
    test('se mantienen los números anotados y cambia la unidad', () {
      final e = session('a', 0, [100, 102.5]).exercises.single;
      final fixed = reinterpretUnit(e, WeightUnit.lb);
      expect(fixed.unit, WeightUnit.lb);
      expect(fixed.sets[1].kg, closeTo(100 * kgPerLb, 1e-9));
      expect(fixed.sets[2].kg, closeTo(102.5 * kgPerLb, 1e-9));
      expect(fixed.sets.first.type, SetType.warmup);
      expect(fromKg(fixed.sets[1].kg!, WeightUnit.lb), closeTo(100, 1e-9), reason: 'vuelve a mostrar 100 lb');
      expect(identical(reinterpretUnit(e, WeightUnit.kg), e), isTrue);
    });

    test('corregido, el progreso deja de caer de 100 a 45', () {
      final workouts = [
        session('a', 0, [100, 100]),
        session('b', 3, [100, 105], unit: WeightUnit.lb),
      ];
      final before = exerciseHistory(workouts, 'press');
      expect(before.first.maxKg, 100);
      expect(before.last.maxKg, closeTo(105 * kgPerLb, 1e-9));
      final fixed = withUnitFixes(workouts, findHistoricUnitIssues(workouts));
      final after = exerciseHistory(fixed, 'press');
      expect(after.first.maxKg, closeTo(100 * kgPerLb, 1e-9));
      expect(after.last.maxKg, greaterThan(after.first.maxKg), reason: 'ahora se ve la subida real');
      expect(findHistoricUnitIssues(fixed), isEmpty);
    });
  });

  group('línea de tendencia', () {
    test('recta de mínimos cuadrados', () {
      final t = linearTrend([(0, 100), (7, 102), (14, 104), (21, 106)])!;
      expect(t.slope, closeTo(2 / 7, 1e-9));
      expect(t.at(0), closeTo(100, 1e-9));
      expect((t.fromDay, t.toDay, t.spanDays), (0, 21, 21));
    });

    test('un registro aislado no da vuelta la tendencia', () {
      // Un mal día a mitad de camino: la serie sigue subiendo.
      final t = linearTrend([(0, 100), (7, 103), (14, 88), (21, 109), (28, 112)])!;
      expect(t.slope, greaterThan(0));
    });

    test('sin tendencia con menos de 3 puntos o todos el mismo día', () {
      expect(linearTrend([(0, 1), (1, 2)]), isNull);
      expect(linearTrend([(5, 1), (5, 2), (5, 3)]), isNull);
    });
  });
}
