/// Arranca la app completa con el backend en memoria para las pruebas de pantallas, y
/// las piezas simuladas que comparten (avisos, GPS, Apple Salud).
///
/// Exporta lo que usan esas pruebas, para que cada archivo importe solo este.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asistente_deportivo/app/app.dart';
import 'package:asistente_deportivo/app/cardio_providers.dart';
import 'package:asistente_deportivo/app/failures.dart';
import 'package:asistente_deportivo/app/progress_providers.dart';
import 'package:asistente_deportivo/app/providers.dart';
import 'package:asistente_deportivo/app/router.dart';
import 'package:asistente_deportivo/core/activity/models.dart';
import 'package:asistente_deportivo/core/activity/reminders.dart';
import 'package:asistente_deportivo/core/cardio/fueling.dart';
import 'package:asistente_deportivo/core/common/date.dart';
import 'package:asistente_deportivo/core/nutrition/models.dart';
import 'package:asistente_deportivo/core/nutrition/seed.dart';
import 'package:asistente_deportivo/core/progress/period.dart';
import 'package:asistente_deportivo/core/suggestions/readiness.dart';
import 'package:asistente_deportivo/data/local/local_store.dart';
import 'package:asistente_deportivo/data/memory/memory_backend.dart';
import 'package:asistente_deportivo/data/repositories.dart' show LookupRepository;
import 'package:asistente_deportivo/features/ai/photo_picker.dart';
import 'package:asistente_deportivo/l10n/l10n.dart';
import 'package:asistente_deportivo/platform/capability.dart';
import 'package:asistente_deportivo/platform/device/device_service.dart';
import 'package:asistente_deportivo/platform/health/health_service.dart';
import 'package:asistente_deportivo/platform/location/location_service.dart';
import 'package:asistente_deportivo/platform/notifications/notification_service.dart';
import 'package:asistente_deportivo/platform/platform_providers.dart';

export 'package:asistente_deportivo/app/app.dart';
export 'package:asistente_deportivo/app/cardio_providers.dart';
export 'package:asistente_deportivo/app/providers.dart';
export 'package:asistente_deportivo/app/failures.dart';
export 'package:asistente_deportivo/app/router.dart';
export 'package:asistente_deportivo/app/theme.dart';
export 'package:asistente_deportivo/app/sim_providers.dart';
export 'package:asistente_deportivo/core/activity/models.dart';
export 'package:asistente_deportivo/core/activity/reminders.dart';
export 'package:asistente_deportivo/core/body/energy.dart';
export 'package:asistente_deportivo/core/body/progress.dart';
export 'package:asistente_deportivo/core/cardio/activity.dart';
export 'package:asistente_deportivo/core/cardio/fueling.dart';
export 'package:asistente_deportivo/core/common/date.dart';
export 'package:asistente_deportivo/core/common/numbers.dart';
export 'package:asistente_deportivo/core/common/units.dart';
export 'package:asistente_deportivo/core/nutrition/models.dart';
export 'package:asistente_deportivo/core/nutrition/goals.dart';
export 'package:asistente_deportivo/core/nutrition/seed.dart';
export 'package:asistente_deportivo/core/strength/models.dart';
export 'package:asistente_deportivo/core/strength/session.dart';
export 'package:asistente_deportivo/core/suggestions/profile.dart';
export 'package:asistente_deportivo/core/suggestions/reason.dart';
export 'package:asistente_deportivo/data/local/local_store.dart';
export 'package:asistente_deportivo/data/memory/memory_backend.dart';
export 'package:asistente_deportivo/data/simulated/sim_data.dart';
export 'package:asistente_deportivo/features/ai/photo_picker.dart';
export 'package:asistente_deportivo/l10n/l10n.dart';
export 'package:asistente_deportivo/platform/capability.dart';
export 'package:asistente_deportivo/platform/device/device_service.dart';
export 'package:asistente_deportivo/platform/health/health_service.dart';
export 'package:asistente_deportivo/platform/location/location_service.dart';
export 'package:asistente_deportivo/platform/notifications/notification_service.dart';
export 'package:asistente_deportivo/platform/platform_providers.dart';
export 'package:asistente_deportivo/ui/format.dart';

/// Registra lo que se programaría y permite simular el toque de un aviso.
class FakeNotifications implements NotificationService {
  List<PlannedReminder> scheduled = const [];
  final _taps = StreamController<String>.broadcast();

