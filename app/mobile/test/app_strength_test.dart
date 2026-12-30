// Rutinas, sesiones, programas y avisos de fatiga en la app completa.

import 'package:asistente_deportivo/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

/// Tocar la rutina abre su vista previa; el tiempo corre desde «Empezar».
Future<void> startChest(WidgetTester tester) async {
  await tap(tester, find.bySemanticsLabel(RegExp('^Ver Rutina de pecho antes de empezar')));
  await tap(tester, find.text('Empezar'));
}

/// Cierra la sesión: responde por las series sin marcar y el esfuerzo, y guarda.
Future<void> finish(WidgetTester tester, {bool pending = true, int? rpe}) async {
  await tap(tester, find.text('Terminar'));
  if (pending) await tap(tester, find.text('No las hice'));
  if (rpe != null) await tap(tester, find.bySemanticsLabel(RegExp('^Esfuerzo $rpe')));
  await tap(tester, find.text('Guardar entrenamiento'));
}

void main() {
  testWidgets('el historial con mil sesiones arma solo las filas a la vista', (tester) async {
    final container = await bootApp(tester);
    final repository = container.read(backendProvider).strength;
    final example = container.read(workoutsProvider).value!.first;
    await tester.runAsync(() async {
      for (var i = 0; i < 1000; i++) {
        final start = example.startedAt - i * 2 * Duration.millisecondsPerDay;
        await repository.saveWorkout(
          demoUser.uid,
          NewWorkout(
            routineId: null,
            name: 'Sesión $i',
            date: toDateKey(DateTime.fromMillisecondsSinceEpoch(start)),
            startedAt: start,
            finishedAt: start + 3600000,
            exercises: example.exercises,
          ),
        );
      }
    });
    await go(tester, container, '/fuerza/historial');
    expect(container.read(workoutsProvider).value!.length, greaterThanOrEqualTo(1000));
    expect(find.byType(CardRow).evaluate().length, lessThan(60));
    await tester.scrollUntilVisible(find.text('Sesión 80'), 600, scrollable: find.descendant(of: find.byType(PageBody), matching: find.byType(Scrollable)).first);
    expect(find.text('Sesión 80'), findsOneWidget);
  });

  testWidgets('CU-02: la sesión contada pide elegir lo que no reconoce y se abre como entrenamiento', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/fuerza');
    // Contar la sesión vive en el botón + de las rutinas.
    await tap(tester, find.byTooltip('Nueva rutina'));
    await tap(tester, find.text('Contar mi sesión'));
    await tap(tester, find.text('Ver un ejemplo'));
    await tap(tester, find.text('Ordenar con el asistente'));
    expect(find.text('Falta confirmar un ejercicio'), findsOneWidget);
    expect(find.text('Elige el ejercicio que falta'), findsOneWidget);
    await tap(tester, find.text('Elegir'));
    await tester.enterText(find.widgetWithText(TextField, 'Buscar en español o inglés…'), 'medicine ball');
    await settle(tester);
    await tap(tester, find.byType(ListTile).first);
    await tap(tester, find.text('Revisar y guardar'));
    final active = container.read(activeWorkoutProvider)!;
    expect(active.exercises, hasLength(3));
    expect(active.exercises.first.sets.every((s) => s.done), isTrue);
    expect(find.text('Terminar'), findsOneWidget);
  });

  testWidgets('elige un programa sugerido y la pantalla de fuerza dice qué rutina toca', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/fuerza/programas');
    // Llega respondido con el perfil; aquí se compara con otra cantidad de días.
    expect(find.textContaining('Con lo que respondiste en tu perfil'), findsOneWidget);
    await tap(tester, find.text('3 días'));
    await tap(tester, find.text('Menos de 6 meses'));
    expect(find.text('MEJOR OPCIÓN'), findsOneWidget);
    await tap(tester, find.text('Usar este programa').first);
    await tap(tester, find.text('Usar programa'));
    expect(find.text('Tu programa'), findsOneWidget);
    expect(find.text('Cuerpo completo · 3 días'), findsOneWidget);
    expect(find.text('Toca: Cuerpo completo A'), findsOneWidget);
    final plan = container.read(trainingPlanProvider).value!;
    expect((plan.programId, plan.routineIds.length, (plan.weekdays.toList()..sort()).join(',')), ('cuerpo-completo-3', 2, '1,3,5'));

    // La rutina creada lleva el rango de repeticiones.
    await tap(tester, find.text('Toca: Cuerpo completo A'));
    await tap(tester, find.text('Empezar'));
    expect(find.textContaining('Objetivo: 6–8 reps'), findsOneWidget);
  });

  testWidgets('rutinas como lista: deslizar edita o elimina con deshacer, y borrar en el editor vuelve a Fuerza', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/fuerza');
    final row = find.byKey(const ValueKey('demo-pecho'));
    expect(row, findsOneWidget);
    Future<void> swipe(double dx) async {
      await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
      await tester.pump();
      await tester.drag(row, Offset(dx, 0));
      await settle(tester);
    }

    // Hacia la derecha: abre el editor y la fila sigue en la lista.
    await swipe(300);
    expect(find.text('Editar rutina'), findsOneWidget);
    container.read(routerProvider).go('/fuerza');
    await settle(tester);

    // Hacia la izquierda, como en iPhone: elimina, y "Deshacer" la devuelve.
    await swipe(-300);
    expect(container.read(strengthDataProvider).value!.routines.any((r) => r.name == 'Rutina de pecho'), isFalse);
    expect(find.text('Rutina «Rutina de pecho» eliminada'), findsOneWidget);
    await tap(tester, find.text('Deshacer'));
    expect(container.read(strengthDataProvider).value!.routines.any((r) => r.name == 'Rutina de pecho'), isTrue);
    expect(row, findsOneWidget);

    // Borrar desde el editor ya no deja la pantalla vacía: vuelve a Fuerza.
    await go(tester, container, '/fuerza/rutinas/demo-pecho');
    await tap(tester, find.byTooltip('Eliminar rutina'));
    expect(container.read(routerProvider).routerDelegate.currentConfiguration.uri.path, '/fuerza');
    expect(find.text('Rutina no encontrada.'), findsNothing);
    expect(find.text('Rutina «Rutina de pecho» eliminada'), findsOneWidget);
  });

  testWidgets('hace un entrenamiento desde la rutina y lo guarda', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/fuerza');
    await startChest(tester);
    expect(find.text('Terminar'), findsOneWidget);

    // Marca la primera serie: toma los valores de la sesión anterior.
    final check = find.bySemanticsLabel('Marcar serie C como hecha').first;
    expect(tester.getSemantics(check), isSemantics(isButton: true, hasEnabledState: true, isEnabled: true, hasToggledState: true, isToggled: false, hasTapAction: true));
    await tap(tester, check);
    expect(find.text('1 serie'), findsOneWidget);

    // Una sola hoja: sin responder por las series sin marcar no se guarda.
    await tap(tester, find.text('Terminar'));
    expect(find.text('¿Qué tan duro fue el entrenamiento?'), findsOneWidget);
    await tap(tester, find.text('Guardar entrenamiento'));
    expect(find.text('Responde para poder guardar.'), findsOneWidget);
    await tap(tester, find.text('No las hice'));
    await tap(tester, find.bySemanticsLabel(RegExp('^Esfuerzo 7')));
    await tap(tester, find.text('Guardar entrenamiento'));
    expect(find.text('¡Entrenamiento terminado!'), findsOneWidget);
    expect(container.read(activeWorkoutProvider), isNull);
    final saved = container.read(workoutsProvider).value!.first;
    expect(saved.rpe, 7);
    expect(find.text('7/10'), findsOneWidget);

    // El esfuerzo se puede cambiar después desde el detalle.
    await tap(tester, find.text('7/10'));
    await tap(tester, find.bySemanticsLabel(RegExp('^Esfuerzo 5')));
    expect(container.read(workoutsProvider).value!.first.rpe, 5);
    expect(find.text('5/10'), findsOneWidget);
  });

  testWidgets('CU-05: una sesión de fuerza y una ruta pegadas generan un aviso que se responde una vez', (tester) async {
    final container = await bootApp(tester, withSampleData: false);
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).subtract(const Duration(hours: 14)); // ayer a las 10:00
    final strength = container.read(backendProvider).strength;
    await tester.runAsync(() => strength.saveWorkout(demoUser.uid, NewWorkout(
          routineId: null,
          name: 'Pierna A',
          date: toDateKey(start),
          startedAt: start.millisecondsSinceEpoch,
          finishedAt: start.add(const Duration(hours: 1)).millisecondsSinceEpoch,
          exercises: const [],
          rpe: 7,
        )));
    final rideStart = start.add(const Duration(hours: 3));
    await container.read(cardioActivitiesProvider.notifier).add(
          CardioActivity(
            id: 'r1',
            discipline: Discipline.cycling,
            title: 'Ruta corta',
            startedAt: rideStart.millisecondsSinceEpoch,
            finishedAt: rideStart.add(const Duration(minutes: 45)).millisecondsSinceEpoch,
            stats: const CardioStats(durationS: 2700, movingS: 2700),
            updatedAt: 0,
            rpe: 5,
          ),
          const CardioTrack([]),
        );
    await go(tester, container, '/fuerza');
    expect(find.text('Poco tiempo entre fuerza y cardio'), findsOneWidget);
    await tap(tester, find.text('Poco tiempo entre fuerza y cardio'));
    expect(find.textContaining('con 2 h entre una y otra'), findsOneWidget);
    await tap(tester, find.text('Entendido'));
    expect(find.text('No te volveremos a mostrar este aviso.'), findsOneWidget);
    final responses = await tester.runAsync(() => container.read(backendProvider).profile.watchSuggestionResponses(demoUser.uid).first);
    expect(responses!.values.single.response, ResponseKind.dismissed);

    await go(tester, container, '/carga');
    expect(find.text('Poco tiempo entre fuerza y cardio'), findsNothing);
    expect(find.text('Avisar desde'), findsOneWidget);
  });

  testWidgets('CU-12: responde el cuestionario, ve el plan sugerido y lo acepta', (tester) async {
    final container = await bootApp(tester, withSampleData: false);
    await go(tester, container, '/fuerza');
    await tap(tester, find.text('¿No sabes qué entrenar?'));
    expect(find.text('Paso 1 de 3'), findsOneWidget);

    // Sin responder no avanza.
    await tap(tester, find.text('Continuar'));
    expect(find.text('Responde todas las preguntas para continuar.'), findsOneWidget);
    await tap(tester, find.text('6 meses a 2 años'));
    await tap(tester, find.text('Fuerza y resistencia por igual'));
    await tap(tester, find.text('Continuar'));

    await tap(tester, find.text('5 días'));
    await tap(tester, find.text('Gimnasio completo'));
    await tap(tester, find.text('Ciclismo'));
    await tap(tester, find.text('Continuar'));

    await tester.enterText(find.widgetWithText(TextField, 'Edad (años)'), '29');
    await tester.enterText(find.widgetWithText(TextField, 'Estatura (cm)'), '178');
    await tester.enterText(find.widgetWithText(TextField, 'Peso (kg)'), '82');
    await tap(tester, find.text('Hombre'));
    await tap(tester, find.text('Ver mi plan'));

    // Se guardaron las respuestas y los datos corporales.
    final athlete = container.read(athleteProfileProvider).value!;
    expect(athlete.goal, AthleteGoal.hybrid);
    expect(athlete.disciplines, {Discipline.cycling});
    final profileRepo = container.read(backendProvider).profile;
    final body = await tester.runAsync(() => profileRepo.watchBodyProfile(demoUser.uid).first);
    final weights = await tester.runAsync(() => profileRepo.watchWeights(demoUser.uid).first);
    expect(body!.heightCm, 178);
    expect(weights!.last.kg, 82);

    expect(find.text('Nivel intermedio, con fuerza y resistencia parejas'), findsOneWidget);
    expect(find.text('¿Por qué este plan?'), findsOneWidget);
    await tap(tester, find.text('Aceptar el plan'));
    expect(find.text('Es tu plan de esta semana'), findsOneWidget);

    final strengthRepo = container.read(backendProvider).strength;
    final weekly = (await tester.runAsync(() => profileRepo.watchWeeklyPlan(demoUser.uid).first))!;
    final training = (await tester.runAsync(() => profileRepo.watchTrainingPlan(demoUser.uid).first))!;
    expect(training.programId, weekly.programId);
    expect(training.weekdays, weekly.strengthWeekdays);
    final routines = (await tester.runAsync(() => strengthRepo.watchRoutines(demoUser.uid).first))!;
    expect(routines, hasLength(training.routineIds.length));

    // Aceptarlo otra vez (tras rehacer el cuestionario) no duplica las rutinas.
    await tester.runAsync(() => container.read(strengthActionsProvider).acceptWeeklyPlan(weekly));
    await settle(tester);
    expect(await tester.runAsync(() => strengthRepo.watchRoutines(demoUser.uid).first), hasLength(routines.length));

    await tap(tester, find.text('Empezar'));
    expect(find.textContaining(RegExp('Hoy en tu plan|Hoy descansas')), findsOneWidget);

    // Quien tiene su propio entrenamiento puede dejar el plan (y su programa).
    await tap(tester, find.byTooltip('Opciones del plan'));
    await tap(tester, find.text('Dejar el plan sugerido'));
    await tap(tester, find.text('Dejar el plan'));
    expect(await tester.runAsync(() => profileRepo.watchWeeklyPlan(demoUser.uid).first), isNull);
    expect((await tester.runAsync(() => profileRepo.watchTrainingPlan(demoUser.uid).first))!.programId, isNull);
    expect(find.textContaining(RegExp('Hoy en tu plan|Hoy descansas')), findsNothing);
    // Y no se le vuelve a sugerir.
    expect(find.text('¿No sabes qué entrenar?'), findsNothing);
    expect(await tester.runAsync(() => strengthRepo.watchRoutines(demoUser.uid).first), hasLength(routines.length));
  });

  testWidgets('Fuerza sin intrusiones: guía de gestos una vez, sugerencia al final y carga en su pestaña', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/fuerza');

    // La primera vez se explica cómo usar la lista; "Entendido" la quita para siempre.
    expect(find.text('Tus rutinas, como una lista de canciones'), findsOneWidget);
    expect(container.read(localFlagProvider(UiFlag.routineGesturesSeen)), isTrue, reason: 'basta con haberla visto');
    await tap(tester, find.text('Entendido'));
    expect(find.text('Tus rutinas, como una lista de canciones'), findsNothing);

    // Ya entrena: la sugerencia va discreta al final y se puede cerrar.
    expect(find.text('Contar mi sesión'), findsNothing);
    expect(find.text('Carga y fatiga cruzada'), findsNothing);
    expect(find.text('¿No sabes qué entrenar?'), findsOneWidget);
    await tap(tester, find.byTooltip('No mostrar más'));
    expect(find.text('¿No sabes qué entrenar?'), findsNothing);

    // El botón + ofrece crear desde cero, contar la sesión o tomar un programa.
    await tap(tester, find.byTooltip('Nueva rutina'));
    expect(find.text('Rutina desde cero'), findsOneWidget);
    expect(find.text('Desde un programa'), findsOneWidget);
    await tap(tester, find.text('Rutina desde cero'));
    expect(find.text('Nueva rutina'), findsWidgets);

    // Carga y fatiga: pestaña con rayo en Fuerza (y en Cardio).
    await go(tester, container, '/fuerza/carga');
    expect(find.text('Carga y fatiga cruzada'), findsOneWidget);
    expect(find.bySemanticsLabel('Carga'), findsOneWidget);
    await go(tester, container, '/cardio/carga');
    expect(find.text('Lo que dice el asistente'), findsOneWidget);
  });

  testWidgets('al terminar sugiere corregir un peso anotado en kg en una máquina en libras', (tester) async {
    final container = await bootApp(tester);
    const bench = 'Barbell_Bench_Press_-_Medium_Grip';
    final last = container.read(workoutsProvider).value!.first.exercises.firstWhere((e) => e.exerciseId == bench);
    final kg = last.sets.last.kg!;
    // Escribe los números de una máquina en libras sin cambiar la unidad (sigue en kg).
    final lb = plainNumber(displayWeight(kg, WeightUnit.lb, decimals: 0));
    container.read(activeWorkoutProvider.notifier).set(ActiveWorkout(name: 'Pecho', startedAt: DateTime.now().millisecondsSinceEpoch, exercises: [
      DraftExercise(key: 'b', exerciseId: bench, sets: [DraftSet(key: '1', kg: lb, reps: '8', done: true), DraftSet(key: '2', kg: lb, reps: '8', done: true)]),
    ]));
    await go(tester, container, '/fuerza/entrenar');
    expect(find.text('KG'), findsOneWidget);

    // La hoja de cierre lo dice, ya marcado para corregirse.
    await tap(tester, find.text('Terminar'));
    expect(find.text('¿Revisamos las unidades?'), findsOneWidget);
    expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isTrue);
    await tap(tester, find.text('Guardar entrenamiento'));

    final saved = container.read(workoutsProvider).value!.first.exercises.single;
    expect(saved.unit, WeightUnit.lb);
    expect(saved.sets.first.kg, closeTo(kg, 0.5));
    // El detalle lo muestra en libras, como se anotó.
    expect(find.text('$lb lb × 8'), findsNWidgets(2));
  });

  testWidgets('el menú del ejercicio cambia a libras y abre la calculadora de discos', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/fuerza');
    await startChest(tester);
    await tap(tester, find.byTooltip('Opciones de Press de banca con barra'));
    await tap(tester, find.text('Anotar en libras (lb)'));
    final ex = container.read(activeWorkoutProvider)!.exercises.first;
    expect(ex.unit, WeightUnit.lb);
    expect(find.text('LB'), findsOneWidget);
    expect(find.text('En lb'), findsOneWidget);

    await tap(tester, find.byTooltip('Opciones de Press de banca con barra'));
    await tap(tester, find.text('Calcular discos'));
    expect(find.text('Discos por lado'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Peso total (lb)'), '225');
    await settle(tester);
    expect(find.text('2 × 45'), findsOneWidget);
  });

  testWidgets('al marcar una serie empieza el descanso y se agregan drop sets desde las opciones', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/fuerza');
    await startChest(tester);

    await tap(tester, find.bySemanticsLabel('Marcar serie C como hecha').first);
    final rest = container.read(activeWorkoutProvider)!.rest!;
    expect(rest.seconds, defaultRestSec);
    expect(find.text('Saltar'), findsOneWidget);
    await tap(tester, find.text('+15'));
    expect(container.read(activeWorkoutProvider)!.rest!.endsAt, rest.endsAt + 15000);
    await tap(tester, find.text('Saltar'));
    expect(container.read(activeWorkoutProvider)!.rest, isNull);
    expect(find.text('Saltar'), findsNothing);

    // Drop set a la serie 1 del primer ejercicio: queda justo después, como "D".
    await tap(tester, find.bySemanticsLabel('Opciones de la serie 1').first);
    await tap(tester, find.text('Agregar drop set'));
    final sets = container.read(activeWorkoutProvider)!.exercises.first.sets;
    final drop = sets.indexWhere((s) => s.type == SetType.drop);
    expect(sets[drop - 1].type, SetType.normal);
    expect(find.text('D'), findsOneWidget);

    // Sin descanso en el ejercicio, marcar no lo inicia.
    await tap(tester, find.bySemanticsLabel(RegExp('^Descanso entre series')).first);
    await tap(tester, find.text('Sin descanso'));
    expect(container.read(activeWorkoutProvider)!.exercises.first.restSec, 0);
    await tap(tester, find.bySemanticsLabel('Marcar serie 1 como hecha').first);
    expect(container.read(activeWorkoutProvider)!.rest, isNull);

    // Terminar también está al final de la lista.
    expect(find.text('Terminar entrenamiento'), findsOneWidget);
  });

  testWidgets('la guía de los gestos no vuelve al salir y entrar, aunque no se toque nada', (tester) async {
    final container = await bootApp(tester);
    const title = 'Tus rutinas, como una lista de canciones';
    await go(tester, container, '/fuerza');
    expect(find.text(title), findsOneWidget);
    await tap(tester, find.bySemanticsLabel('Historial'));
    await tap(tester, find.bySemanticsLabel('Entrenar'));
    expect(find.text(title), findsNothing);
  });

  testWidgets('desmarcar la serie que empezó el descanso lo detiene', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/fuerza');
    await startChest(tester);
    await tap(tester, find.bySemanticsLabel('Marcar serie C como hecha').first);
    expect(container.read(activeWorkoutProvider)!.rest, isNotNull);
    await tap(tester, find.bySemanticsLabel(RegExp('^Desmarcar serie C')).first);
    expect(container.read(activeWorkoutProvider)!.rest, isNull);
    expect(find.text('Saltar'), findsNothing);
  });

  testWidgets('si la sesión quedó abierta, propone terminar con la última serie', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/fuerza');
    await startChest(tester);
    // Partió hace tres horas y la última serie se marcó hace dos.
    final now = DateTime.now().millisecondsSinceEpoch;
    const hour = 3600000;
    container.read(activeWorkoutProvider.notifier).update((w) => ActiveWorkout(
          routineId: w.routineId,
          name: w.name,
          startedAt: now - 3 * hour,
          exercises: [
            for (final (i, e) in w.exercises.indexed)
              e.withSets([for (final (j, x) in e.sets.indexed) i == 0 && j == 1 ? x.copyWith(kg: '55', reps: '8', done: true, doneAt: now - 2 * hour) : x]),
          ],
        ));
    await settle(tester);
    // Propone la hora de la última serie, sin preguntar aparte.
    await tap(tester, find.text('Terminar'));
    expect(find.textContaining('Con la última serie'), findsOneWidget);
    await tap(tester, find.text('No las hice'));
    await tap(tester, find.text('Guardar entrenamiento'));
    final saved = container.read(workoutsProvider).value!.first;
    expect(saved.finishedAt - saved.startedAt, hour, reason: 'una hora de entrenamiento, no tres');
  });

  testWidgets('una sesión olvidada dice desde cuándo quedó abierta y no se guarda con días de duración', (tester) async {
    final container = await bootApp(tester);
    final started = DateTime.now().subtract(const Duration(days: 50));
    // Pasado un mes y medio se dice la fecha: "hace 50 días" obliga a sacar la cuenta.
    final since = 'Abierta ${relativeDay(toDateKey(started))}';
    expect(since, contains('Abierta el ${started.day} de '));
    // De una versión anterior: sus series no traen la hora.
    container.read(activeWorkoutProvider.notifier).set(workoutFromRoutine(container.read(routinesProvider).value!.first, started.millisecondsSinceEpoch));
    container.read(activeWorkoutProvider.notifier).update((w) => w.copyWith(exercises: [
          for (final (i, e) in w.exercises.indexed)
            e.withSets([for (final (j, x) in e.sets.indexed) i == 0 && j == 1 ? x.copyWith(kg: '55', reps: '8', done: true) : x]),
        ]));
    await go(tester, container, '/fuerza');
    expect(find.textContaining(since), findsWidgets);
    await go(tester, container, '/fuerza/entrenar');
    expect(find.text(since), findsOneWidget);
    await tap(tester, find.text('Terminar'));
    expect(find.textContaining('Empezaste ${relativeDay(toDateKey(started))}'), findsOneWidget);
    expect(find.textContaining('Ahora, a las'), findsNothing);
    expect(find.text('Cambiar'), findsOneWidget);
    expect(find.text('Duró cerca de una hora'), findsOneWidget);
    await tap(tester, find.text('No las hice'));
    await tap(tester, find.text('Guardar entrenamiento'));
    final saved = container.read(workoutsProvider).value!.firstWhere((w) => w.startedAt == started.millisecondsSinceEpoch);
    expect(saved.finishedAt - saved.startedAt, 3600000);
  });

  testWidgets('la rutina avisa antes de perder cambios, y no pregunta si no los hay', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/fuerza/rutinas/demo-pecho');
    expect(find.text('Editar rutina'), findsOneWidget);
    await tap(tester, find.byTooltip('Volver'));
    expect(find.text('Editar rutina'), findsNothing, reason: 'sin cambios se cierra sin preguntar');

    await go(tester, container, '/fuerza/rutinas/demo-pecho');
    await tester.enterText(find.byType(TextField).first, 'Pecho pesado');
    await settle(tester);
    await tap(tester, find.byTooltip('Volver'));
    expect(find.textContaining('Tienes cambios sin guardar'), findsOneWidget);
    await tap(tester, find.text('Cancelar'));
    expect(find.widgetWithText(TextField, 'Pecho pesado'), findsOneWidget);

    // Tocar el módulo abierto también la cerraría: pregunta igual.
    await tester.tap(find.bySemanticsLabel('Fuerza'));
    await settle(tester);
    expect(find.textContaining('Tienes cambios sin guardar'), findsOneWidget);
    await tap(tester, find.text('Salir sin guardar'));
    expect(find.text('Editar rutina'), findsNothing);
    expect(container.read(routinesProvider).value!.map((r) => r.name), contains('Rutina de pecho'));

    // Cambiar de módulo no pierde nada: no pregunta, y al volver sigue ahí.
    await go(tester, container, '/fuerza/rutinas/demo-pecho');
    await tester.enterText(find.byType(TextField).first, 'Pecho liviano');
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Cardio'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Fuerza'));
    await settle(tester);
    expect(find.widgetWithText(TextField, 'Pecho liviano'), findsOneWidget);
    // Guardar no pregunta.
    await tap(tester, find.text('Guardar'));
    expect(find.textContaining('Tienes cambios sin guardar'), findsNothing);
    expect(container.read(routinesProvider).value!.map((r) => r.name), contains('Pecho liviano'));
  });

  testWidgets('cerrar la hoja de término no termina el entrenamiento', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/fuerza');
    await startChest(tester);
    await tap(tester, find.bySemanticsLabel('Marcar serie C como hecha').first);
    await tap(tester, find.text('Terminar'));
    await tester.enterText(find.widgetWithText(TextField, 'Nota de la sesión'), 'Hombro sensible');
    await settle(tester);
    await tester.tapAt(const Offset(200, 20)); // fuera de la hoja
    await settle(tester);
    expect(container.read(activeWorkoutProvider), isNotNull);
    expect(container.read(activeWorkoutProvider)!.note, 'Hombro sensible', reason: 'lo escrito no se pierde');

    // Sin indicar el esfuerzo también se guarda.
    await finish(tester);
    expect(find.text('¡Entrenamiento terminado!'), findsOneWidget);
    final saved = container.read(workoutsProvider).value!.first;
    expect(saved.rpe, isNull);
    expect(saved.note, 'Hombro sensible');
    expect(find.text('Estimada (sin esfuerzo)'), findsOneWidget);
  });
}
