import 'package:asistente_deportivo/core/body/measurements.dart';
import 'package:asistente_deportivo/core/common/units.dart';
import 'package:asistente_deportivo/core/nutrition/models.dart';
import 'package:asistente_deportivo/core/nutrition/quick_foods.dart';
import 'package:asistente_deportivo/core/strength/export_csv.dart';
import 'package:asistente_deportivo/core/strength/models.dart';
import 'package:asistente_deportivo/core/strength/session.dart';
import 'package:asistente_deportivo/core/strength/session_tools.dart';
import 'package:asistente_deportivo/core/strength/stats.dart';
import 'package:flutter_test/flutter_test.dart';

DraftExercise ex(String key, {String? group, int sets = 3, int rest = 90, List<bool>? done}) => DraftExercise(
      key: key,
      exerciseId: key,
      restSec: rest,
      group: group,
      sets: [for (var i = 0; i < sets; i++) DraftSet(key: '$key$i', reps: '8', kg: '50', done: done?[i] ?? false)],
    );

NewDiaryEntry entry(String id, double grams) =>
    NewDiaryEntry(kind: EntryKind.food, refId: id, name: 'Alimento $id', grams: grams, macros: const Macros(), meal: MealSlot.desayuno);

void main() {
  group('superseries', () {
    test('unir con el siguiente, etiquetar y salir', () {
      var list = [ex('a'), ex('b'), ex('c')];
      list = joinWithNext(list, 0);
      expect(list[0].group, isNotNull);
      expect(list[0].group, list[1].group);
      expect(list[2].group, isNull);
      expect(groupLabels([for (final e in list) e.group]), ['A1', 'A2', null]);
      list = joinWithNext(list, 1);
      expect(groupLabels([for (final e in list) e.group]), ['A1', 'A2', 'A3']);
      list = leaveGroup(list, 2);
      expect(groupLabels([for (final e in list) e.group]), ['A1', 'A2', null]);
      list = leaveGroup(list, 0);
      expect(list.every((e) => e.group == null), isTrue, reason: 'un grupo de uno no es superserie');
    });

    test('el descanso va al terminar la vuelta', () {
      final list = [ex('a', group: 'g', rest: 60), ex('b', group: 'g', rest: 120), ex('c')];
      // Serie 1 de A: falta la serie 1 de B, sin descanso.
      expect(restAfterInWorkout([list[0].withSets([list[0].sets[0].copyWith(done: true), ...list[0].sets.skip(1)]), list[1], list[2]], 0, 0), isNull);
      // Serie 1 de B (cierra la vuelta): el descanso más largo del grupo.
      expect(restAfterInWorkout(list, 1, 0), 120);
      // Ejercicio suelto: su propio descanso.
      expect(restAfterInWorkout(list, 2, 0), 90);
    });

    test('dos grupos distintos se etiquetan A y B', () {
      expect(groupLabels(['x', 'x', null, 'y', 'y']), ['A1', 'A2', null, 'B1', 'B2']);
    });
  });

  group('calentamiento', () {
    test('con barra: barra sola y 40/60/80 % redondeados a discos', () {
      expect(warmupSets(100, WeightUnit.kg, barbell: true).map((w) => (w.weight, w.reps)), [(20.0, 10), (40.0, 8), (60.0, 5), (80.0, 3)]);
      expect(warmupSets(225, WeightUnit.lb, barbell: true).first.weight, 45);
      expect(warmupSets(225, WeightUnit.lb, barbell: true).map((w) => w.weight % 5), everyElement(0));
    });

    test('pesos bajos: se omiten los que no superan la barra', () {
      final w = warmupSets(30, WeightUnit.kg, barbell: true);
      expect(w.every((s) => s.weight >= 20 && s.weight < 30), isTrue);
    });

    test('mancuernas o máquina: 50 y 75 %', () {
      expect(warmupSets(40, WeightUnit.kg).map((w) => w.weight), [20, 30]);
    });

    test('se ponen al inicio y reemplazan los calentamientos sin marcar', () {
      final e = ex('a').withSets([const DraftSet(key: 'w', type: SetType.warmup, kg: '10'), ...ex('a').sets]);
      final out = withWarmups(e, 100, barbell: true);
      expect(out.sets.where((s) => s.type == SetType.warmup).length, 4);
      expect(out.sets.first.kg, '20');
      expect(out.sets.where((s) => s.type == SetType.normal).length, 3);
    });

    test('peso de trabajo: el escrito o la sugerencia', () {
      expect(workWeight(ex('a'), const [null, null, null]), 50);
      final empty = DraftExercise(key: 'b', exerciseId: 'b', unit: WeightUnit.lb, sets: const [DraftSet(key: 's')]);
      expect(workWeight(empty, const [StrengthSet(kg: 45.359237, reps: 8)]), 100);
    });
  });

  group('récord en vivo', () {
    final history = [
      ExerciseSession(workoutId: 'a', date: '2026-01-01', startedAt: 0, maxKg: 100, repsAtMax: 5, maxReps: 8, best1RM: estimate1RM(100, 5), volume: 0, sets: 3),
    ];

    test('más peso que nunca', () {
      final r = liveRecord(kg: 102.5, reps: 3, history: history, doneToday: const []);
      expect(r?.kind, RecordKind.weight);
    });

    test('mismo peso con más repeticiones: récord de 1RM', () {
      expect(liveRecord(kg: 100, reps: 7, history: history, doneToday: const [])?.kind, RecordKind.oneRepMax);
    });

    test('sin mejora, sin historial o ya superado hoy: no avisa', () {
      expect(liveRecord(kg: 95, reps: 5, history: history, doneToday: const []), isNull);
      expect(liveRecord(kg: 200, reps: 5, history: const [], doneToday: const []), isNull);
      expect(liveRecord(kg: 102.5, reps: 3, history: history, doneToday: const [StrengthSet(kg: 105, reps: 3)]), isNull);
    });
  });

  group('recientes y favoritos', () {
    test('lo último registrado sube al primer lugar con su cantidad', () {
      var recent = recordRecentFoods(const [], [entry('a', 100), entry('b', 50)], 1);
      recent = recordRecentFoods(recent, [entry('a', 150)], 2);
      expect(recent.map((q) => (q.refId, q.grams, q.uses)), [('a', 150.0, 2), ('b', 50.0, 1)]);
    });

    test('hay un tope de recientes', () {
      final many = recordRecentFoods(const [], [for (var i = 0; i < 40; i++) entry('$i', 10)], 1);
      expect(many.length, maxRecentFoods);
    });

    test('favoritos: marcar, desmarcar y no repetir en recientes', () {
      final a = QuickFood(kind: EntryKind.food, refId: 'a', name: 'A', grams: 100);
      var fav = toggleFavoriteFood(const [], a);
      expect(fav.single.key, 'food:a');
      final recent = recordRecentFoods(const [], [entry('a', 100), entry('b', 50)], 1);
      expect(recentsWithoutFavorites(recent, fav).map((q) => q.refId), ['b']);
      fav = toggleFavoriteFood(fav, a);
      expect(fav, isEmpty);
      expect(QuickFood.fromJson(a.toJson()).key, a.key);
    });
  });

  group('medidas', () {
    test('historial, último valor y cambio desde el inicio', () {
      final entries = [
        const MeasurementEntry(date: '2026-03-01', cm: {BodyMeasure.waist: 88, BodyMeasure.arm: 34}),
        const MeasurementEntry(date: '2026-02-01', cm: {BodyMeasure.waist: 91}),
      ];
      expect(measureHistory(entries, BodyMeasure.waist), [('2026-02-01', 91.0), ('2026-03-01', 88.0)]);
      final s = measureSummary(entries, BodyMeasure.waist)!;
      expect((s.latest, s.change), (88.0, -3.0));
      expect(measureSummary(entries, BodyMeasure.hip), isNull);
      final back = MeasurementEntry.fromMap('2026-03-01', entries.first.toMap());
      expect(back.cm, entries.first.cm);
    });
  });

  group('CSV de fuerza', () {
    test('una fila por serie, con punto y coma, coma decimal y la unidad anotada', () {
      final w = Workout(
        id: 'w',
        routineId: null,
        name: 'Pecho; día 1',
        date: '2026-03-02',
        startedAt: DateTime(2026, 3, 2, 18, 5).millisecondsSinceEpoch,
        finishedAt: DateTime(2026, 3, 2, 19, 5).millisecondsSinceEpoch,
        rpe: 7,
        exercises: const [
          WorkoutExercise(exerciseId: 'p', name: 'Press', unit: WeightUnit.lb, sets: [
            StrengthSet(type: SetType.warmup, kg: 20.41166665, reps: 10),
            StrengthSet(kg: 45.359237, reps: 8),
          ]),
        ],
      );
      final csv = workoutsCsv([w]);
      expect(csv.startsWith('﻿'), isTrue);
      final lines = csv.substring(1).trim().split('\r\n');
      expect(lines.length, 3);
      expect(lines.first.split(';').first, 'Fecha');
      expect(lines[1], contains('"Pecho; día 1"'), reason: 'el separador dentro del texto va entre comillas');
      expect(lines[2], contains(';Normal;100;lb;45,36;8;362,87'));
      expect(lines[1], contains(';Calentamiento;45;lb;'));
      expect(lines[1], endsWith(';0;;;;;;'), reason: 'el calentamiento no suma volumen');
      expect(lines[1], contains('2026-03-02;18:05;'));
    });
  });
}