  void tap(String route) => _taps.add(route);

  @override
  Future<CapabilityStatus> status() async => CapabilityStatus.granted;

  @override
  Future<CapabilityStatus> requestPermission() async => CapabilityStatus.granted;

  @override
  Future<void> replaceAll(List<PlannedReminder> reminders) async => scheduled = reminders;

  @override
  Future<void> scheduleRestEnd(DateTime? at) async {}

  List<FuelNotice> fuel = const [];
  final pendingFuel = <FuelAction>[];

  @override
  Future<void> scheduleFuel(List<FuelNotice> notices) async => fuel = notices;

  @override
  Future<List<FuelAction>> drainFuelActions() async {
    final out = [...pendingFuel];
    pendingFuel.clear();
    return out;
  }

  @override
  Future<String?> launchRoute() async => null;

  @override
  Stream<String> get taps => _taps.stream;
}

/// GPS simulado: las pruebas empujan los puntos.
class FakeLocation implements LocationService {
  // Cada punto llega al momento: así la prueba puede adelantar el reloj entre uno y otro.
  final _points = StreamController<GeoPoint>.broadcast(sync: true);

  /// `background` de cada vez que se pidió el GPS.
  final background = <bool>[];

  void emit(GeoPoint p) => _points.add(p);

  bool get listening => _points.hasListener;

  @override
  Future<CapabilityStatus> status() async => CapabilityStatus.granted;

  @override
  Future<CapabilityStatus> requestAccess({bool background = false}) async => CapabilityStatus.granted;

  @override
  Future<GeoPoint?> current() async => null;

  @override
  Stream<GeoPoint> track({double distanceFilterMeters = 5, bool background = false}) {
    this.background.add(background);
    return _points.stream;
  }
}

/// Face ID, voz y cámara simulados.
class FakeDevice implements DeviceService {
  FakeDevice({this.passcode = true, this.photo});

  /// El teléfono tiene código.
  bool passcode;

  /// Lo que responde la persona cuando se le pide Face ID.
  bool accepts = true;

  /// La foto que "saca" la cámara; null = no hay cámara.
  Uint8List? photo;

  /// Veces que se pidió Face ID, frases dichas y qué se mostró sobre la cámara.
  int asked = 0;
  final spoken = <String>[];
  final guides = <({bool guide, bool ghost})>[];

  @override
  bool get picksFiles => false;

  @override
  Future<String?> pickTextFile() async => null;

  @override
  Future<bool> canAuthenticate() async => passcode;

  @override
  Future<bool> authenticate(String reason) async {
    asked++;
    return accepts;
  }

  @override
  Future<void> speak(String text, {required String language}) async => spoken.add(text);

  @override
  Future<void> stopSpeaking() async {}

  @override
  Future<bool> hasCamera() async => photo != null;

  @override
  Future<Uint8List?> posePhoto({required Uint8List guide, Uint8List? ghost, required Map<String, String> labels}) async {
    guides.add((guide: guide.isNotEmpty, ghost: ghost != null));
    return photo;
  }
}

/// Apple Salud con pasos fijos: 1000 × (día del mes) y 100 × hora.
class StepsHealth implements HealthService {
  StepsHealth({this.nights = const []});

  /// Horas dormidas, de la última noche hacia atrás.
  final List<double> nights;

  @override
  Future<List<SleepSpan>> sleep({required DateTime from, required DateTime to}) async => [
        for (final (i, h) in nights.indexed)
          () {
            final end = DateTime(to.year, to.month, to.day - i, 7);
            return SleepSpan(start: end.subtract(Duration(minutes: (h * 60).round())), end: end);
          }(),
      ];

  @override
  String get providerName => 'Apple Salud';

  @override
  Future<CapabilityStatus> status() async => CapabilityStatus.granted;

  @override
  Future<CapabilityStatus> requestAccess(Set<HealthMetric> metrics) async => CapabilityStatus.granted;

  @override
  Future<List<DailySteps>> dailySteps({required String from, required String to}) async => [
        for (var d = from; d.compareTo(to) <= 0; d = addDays(d, 1)) DailySteps(date: d, steps: 1000 * fromDateKey(d).day, source: DataSource.appleHealth),
      ];

  @override
  Future<List<HourlySteps>> hourlySteps(String date) async => [for (var h = 0; h < 24; h++) HourlySteps(hour: h, steps: h == 18 ? 2500 : 100)];

