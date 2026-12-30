/// Mapa corporal, detalle de un músculo, recuperación y equilibrio (R18, R19).
library;

import 'dart:convert';
import 'dart:io';

import 'package:asistente_deportivo/core/cardio/activity.dart';
import 'package:asistente_deportivo/core/common/date.dart';
import 'package:asistente_deportivo/core/strength/balance.dart';
import 'package:asistente_deportivo/core/strength/catalog.dart';
import 'package:asistente_deportivo/core/strength/models.dart';
import 'package:asistente_deportivo/core/strength/muscle_detail.dart';
import 'package:asistente_deportivo/core/strength/muscles.dart';
import 'package:asistente_deportivo/core/training/recovery.dart';
import 'package:flutter_test/flutter_test.dart';

const bench = 'Barbell_Bench_Press_-_Medium_Grip';
const squat = 'Barbell_Squat';
const row = 'Bent_Over_Barbell_Row';
const today = '2026-12-30'; // miércoles

late final Map<String, Exercise> catalog;
Exercise? exerciseOf(String id) => catalog[id];

int at(String date, [int hour = 19]) => fromDateKey(date).add(Duration(hours: hour)).millisecondsSinceEpoch;

Workout workout(String date, Map<String, int> sets, {double kg = 60, double reps = 8, int? rpe, String? id, int hour = 19}) => Workout(
      id: id ?? 'w-$date',
      routineId: null,
      name: 'Sesión',
      date: date,
      startedAt: at(date, hour),
      finishedAt: at(date, hour) + 3600000,
      rpe: rpe,
      exercises: [
        for (final e in sets.entries)
          WorkoutExercise(exerciseId: e.key, name: catalog[e.key]?.name ?? e.key, sets: [for (var i = 0; i < e.value; i++) StrengthSet(kg: kg, reps: reps)]),
      ],
    );

CardioActivity route(String date, Discipline d, {required double km, required int minutes, int? rpe, double lossM = 0, int hour = 8}) => CardioActivity(
      id: 'c-$date',
      discipline: d,
      title: 'Ruta',
      startedAt: at(date, hour),
      finishedAt: at(date, hour) + minutes * 60000,
      stats: CardioStats(distanceM: km * 1000, durationS: minutes * 60, movingS: minutes * 60, lossM: lossM),
      updatedAt: 0,
      rpe: rpe,
    );

DateTime clock(String date, int hour) => DateTime.fromMillisecondsSinceEpoch(at(date, hour));

