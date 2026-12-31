// La carrera que se prepara, por pantallas (R34, CU-46).

import 'package:asistente_deportivo/app/plan_providers.dart';
import 'package:asistente_deportivo/app/privacy.dart';
import 'package:asistente_deportivo/app/race_providers.dart';
import 'package:asistente_deportivo/core/strength/calendar.dart';
import 'package:asistente_deportivo/core/strength/plan.dart';
import 'package:asistente_deportivo/core/suggestions/race.dart';
import 'package:asistente_deportivo/core/suggestions/week_plan.dart';
import 'package:asistente_deportivo/core/suggestions/weekly_plan.dart';
import 'package:asistente_deportivo/features/race/race_widgets.dart';
import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

final monday = weekStart(todayKey());

/// La app en ese día, con un plan de tres sesiones (si `plan`) y salidas ya corridas.
Future<ProviderContainer> _boot(WidgetTester tester, {String? today, bool plan = true, bool program = true, List<CardioActivity> runs = const [], RaceGoal? goal, List<Locale> locales = const [Locale('es', 'CL')]}) async {
  final day = today ?? monday;
  final container = await bootApp(tester, withSampleData: false, locales: locales, overrides: [
    todayProvider.overrideWithValue(day),
    clockProvider.overrideWithValue(() => fromDateKey(day).add(const Duration(hours: 12))),
  ]);
  final b = container.read(backendProvider);
  final uid = demoUser.uid;
  StrengthSet set(double kg) => StrengthSet(kg: kg, reps: 8);
  await tester.runAsync(() async {
    final chest = await b.strength.saveRoutine(uid, name: 'Pecho', exercises: [
      RoutineExercise(exerciseId: 'Barbell_Bench_Press_-_Medium_Grip', sets: [set(60), set(60), set(60)]),
    ]);
    final legs = await b.strength.saveRoutine(uid, name: 'Pierna', exercises: [
      RoutineExercise(exerciseId: 'Barbell_Squat', sets: [set(80), set(80), set(80)]),
    ]);
    if (program) await b.profile.saveTrainingPlan(uid, TrainingPlan(programId: 'p', routineIds: [chest, legs], weekdays: const {2, 5}, startDate: '2020-01-06'));
    if (plan) {
      await b.profile.saveWeeklyPlan(
        uid,
        WeeklyPlan(
          level: Level.intermediate,
          orientation: Orientation.balanced,
          why: const [Reason('Porque sí')],
          programId: 'p',
          createdAt: '2020-01-06',
          sessions: [
            PlannedSession(id: 'a', kind: SessionKind.strength, weekday: 2, title: 'Pecho', minutes: 60, rpe: 7, routineId: chest),
            PlannedSession(id: 'b', kind: SessionKind.strength, weekday: 5, title: 'Pierna', minutes: 60, rpe: 7, legHeavy: true, routineId: legs),
            const PlannedSession(id: 'c', kind: SessionKind.cardio, weekday: 7, minutes: 45, rpe: 4, discipline: Discipline.cycling, intensity: CardioIntensity.easy),
          ],
        ),
      );
    }
    for (final a in runs) {
      await container.read(cardioActivitiesProvider.notifier).add(a);
    }
    // Que las rutinas recién guardadas lleguen a la app.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (goal != null) await container.read(raceActionsProvider).accept(goal);
  });
  await settle(tester);
  return container;
}

CardioActivity _run(String date, double km, {int? minutes, Map<int, int>? efforts}) {
  final at = fromDateKey(date).add(const Duration(hours: 8)).millisecondsSinceEpoch, s = (minutes ?? (km * 6).round()) * 60;
  return CardioActivity(id: 'r$date', discipline: Discipline.running, title: 'Trote', startedAt: at, finishedAt: at + s * 1000, updatedAt: at, efforts: efforts, stats: CardioStats(distanceM: km * 1000, durationS: s.toDouble(), movingS: s.toDouble()));
}

/// Seis semanas de tres salidas antes de `end`, 24 km cada una.
List<CardioActivity> _months(String end) => [
      for (var w = 1; w <= 6; w++)
        for (final (back, km) in const [(1, 8.0), (3, 8.0), (5, 8.0)]) _run(addDays(end, -7 * w + 7 - back), km, efforts: km >= 5 ? {5000: 1500 + w * 10} : null),
    ];

/// El domingo de `weeks` semanas más.
RaceGoal _goal(int weeks, {RaceDistance d = RaceDistance.k10, int days = 3, String? start, String name = ''}) =>
    RaceGoal(distance: d, date: addDays(start ?? monday, 7 * weeks - 1), days: days, start: start ?? monday, name: name);

