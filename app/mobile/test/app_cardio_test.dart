// Grabación, respaldo y alimentación en ruta en la app completa.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

void main() {
  testWidgets('cambiar la disciplina de una actividad guardada se puede deshacer', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/cardio/historial/demo-running-1');
    Discipline saved() => container.read(cardioActivitiesProvider).value!.firstWhere((a) => a.id == 'demo-running-1').discipline;
    await tap(tester, find.text('Ciclismo'));
    expect(saved(), Discipline.cycling);
    expect(find.text('Ahora es ciclismo'), findsOneWidget);
    // El aviso sigue sirviendo aunque se salga de la actividad.
    await tap(tester, find.byTooltip('Volver'));
    await tester.tap(find.text('Deshacer'));
    await settle(tester);
    expect(saved(), Discipline.running);
  });

  testWidgets('graba una ruta con el GPS, cambia de disciplina, la guarda y se respalda', (tester) async {
    final gps = FakeLocation();
    final container = await bootApp(tester, location: gps, withSampleData: false);
    await go(tester, container, '/cardio');
    await tap(tester, find.bySemanticsLabel(RegExp('^Iniciar')));
    expect(find.text('TIEMPO'), findsOneWidget);

    // 600 m hacia el norte a 3 m/s, un punto por segundo.
    final start = DateTime.now();
    for (var s = 0; s <= 200; s++) {
      gps.emit(GeoPoint(latitude: -33.45 + s * 3 / 111195, longitude: -70.66, at: start.add(Duration(seconds: s)), altitude: 550, accuracy: 5, speed: 3));
    }
    await settle(tester);
    expect(find.text('0,6 km'), findsOneWidget);

    // Cambiar a ciclismo en plena grabación muestra la velocidad.
    await tap(tester, find.bySemanticsLabel('Ciclismo'));
    expect(find.text('Vel. media'), findsOneWidget);

    await tap(tester, find.bySemanticsLabel('Pausar'));
    expect(find.text('EN PAUSA'), findsOneWidget);
    await tap(tester, find.text('Terminar'));
    expect(find.text('Guardar actividad'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Título'), 'Vuelta al parque');
    // Con el campo enfocado, la lista vuelve a mostrarlo; se cierra el teclado antes de tocar Guardar.
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    await tap(tester, find.bySemanticsLabel(RegExp('^Esfuerzo 6')));
    expect(find.text('6 · Duro'), findsOneWidget);
    await tap(tester, find.text('Guardar'));

    expect(find.text('Vuelta al parque'), findsWidgets);
    expect(find.text('Velocidad media'), findsOneWidget);
    final saved = container.read(cardioActivitiesProvider).value!.single;
    expect((saved.discipline, saved.stats.distanceM.round(), saved.syncState, saved.rpe), (Discipline.cycling, 600, SyncState.synced, 6));
    expect(find.text('6/10'), findsOneWidget);
    expect(await container.read(backendProvider).cardio.index(demoUser.uid), contains(saved.id));
    expect(container.read(recordingProvider), isNull);
    expect(container.read(streakProvider).value!.activeToday, isTrue);
  });

  testWidgets('alimentación en ruta: avisa, anota lo comido, lo suma al diario y sube la meta del día', (tester) async {
    final gps = FakeLocation();
    final notifications = FakeNotifications();
    final container = await bootApp(tester, location: gps, notifications: notifications, withSampleData: false);
    final today = todayKey();
    await tester.runAsync(() => container.read(nutritionActionsProvider).saveWeight(WeightEntry(date: today, kg: 70)));
    await go(tester, container, '/cardio');

    await tap(tester, find.bySemanticsLabel('Comer: Sin avisos'));
    await tap(tester, find.text('Guardar y activar'));
    expect(container.read(fuelPrefsProvider(Discipline.running)).enabled, isTrue);
    await tap(tester, find.bySemanticsLabel(RegExp('^Iniciar')));

    // Trote de 1–2 h sin historial: 30 g/h, un aviso cada 30 min desde los 40.
    final fuel = container.read(recordingProvider)!.recording.fuel!;
    expect(fuel.plan.summary, '30 g/h · cada 30 min');
    expect(find.textContaining('Comer en'), findsOneWidget);
    expect(notifications.fuel.first.title, 'Hora de comer');
    expect(notifications.fuel.first.body, contains('15 g de carbohidratos'));

    final start = DateTime.now();
    for (var s = 0; s <= 200; s++) {
      gps.emit(GeoPoint(latitude: -33.45 + s * 3 / 111195, longitude: -70.66, at: start.add(Duration(seconds: s)), altitude: 550, accuracy: 5, speed: 3));
    }
    await settle(tester);
    await tap(tester, find.text('Comí'));
    expect(container.read(recordingProvider)!.recording.fuel!.events.single.units, 15);

    await tap(tester, find.bySemanticsLabel('Pausar'));
    // En pausa no suena ningún aviso.
    expect(notifications.fuel, isEmpty);
    await tap(tester, find.text('Terminar'));
    expect(find.text('Sumar a mi registro (recomendado)'), findsOneWidget);
    await tap(tester, find.text('Bien'));
    await tap(tester, find.text('Guardar'));

    final saved = container.read(cardioActivitiesProvider).value!.single;
    expect((saved.fueling!.feeling, saved.fueling!.logged, saved.fueling!.totalMacros.carbs), (FuelFeeling.good, true, 15));
    final entries = await tester.runAsync(() => container.read(backendProvider).diary.watchDay(demoUser.uid, today).first);
    final route = entries!.single;
    expect((route.fromRoute, route.activityId, route.meal, route.macros.kcal), (true, saved.id, MealSlot.snack, 60));

    // La meta del día sube con el gasto neto de la ruta (sobre todo en carbohidratos).
    // La salida grabada dura lo que tarde el equipo en correr la prueba: se mide con una hora de
    // bici aparte, y lo que ya sumaba esa salida se descuenta.
    await tester.runAsync(() => container.read(goalsProvider.future));
    final recorded = container.read(routeBonusKcalProvider(today));
    final now = DateTime.now().millisecondsSinceEpoch;
    await tester.runAsync(() => container.read(cardioActivitiesProvider.notifier).add(
          CardioActivity(
            id: 'bici',
            discipline: Discipline.cycling,
            title: 'Bici',
            // Empieza "ahora" para que caiga hoy a cualquier hora (las estadísticas dicen 1 h).
            startedAt: now,
            finishedAt: now,
            stats: const CardioStats(distanceM: 25000, durationS: 3600, movingS: 3600),
            updatedAt: now,
          ),
          const CardioTrack([]),
        ));
    await settle(tester);
    final bonus = container.read(routeBonusKcalProvider(today));
    // (MET 10,5 a 25 km/h − 1) × 70 kg × 1 h.
    expect(bonus - recorded, 665);
    final base = container.read(goalsProvider).value!;
    expect(container.read(dayGoalsProvider(today))!.range(MacroKey.kcal).min, base.range(MacroKey.kcal).min + bonus);

    // La próxima sugerencia recuerda que fue bien.
    expect(container.read(fuelHistoryProvider(Discipline.running)).single.record.feeling, FuelFeeling.good);
  });

  testWidgets('el GPS de la pantalla de inicio se apaga al salir de la app y vuelve al regresar', (tester) async {
    final gps = FakeLocation();
    final container = await bootApp(tester, location: gps, withSampleData: false);
    await go(tester, container, '/cardio');
    expect(gps.listening, isTrue);
    // Misma configuración que la grabación: el GPS de iOS es un stream compartido
    // y la grabación que empieza encima recibe la del calentamiento.
    expect(gps.background, [true]);

    Future<void> lifecycle(List<AppLifecycleState> states) async {
      for (final s in states) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await settle(tester);
    }

    await lifecycle([AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]);
    expect(gps.listening, isFalse);
    await lifecycle([AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]);
    expect(gps.listening, isTrue);

    // Solo la grabación sigue con la app en segundo plano (el calentamiento se apagó arriba).
    await tap(tester, find.bySemanticsLabel(RegExp('^Iniciar')));
    expect(gps.background.last, isTrue);
    await tester.runAsync(() => container.read(recordingProvider.notifier).discard());
  });

  testWidgets('baja las actividades respaldadas y la grabación sobrevive a reiniciar', (tester) async {
    final container = await bootApp(tester);
    // El teléfono empieza vacío: las rutas de ejemplo llegan desde la "nube".
    await tester.runAsync(() => container.read(cardioActivitiesProvider.notifier).sync());
    await settle(tester);
    final list = container.read(cardioActivitiesProvider).value!;
    expect(list.map((a) => a.discipline), [Discipline.running, Discipline.cycling, Discipline.trekking]);
    expect(list.every((a) => a.syncState == SyncState.synced), isTrue);

    // Una grabación escrita en el teléfono se recupera al abrir la app.
    final store = container.read(cardioStoreProvider)!;
    final r = Recording(id: 'en-curso', discipline: Discipline.trekking, startedAt: DateTime.now().millisecondsSinceEpoch - 60000)..pause(DateTime.now().millisecondsSinceEpoch);
    await store.writeRecording(r);
    container.invalidate(recordingProvider);
    container.read(recordingProvider);
    await settle(tester);
    expect(container.read(recordingProvider)?.recording.id, 'en-curso');
    // Se ve desde cualquier módulo, no solo en Cardio.
    for (final module in ['/', '/cardio', '/progreso']) {
      await go(tester, container, module);
      expect(find.bySemanticsLabel(RegExp('^Grabación de Trekking en curso')), findsOneWidget, reason: module);
    }
  });
}
