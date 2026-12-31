// Períodos, resúmenes, marcas del período, relaciones y línea de tiempo (R27).

import 'package:asistente_deportivo/core/activity/calendar.dart';
import 'package:asistente_deportivo/core/awards/medals.dart';
import 'package:asistente_deportivo/core/body/progress.dart';
import 'package:asistente_deportivo/core/body/trend.dart';
import 'package:asistente_deportivo/core/cardio/activity.dart';
import 'package:asistente_deportivo/core/cardio/geo.dart';
import 'package:asistente_deportivo/core/common/date.dart';
import 'package:asistente_deportivo/core/nutrition/models.dart';
import 'package:asistente_deportivo/core/progress/compare.dart';
import 'package:asistente_deportivo/core/progress/period.dart';
import 'package:asistente_deportivo/core/progress/relations.dart';
import 'package:asistente_deportivo/core/progress/summary.dart';
import 'package:asistente_deportivo/core/progress/timeline.dart';
import 'package:asistente_deportivo/core/strength/models.dart';
import 'package:asistente_deportivo/core/strength/muscles.dart';
import 'package:asistente_deportivo/core/suggestions/readiness.dart';
import 'package:flutter_test/flutter_test.dart';

int at(String date, int hour, [int minute = 0]) => fromDateKey(date).add(Duration(hours: hour, minutes: minute)).millisecondsSinceEpoch;

Workout workout(String id, String date, {String exercise = 'press', double kg = 60, double reps = 8, int sets = 3, LogMode mode = LogMode.weight, double? help, int minutes = 60, int hour = 18}) => Workout(
      id: id,
      name: 'Pecho',
      date: date,
      startedAt: at(date, hour),
      finishedAt: at(date, hour) + minutes * 60000,
      routineId: null,
      rpe: 7,
      exercises: [
        WorkoutExercise(exerciseId: exercise, name: exercise, mode: mode, sets: [for (var i = 0; i < sets; i++) StrengthSet(kg: help == null ? kg : null, reps: reps, assistKg: help)]),
      ],
    );

CardioActivity outing(String id, String date, {double km = 5, int minutes = 30, Map<int, int>? efforts}) => CardioActivity(
      id: id,
      discipline: Discipline.running,
      title: 'Trote',
      startedAt: at(date, 8),
      finishedAt: at(date, 8) + minutes * 60000,
      updatedAt: 0,
      rpe: 5,
      efforts: efforts,
      stats: CardioStats(distanceM: km * 1000, durationS: minutes * 60, movingS: minutes * 60, gainM: 40),
    );

ProgressData data({List<Workout> workouts = const [], List<CardioActivity> cardio = const [], List<LoggedDay> days = const [], List<WeightEntry> weights = const []}) =>
    ProgressData(workouts: workouts, cardio: cardio, days: days, weights: smoothWeights(weights), exercise: (_) => null);

