// El plan que se adapta y la preparación del día, por pantallas (R29, R35, CU-42, CU-47).

import 'package:asistente_deportivo/app/day_goal_providers.dart';
import 'package:asistente_deportivo/app/plan_providers.dart';
import 'package:asistente_deportivo/app/today_providers.dart';
import 'package:asistente_deportivo/core/progress/timeline.dart';
import 'package:asistente_deportivo/core/strength/calendar.dart';
import 'package:asistente_deportivo/core/strength/plan.dart';
import 'package:asistente_deportivo/core/suggestions/readiness.dart';
import 'package:asistente_deportivo/core/suggestions/today.dart';
import 'package:asistente_deportivo/core/suggestions/volume.dart';
import 'package:asistente_deportivo/core/suggestions/weekly_plan.dart';
import 'package:asistente_deportivo/data/repositories.dart';
import 'package:asistente_deportivo/features/progress/day_timeline.dart';
import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

/// Viernes de esta semana: así hay días antes y después, sea cual sea el día de la prueba.
final monday = weekStart(todayKey());
final friday = addDays(monday, 4);

PlannedSession _strength(String id, int weekday, String routine, {bool legs = false}) =>
    PlannedSession(id: id, kind: SessionKind.strength, weekday: weekday, title: routine, minutes: 60, rpe: 7, legHeavy: legs, routineId: routine);

PlannedSession _run(String id, int weekday, CardioIntensity i, {int minutes = 45}) =>
    PlannedSession(id: id, kind: SessionKind.cardio, weekday: weekday, minutes: minutes, rpe: i.rpe, discipline: Discipline.running, intensity: i);

/// La app en viernes, con un plan: martes pecho, viernes pierna, domingo salida larga.
Future<ProviderContainer> _boot(WidgetTester tester, {String since = '2020-01-06', HealthService? health, List<PlannedSession>? sessions, String? today}) async {
  final container = await bootApp(tester, withSampleData: false, health: health, overrides: [
    todayProvider.overrideWithValue(today ?? friday),
    clockProvider.overrideWithValue(() => fromDateKey(today ?? friday).add(const Duration(hours: 12))),
  ]);
  final b = container.read(backendProvider);
  final uid = demoUser.uid;
  StrengthSet set(double kg) => StrengthSet(kg: kg, reps: 8);
  await tester.runAsync(() async {
    final chest = await b.strength.saveRoutine(uid, name: 'Pecho', exercises: [
      RoutineExercise(exerciseId: 'Barbell_Bench_Press_-_Medium_Grip', sets: [set(60), set(60), set(60)]),
      RoutineExercise(exerciseId: 'Barbell_Curl', sets: [set(20), set(20), set(20)]),
    ]);
    final legs = await b.strength.saveRoutine(uid, name: 'Pierna', exercises: [
      RoutineExercise(exerciseId: 'Barbell_Squat', sets: [set(80), set(80), set(80)]),
    ]);
    await b.profile.saveTrainingPlan(uid, TrainingPlan(programId: 'p', routineIds: [chest, legs], weekdays: const {2, 5}, startDate: '2020-01-06'));
    await b.profile.saveWeeklyPlan(
      uid,
      WeeklyPlan(
        level: Level.intermediate,
        orientation: Orientation.balanced,
        why: const [Reason('Porque sí')],
        programId: 'p',
        createdAt: since,
        sessions: sessions ?? [_strength('a', 2, chest), _strength('b', 5, legs, legs: true), _run('c', 7, CardioIntensity.long, minutes: 90)],
      ),
    );
  });
  await settle(tester);
  return container;
}

Future<Map<String, dynamic>> _doc(WidgetTester tester, ProviderContainer c, SettingsDoc doc) async =>
    (await tester.runAsync(() => c.read(backendProvider).settings.watch(demoUser.uid, doc).first))!;

