import 'package:asistente_deportivo/core/common/date.dart';
import 'package:asistente_deportivo/core/strength/models.dart';
import 'package:asistente_deportivo/core/strength/routine_rank.dart';
import 'package:flutter_test/flutter_test.dart';

const pecho = Routine(id: 'pecho', name: 'Pecho', exercises: []);
const pierna = Routine(id: 'pierna', name: 'Pierna', exercises: []);
const espalda = Routine(id: 'espalda', name: 'Espalda', exercises: []);
const routines = [espalda, pierna, pecho];

/// 2026-11-23 es lunes.
const monday = '2026-11-23';

Workout w(String routineId, String date) => Workout(
      id: '$routineId-$date',
      routineId: routineId,
      name: routineId,
      date: date,
      startedAt: fromDateKey(date).millisecondsSinceEpoch,
      finishedAt: fromDateKey(date).millisecondsSinceEpoch,
      exercises: const [],
    );

List<String> order(List<Workout> workouts, {String today = monday, String? next}) =>
    [for (final r in rankRoutines(routines, workouts, today, programNext: next)) r.routine.id];

void main() {
  test('sin historial respeta el orden original', () {
    expect(order(const []), ['espalda', 'pierna', 'pecho']);
  });

  test('la rutina de varios lunes seguidos queda primera el lunes', () {
    final hist = [
      for (var k = 1; k <= 3; k++) ...[w('pecho', addDays(monday, -7 * k)), w('pierna', addDays(monday, -7 * k + 1)), w('espalda', addDays(monday, -7 * k + 3))],
    ];
    final ranks = rankRoutines(routines, hist, monday);
    expect(ranks.first.routine.id, 'pecho');
    expect(ranks.first.reason, 'Los lunes: las últimas 3 semanas');
    expect(ranks.first.likely, isTrue);
    // El martes, la de los martes.
    expect(order(hist, today: addDays(monday, 1)).first, 'pierna');
  });

  test('un lunes sin entrenar no corta la racha; uno con otra rutina sí', () {
    final skipped = [w('pecho', addDays(monday, -7)), w('pecho', addDays(monday, -21))];
    expect(rankRoutines(routines, skipped, monday).first.reason, contains('últimas 2 semanas'));
    final broken = [w('pecho', addDays(monday, -7)), w('espalda', addDays(monday, -14)), w('pecho', addDays(monday, -21))];
    expect(rankRoutines(routines, broken, monday).first.reason, 'Sueles hacerla los lunes');
  });

  test('lo hecho hoy baja al final', () {
    final hist = [w('pecho', addDays(monday, -7)), w('pecho', addDays(monday, -14)), w('pecho', monday)];
    final ranks = rankRoutines(routines, hist, monday);
    expect(ranks.last.routine.id, 'pecho');
    expect(ranks.last.doneToday, isTrue);
  });

  test('sin día fijo: sube la que suele seguir a la última', () {
    // Rota pecho → pierna → espalda en días variados; la última fue pierna.
    final hist = [
      w('pecho', '2026-10-01'), w('pierna', '2026-10-03'), w('espalda', '2026-10-06'),
      w('pecho', '2026-10-10'), w('pierna', '2026-10-13'), w('espalda', '2026-10-15'),
      w('pecho', '2026-11-18'), w('pierna', '2026-11-20'),
    ];
    expect(order(hist).first, 'espalda');
  });

  test('la que toca en el programa sube', () {
    expect(order(const [], next: 'pecho').first, 'pecho');
  });
}