  @override
  Future<List<HeartRateSample>> heartRate({required DateTime from, required DateTime to}) async => const [];

  @override
  Future<List<ActivitySession>> sessions({required DateTime from, required DateTime to}) async => const [];
}

Future<ProviderContainer> bootApp(
  WidgetTester tester, {
  bool signedIn = true,
  bool withSampleData = true,

  /// La cuenta ya aceptó los términos.
  bool consented = true,

  /// Semanas de historial de ejemplo (ver `demo_history.dart`).
  int historyWeeks = 0,

  /// Idiomas del iPhone.
  List<Locale> locales = const [Locale('es', 'CL')],
  NotificationService? notifications,
  LocationService? location,
  Uint8List? photo,
  HealthService? health,
  List<Food> Function(List<Food> seed)? editFoods,
  LookupRepository? lookup,
  DeviceService? device,

  /// Deja el aviso de resumen listo, que sale según la fecha en que corren las pruebas.
  bool recapNotice = false,
  List<Override> overrides = const [],
}) async {
  // Una lectura que quedó a medias en la prueba anterior no terminaría nunca en esta.
  rootBundle.clear();
  tester.platformDispatcher.localesTestValue = locales;
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  addTearDown(() => useLanguage(AppLanguage.es));
  SharedPreferences.setMockInitialValues({
    if (!recapNotice) 'resumenes-vistos': [for (final k in PeriodKind.values) recapId(Period.of(k, todayKey()).previous)],
  });
  final prefs = await SharedPreferences.getInstance();
  final seed = seedFoodsFromJson(jsonDecode(File('assets/data/foods.seed.json').readAsStringSync()) as Map<String, dynamic>, demoUser.uid);
  final container = ProviderContainer(observers: [failedProviders], retry: retryQuickly, overrides: [
    backendProvider.overrideWithValue(memoryBackend(seedFoods: editFoods?.call(seed) ?? seed, lookup: lookup ?? OfflineLookupRepository(), signedIn: signedIn, withSampleData: withSampleData, consented: consented, historyWeeks: historyWeeks)),
    localStoreProvider.overrideWithValue(LocalStore(prefs)),
    seedFoodsProvider.overrideWith((ref) async => seed),
    if (notifications != null) notificationServiceProvider.overrideWithValue(notifications),
    if (location != null) locationServiceProvider.overrideWithValue(location),
    // Sin cámara en las pruebas: la "foto" llega directo.
    photoSourceProvider.overrideWithValue((context, {required title}) async => photo),
    if (health != null) healthServiceProvider.overrideWithValue(health),
    if (device != null) deviceServiceProvider.overrideWithValue(device),
    // Sin teselas del mapa: las pruebas no usan la red.
    mapTilesProvider.overrideWithValue(false),
    ...overrides,
  ]);
  addTearDown(container.dispose);
  // iPhone 15/16 (390 × 844 pt).
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  // El catálogo de ejercicios se lee de los assets (E/S real, fuera del reloj simulado).
  await tester.runAsync(() => container.read(exerciseCatalogProvider.future));
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AsistenteApp()));
  await settle(tester);
  return container;
}

/// Avanza el reloj sin esperar a que terminen los cronómetros (que nunca terminan).
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 400));
  }
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  // Al centro de la pantalla: arriba y abajo hay barras translúcidas con el contenido por debajo.
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
}

/// Elige la comida en que se anota, en Registrar.
Future<void> pickMeal(WidgetTester tester, String meal) async {
  await tap(tester, find.byTooltip(RegExp('^Se anota en ')));
  await tester.tap(find.text(meal).last);
  await settle(tester);
}

Future<void> go(WidgetTester tester, ProviderContainer container, String location) async {
  container.read(routerProvider).go(location);
  await settle(tester);
}

/// Lista de comida de las pruebas: los cuatro alimentos están en el catálogo base.
const foodList = 'Arroz 100g\n1 Tomate mediano\nHuevos x3\nAtún 150g';

/// Escribe la lista en Registrar y la analiza.
Future<void> analyze(WidgetTester tester, [String text = foodList]) async {
  // La lista es una segunda forma de registrar: se abre desde la búsqueda.
  if (find.text('Analizar').evaluate().isEmpty) await tap(tester, find.widgetWithText(ActionChip, 'Lista'));
  await tester.enterText(find.byType(TextField).first, text);
  await settle(tester);
  await tap(tester, find.text('Analizar'));
}