void main() {
  testWidgets('los avisos de entrenar siguen el plan: fuerza hoy, y la salida donde quede', (tester) async {
    final container = await _boot(tester);
    await go(tester, container, '/notificaciones');
    List<PlannedReminder> of(ReminderKind kind) => [for (final r in container.read(reminderPlanProvider)!) if (r.kind == kind) r];
    expect(find.textContaining('Los días salen de tu semana'), findsOneWidget);
    expect(find.text('Días de fuerza'), findsNothing);
    Future<void> turnOn(String title) => tap(tester, find.descendant(of: find.ancestor(of: find.text(title), matching: find.byType(Row)).first, matching: find.byType(Switch)));
    await turnOn('Fuerza');
    await turnOn('Cardio');
    expect(toDateKey(of(ReminderKind.training).first.at), friday);
    expect(of(ReminderKind.training).first.body, 'Te toca Pierna. ¡A darle!');
    expect([for (final r in of(ReminderKind.cardio)) toDateKey(r.at)], [addDays(monday, 6)]);

    // Al mover la salida al sábado, su aviso se mueve con ella.
    await tester.runAsync(() => container.read(planActionsProvider).move(monday, 'c', 6));
    await settle(tester);
    expect([for (final r in of(ReminderKind.cardio)) toDateKey(r.at)], [addDays(monday, 5)]);
  });

  group('tu semana', () {
    testWidgets('mover una sesión avisa si junta cargas, propone un día mejor y se puede deshacer', (tester) async {
      final container = await _boot(tester);
      await go(tester, container, '/semana');
      expect(find.text('0 de 3 sesiones'), findsOneWidget);
      expect(find.textContaining('Quedó pendiente'), findsOneWidget, reason: 'el pecho del martes');

      await tap(tester, find.text('Pierna'));
      // El sábado es la víspera de la salida larga.
      final saturday = '${fromDateKey(addDays(monday, 5)).day}';
      await tap(tester, find.text(saturday).last);
      expect(find.textContaining('el día antes de una sesión exigente'), findsOneWidget);
      expect(find.text('Dejarla el viernes'), findsOneWidget, reason: 'donde está es lo mejor');
      await tap(tester, find.text('Mover igual'));
      expect(container.read(planWeekProvider(monday))!.byId('b')!.weekday, 6);
      expect(find.textContaining('Estaba el viernes'), findsOneWidget);
      // La próxima semana sigue igual.
      expect(container.read(planWeekProvider(addDays(monday, 7)))!.byId('b')!.weekday, 5);

      await tester.tap(find.text('Deshacer'));
      await settle(tester);
      expect(container.read(planWeekProvider(monday))!.byId('b')!.weekday, 5);
    });

    testWidgets('un cambio para todas las semanas mueve el plan y los días del programa', (tester) async {
      final container = await _boot(tester);
      await go(tester, container, '/semana?semana=proxima');
      await tap(tester, find.text('Pecho'));
      await tap(tester, find.text('${fromDateKey(addDays(monday, 9)).day}').last); // miércoles
      await tap(tester, find.byType(Switch).last);
      await tap(tester, find.text('Pasarla al miércoles'));
      expect(container.read(weeklyPlanProvider).value!.sessions.firstWhere((s) => s.id == 'a').weekday, 3);
      expect(container.read(weeklyPlanProvider).value!.edited, isTrue);
      final training = await tester.runAsync(() => container.read(backendProvider).profile.watchTrainingPlan(demoUser.uid).first);
      expect(training!.weekdays, {3, 5});
      // Las semanas que pasaron conservan lo que se esperaba entonces.
      expect(container.read(planWeekProvider(addDays(monday, -7)))!.byId('a')!.weekday, 2);
    });

    testWidgets('agregar cardio: aparece en la semana y al empezar deja puesta su meta', (tester) async {
      final container = await _boot(tester);
      await go(tester, container, '/semana');
      await tap(tester, find.text('Agregar sesión'));
      await tap(tester, find.text('Cardio').last);
      await tap(tester, find.text('Suave'));
      await tap(tester, find.byTooltip('Más minutos'));
      expect(find.text('45 min'), findsOneWidget);
      await tap(tester, find.textContaining('Agregar para el'));
      final added = container.read(planWeekProvider(monday))!.sessions.singleWhere((s) => s.added);
      expect((added.session.minutes, added.session.intensity), (45, CardioIntensity.easy));

      await tester.pump(const Duration(seconds: 6));
      await tap(tester, find.textContaining('Agregada por ti'));
      await tap(tester, find.textContaining(RegExp('Empezar|Hacerla hoy')));
      expect(container.read(routerProvider).state.uri.path, '/cardio');
      expect(container.read(nextPlanProvider(Discipline.running))?.seconds, 45 * 60);
    });

    testWidgets('lo registrado cumple su sesión, aunque sea otro día', (tester) async {
      final container = await _boot(tester);
      final b = container.read(backendProvider);
      await tester.runAsync(() async {
        final routine = (await b.strength.watchRoutines(demoUser.uid).first).firstWhere((r) => r.name == 'Pecho');
        final at = fromDateKey(addDays(monday, 2)).add(const Duration(hours: 18)).millisecondsSinceEpoch;
        await b.strength.saveWorkout(demoUser.uid, NewWorkout(routineId: routine.id, name: 'Pecho', date: addDays(monday, 2), startedAt: at, finishedAt: at + 3600000, exercises: const [
          WorkoutExercise(exerciseId: 'Barbell_Bench_Press_-_Medium_Grip', name: 'Press banca', sets: [StrengthSet(kg: 60, reps: 8)]),
        ]));
      });
      await settle(tester);
      await go(tester, container, '/semana');
      expect(find.text('1 de 3 sesiones'), findsOneWidget);
      expect(find.textContaining('Hecha el miércoles'), findsOneWidget);
      expect(find.textContaining('Quedó pendiente'), findsNothing);
    });
  });

  group('«Hoy»', () {
    testWidgets('una sesión que quedó pendiente se mueve o se salta desde la tarjeta', (tester) async {
      final container = await _boot(tester);
      expect(find.text('Quedó pendiente: Pecho, del martes'), findsOneWidget);
      await tap(tester, find.text('Saltar esta semana'));
      expect(container.read(planWeekProvider(monday))!.byId('a')!.skipped, isTrue);
      expect(find.textContaining('Quedó pendiente'), findsNothing);
      expect(find.text('0 de 2 esta semana'), findsOneWidget, reason: 'saltarla no cuenta en contra');
    });

    testWidgets('amanecer mal: propone descansar, y descansar ofrece otro día', (tester) async {
      final container = await _boot(tester);
      expect(find.text('¿Cómo amaneciste?'), findsOneWidget);
      await tap(tester, find.text('Mal'));
      expect(find.text('Baja'), findsOneWidget);
      expect(find.text('Dijiste que amaneciste mal.'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Descansar'), findsOneWidget, reason: 'la recomendada va destacada');
      await tap(tester, find.text('Descansar'));
      expect(find.text('Hoy descansas'), findsOneWidget);
      expect((await _doc(tester, container, SettingsDoc.checkins))[friday], {'feel': 'bad', 'choice': 'rest'});
      expect(container.read(todaySuggestionsProvider).value!.first.kind, TodayKind.rest);
      // La respuesta también queda en la línea de tiempo del día.
      expect(container.read(dayTimelineProvider(friday))!.whereType<FeelItem>().single.feel, Feel.bad);

      await tap(tester, find.textContaining(RegExp('Pasarla (a|al) ')).first);
      expect(container.read(planWeekProvider(monday))!.byId('b')!.weekday, isNot(5));
    });

    testWidgets('más suave: la rutina de hoy trae menos series y se puede volver a la completa', (tester) async {
      final container = await _boot(tester);
      await tester.runAsync(() => container.read(planActionsProvider).choose(DayChoice.easier));
      await settle(tester);
      final routine = container.read(routinesProvider).value!.firstWhere((r) => r.name == 'Pierna');
      await go(tester, container, '/fuerza/previa/${routine.id}');
      expect(find.text('Versión suave'), findsOneWidget);
      expect(find.textContaining('Una serie menos'), findsOneWidget);
      await tap(tester, find.text('Empezar'));
      expect(container.read(activeWorkoutProvider)!.exercises.single.sets, hasLength(2));
      container.read(activeWorkoutProvider.notifier).set(null);
      await settle(tester);

      await go(tester, container, '/fuerza/previa/${routine.id}');
      await tap(tester, find.byType(Switch).first);
      await tap(tester, find.text('Empezar'));
      expect(container.read(activeWorkoutProvider)!.exercises.single.sets, hasLength(3));
      container.read(activeWorkoutProvider.notifier).set(null);
    });

    testWidgets('el sueño entra en la preparación solo después de permitirlo', (tester) async {
      final container = await _boot(tester, health: StepsHealth(nights: const [4.5, 8, 8, 8, 8, 8, 8]), today: todayKey());
      expect(container.read(sleepProvider).value, isNull);
      await tap(tester, find.text('Bien'));
      expect(container.read(readinessProvider)!.level, ReadinessLevel.high);
      await tap(tester, find.text('Preparación de hoy'));
      expect(find.text('Falta tu sueño'), findsOneWidget);
      await tap(tester, find.text('Usar mi sueño de Apple Salud'));
      expect(find.textContaining('Dormiste muy poco (4 h 30 min)'), findsWidgets);
      expect(container.read(readinessProvider)!.level, ReadinessLevel.medium);
    });
  });

  group('metas de comida', () {
    testWidgets('siguen al entrenamiento desde que se activan', (tester) async {
      final container = await _boot(tester);
      final b = container.read(backendProvider);
      await tester.runAsync(() => b.profile.saveWeight(demoUser.uid, WeightEntry(date: friday, kg: 80)));
      await settle(tester);
      double kcal(String date) => container.read(dayGoalsProvider(date))!.range(MacroKey.kcal).min;
      final usual = kcal(friday);

      await go(tester, container, '/diario');
      expect(find.text('Ajusta tu comida a lo que entrenas'), findsOneWidget);
      await tap(tester, find.text('Ajusta tu comida a lo que entrenas'));
      expect(find.text('Así quedaría'), findsOneWidget);
      expect(find.text('Antes de entrenar'), findsOneWidget, reason: 'la pierna de hoy');
      expect(kcal(friday), usual, reason: 'mirar no cambia nada');

      await tap(tester, find.text('Seguir mi entrenamiento'));
      expect(find.text('Así quedaría'), findsNothing);
      expect(kcal(friday), greaterThan(usual));
      expect(kcal(addDays(friday, 1)), lessThan(usual), reason: 'el sábado descansa');
      expect(kcal(addDays(friday, 2)), greaterThan(kcal(friday)), reason: 'la salida larga se suma');
      expect(kcal(addDays(friday, -1)), usual, reason: 'los días anteriores conservan su meta');

      await go(tester, container, '/diario');
      expect(find.textContaining('Hoy tu meta sube'), findsOneWidget);
      expect(find.textContaining('Pierna'), findsWidgets);
    });

    testWidgets('sin el peso lo pide, y con las calorías ocultas habla de carbohidratos', (tester) async {
      final container = await _boot(tester);
      await go(tester, container, '/metas');
      expect(find.text('Falta tu peso'), findsOneWidget);
      await tester.runAsync(() => container.read(backendProvider).profile.saveWeight(demoUser.uid, WeightEntry(date: friday, kg: 80)));
      container.read(localFlagProvider(UiFlag.kcalHidden).notifier).set(true);
      container.read(trainingGoalsProvider.notifier).set(true);
      await settle(tester);
      expect(find.textContaining('kcal'), findsNothing);
      expect(find.textContaining('g de carbohidratos'), findsWidgets);
      await go(tester, container, '/diario');
      expect(find.textContaining('más de carbohidratos'), findsOneWidget);
    });
  });

  group('ajuste de la semana', () {
    testWidgets('subir el volumen cambia el plan, queda registrado y se deshace', (tester) async {
      final container = await _boot(tester, sessions: [_run('a', 2, CardioIntensity.easy, minutes: 40)]);
      final b = container.read(backendProvider);
      await tester.runAsync(() async {
        for (final week in [1, 2, 3]) {
          final date = addDays(monday, -7 * week + 1);
          final at = fromDateKey(date).add(const Duration(hours: 8)).millisecondsSinceEpoch;
          await b.cardio.saveActivity(
            demoUser.uid,
            CardioActivity(id: 'r$week', discipline: Discipline.running, title: 'Trote', startedAt: at, finishedAt: at + 2400000, rpe: 5, updatedAt: at, stats: const CardioStats(distanceM: 7000, durationS: 2400, movingS: 2400)),
          );
        }
      });
      container.invalidate(cardioActivitiesProvider);
      await settle(tester);
      expect(container.read(volumeProposalProvider)?.advice, VolumeAdvice.raise);
      await go(tester, container, '/semana');
      expect(find.text('Puedes subir un poco'), findsOneWidget);
      expect(find.textContaining('La semana pasada hiciste 1 de 1 sesión.'), findsOneWidget);
      await tap(tester, find.text('Ver por qué'));
      expect(find.text('La semana pasada hiciste 1 de 1 sesión.'), findsOneWidget);
      await tap(tester, find.text('Aceptar'));
      expect(container.read(weeklyPlanProvider).value!.volume, 1);
      expect(((await _doc(tester, container, SettingsDoc.weeks))[monday] as Map)['why'], isNotEmpty);
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
      await tap(tester, find.text('Deshacer'));
      expect(container.read(weeklyPlanProvider).value!.volume, 0);
      expect(find.text('Puedes subir un poco'), findsOneWidget);
    });
  });
}
