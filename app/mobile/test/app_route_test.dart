// Lo nuevo del cardio (R26) en la app completa: pausa automática, vueltas, metas, voz, bloqueo,
// fotos, sesiones a mano, tendencias, marcas y equipo.

import 'dart:convert';
import 'dart:typed_data';

import 'package:asistente_deportivo/app/gear_providers.dart';
import 'package:asistente_deportivo/core/cardio/coach.dart';
import 'package:asistente_deportivo/core/cardio/gear.dart';
import 'package:asistente_deportivo/core/cardio/route_plan.dart';
import 'package:asistente_deportivo/features/cardio/cardio_home_page.dart' show ActivityTile;
import 'package:asistente_deportivo/features/cardio/route_photos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderContainer;
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

/// Reloj de la grabación, que la prueba adelanta.
class _Clock {
  DateTime now = DateTime.now();

  void forward(int seconds) => now = now.add(Duration(seconds: seconds));
}

/// Un píxel.
final _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

void main() {
  late _Clock clock;
  late FakeLocation gps;
  late FakeDevice phone;
  var meters = 0.0;

  setUp(() {
    clock = _Clock();
    gps = FakeLocation();
    phone = FakeDevice();
    meters = 0;
  });

  Future<ProviderContainer> boot(WidgetTester tester, {bool withSampleData = false}) => bootApp(
        tester,
        location: gps,
        device: phone,
        withSampleData: withSampleData,
        overrides: [
          recordingClockProvider.overrideWithValue(() => clock.now),
          routeCameraProvider.overrideWithValue(() async => _png),
        ],
      );

  /// `seconds` segundos a `speed` m/s hacia el norte.
  Future<void> move(WidgetTester tester, int seconds, {double speed = 3}) async {
    for (var s = 0; s < seconds; s++) {
      clock.forward(1);
      meters += speed;
      gps.emit(GeoPoint(latitude: -33.45 + meters / 111195, longitude: -70.66, at: clock.now, altitude: 550, accuracy: 5, speed: speed));
    }
    await tester.pump();
  }

  /// Empieza a grabar. Sin `runAsync`: el segundero debe seguir el reloj de la prueba.
  Future<void> begin(WidgetTester tester, ProviderContainer c, Discipline d, {RoutePlan? plan}) async {
    c.read(recordingProvider.notifier).start(d, plan: plan).ignore();
    await settle(tester);
    expect(c.read(recordingProvider)?.tracking, isTrue);
  }

  /// Apaga el segundero: una prueba no puede terminar con un cronómetro andando.
  Future<void> end(WidgetTester tester, ProviderContainer c) async {
    c.read(recordingProvider.notifier).discard().ignore();
    await settle(tester);
  }

  Recording rec(ProviderContainer c) => c.read(recordingProvider)!.recording;

  testWidgets('se pausa sola al detenerse, sin contar ese tiempo, y sigue al moverse', (tester) async {
    final container = await boot(tester);
    await begin(tester, container, Discipline.running);
    await go(tester, container, '/cardio/grabar');
    await move(tester, 60);
    await move(tester, 7, speed: 0);
    expect(rec(container).paused, isFalse, reason: 'todavía puede ser un semáforo');
    await move(tester, 20, speed: 0);
    expect((rec(container).paused, rec(container).autoPaused), (true, true));
    expect(rec(container).activeMs(clock.now.millisecondsSinceEpoch) ~/ 1000, closeTo(60, 1));
    await settle(tester);
    expect(find.text('EN PAUSA · SIGUE SOLA AL MOVERTE'), findsOneWidget);

    await move(tester, 30);
    expect(rec(container).paused, isFalse);
    expect(rec(container).metrics.distanceM, closeTo(270, 8), reason: 'los metros del arranque también cuentan');
    expect(rec(container).activeMs(clock.now.millisecondsSinceEpoch) ~/ 1000, closeTo(90, 2));
    await end(tester, container);
  });

  testWidgets('sin GPS que avise, el reloj también la pausa; y se puede apagar', (tester) async {
    final container = await boot(tester);
    await begin(tester, container, Discipline.running);
    await move(tester, 30);
    await move(tester, 1, speed: 0);
    clock.forward(30);
    await tester.pump(const Duration(seconds: 1));
    expect(rec(container).autoPaused, isTrue);

    container.read(recordingProvider.notifier).resume();
    container.read(autoPauseProvider(Discipline.running).notifier).set(false);
    await move(tester, 60, speed: 0);
    expect(rec(container).paused, isFalse);
    // En el cerro viene apagada.
    expect(container.read(autoPauseProvider(Discipline.trekking)), isFalse);
    await end(tester, container);
  });

  testWidgets('una pausa puesta a mano no se quita sola', (tester) async {
    final container = await boot(tester);
    await begin(tester, container, Discipline.running);
    await move(tester, 20);
    container.read(recordingProvider.notifier).pause();
    await move(tester, 60);
    expect(rec(container).paused, isTrue);
    expect(rec(container).metrics.distanceM, lessThan(65));
    await end(tester, container);
  });

  testWidgets('marca vueltas, las dice y quedan en el detalle', (tester) async {
    final container = await boot(tester);
    container.read(voicePrefsProvider.notifier).set(const VoicePrefs(enabled: true));
    await begin(tester, container, Discipline.running);
    await go(tester, container, '/cardio/grabar');
    await move(tester, 100);
    await tester.tap(find.bySemanticsLabel('Marcar una vuelta'));
    await settle(tester);
    expect(find.textContaining('Vuelta 1: 1:40'), findsOneWidget);
    expect(phone.spoken.last, 'Vuelta 1: 1 minuto 40 segundos, 300 metros.');
    await move(tester, 50, speed: 4);
    await tester.runAsync(() => container.read(recordingProvider.notifier).save(title: 'Con vueltas'));
    await settle(tester);
    final saved = container.read(cardioActivitiesProvider).value!.single;
    expect([for (final l in saved.laps) l.seconds], [100, 50]);
    await go(tester, container, '/cardio/historial/${saved.id}');
    await tester.scrollUntilVisible(find.text('Vuelta 2'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Vuelta 1'), findsOneWidget);
  });

  testWidgets('la voz dice cada kilómetro y la meta cumplida', (tester) async {
    final container = await boot(tester);
    container.read(voicePrefsProvider.notifier).set(const VoicePrefs(enabled: true));
    await begin(tester, container, Discipline.running, plan: const RoutePlan.distance(1500));
    await move(tester, 340);
    expect(phone.spoken, [startsWith('1 kilómetro. Tiempo, 5 minutos 35 segundos.')]);
    expect(phone.spoken.single, endsWith('Te quedan 500 metros.'));
    await move(tester, 170);
    expect(phone.spoken, contains('Meta cumplida: 1,5 kilómetros.'));
    expect(rec(container).goalDone, isTrue);
    await end(tester, container);
  });

  testWidgets('con la voz apagada no dice nada', (tester) async {
    final container = await boot(tester);
    await begin(tester, container, Discipline.running);
    await move(tester, 400);
    expect(phone.spoken, isEmpty);
    await end(tester, container);
  });

  testWidgets('los intervalos avanzan solos y se pueden saltar', (tester) async {
    final container = await boot(tester);
    container.read(voicePrefsProvider.notifier).set(const VoicePrefs(enabled: true, everyM: null));
    const plan = RoutePlan.intervals(reps: 2, work: StepTarget.meters(300), rest: StepTarget.seconds(60), warmup: StepTarget.seconds(120));
    await begin(tester, container, Discipline.running, plan: plan);
    await go(tester, container, '/cardio/grabar');
    expect(find.text('Calentamiento'), findsOneWidget);
    expect(find.text('Después: Esfuerzo 1 de 2, 300 m'), findsOneWidget);
    await move(tester, 121);
    await settle(tester);
    expect(find.text('Esfuerzo 1 de 2'), findsOneWidget);
    await move(tester, 102, speed: 3);
    expect(phone.spoken, ['Calentamiento: 2 minutos.', 'Esfuerzo 1 de 2: 300 metros.', 'Descanso: 1 minuto.']);
    // Saltarse el descanso.
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Pasar al siguiente paso'));
    await settle(tester);
    expect(find.text('Esfuerzo 2 de 2'), findsOneWidget);
    expect(find.text('Es el último paso'), findsOneWidget);
    await move(tester, 105);
    expect(phone.spoken.last, 'Terminaste los intervalos.');
    await tester.runAsync(() => container.read(recordingProvider.notifier).save());
    expect([for (final l in container.read(cardioActivitiesProvider).value!.single.laps) l.kind].take(4), [LapKind.warmup, LapKind.work, LapKind.rest, LapKind.work]);
  });

  testWidgets('se elige la meta en la portada, vale para una salida y queda para repetirla', (tester) async {
    final container = await boot(tester);
    await go(tester, container, '/cardio');
    await tap(tester, find.bySemanticsLabel('Meta: Sin meta'));
    await tap(tester, find.text('10 km'));
    await tap(tester, find.text('Usar esta meta'));
    expect(find.bySemanticsLabel('Meta: 10 km'), findsOneWidget);
    await tap(tester, find.bySemanticsLabel(RegExp('^Iniciar')));
    expect(rec(container).plan, const RoutePlan.distance(10000));
    expect(find.text('Falta 10 km'), findsOneWidget);
    expect(container.read(nextPlanProvider(Discipline.running)), isNull);
    expect(container.read(nextPlanProvider(Discipline.running).notifier).last, const RoutePlan.distance(10000));
    await end(tester, container);
  });

  testWidgets('bloqueada no responde a los toques; se desbloquea manteniendo apretado', (tester) async {
    final container = await boot(tester);
    await begin(tester, container, Discipline.running);
    await go(tester, container, '/cardio/grabar');
    await move(tester, 10);
    await tester.tap(find.bySemanticsLabel('Bloquear los toques'));
    await settle(tester);
    expect(find.text('Mantén apretado para desbloquear'), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.byIcon(Icons.pause)));
    await tester.pump();
    expect(rec(container).paused, isFalse);
    // Un toque corto no la desbloquea.
    await tester.tap(find.text('Mantén apretado para desbloquear'));
    await settle(tester);
    expect(find.text('Mantén apretado para desbloquear'), findsOneWidget);
    final hold = await tester.startGesture(tester.getCenter(find.text('Mantén apretado para desbloquear')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
    await hold.up();
    await settle(tester);
    expect(find.text('Mantén apretado para desbloquear'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Pausar'));
    await tester.pump();
    expect(rec(container).paused, isTrue);
    await end(tester, container);
  });

  testWidgets('las fotos quedan en su lugar de la ruta y se borran con ella', (tester) async {
    final container = await boot(tester);
    await begin(tester, container, Discipline.running);
    await go(tester, container, '/cardio/grabar');
    await move(tester, 100);
    await tester.tap(find.byTooltip('Sacar una foto'));
    await settle(tester);
    await move(tester, 100);
    await tester.runAsync(() => container.read(recordingProvider.notifier).save(title: 'Con foto'));
    await settle(tester);
    final id = container.read(cardioActivitiesProvider).value!.single.id;
    final store = container.read(routePhotoStoreProvider)!;
    expect((await store.list(id)).single.atS, 100);
    await go(tester, container, '/cardio/historial/$id');
    await tester.scrollUntilVisible(find.text('Fotos de la ruta'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.bySemanticsLabel('Foto a los 0,3 km'), findsWidgets);
    await tester.runAsync(() => container.read(cardioActivitiesProvider.notifier).remove(id));
    expect(await store.list(id), isEmpty);
  });

  testWidgets('descartar una grabación borra sus fotos', (tester) async {
    final container = await boot(tester);
    final ctrl = container.read(recordingProvider.notifier);
    await begin(tester, container, Discipline.running);
    final id = rec(container).id;
    await tester.runAsync(() => ctrl.addPhoto(Uint8List.fromList(_png)));
    expect(await container.read(routePhotoStoreProvider)!.list(id), hasLength(1));
    await tester.runAsync(ctrl.discard);
    expect(await container.read(routePhotoStoreProvider)!.list(id), isEmpty);
  });

  testWidgets('una sesión a mano cuenta en la carga, la racha y la meta del día', (tester) async {
    final container = await boot(tester);
    await tester.runAsync(() => container.read(nutritionActionsProvider).saveWeight(WeightEntry(date: todayKey(), kg: 70)));
    await go(tester, container, '/cardio');
    await tap(tester, find.text('Anotar sin GPS'));
    await tap(tester, find.text('Otro'));
    await tap(tester, find.text('Natación'));
    await tap(tester, find.text('Guardar sesión'));
    expect(find.text('Indica cuántos minutos duró.'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Minutos'), '40');
    await tester.pump();
    await tap(tester, find.text('Guardar sesión'));
    expect(find.text('Elige un valor para calcular tu carga.'), findsOneWidget);
    // La página baja sola hasta lo que falta.
    expect(tester.getRect(find.bySemanticsLabel(RegExp('^Esfuerzo 10'))).bottom, lessThan(tester.getRect(find.text('Guardar sesión')).top));
    await tap(tester, find.bySemanticsLabel(RegExp('^Esfuerzo 6')));
    // Natación con esfuerzo 6: 7,8 MET; sobre el reposo, 6,8 × 70 × 40/60 = 317.
    expect(find.text('Carga: 240. Tu meta de ese día sube 317 kcal.'), findsOneWidget);
    await tap(tester, find.text('Guardar sesión'));
    final saved = container.read(cardioActivitiesProvider).value!.single;
    expect((saved.manual, saved.sport, saved.stats.durationS, saved.syncState), (true, OtherSport.swimming, 2400, SyncState.synced));
    expect(find.text('Natación · Anotada a mano'), findsOneWidget);
    // Pasada la medianoche, una sesión que termina ahora empezó ayer.
    expect(container.read(streakProvider).value!.activeToday, saved.date == todayKey());
    expect(container.read(routeBonusKcalProvider(saved.date)), 317);
  });

  testWidgets('una sesión a mano se puede corregir, y avisa si la velocidad no cuadra', (tester) async {
    final container = await boot(tester);
    final start = DateTime.now().subtract(const Duration(hours: 3)).millisecondsSinceEpoch;
    await tester.runAsync(() => container.read(cardioActivitiesProvider.notifier).add(manualActivity(id: 'm1', discipline: Discipline.running, startedAt: start, seconds: 3000, km: 10, rpe: 7, title: 'Trotadora', now: start + 1)));
    await go(tester, container, '/cardio/historial/m1');
    await tap(tester, find.byTooltip('Opciones'));
    await tester.tap(find.text('Editar la sesión').last);
    await settle(tester);
    // Al tocar una cifra queda seleccionada, para escribir encima; con otro toque se pone el cursor.
    final minutes = find.widgetWithText(TextField, '50');
    TextSelection selection() => tester.widget<TextField>(minutes).controller!.selection;
    await tap(tester, minutes);
    expect(selection(), const TextSelection(baseOffset: 0, extentOffset: 2));
    await tap(tester, minutes);
    expect(selection().isCollapsed, isTrue);
    await tester.enterText(find.widgetWithText(TextField, '10'), '100');
    await tester.pump();
    await tap(tester, find.text('Guardar sesión'));
    expect(find.textContaining('irías a 120 km/h'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, '100'), '9');
    await tester.pump();
    await tap(tester, find.text('Guardar sesión'));
    final saved = container.read(cardioActivitiesProvider).value!.single;
    expect((saved.id, saved.stats.distanceM, saved.startedAt, saved.rpe), ('m1', 9000, start, 7));
  });

  testWidgets('el historial filtra por disciplina y compara semanas y meses', (tester) async {
    final container = await boot(tester, withSampleData: true);
    await go(tester, container, '/cardio/historial');
    expect(find.text('Semanas'), findsOneWidget);
    final all = container.read(cardioActivitiesProvider).value!;
    await tap(tester, find.text('Trekking').first);
    final only = all.where((a) => a.discipline == Discipline.trekking).length;
    expect(find.byType(ActivityTile), findsNWidgets(only));
    await tap(tester, find.text('Meses'));
    await tap(tester, find.text('Tiempo'));
    expect(find.textContaining(' de 20'), findsWidgets);
    await tap(tester, find.text('Mejores marcas'));
    expect(find.text('5 km'), findsOneWidget);
  });

  testWidgets('las rutas guardadas antes reciben sus mejores tiempos sin volver a respaldarse', (tester) async {
    final container = await boot(tester, withSampleData: true);
    final runs = container.read(cardioActivitiesProvider).value!.where((a) => a.discipline == Discipline.running);
    expect(runs.every((a) => a.efforts != null), isTrue);
    expect(runs.first.efforts!.keys, containsAll([1000, 5000]));
    expect(runs.every((a) => a.syncState == SyncState.synced), isTrue);
  });

  testWidgets('el equipo suma kilómetros, se propone al guardar y se puede borrar', (tester) async {
    final container = await boot(tester);
    await go(tester, container, '/cardio/equipo');
    await tap(tester, find.text('Agregar'));
    await tester.enterText(find.widgetWithText(TextField, 'Nombre'), 'Azules');
    await tester.enterText(find.widgetWithText(TextField, 'Kilómetros que ya tiene'), '99,8');
    await tester.enterText(find.widgetWithText(TextField, 'Avisar desde (km)'), '100');
    await tester.pump();
    await tap(tester, find.text('Guardar'));
    expect(find.text('Azules'), findsOneWidget);
    final gear = container.read(gearProvider).items.single;
    expect((gear.discipline, gear.startKm, gear.limitKm), (Discipline.running, 99.8, 100));

    await begin(tester, container, Discipline.running);
    await move(tester, 200);
    await tester.runAsync(() => container.read(recordingProvider.notifier).stop());
    await go(tester, container, '/cardio/guardar');
    expect(find.text('¿Con qué saliste?'), findsOneWidget);
    await tap(tester, find.text('Guardar'));
    expect(find.text('Azules ya pasó los kilómetros que pusiste'), findsOneWidget);
    final saved = container.read(cardioActivitiesProvider).value!.single;
    expect(saved.gearId, gear.id);
    expect(container.read(gearKmProvider)[gear.id], closeTo(100.4, 0.05));

    await tester.runAsync(() => container.read(gearActionsProvider).remove(gear.id));
    await settle(tester);
    expect(container.read(cardioActivitiesProvider).value!.single.gearId, isNull);
    expect(container.read(gearProvider).items, isEmpty);
  });

  test('GearList vacío no propone nada', () => expect(const GearList().suggested(Discipline.running), isNull));
}