void main() {
  group('períodos', () {
    test('semana, mes y año con sus días', () {
      final week = Period.of(PeriodKind.week, '2026-12-31');
      expect((week.from, week.to, week.days), ('2026-12-28', '2027-01-03', 7));
      final month = Period.of(PeriodKind.month, '2028-02-10');
      expect((month.from, month.to, month.days), ('2028-02-01', '2028-02-29', 29));
      expect(Period.of(PeriodKind.year, '2026-05-01').days, 365);
      expect(month.previous.from, '2028-01-01');
      expect(month.next.to, '2028-03-31');
    });

    test('a medias se compara con la misma parte del anterior', () {
      final week = Period.of(PeriodKind.week, '2026-12-30');
      final same = week.comparable('2026-12-30');
      expect((same.from, same.to), ('2026-12-21', '2026-12-23'));
      expect(week.comparable('2027-02-01'), week.previous, reason: 'ya cerrada, completa');
      // Marzo tiene más días que febrero: no se pasa de su fin.
      expect(Period.of(PeriodKind.month, '2027-03-31').comparable('2027-03-31').to, '2027-02-28');
    });
  });

  group('resumen', () {
    final p = Period.of(PeriodKind.week, '2026-12-23');

    test('suma fuerza, cardio, comida y peso del período', () {
      final s = PeriodStats.of(
        p,
        data(
          workouts: [workout('a', '2026-12-21'), workout('b', '2026-12-23'), workout('fuera', '2026-12-28')],
          cardio: [outing('r', '2026-12-23')],
          days: [for (final d in ['2026-12-21', '2026-12-22', '2026-12-23']) LoggedDay(date: d, entries: 3, kcal: 2100), const LoggedDay(date: '2026-12-24', entries: 1, kcal: 200)],
          weights: const [WeightEntry(date: '2026-12-15', kg: 80), WeightEntry(date: '2026-12-26', kg: 79)],
        ),
      );
      expect((s.workouts, s.outings, s.sessions, s.trainedDays, s.activeWeeks), (2, 1, 3, 2, 1));
      expect((s.sets, s.volumeKg, s.strengthMinutes, s.km, s.cardioMinutes), (6, 2880, 120, 5, 30));
      expect(s.load, 60 * 7 * 2 + 30 * 5);
      expect((s.loggedDays, s.avgKcal), (4, 2100), reason: 'el día con un solo registro no entra al promedio');
      expect(s.weightChange, lessThan(0));
    });

    test('sin registros dice que no hay datos', () {
      final s = PeriodStats.of(p, data());
      expect((s.empty, s.avgKcal, s.weight, s.weightChange), (true, null, null, null));
      expect(percentChange(3, 0), isNull);
      expect(percentChange(3, 2), 50);
    });
  });

  group('marcas del período', () {
    final p = Period.of(PeriodKind.week, '2026-12-23');

    test('cuenta lo que superó a lo anterior, no lo que se hizo por primera vez', () {
      final r = periodRecords(p, data(workouts: [workout('a', '2026-12-01', kg: 60), workout('b', '2026-12-22', kg: 65), workout('c', '2026-12-22', exercise: 'nuevo', kg: 100)]));
      expect([for (final x in r) x.name], ['press']);
      expect((r.single.mark.kg, r.single.before.kg, r.single.mark.sourceId), (65, 60, 'b'));
    });

    test('más repeticiones con el mismo peso también es una marca', () {
      final r = periodRecords(p, data(workouts: [workout('a', '2026-12-01', reps: 6), workout('b', '2026-12-22', reps: 9)]));
      expect((r.single.kind, r.single.mark.reps), (RecordKind.weight, 9));
      expect(r.single.gain, greaterThan(0));
    });

    test('con ayuda, menos es mejor, y en cardio cuentan el tiempo y la distancia', () {
      final help = periodRecords(p, data(workouts: [workout('a', '2026-12-01', mode: LogMode.assisted, help: 30), workout('b', '2026-12-22', mode: LogMode.assisted, help: 20)]));
      expect((help.single.kind, help.single.mark.value), (RecordKind.assist, 20));
      final run = periodRecords(p, data(cardio: [outing('a', '2026-12-01', efforts: {5000: 1800}), outing('b', '2026-12-22', km: 6, efforts: {5000: 1700})]));
      expect({for (final x in run) x.kind}, {RecordKind.effort, RecordKind.outing});
      expect(periodRecords(p, data(workouts: [workout('a', '2026-12-01', kg: 70), workout('b', '2026-12-22', kg: 65)])), isEmpty);
    });
  });

  group('una meta posible', () {
    const none = MuscleSets();
    test('una sesión más, hasta lo que pide el plan', () {
      expect(nextGoal(const PeriodStats(workouts: 1), none, weeks: 1), isA<NextGoal>().having((g) => (g.kind, g.target), 'meta', (NextGoalKind.sessions, 2)));
      expect(nextGoal(const PeriodStats(workouts: 3), none, weeks: 1, planned: 4).target, 4);
    });

    test('la parte del cuerpo que quedó atrás y después los registros', () {
      final sets = MuscleSets(parts: {'pecho': 10, 'espalda': 2, for (final p in ['hombros', 'brazos', 'core', 'gluteos', 'piernas']) p: 6});
      final part = nextGoal(const PeriodStats(workouts: 3), sets, weeks: 1);
      expect((part.kind, part.part?.id), (NextGoalKind.part, 'espalda'));
      const all = MuscleSets(parts: {'pecho': 10, 'espalda': 9, 'hombros': 6, 'brazos': 6, 'core': 6, 'gluteos': 6, 'piernas': 6});
      expect(nextGoal(const PeriodStats(workouts: 3, loggedDays: 2), all, weeks: 1).kind, NextGoalKind.loggedDays);
      expect(nextGoal(const PeriodStats(workouts: 3, loggedDays: 6), all, weeks: 1).kind, NextGoalKind.keep);
    });
  });

  group('relaciones', () {
    WeekPoint week(int i, double load, double? kcal) => WeekPoint(monday: '$i', load: load, kcal: kcal, weightChange: null);

    test('la correlación usa los puestos y reparte los empates', () {
      expect(spearman([1, 2, 3, 4], [10, 20, 30, 1000]), 1);
      expect(spearman([1, 2, 3, 4], [4, 3, 2, 1]), -1);
      expect(spearman([1, 1, 1], [1, 2, 3]), isNull, reason: 'sin variación no hay relación');
    });

    test('con menos de seis semanas no se dice nada, y con más, solo si es clara', () {
      final few = relations([for (var i = 0; i < 5; i++) week(i, i * 100, 2000 + i * 50)]).first;
      expect((few.r, few.clear, few.weeks), (null, false, 5));
      final clear = relations([for (var i = 0; i < 8; i++) week(i, i * 100, 2000 + i * 50)]).first;
      expect((clear.clear, clear.positive), (true, true));
      final noise = relations([for (final (i, k) in [2100.0, 1900.0, 2300.0, 2000.0, 2200.0, 1950.0, 2250.0, 2050.0].indexed) week(i, i * 100, k)]).first;
      expect(noise.clear, isFalse);
    });

    test('las semanas completas, desde que hay datos', () {
      final points = weekPoints(data(workouts: [workout('a', '2026-12-08'), workout('b', '2026-12-22')]), '2026-12-31');
      expect([for (final w in points) w.monday], ['2026-12-07', '2026-12-14', '2026-12-21']);
      expect(points[1].load, 0);
    });
  });

  test('la línea de tiempo ordena el día y no inventa horas', () {
    const day = '2026-12-22';
    DiaryEntry entry(String id, MealSlot meal, int createdAt) =>
        DiaryEntry(id: id, createdAt: createdAt, kind: EntryKind.food, refId: 'x', name: 'Pan', grams: 50, macros: const Macros(kcal: 100), meal: meal);
    final items = dayTimeline(
      day,
      feel: Feel.good,
      weights: const [WeightEntry(date: day, kg: 80), WeightEntry(date: '2026-12-21', kg: 81)],
      entries: [entry('1', MealSlot.desayuno, at(day, 22)), entry('2', MealSlot.almuerzo, at(day, 13, 10)), entry('3', MealSlot.almuerzo, at(day, 13, 20))],
      workouts: [workout('w', day)],
      cardio: [outing('r', day)],
      medals: const [Medal(kind: MedalKind.sessions, level: 1, target: 10, value: 10, date: day, workoutId: 'w')],
    );
    expect([for (final i in items) i.runtimeType], [FeelItem, WeightItem, MealItem, OutingItem, MealItem, WorkoutItem, MedalItem]);
    final meals = items.whereType<MealItem>().toList();
    expect((meals[0].meal, meals[0].exact), (MealSlot.desayuno, false), reason: 'anotado en la noche');
    expect((meals[1].at, meals[1].exact, meals[1].entries.length), (13 * 60 + 10, true, 2));
  });

  test('dos sesiones se comparan por ejercicio, primero los que están en ambas', () {
    Workout two(String id, List<String> names) => Workout(id: id, name: 'x', date: '2026-12-22', startedAt: 0, finishedAt: 1, routineId: null, exercises: [for (final n in names) WorkoutExercise(exerciseId: n, name: n, sets: const [StrengthSet(kg: 10, reps: 5)])]);
    final pairs = exercisePairs(two('a', ['x', 'y']), two('b', ['z', 'y']));
    expect([for (final p in pairs) (p.id, p.a != null, p.b != null)], [('y', true, true), ('x', true, false), ('z', false, true)]);
  });

  group('marcas para compartir', () {
    test('la mejor de un ejercicio trae la que superó ese día', () {
      final d = data(workouts: [workout('a', '2026-11-02', kg: 60), workout('b', '2026-11-09', kg: 65), workout('c', '2026-11-16', kg: 62.5)]);
      final r = bestRecord('press', d)!;
      expect((r.kind, r.mark.value, r.before.value, r.mark.date), (RecordKind.weight, 65, 60, '2026-11-09'));
      expect(bestRecord('otro', d), isNull);
    });

    test('con asistencia cuenta menos ayuda, y la primera marca no supera a nadie', () {
      final d = data(workouts: [workout('a', '2026-11-02', mode: LogMode.assisted, help: 30), workout('b', '2026-11-09', mode: LogMode.assisted, help: 20)]);
      final r = bestRecord('press', d)!;
      expect((r.kind, r.mark.value, r.before.value), (RecordKind.assist, 20, 30));
      expect(bestRecord('press', data(workouts: [workout('a', '2026-11-02')]))!.before.value, 0);
    });

    test('el mejor tiempo en 5 km y el que había antes', () {
      final d = data(cardio: [outing('a', '2026-11-02', efforts: {5000: 1600}), outing('b', '2026-11-20', efforts: {5000: 1500}), outing('c', '2026-11-25', efforts: {5000: 1550})]);
      final r = bestEffortRecord(Discipline.running, 5000, d)!;
      expect((r.mark.value, r.before.value, r.meters, r.mark.sourceId), (1500, 1600, 5000, 'b'));
      expect(bestEffortRecord(Discipline.running, 10000, d), isNull);
    });
  });

  test('la parte con más series, y ninguna si no hubo fuerza', () {
    expect(topPart(data().muscles(Period.of(PeriodKind.week, '2026-11-02'))), isNull);
  });

  group('extremos de una ruta (R28.2)', () {
    // Un kilómetro hacia el norte, un punto cada 100 m.
    List<LatLng> line(int points) => [for (var i = 0; i < points; i++) LatLng(-33 + i * 100 / 111195, -70)];
    double length(List<List<LatLng>> segs) => [for (final s in segs) for (var i = 1; i < s.length; i++) haversine(s[i - 1].lat, s[i - 1].lng, s[i].lat, s[i].lng)].fold(0, (a, b) => a + b);

    test('quita 200 m al comienzo y al final', () {
      final cut = trimEnds([line(11)]);
      expect(length(cut), closeTo(600, 2));
      expect(haversine(-33, -70, cut.first.first.lat, cut.first.first.lng), closeTo(200, 2));
    });

    test('una ruta corta no se muestra, y con pausas el recorte sigue en el tramo siguiente', () {
      expect(trimEnds([line(4)]).expand((s) => s), isEmpty);
      final whole = line(11);
      final paused = trimEnds([whole.sublist(0, 2), whole.sublist(1, 11)]);
      expect(length(paused), closeTo(600, 2));
      expect(paused, hasLength(1));
    });
  });
}