void main() {
  setUpAll(() {
    final raw = (jsonDecode(File('assets/data/exercises.json').readAsStringSync()) as Map<String, dynamic>)['exercises'] as List;
    final names = jsonDecode(File('assets/data/exercises_es.json').readAsStringSync()) as Map<String, dynamic>;
    catalog = {for (final e in buildExercises(raw.cast<Map<String, dynamic>>(), names)) e.id: e};
  });

  group('series por período', () {
    test('el promedio semanal usa solo las semanas con historial', () {
      final list = [workout('2026-12-17', {bench: 6}), workout('2026-12-29', {bench: 8})];
      // Empezó hace dos semanas: en "3 meses" promedia 14 días, no 90.
      final quarter = periodMuscleSets(list, exerciseOf, MusclePeriod.quarter, today);
      expect(quarter.muscle('chest'), 14);
      expect(quarter.weeks, closeTo(2, 0.01));
      expect(quarter.weekly('chest'), closeTo(7, 0.05));
      // En 7 días solo entra la última.
      expect(periodMuscleSets(list, exerciseOf, MusclePeriod.week, today).weekly('chest'), 8);
    });

    test('un período sin sesiones queda vacío y ofrece uno más largo', () {
      final list = [workout('2026-11-01', {bench: 6})];
      expect(periodMuscleSets(list, exerciseOf, MusclePeriod.week, today).isEmpty, isTrue);
      expect(MusclePeriod.week.wider, MusclePeriod.month);
      expect(MusclePeriod.all.wider, isNull);
      expect(periodMuscleSets(const [], exerciseOf, MusclePeriod.all, today).weeks, 1);
    });

    test('las sesiones con fecha futura no cuentan', () {
      expect(periodMuscleSets([workout('2027-01-05', {bench: 6})], exerciseOf, MusclePeriod.all, today).isEmpty, isTrue);
    });

    test('empuje y tirón, tren superior e inferior', () {
      final s = weekMuscleSets([workout(today, {bench: 4, row: 3, squat: 5})], exerciseOf, today);
      expect((s.push, s.pull, s.upper, s.lower), (4, 3, 7, 5));
    });

    test('mil sesiones se suman en menos de 200 ms (RNF-19)', () {
      final many = [for (var i = 0; i < 1000; i++) workout(addDays(today, -i), {bench: 4, row: 4, squat: 4, 'Barbell_Curl': 3, 'Barbell_Deadlift': 3})];
      final watch = Stopwatch()..start();
      periodMuscleSets(many, exerciseOf, MusclePeriod.all, today);
      expect(watch.elapsedMilliseconds, lessThan(200));
    });
  });

  group('hombro por partes', () {
    Set<ShoulderHead> main(String id) => {for (final e in shoulderCredit(catalog[id]!).entries) if (e.value >= 1) e.key};

    test('cada ejercicio va a la parte que trabaja', () {
      expect(main('Side_Lateral_Raise'), {ShoulderHead.side});
      expect(main('Front_Dumbbell_Raise'), {ShoulderHead.front});
      expect(main('Face_Pull'), {ShoulderHead.rear});
      expect(main('Reverse_Machine_Flyes'), {ShoulderHead.rear});
      expect(main('Bent_Over_Low-Pulley_Side_Lateral'), {ShoulderHead.rear});
      expect(main('Dumbbell_Lying_Rear_Lateral_Raise'), {ShoulderHead.rear});
      expect(main('Standing_Military_Press'), {ShoulderHead.front});
      expect(main('Upright_Barbell_Row'), {ShoulderHead.side});
    });

    test('como apoyo: adelante al empujar y atrás al tirar', () {
      expect(shoulderCredit(catalog[bench]!), {ShoulderHead.front: 0.5});
      expect(shoulderCredit(catalog[row]!), {ShoulderHead.rear: 0.5});
      expect(shoulderCredit(catalog['Barbell_Curl']!), isEmpty);
    });

    test('un ejercicio propio se reconoce por su nombre en español', () {
      const own = Exercise(id: 'u:1', name: 'Elevaciones laterales en polea', primary: ['shoulders'], custom: true);
      expect(shoulderCredit(own), {ShoulderHead.side: 1});
      const birds = Exercise(id: 'u:2', name: 'Pájaros con mancuerna', primary: ['shoulders'], custom: true);
      expect(shoulderCredit(birds), {ShoulderHead.rear: 1});
    });

    test('todos los ejercicios de hombro quedan en alguna parte', () {
      for (final e in catalog.values.where((e) => e.primary.contains('shoulders'))) {
        expect(shoulderCredit(e), isNotEmpty, reason: e.name);
      }
    });
  });

  group('detalle de un músculo', () {
    test('series por semana, última vez, ejercicios y mejor marca', () {
      final list = [
        workout('2026-12-15', {bench: 4}, kg: 70, reps: 5),
        workout('2026-12-22', {bench: 3}, kg: 60),
        workout('2026-12-28', {bench: 5, 'Dips_-_Triceps_Version': 2}, kg: 62.5),
      ];
      final d = muscleDetail('chest', list, exerciseOf, today);
      expect(d.weeks.length, detailWeeks);
      expect(d.weeks.last.$1, '2026-12-28');
      // Los fondos ayudan: sus dos series suman una.
      expect(d.thisWeek, 6);
      expect(d.weeks[d.weeks.length - 2].$2, 3);
      expect(d.daysSince(today), 2);
      expect(d.recent.map((e) => (e.exerciseId, e.main)), [(bench, true), ('Dips_-_Triceps_Version', false)]);
      // La mejor marca es por 1RM estimado y solo de ejercicios que lo trabajan como principal.
      expect((d.best!.kg, d.best!.reps, d.best!.date), (70, 5, '2026-12-15'));
    });

    test('sin historial no inventa nada', () {
      final d = muscleDetail('calves', [workout(today, {bench: 3})], exerciseOf, today);
      expect((d.thisWeek, d.lastDate, d.best, d.recent.length), (0, null, null, 0));
    });

    test('los ejercicios para agregar son los conocidos que no se han hecho hace poco', () {
      final list = exercisesToAdd('chest', catalog.values, [workout('2026-12-20', {bench: 3})], today: today);
      expect(list, hasLength(6));
      expect(list.map((e) => e.id), isNot(contains(bench)));
      expect(list.every((e) => e.common && e.primary.contains('chest')), isTrue);
      // Con el equipo que ya usa primero.
      expect(list.first.equipment, 'barbell');
    });
  });

  group('recuperación', () {
    Map<String, MuscleRecovery> after({List<Workout> workouts = const [], List<CardioActivity> cardio = const [], required DateTime now, Map<String, MuscleFeel> feels = const {}}) =>
        muscleRecovery(workouts: workouts, activities: cardio, exercise: exerciseOf, now: now, feels: feels);

    test('diez series dejan el músculo con carga y en tres días está listo', () {
      final w = [workout('2026-12-28', {bench: 10}, rpe: 6)];
      final next = after(workouts: w, now: clock('2026-12-29', 20))['chest']!;
      expect(next.state, RecoveryState.tired);
      expect(next.cause!.sets, 10);
      expect(after(workouts: w, now: clock('2026-12-30', 20))['chest']!.state, RecoveryState.half);
      expect(after(workouts: w, now: clock('2026-12-31', 21))['chest'], isNull);
    });

    test('los que solo ayudan se recuperan antes', () {
      final r = after(workouts: [workout('2026-12-28', {bench: 6}, rpe: 6)], now: clock('2026-12-29', 20));
      expect(r['triceps']!.percent, greaterThan(r['chest']!.percent));
    });

    test('el esfuerzo pesa: la misma sesión al máximo deja más fatiga', () {
      double chest(int rpe) => after(workouts: [workout('2026-12-28', {bench: 6}, rpe: rpe)], now: clock('2026-12-29', 20))['chest']!.percent;
      expect(chest(10), lessThan(chest(6)));
      expect(chest(3), greaterThan(chest(6)));
    });

    test('correr carga las piernas y no el pecho (R19.2)', () {
      final r = after(cardio: [route('2026-12-29', Discipline.running, km: 12, minutes: 66, rpe: 6)], now: clock(today, 8));
      expect(partRecovery('piernas', r).state, RecoveryState.half);
      expect(partRecovery('pecho', r).percent, 100);
      expect(r['calves']!.cause!.describe(today), 'los 12 km de ayer');
    });

    test('bajar cerros castiga más los cuádriceps', () {
      double quads(double loss) => after(cardio: [route('2026-12-29', Discipline.trekking, km: 10, minutes: 120, rpe: 4, lossM: loss)], now: clock(today, 8))['quadriceps']!.percent;
      expect(quads(900), lessThan(quads(0)));
    });

    test('la persona manda: "cargado" baja el estado y "bien" lo borra (R19.4)', () {
      final now = clock(today, 12);
      final loaded = after(now: now, feels: {'quadriceps': MuscleFeel(loaded: true, at: now.millisecondsSinceEpoch)})['quadriceps']!;
      expect(loaded.state, RecoveryState.tired);
      expect(loaded.feel, isNotNull);
      expect(loaded.hoursLeft, inInclusiveRange(30, 48));
      final w = [workout('2026-12-29', {squat: 10}, rpe: 8)];
      expect(after(workouts: w, now: now)['quadriceps']!.state, RecoveryState.tired);
      final fine = after(workouts: w, now: now, feels: {'quadriceps': MuscleFeel(loaded: false, at: now.millisecondsSinceEpoch)})['quadriceps']!;
      expect(fine.percent, 100);
      // Lo que entrene después vuelve a contar.
      final later = after(workouts: [...w, workout(today, {squat: 10}, id: 'w2')], now: clock(today, 21), feels: {'quadriceps': MuscleFeel(loaded: false, at: now.millisecondsSinceEpoch)});
      expect(later['quadriceps']!.state, RecoveryState.tired);
      // "Cargado" se va solo en dos días.
      expect(after(now: clock('2027-01-01', 13), feels: {'quadriceps': MuscleFeel(loaded: true, at: now.millisecondsSinceEpoch)})['quadriceps'], isNull);
    });

    test('guardar y leer lo que dijo la persona', () {
      const feel = MuscleFeel(loaded: true, at: 123);
      expect(feelsFromMap({'calves': feel.toMap(), 'otro': 'x'}).keys, ['calves']);
      expect(feelsFromMap({'calves': feel.toMap()})['calves']!.loaded, isTrue);
    });
  });

  group('rutina según lo descansado (R19.3)', () {
    Routine routine(String id, Map<String, int> sets) => Routine(
          id: id,
          name: id,
          updatedAt: 0,
          exercises: [for (final e in sets.entries) RoutineExercise(exerciseId: e.key, sets: [for (var i = 0; i < e.value; i++) const StrengthSet(kg: 60, reps: 8)])],
        );

    test('explica qué la frena y por qué', () {
      final r = muscleRecovery(
        workouts: const [],
        activities: [route('2026-12-29', Discipline.running, km: 12, minutes: 66, rpe: 6)],
        exercise: exerciseOf,
        now: clock(today, 8),
      );
      final legs = routineReadiness(routine('Piernas', {squat: 6}), exerciseOf, r);
      expect(legs.state, RecoveryState.half);
      expect(legs.reason(today), 'Piernas a media recuperación por los 12 km de ayer');
      final push = routineReadiness(routine('Empuje', {bench: 6}), exerciseOf, r);
      expect((push.percent, push.reason(today)), (100, null));
    });

    test('un ejercicio de dos series no frena la rutina completa', () {
      final r = muscleRecovery(workouts: [workout('2026-12-29', {'Barbell_Curl': 10}, rpe: 8)], activities: const [], exercise: exerciseOf, now: clock(today, 8));
      expect(r['biceps']!.state, RecoveryState.tired);
      final mixed = routineReadiness(routine('Piernas y bíceps', {squat: 8, 'Barbell_Curl': 2}), exerciseOf, r);
      expect(mixed.limiting, isNull);
    });

    test('una rutina sin ejercicios conocidos está lista', () {
      expect(routineReadiness(routine('Vacía', {}), exerciseOf, const {}).percent, 100);
    });
  });

  group('parte sin entrenar (R19.6)', () {
    test('se nombra la que lleva más tiempo, una vez por semana', () {
      final list = [
        workout('2026-12-01', {squat: 4}),
        for (final d in ['2026-12-18', '2026-12-22', '2026-12-26', '2026-12-29']) workout(d, {bench: 4, row: 4, 'Crunches': 3}),
      ];
      final gap = untrainedPart(list, exerciseOf, today)!;
      expect((gap.part, gap.days, gap.week), ('piernas', 29, '2026-12-28'));
      // Un ejercicio que solo las ayuda también cuenta.
      expect(untrainedPart([...list, workout('2026-12-27', {'Barbell_Hip_Thrust': 3})], exerciseOf, today), isNull);
    });

    test('nada que decir si entrena todo, si recién empieza o si está en pausa', () {
      final all = [for (final d in ['2026-12-22', '2026-12-26', '2026-12-29']) workout(d, {bench: 4, row: 4, squat: 4, 'Crunches': 3})];
      expect(untrainedPart(all, exerciseOf, today), isNull);
      expect(untrainedPart([workout('2026-12-29', {bench: 4})], exerciseOf, today), isNull);
      expect(untrainedPart([workout('2026-10-01', {bench: 4}), workout('2026-10-03', {bench: 4}), workout('2026-10-05', {bench: 4})], exerciseOf, today), isNull);
      expect(untrainedPart(const [], exerciseOf, today), isNull);
    });

    test('una parte que nunca se entrenó', () {
      final list = [for (final d in ['2026-12-10', '2026-12-20', '2026-12-26', '2026-12-29']) workout(d, {bench: 4, row: 4, squat: 4})];
      final gap = untrainedPart(list, exerciseOf, today)!;
      expect((gap.part, gap.days), ('core', null));
    });
  });
}