List<PlannedSession> _sessions(ProviderContainer c, String monday) => [for (final s in c.read(planWeekProvider(monday))!.sessions) s.session];
Iterable<PlannedSession> _runs(ProviderContainer c, String monday) => _sessions(c, monday).where((s) => s.race);

/// Toca y espera también lo que se guarda en el teléfono.
Future<void> _press(WidgetTester tester, Finder finder, {bool scroll = true}) async {
  scroll ? await tap(tester, finder) : await tester.tap(finder);
  await settle(tester);
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await settle(tester);
}

Future<void> _act(WidgetTester tester, ProviderContainer c, Future<void> Function(RaceActions a) change) async {
  await tester.runAsync(() => change(c.read(raceActionsProvider)));
  await settle(tester);
}

void main() {
  group('elegir la carrera', () {
    testWidgets('con lo que ya corre, arma las semanas y toma el lugar del cardio de siempre', (tester) async {
      final container = await _boot(tester, runs: _months(monday));
      await go(tester, container, '/cardio');
      await tap(tester, find.text('Preparar una carrera'));
      await tap(tester, find.text('Elegir mi carrera'));
      expect(find.text('Unos 24 km por semana, y 8 km en tu salida más larga del último mes.'), findsOneWidget);
      expect(find.text('Alcanza el tiempo'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Nombre'), 'Corrida del puerto');
      await _press(tester, find.text('Empezar este plan'));

      expect(find.text('Corrida del puerto'), findsOneWidget);
      expect(find.textContaining('Semana 1 de '), findsOneWidget);
      final week = _sessions(container, monday);
      expect(week.where((s) => s.kind == SessionKind.strength).map((s) => s.weekday), [2, 5], reason: 'la fuerza sigue igual');
      expect(week.where((s) => s.kind == SessionKind.cardio).every((s) => s.race), isTrue, reason: 'la bicicleta cede su lugar');
      expect(_runs(container, monday), hasLength(3));
      // Y se ven en «Tu semana», con su entrada.
      await go(tester, container, '/semana');
      expect(find.text('Corrida del puerto'), findsOneWidget);
      expect(find.textContaining('8 km'), findsWidgets);
    });

    testWidgets('sin tiempo suficiente ofrece otra fecha u otra distancia, y sirven', (tester) async {
      final container = await _boot(tester, runs: _months(monday));
      await go(tester, container, '/carrera/meta');
      await tap(tester, find.text('42 km'));
      // Con la fecha que propone alcanza; a tres semanas, no.
      await tester.runAsync(() async {});
      expect(find.text('Alcanza el tiempo'), findsOneWidget);
      await tap(tester, find.text('Fecha'));
      container.read(routerProvider).pop(fromDateKey(addDays(monday, 34)));
      await settle(tester);
      expect(find.text('Falta tiempo para preparar 42 km'), findsOneWidget);
      expect(find.textContaining('Llegarías con una salida larga de'), findsOneWidget);
      await tap(tester, find.text('Preparar 10 km'));
      expect(find.text('Alcanza el tiempo'), findsOneWidget);
      await tap(tester, find.text('42 km'));
      await tap(tester, find.textContaining('Cambiar al '));
      expect(find.text('Alcanza el tiempo'), findsOneWidget);
    });

    testWidgets('sin salidas parte con trote y caminata, y se puede escribir lo que se corre', (tester) async {
      final container = await _boot(tester);
      await go(tester, container, '/carrera/meta');
      await tap(tester, find.text('5 km'));
      expect(find.textContaining('En 9 semanas pasas de caminar'), findsOneWidget);
      expect(find.text('Trote y caminata'), findsNWidgets(3));
      await tester.enterText(find.widgetWithText(TextField, 'Km por semana'), '25');
      await tester.enterText(find.widgetWithText(TextField, 'Salida más larga'), '10');
      await settle(tester);
      expect(find.text('Trote y caminata'), findsNothing);
      expect(find.textContaining('La más alta suma'), findsOneWidget);
    });

    testWidgets('empezado a mitad de semana, la actual no cambia', (tester) async {
      final thursday = addDays(monday, 3);
      final container = await _boot(tester, today: thursday, runs: _months(monday));
      await go(tester, container, '/carrera/meta');
      await _press(tester, find.text('Empezar este plan'));
      expect(container.read(raceGoalProvider)!.start, addDays(monday, 7));
      expect(_sessions(container, monday).map((s) => s.id), ['a', 'b', 'c']);
      expect(_runs(container, addDays(monday, 7)), hasLength(3));
      expect(find.textContaining('Parte el '), findsWidgets);
    });

    testWidgets('sin plan semanal crea uno con los días del programa, y al dejarla se va', (tester) async {
      final container = await _boot(tester, plan: false, runs: _months(monday), goal: _goal(10));
      final plan = container.read(weeklyPlanProvider).value!;
      expect(plan.forRace, isTrue);
      expect(plan.sessions.map((s) => (s.title, s.weekday)), [('Pecho', 2), ('Pierna', 5)]);
      expect(plan.sessions.last.legHeavy, isTrue);
      await go(tester, container, '/semana');
      await tap(tester, find.byTooltip('Opciones del plan'));
      expect(find.text('Dejar el plan'), findsNothing, reason: 'se deja desde la carrera');
      await tester.tapAt(const Offset(20, 700));
      await settle(tester);
      await _act(tester, container, (a) => a.leave());
      expect(container.read(weeklyPlanProvider).value, isNull);
      expect(container.read(raceGoalProvider), isNull);
    });

    testWidgets('sin plan ni programa, la semana trae solo las salidas', (tester) async {
      final container = await _boot(tester, plan: false, program: false, goal: _goal(10, d: RaceDistance.k5));
      expect(_sessions(container, monday).every((s) => s.race), isTrue);
      await go(tester, container, '/');
      expect(find.text('Trote y caminata'), findsOneWidget);
      await go(tester, container, '/fuerza');
      expect(tester.takeException(), isNull);
    });
  });

  group('en marcha', () {
    testWidgets('cada lunes se ajusta y dice por qué', (tester) async {
      final next = addDays(monday, 7);
      final container = await _boot(tester, today: next, runs: [..._months(monday), _run(addDays(monday, 2), 6), _run(addDays(monday, 5), 7)], goal: _goal(10));
      await go(tester, container, '/carrera');
      expect(find.textContaining(RegExp(r'La semana pasada corriste 13 de \d+ km: esta repite el nivel')), findsOneWidget);
      expect(find.text('Semana 2 de 10 · subida'), findsOneWidget);
    });

    testWidgets('mover una salida en todas las semanas la deja en ese día', (tester) async {
      final container = await _boot(tester, runs: _months(monday), goal: _goal(10));
      final long = _runs(container, monday).firstWhere((s) => s.id == RaceRun.long);
      expect(long.weekday, 7);
      await go(tester, container, '/carrera');
      await tap(tester, find.text('Running largo').first);
      await tap(tester, find.text('${fromDateKey(addDays(monday, 5)).day}').last);
      await tap(tester, find.byType(Switch).last);
      await _press(tester, find.text('Mover igual'));
      expect(container.read(raceGoalProvider)!.fixed, {RaceRun.long: 6});
      for (final w in [0, 7, 14]) {
        expect(_runs(container, addDays(monday, w)).firstWhere((s) => s.id == RaceRun.long).weekday, 6);
      }
      // No se puede quitar una salida de todas las semanas: para eso está dejar la carrera.
      await tap(tester, find.text('Running largo').first);
      expect(find.text('Quitarla de todas las semanas'), findsNothing);
    });

    testWidgets('cambiar la meta sigue desde donde iba; solo el nombre no rehace nada', (tester) async {
      final today = addDays(monday, 21);
      final runs = [..._months(monday), for (var w = 0; w < 3; w++) for (final d in const [1, 3, 6]) _run(addDays(monday, 7 * w + d), 8)];
      final container = await _boot(tester, today: today, runs: runs, goal: _goal(12));
      final before = container.read(racePlanProvider)!;
      expect(before.weekOf(today)!.level.km, greaterThan(24));

      await go(tester, container, '/carrera/meta');
      await tester.enterText(find.widgetWithText(TextField, 'Nombre'), 'La del puerto');
      await _press(tester, find.text('Guardar los cambios'));
      expect(container.read(raceGoalProvider)!.name, 'La del puerto');
      expect(container.read(raceGoalProvider)!.start, monday, reason: 'sigue siendo el mismo plan');

      await go(tester, container, '/carrera/meta');
      await tap(tester, find.text('21 km'));
      await _press(tester, find.text('Guardar los cambios'));
      final goal = container.read(raceGoalProvider)!;
      expect(goal.distance, RaceDistance.half);
      expect(goal.start, today);
      expect(goal.baseKm, closeTo(before.weekOf(today)!.level.km, 0.01));
      // Las semanas que ya pasaron conservan sus salidas.
      expect(_runs(container, monday), hasLength(3));
      expect(container.read(weekProgressProvider(monday))!.doneCount, greaterThanOrEqualTo(3));
    });

    testWidgets('detener deja solo la fuerza; retomar parte de nuevo', (tester) async {
      final container = await _boot(tester, runs: _months(monday), goal: _goal(12));
      await go(tester, container, '/carrera');
      await tap(tester, find.byTooltip('Opciones de la carrera'));
      await tester.tap(find.text('Detener el plan').last);
      await settle(tester);
      await _press(tester, find.text('Detener el plan').last, scroll: false);
      expect(_runs(container, monday), isEmpty);
      expect(_sessions(container, monday).map((s) => s.id), ['a', 'b'], reason: 'la bicicleta no vuelve mientras hay una carrera');
      expect(find.textContaining('Detenido desde el '), findsOneWidget);
      await tap(tester, find.text('Retomar'));
      await _press(tester, find.text('Guardar los cambios'));
      expect(container.read(raceGoalProvider)!.pausedAt, isNull);
      expect(_runs(container, monday), hasLength(3));
    });

    testWidgets('dejarla devuelve la semana de antes, y se puede deshacer', (tester) async {
      final container = await _boot(tester, runs: _months(monday), goal: _goal(12, name: 'La del puerto'));
      await go(tester, container, '/carrera');
      await tap(tester, find.byTooltip('Opciones de la carrera'));
      await tester.tap(find.text('Dejar esta carrera').last);
      await settle(tester);
      await _press(tester, find.text('Dejar esta carrera').last, scroll: false);
      expect(container.read(raceGoalProvider), isNull);
      expect(_sessions(container, monday).map((s) => s.id), ['a', 'b', 'c']);
      await _press(tester, find.text('Deshacer'), scroll: false);
      expect(container.read(raceGoalProvider)!.name, 'La del puerto');
      expect(_runs(container, monday), hasLength(3));
    });

    testWidgets('dos semanas sin correr: lo dice en Hoy y ofrece rehacerlo o detenerlo', (tester) async {
      final container = await _boot(tester, today: addDays(monday, 21), runs: _months(monday), goal: _goal(14));
      expect(container.read(raceNoticeProvider), RaceNotice.stalled);
      await go(tester, container, '/');
      await tap(tester, find.text('Llevas dos semanas sin correr'));
      expect(find.text('Rehacerlo'), findsOneWidget);
      await tap(tester, find.text('Rehacerlo'));
      await _press(tester, find.text('Guardar los cambios'));
      final plan = container.read(racePlanProvider)!;
      expect(plan.goal.start, addDays(monday, 21));
      expect(plan.kmOf(plan.weeks.first), lessThan(20), reason: 'parte de menos que antes');
    });

    testWidgets('una salida de otro deporte no cumple la de la carrera', (tester) async {
      final container = await _boot(tester, today: addDays(monday, 6), goal: _goal(9, d: RaceDistance.k5));
      final ride = _run(addDays(monday, 6), 20, minutes: 60);
      await tester.runAsync(() => container.read(cardioActivitiesProvider.notifier).add(CardioActivity(id: 'bici', discipline: Discipline.cycling, title: 'Bici', startedAt: ride.startedAt, finishedAt: ride.finishedAt, updatedAt: ride.updatedAt, stats: ride.stats)));
      await settle(tester);
      final p = container.read(weekProgressProvider(monday))!;
      expect(p.week.sessions.where((s) => s.session.race).every((s) => p.statusOf(s) != SessionStatus.done), isTrue);
    });
  });

  group('el día y después', () {
    testWidgets('la semana anterior avisa en Hoy y lleva a la comida', (tester) async {
      final container = await _boot(tester, today: addDays(monday, 14), runs: _months(monday), goal: _goal(3, name: 'La del puerto'));
      await go(tester, container, '/');
      expect(find.byType(RaceCard), findsOneWidget);
      await tap(tester, find.text('Faltan 6 días para tu carrera'));
      expect(find.text('Comida y agua'), findsOneWidget);
      expect(find.text('No estrenes nada ese día'), findsOneWidget);
    });

    testWidgets('con el peso anotado da gramos; con el peso oculto no dice cuánto es por kilo', (tester) async {
      final container = await _boot(tester, runs: _months(monday), goal: _goal(14, d: RaceDistance.half));
      await go(tester, container, '/carrera/dia');
      expect(find.text('Anota tu peso para ver las cantidades en gramos.'), findsOneWidget);
      expect(find.textContaining('por kilo'), findsWidgets);
      await tester.runAsync(() => container.read(nutritionActionsProvider).saveWeight(WeightEntry(date: monday, kg: 70)));
      await settle(tester);
      expect(find.textContaining('Come entre 700 y 840 g de carbohidratos al día'), findsOneWidget);
      expect(find.textContaining('por kilo'), findsNothing);
      container.read(localFlagProvider(UiFlag.weightHidden).notifier).set(true);
      await settle(tester);
      expect(shown.weight, isFalse);
      expect(find.textContaining('por kilo'), findsNothing);
      expect(find.textContaining('70 kg'), findsNothing);
    });

    testWidgets('los avisos de comida quedan puestos para grabar', (tester) async {
      final container = await _boot(tester, runs: _months(monday), goal: _goal(14, d: RaceDistance.half));
      await go(tester, container, '/carrera/dia');
      await tap(tester, find.text('Usarlo al grabar'));
      expect(container.read(fuelPrefsProvider(Discipline.running)).enabled, isTrue);
    });

    testWidgets('al correrla muestra el tiempo, y al cerrarla queda en la lista y vuelve la semana de siempre', (tester) async {
      final goal = _goal(3, name: 'La del puerto');
      final container = await _boot(tester, today: goal.date, runs: _months(monday), goal: goal);
      expect(container.read(raceNoticeProvider), RaceNotice.today);
      await go(tester, container, '/');
      expect(find.text('Hoy es tu carrera'), findsOneWidget);
      expect(find.text('Carrera de 10 km'), findsOneWidget);

      await tester.runAsync(() => container.read(cardioActivitiesProvider.notifier).add(_run(goal.date, 10.1, minutes: 54, efforts: {5000: 1580, 10000: 3205})));
      await settle(tester);
      expect(find.text('¡La terminaste!'), findsOneWidget);
      final p = container.read(weekProgressProvider(weekStart(goal.date)))!;
      expect(p.statusOf(p.week.sessions.firstWhere((s) => s.id == RaceRun.event)), SessionStatus.done);
      await go(tester, container, '/carrera');
      expect(find.text('53:25'), findsOneWidget);
      expect(find.textContaining('El rango estimado era de '), findsOneWidget);
      await _press(tester, find.text('Cerrar esta carrera'));
      expect(container.read(raceGoalProvider), isNull);
      expect(find.text('Carreras que corriste'), findsOneWidget);
      expect(find.textContaining('53:25'), findsOneWidget);
      // Esa semana se conserva; la próxima vuelve a ser la de siempre.
      expect(_runs(container, weekStart(goal.date)), isNotEmpty);
      expect(_sessions(container, addDays(weekStart(goal.date), 7)).map((s) => s.id), ['a', 'b', 'c']);
      await tester.pump(const Duration(seconds: 5));
      await tap(tester, find.byTooltip('Quitar de la lista'));
      expect(container.read(pastRacesProvider), isEmpty);
    });

    testWidgets('si no la grabó, pregunta cómo le fue y deja anotarla', (tester) async {
      final goal = _goal(3);
      final container = await _boot(tester, today: addDays(goal.date, 2), runs: _months(monday), goal: goal);
      await go(tester, container, '/');
      await tap(tester, find.text('¿Cómo te fue?'));
      expect(find.textContaining('No hay una salida de 10 km ese día'), findsOneWidget);
      expect(find.text('Anotarla'), findsOneWidget);
      await _press(tester, find.text('Cerrar esta carrera'));
      expect(container.read(pastRacesProvider).single.seconds, isNull);
    });
  });

  testWidgets('en inglés no queda nada en español', (tester) async {
    final container = await _boot(tester, runs: _months(monday), goal: _goal(12, d: RaceDistance.half), locales: const [Locale('en')]);
    final spanish = RegExp('[áéíóúñ¿¡]| (de|la|el|los|las|para|con|tu|una|que) ');
    for (final route in ['/carrera', '/carrera/meta', '/carrera/dia', '/cardio', '/']) {
      tester.view.physicalSize = const Size(390 * 3, 3000 * 3);
      await go(tester, container, route);
      final found = [for (final t in tester.widgetList<Text>(find.byType(Text))) if (t.data ?? t.textSpan?.toPlainText() case final s? when spanish.hasMatch(s) && !s.contains('Muñoz')) s];
      expect(found, isEmpty, reason: route);
    }
  });
}
