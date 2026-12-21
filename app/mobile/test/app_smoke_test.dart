// Prueba de humo: arranca la app completa con el backend en memoria y recorre
// todas las pantallas. Falla si alguna lanza una excepción o se desborda
// (overflow) en un ancho de iPhone.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:asistente_deportivo/app/app.dart';
import 'package:asistente_deportivo/app/providers.dart';
import 'package:asistente_deportivo/app/router.dart';
import 'package:asistente_deportivo/app/sim_providers.dart';
import 'package:asistente_deportivo/data/simulated/sim_data.dart';
import 'package:asistente_deportivo/core/body/progress.dart';
import 'package:asistente_deportivo/core/cardio/fueling.dart';
import 'package:asistente_deportivo/core/body/energy.dart';
import 'package:asistente_deportivo/core/common/date.dart';
import 'package:asistente_deportivo/core/nutrition/models.dart';
import 'package:asistente_deportivo/core/nutrition/score.dart';
import 'package:asistente_deportivo/core/nutrition/seed.dart';
import 'package:asistente_deportivo/core/strength/models.dart';
import 'package:asistente_deportivo/core/suggestions/profile.dart';
import 'package:asistente_deportivo/features/ai/photo_picker.dart';
import 'package:asistente_deportivo/core/suggestions/reason.dart';
import 'package:asistente_deportivo/core/strength/session.dart';
import 'package:asistente_deportivo/core/common/units.dart';
import 'package:asistente_deportivo/core/common/numbers.dart';
import 'package:asistente_deportivo/app/cardio_providers.dart';
import 'package:asistente_deportivo/core/activity/models.dart';
import 'package:asistente_deportivo/core/activity/reminders.dart';
import 'package:asistente_deportivo/core/cardio/activity.dart';
import 'package:asistente_deportivo/platform/location/location_service.dart';
import 'package:asistente_deportivo/data/local/local_store.dart';
import 'package:asistente_deportivo/platform/capability.dart';
import 'package:asistente_deportivo/platform/health/health_service.dart';
import 'package:asistente_deportivo/platform/notifications/notification_service.dart';
import 'package:asistente_deportivo/platform/platform_providers.dart';
import 'package:asistente_deportivo/ui/format.dart';
import 'package:asistente_deportivo/data/memory/memory_backend.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Registra lo que se programaría y permite simular el toque de un aviso.
class _FakeNotifications implements NotificationService {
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
class _FakeLocation implements LocationService {
  final _points = StreamController<GeoPoint>.broadcast();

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

/// Apple Salud con pasos fijos: 1000 × (día del mes) y 100 × hora.
class _StepsHealth implements HealthService {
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

Future<ProviderContainer> _boot(
  WidgetTester tester, {
  bool signedIn = true,
  bool withSampleData = true,
  NotificationService? notifications,
  LocationService? location,
  Uint8List? photo,
  HealthService? health,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final seed = seedFoodsFromJson(jsonDecode(File('assets/data/foods.seed.json').readAsStringSync()) as Map<String, dynamic>, demoUser.uid);
  final container = ProviderContainer(overrides: [
    backendProvider.overrideWithValue(memoryBackend(seedFoods: seed, lookup: OfflineLookupRepository(), signedIn: signedIn, withSampleData: withSampleData)),
    localStoreProvider.overrideWithValue(LocalStore(prefs)),
    if (notifications != null) notificationServiceProvider.overrideWithValue(notifications),
    if (location != null) locationServiceProvider.overrideWithValue(location),
    // Sin cámara en las pruebas: la "foto" llega directo.
    photoSourceProvider.overrideWithValue((context, {required title}) async => photo),
    if (health != null) healthServiceProvider.overrideWithValue(health),
    // Sin teselas del mapa: las pruebas no usan la red.
    mapTilesProvider.overrideWithValue(false),
  ]);
  addTearDown(container.dispose);
  // iPhone 15/16 (390 × 844 pt).
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  // El catálogo de ejercicios se lee de los assets (E/S real, fuera del reloj simulado).
  await tester.runAsync(() => container.read(exerciseCatalogProvider.future));
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AsistenteApp()));
  await _settle(tester);
  return container;
}

/// Avanza el reloj sin esperar a que terminen los cronómetros (que nunca terminan).
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 400));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  // Al centro de la pantalla: arriba y abajo hay barras translúcidas con el contenido por debajo.
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pump();
  await tester.tap(finder);
  await _settle(tester);
}

Future<void> _go(WidgetTester tester, ProviderContainer container, String location) async {
  container.read(routerProvider).go(location);
  await _settle(tester);
}

void main() {
  testWidgets('sin sesión muestra el ingreso y entra en modo demostración', (tester) async {
    await _boot(tester, signedIn: false);
    expect(find.text('Entrar en modo demostración'), findsOneWidget);
    await _tap(tester, find.text('Entrar en modo demostración'));
    expect(find.text('PUNTAJE'), findsOneWidget);
  });

  testWidgets('registra la lista de ejemplo y la ve en el diario', (tester) async {
    final container = await _boot(tester);
    expect(find.text('Sin registros este día'), findsOneWidget);

    await _go(tester, container, '/registrar');
    await _tap(tester, find.text('Analizar'));
    expect(find.text('Arroz blanco cocido'), findsOneWidget);
    expect(find.textContaining('4 ok · 0 revisar · 0 faltan'), findsOneWidget);

    await _tap(tester, find.text('Guardar'));
    expect(find.text('PUNTAJE'), findsOneWidget);
    expect(find.text('Arroz blanco cocido'), findsOneWidget);
    expect(find.text('Sin registros este día'), findsNothing);
  });

  testWidgets('recorre nutrición, fuerza, cardio y ajustes', (tester) async {
    final container = await _boot(tester);
    final screens = {
      '/alimentos': 'Arroz blanco cocido',
      '/recetas': 'Aún no tienes recetas',
      '/recetas/nueva': 'Nueva receta',
      '/progreso': 'Registrar peso',
      '/objetivos': 'Objetivos diarios',
      '/fuerza': 'Rutina de pecho',
      '/fuerza/rutinas/demo-pecho': 'Editar rutina',
      '/fuerza/historial': 'Historial',
      '/fuerza/historial/demo-w2': 'Tus avances',
      '/fuerza/progreso': 'Constancia',
      '/fuerza/ejercicios': 'Ejercicios',
      '/fuerza/ejercicios/Barbell_Bench_Press_-_Medium_Grip': 'Press de banca con barra',
      '/cardio': 'INICIAR',
      '/cardio/historial': 'Carrera de la mañana',
      '/cardio/historial/demo-running-1': 'Parciales por kilómetro',
      '/cardio/historial/demo-trekking-6/exportar': 'Imagen para historias',
      '/ajustes': 'Integraciones del sistema',
      '/actividad': '12 días seguidos',
      '/perfil': 'Gasto calórico estimado',
      '/notificaciones': 'Racha en riesgo',
      '/fuerza/programas': 'Sugeridos para ti',
    };
    for (final MapEntry(key: location, value: text) in screens.entries) {
      await _go(tester, container, location);
      expect(find.textContaining(text), findsWidgets, reason: location);
    }
  });

  testWidgets('la tarjeta de pasos abre el detalle: por hora, periodos, estadísticas y meta', (tester) async {
    final container = await _boot(tester, health: _StepsHealth());
    await _go(tester, container, '/');
    await _tap(tester, find.text('pasos hoy'));
    expect(find.text('Por hora'), findsOneWidget);
    expect(find.textContaining('Más activo entre las 18:00 y las 19:00'), findsOneWidget);
    expect(find.text('Promedio diario'), findsOneWidget);
    expect(find.text('Días con la meta'), findsOneWidget);
    await _tap(tester, find.text('30 días'));
    expect(find.text('Últimos 30 días'), findsOneWidget);
    await _tap(tester, find.text('10.000'));
    expect(container.read(stepsGoalProvider), 10000);
  });

  testWidgets('la sección de fatiga muestra la explicación del asistente y las sesiones de la semana', (tester) async {
    final container = await _boot(tester);
    await _go(tester, container, '/carga');
    await _settle(tester);
    expect(find.text('Carga y fatiga cruzada'), findsOneWidget);
    expect(find.text('Lo que dice el asistente'), findsOneWidget);
    expect(find.text('Todavía estamos conociendo tu carga'), findsOneWidget);
    expect(find.text('Sesiones de la semana'), findsOneWidget);
  });

  testWidgets('CU-07: comida con foto, revisar lo dudoso y guardar en el diario', (tester) async {
    final container = await _boot(tester, photo: Uint8List.fromList([1, 2, 3]));
    await _go(tester, container, '/ia/foto');
    await _tap(tester, find.text('Sacar o elegir una foto'));
    expect(find.text('Alimentos detectados'), findsOneWidget);
    // El aceite (confianza 45 %) se debe revisar antes de guardar.
    expect(find.text('Revisa 1 alimento para guardar'), findsOneWidget);
    await _tap(tester, find.byTooltip(RegExp('^Confirmar')));
    expect(find.text('Guardar en mi diario'), findsOneWidget);
    await _tap(tester, find.text('Guardar en mi diario'));
    final today = toDateKey(DateTime.now());
    final entries = await tester.runAsync(() => container.read(backendProvider).diary.watchDay(demoUser.uid, today).first);
    expect(entries!.where((e) => e.rawInput == 'IA: foto'), hasLength(4));
    // El arroz está en el catálogo: sus macros salen del catálogo, no del asistente.
    final rice = entries.firstWhere((e) => e.name.toLowerCase().contains('arroz'));
    expect(rice.refId.startsWith('ia:'), isFalse);
  });

  testWidgets('CU-02: la sesión contada pide elegir lo que no reconoce y se abre como entrenamiento', (tester) async {
    final container = await _boot(tester);
    await _go(tester, container, '/fuerza');
    // Contar la sesión vive en el botón + de las rutinas.
    await _tap(tester, find.byTooltip('Nueva rutina'));
    await _tap(tester, find.text('Contar mi sesión'));
    await _tap(tester, find.text('Ver un ejemplo'));
    await _tap(tester, find.text('Ordenar con el asistente'));
    expect(find.text('Falta confirmar un ejercicio'), findsOneWidget);
    expect(find.text('Elige el ejercicio que falta'), findsOneWidget);
    await _tap(tester, find.text('Elegir'));
    await tester.enterText(find.widgetWithText(TextField, 'Buscar en español o inglés…'), 'medicine ball');
    await _settle(tester);
    await _tap(tester, find.byType(ListTile).first);
    await _tap(tester, find.text('Revisar y guardar'));
    final active = container.read(activeWorkoutProvider)!;
    expect(active.exercises, hasLength(3));
    expect(active.exercises.first.sets.every((s) => s.done), isTrue);
    expect(find.text('Terminar'), findsOneWidget);
  });

  testWidgets('la foto de la etiqueta completa el formulario del alimento', (tester) async {
    final container = await _boot(tester, photo: Uint8List.fromList([1]));
    await _go(tester, container, '/alimentos');
    await _tap(tester, find.byTooltip('Nuevo alimento'));
    await _tap(tester, find.byTooltip('Leer la tabla nutricional con una foto'));
    expect(find.textContaining('Etiqueta leída por el asistente'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Yogur proteico natural'), findsOneWidget);
    expect(find.text('62'), findsOneWidget);
  });

  testWidgets('recorre las pantallas de diseño con datos simulados', (tester) async {
    final container = await _boot(tester);
    final screens = {
      '/comunidad': 'Tu muro',
      '/comunidad/buscar': 'Personas sugeridas',
      '/comunidad/buscar?q=xyz': 'No encontramos a nadie',
      '/comunidad/perfil': 'Aún no has publicado',
      '/comunidad/usuario/camila': 'Triatleta',
      '/comunidad/post/p1': 'Ejercicios',
      '/comunidad/post/p2': 'Ingredientes',
      '/comunidad/post/p3': 'Inicio y final ocultos',
      '/comunidad/post/p1/agregar': 'Creada por',
      '/comunidad/post/p1/agregar?estado=listo': 'Quedó agregada',
      '/comunidad/post/p3/agregar': 'Agregar a mi cardio',
      '/comunidad/post/p2/receta': 'Ingredientes ajustados',
      '/comunidad/post/p2/receta?estado=metas': 'Ya cumpliste tus metas',
      '/comunidad/post/p1/reportar': '¿Cuál es el motivo?',
      '/comunidad/post/p1/reportar?estado=listo': 'Gracias por avisar',
      '/comunidad/publicar?ejemplo=1': 'Son mías o tengo permiso',
      '/comunidad/publicar?ejemplo=1&tipo=ruta': 'Ocultamos el inicio',
      '/ia/fuerza': 'Ordenar con el asistente',
      '/ia/fuerza?estado=analizando': 'El asistente está ordenando',
      '/ia/fuerza?estado=revision': 'Falta confirmar un ejercicio',
      '/ia/comida': 'Estimar con el asistente',
      '/ia/comida?estado=revision': 'Alimentos detectados',
      '/ia/foto': 'Encuadra tu plato',
      '/ia/foto?estado=analizando': 'mirando tu plato',
      '/ia/foto?estado=revision': 'Revisa lo marcado',
      '/carga': 'Carga de esta semana',
      '/carga?estado=faltan': 'Faltan datos',
      '/carga/alerta': 'Baja un 10 a 20 %',
      '/metas': 'Cuándo te conviene comer',
      '/metas?dia=descanso': 'día de descanso',
      '/cardio/manual?ejemplo=1': 'Datos de la sesión',
      '/cardio/reloj': 'Conectar con Salud',
      '/cardio/reloj?estado=conectado': 'Sesiones nuevas',
      '/cardio/archivo': 'Elige tu archivo',
      '/cardio/archivo?estado=error': 'No pudimos usar este archivo',
      '/cardio/archivo?estado=resumen': 'Potencia',
      '/bienvenida/terminos': 'Antes de empezar',
      '/bienvenida/terminos?estado=cambios': 'Actualizamos los términos',
      '/bienvenida/terminos?estado=rechazo': 'Son necesarios',
      '/bienvenida/cuestionario?ejemplo=1': 'objetivo principal',
      '/bienvenida/cuestionario?paso=1&ejemplo=1': 'equipamiento',
      '/bienvenida/cuestionario?paso=2&ejemplo=1': 'Estatura',
      '/bienvenida/cuestionario?estado=falta': 'Responde todas',
      '/bienvenida/plan': 'Aceptar el plan',
      '/bienvenida/plan?estado=listo': 'Es tu plan de esta semana',
      '/ajustes/datos': 'Datos de salud',
      '/ajustes/datos/eliminar?ejemplo=1': 'Esta acción no se puede deshacer',
      '/premium': 'IVA incluido',
      '/premium?estado=activo': 'Ya tienes el plan premium',
      '/premium?estado=rechazado': 'No se pudo completar el pago',
      '/premium/suscripcion': 'Próximo cobro',
      '/premium/suscripcion?estado=cancelada': 'Premium hasta',
    };
    for (final MapEntry(key: location, value: text) in screens.entries) {
      // Otra pantalla entre medio: cambiar solo la consulta reutilizaría el estado de la anterior.
      await _go(tester, container, '/ajustes');
      await _go(tester, container, location);
      expect(find.textContaining(text), findsWidgets, reason: location);
    }
  });

  // CU-27: crear una receta. Sigue el curso normal y el alterno del capítulo 7.
  testWidgets('CU-27: crea una receta, avisa lo que falta y la deja disponible para publicar', (tester) async {
    final container = await _boot(tester);
    FilledButton save() => tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Guardar'));

    // 1-2. Abre «Mis recetas» y pulsa Nueva receta: el formulario está vacío.
    await _go(tester, container, '/recetas');
    expect(find.text('Aún no tienes recetas'), findsOneWidget);
    await _tap(tester, find.byTooltip('Nueva receta'));
    expect(find.text('Nueva receta'), findsOneWidget);
    // Curso alterno: sin nombre ni ingredientes no se puede guardar, y la aplicación dice por qué.
    expect(save().onPressed, isNull);
    expect(find.text('Para guardar, escribe un nombre y agrega al menos un ingrediente.'), findsOneWidget);

    // 3. Escribe el nombre (las porciones parten en 1).
    await tester.enterText(find.byType(TextField).first, 'Avena con leche');
    await _settle(tester);
    expect(find.text('Para guardar, agrega al menos un ingrediente.'), findsOneWidget);

    // 4-6. Agrega un ingrediente desde el catálogo.
    await _tap(tester, find.byTooltip('Agregar ingrediente'));
    await tester.enterText(find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'Buscar en el catálogo…'), 'avena');
    await _settle(tester);
    await _tap(tester, find.text('Avena en hojuelas'));
    expect(find.text('Avena en hojuelas'), findsOneWidget);
    // 7. Muestra el total y lo que aporta cada porción.
    expect(find.textContaining('Por porción'), findsOneWidget);
    expect(save().onPressed, isNotNull);
    expect(find.textContaining('Para guardar'), findsNothing);

    // Curso alterno: un ingrediente en cero gramos impide guardar.
    await tester.enterText(find.widgetWithText(TextFormField, '100'), '0');
    await _settle(tester);
    expect(save().onPressed, isNull);
    expect(find.text('Para guardar, indica los gramos de cada ingrediente.'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, '0'), '60');
    await _settle(tester);

    // 8-9. Guarda: vuelve a la lista con la receta.
    await _tap(tester, find.widgetWithText(FilledButton, 'Guardar'));
    final recipes = container.read(recipesProvider).value!;
    expect(recipes.map((r) => r.name), ['Avena con leche']);
    expect(recipes.single.ingredients.single.grams, 60);
    expect(find.text('Avena con leche'), findsOneWidget);

    // CU-09: la receta guardada se puede publicar, con sus ingredientes.
    await _go(tester, container, '/comunidad/publicar?tipo=receta');
    expect(find.text('Avena con leche'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Mi desayuno de los días de pesas');
    await _settle(tester);
    await _tap(tester, find.widgetWithText(FilledButton, 'Publicar'));
    final post = container.read(simProvider).published.single;
    expect(post.kind, SimPostKind.recipe);
    expect(post.title, 'Avena con leche');
    expect(post.ingredients.single.grams, 60);
  });

  testWidgets('CU-09: sin recetas creadas no se puede publicar una receta', (tester) async {
    final container = await _boot(tester);
    await _go(tester, container, '/comunidad/publicar?tipo=receta');
    expect(find.text('Aún no tienes recetas'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Texto');
    await _settle(tester);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Publicar')).onPressed, isNull);
  });

  testWidgets('repite el desayuno de ayer con un toque', (tester) async {
    final container = await _boot(tester);
    expect(find.text('Repetir de ayer'), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel('Copiar desayuno'));
    expect(find.text('Avena en hojuelas'), findsOneWidget);
    expect(find.bySemanticsLabel('Copiar desayuno'), findsNothing);
    final today = await tester.runAsync(() => container.read(dayEntriesProvider(todayKey()).future));
    expect(today!.map((e) => e.name), ['Avena en hojuelas', 'Leche semidescremada']);
  });

  testWidgets('el calendario abre el detalle de un día', (tester) async {
    final container = await _boot(tester);
    await _go(tester, container, '/actividad');
    final yesterday = addDays(todayKey(), -1);
    await _tap(tester, find.bySemanticsLabel(RegExp('^${longDate(yesterday)}, con registro')));
    expect(find.text('4 registros'), findsOneWidget);
  });

  testWidgets('el perfil calcula el gasto y aplica los objetivos sugeridos', (tester) async {
    final container = await _boot(tester);
    await container
        .read(backendProvider)
        .profile
        .saveBodyProfile(demoUser.uid, const BodyProfile(heightCm: 178, birthDate: '1990-01-01', sex: Sex.male, activity: ActivityLevel.high));
    await _go(tester, container, '/perfil');
    expect(find.textContaining('Reposo'), findsOneWidget);
    await _tap(tester, find.text('Aplicar a mis objetivos'));
    await _tap(tester, find.text('Aplicar'));
    expect(find.text('Objetivos diarios'), findsOneWidget);
    final goals = container.read(goalsProvider).value!;
    expect(goals.range(MacroKey.kcal), isNot(defaultGoals.range(MacroKey.kcal)));
  });

  testWidgets('la racha suma el día al registrar y celebra el hito', (tester) async {
    final container = await _boot(tester, withSampleData: false);
    // Cuatro días seguidos de entrenamiento antes de hoy.
    final strength = container.read(backendProvider).strength;
    for (var i = 4; i >= 1; i--) {
      final start = fromDateKey(addDays(todayKey(), -i)).add(const Duration(hours: 8)).millisecondsSinceEpoch;
      await strength.saveWorkout(demoUser.uid, NewWorkout(routineId: null, name: 'Libre', date: addDays(todayKey(), -i), startedAt: start, finishedAt: start + 3600000, exercises: const []));
    }
    await _settle(tester);
    expect(find.bySemanticsLabel(RegExp(r'^Racha: 4 días')), findsOneWidget);

    await _go(tester, container, '/registrar');
    await _tap(tester, find.text('Analizar'));
    await _tap(tester, find.text('Guardar'));
    expect(find.text('¡5 días seguidos!'), findsOneWidget);
    await _tap(tester, find.text('¡Vamos!'));
    expect(find.text('¡5 días seguidos!'), findsNothing);
    expect(find.bySemanticsLabel('Racha: 5 días'), findsOneWidget);
  });

  testWidgets('elige un programa sugerido y la pantalla de fuerza dice qué rutina toca', (tester) async {
    final container = await _boot(tester);
    await _go(tester, container, '/fuerza/programas');
    expect(find.text('MEJOR OPCIÓN'), findsOneWidget);
    await _tap(tester, find.text('Usar este programa').first);
    await _tap(tester, find.text('Usar programa'));
    expect(find.text('Tu programa'), findsOneWidget);
    expect(find.text('Cuerpo completo · 3 días'), findsOneWidget);
    expect(find.text('Toca: Cuerpo completo A'), findsOneWidget);
    final plan = container.read(trainingPlanProvider).value!;
    expect((plan.programId, plan.routineIds.length, (plan.weekdays.toList()..sort()).join(',')), ('cuerpo-completo-3', 2, '1,3,5'));

    // La rutina creada lleva el rango de repeticiones.
    await _tap(tester, find.text('Toca: Cuerpo completo A'));
    expect(find.textContaining('Objetivo: 6–8 reps'), findsOneWidget);
  });

  testWidgets('programa los recordatorios y abre la pantalla del aviso tocado', (tester) async {
    final fake = _FakeNotifications();
    final container = await _boot(tester, notifications: fake);
    expect(fake.scheduled, isEmpty);
    container.read(reminderSettingsProvider.notifier).set(ReminderSettings.suggested);
    await _settle(tester);
    expect(fake.scheduled.where((r) => r.kind == ReminderKind.meal), isNotEmpty);
    expect(fake.scheduled.where((r) => r.kind == ReminderKind.streak), isNotEmpty);

    fake.tap('/fuerza');
    await _settle(tester);
    expect(container.read(routerProvider).state.uri.path, '/fuerza');

    // Desactivar todo cancela los avisos.
    container.read(reminderSettingsProvider.notifier).set(const ReminderSettings());
    await _settle(tester);
    expect(fake.scheduled, isEmpty);
  });

  testWidgets('graba una ruta con el GPS, cambia de disciplina, la guarda y se respalda', (tester) async {
    final gps = _FakeLocation();
    final container = await _boot(tester, location: gps, withSampleData: false);
    await _go(tester, container, '/cardio');
    await _tap(tester, find.bySemanticsLabel(RegExp('^Iniciar')));
    expect(find.text('TIEMPO'), findsOneWidget);

    // 600 m hacia el norte a 3 m/s, un punto por segundo.
    final start = DateTime.now();
    for (var s = 0; s <= 200; s++) {
      gps.emit(GeoPoint(latitude: -33.45 + s * 3 / 111195, longitude: -70.66, at: start.add(Duration(seconds: s)), altitude: 550, accuracy: 5, speed: 3));
    }
    await _settle(tester);
    expect(find.text('0,6 km'), findsOneWidget);

    // Cambiar a ciclismo en plena grabación muestra la velocidad.
    await _tap(tester, find.bySemanticsLabel('Ciclismo'));
    expect(find.text('Vel. media'), findsOneWidget);

    await _tap(tester, find.bySemanticsLabel('Pausar'));
    expect(find.text('EN PAUSA'), findsOneWidget);
    await _tap(tester, find.text('Terminar'));
    expect(find.text('Guardar actividad'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Título'), 'Vuelta al parque');
    // Con el campo enfocado, la lista vuelve a mostrarlo; se cierra el teclado antes de tocar Guardar.
    FocusManager.instance.primaryFocus?.unfocus();
    await _settle(tester);
    await _tap(tester, find.bySemanticsLabel(RegExp('^Esfuerzo 6')));
    expect(find.text('6 · Duro'), findsOneWidget);
    await _tap(tester, find.text('Guardar'));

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
    final gps = _FakeLocation();
    final notifications = _FakeNotifications();
    final container = await _boot(tester, location: gps, notifications: notifications, withSampleData: false);
    final today = todayKey();
    await tester.runAsync(() => container.read(nutritionActionsProvider).saveWeight(WeightEntry(date: today, kg: 70)));
    await _go(tester, container, '/cardio');

    expect(find.text('Alimentación en ruta'), findsOneWidget);
    await _tap(tester, find.byType(Switch));
    expect(container.read(fuelPrefsProvider(Discipline.running)).enabled, isTrue);
    await _tap(tester, find.bySemanticsLabel(RegExp('^Iniciar')));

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
    await _settle(tester);
    await _tap(tester, find.text('Comí'));
    expect(container.read(recordingProvider)!.recording.fuel!.events.single.units, 15);

    await _tap(tester, find.bySemanticsLabel('Pausar'));
    // En pausa no suena ningún aviso.
    expect(notifications.fuel, isEmpty);
    await _tap(tester, find.text('Terminar'));
    expect(find.text('Sumar a mi registro (recomendado)'), findsOneWidget);
    await _tap(tester, find.text('Bien'));
    await _tap(tester, find.text('Guardar'));

    final saved = container.read(cardioActivitiesProvider).value!.single;
    expect((saved.fueling!.feeling, saved.fueling!.logged, saved.fueling!.totalMacros.carbs), (FuelFeeling.good, true, 15));
    final entries = await tester.runAsync(() => container.read(backendProvider).diary.watchDay(demoUser.uid, today).first);
    final route = entries!.single;
    expect((route.fromRoute, route.activityId, route.meal, route.macros.kcal), (true, saved.id, MealSlot.snack, 60));

    // La meta del día sube con el gasto neto de la ruta (sobre todo en carbohidratos).
    // (En la prueba el reloj no avanza, así que se agrega una hora de bici aparte.)
    await tester.runAsync(() => container.read(goalsProvider.future));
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
    await _settle(tester);
    final bonus = container.read(routeBonusKcalProvider(today));
    // (MET 10,5 a 25 km/h − 1) × 70 kg × 1 h.
    expect(bonus, 665);
    expect(bonus, greaterThan(0));
    final base = container.read(goalsProvider).value!;
    expect(container.read(dayGoalsProvider(today))!.range(MacroKey.kcal).min, base.range(MacroKey.kcal).min + bonus);

    // La próxima sugerencia recuerda que fue bien.
    expect(container.read(fuelHistoryProvider(Discipline.running)).single.record.feeling, FuelFeeling.good);
  });

  testWidgets('al llegar a la meta de peso pregunta si mantener y reajusta las calorías', (tester) async {
    final container = await _boot(tester, withSampleData: false);
    final actions = container.read(nutritionActionsProvider);
    final today = todayKey();
    await tester.runAsync(() async {
      await container.read(backendProvider).profile
          .saveBodyProfile(demoUser.uid, const BodyProfile(heightCm: 178, birthDate: '1990-01-01', sex: Sex.male, activity: ActivityLevel.moderate));
      await actions.saveWeight(WeightEntry(date: addDays(today, -30), kg: 80));
      await actions.saveBodyGoal(BodyGoal(type: GoalType.lose, targetKg: 75, startDate: addDays(today, -30)));
    });
    await _go(tester, container, '/progreso');
    expect(find.text('Para llegar a la meta'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, '74,6');
    await _tap(tester, find.byTooltip('Registrar peso'));
    expect(find.text('¡Llegaste a tu meta!'), findsOneWidget);
    await _tap(tester, find.text('Mantener'));

    final goal = container.read(bodyGoalProvider).value!;
    expect((goal.type, goal.targetKg, goal.startDate), (GoalType.maintain, 75, today));
    // Calorías de mantención (sin el 15 % de déficit), con el peso nuevo.
    final tdee = container.read(dailyExpenditureProvider)!;
    expect(container.read(goalsProvider).value!.range(MacroKey.kcal).min, closeTo(tdee * 0.95, 10));
    expect(find.textContaining('Tus objetivos se ajustaron'), findsOneWidget);
    expect(find.text('Diferencia con la meta'), findsOneWidget);
  });

  testWidgets('rutinas como lista: deslizar edita o elimina con deshacer, y borrar en el editor vuelve a Fuerza', (tester) async {
    final container = await _boot(tester);
    await _go(tester, container, '/fuerza');
    final row = find.byKey(const ValueKey('demo-pecho'));
    expect(row, findsOneWidget);
    Future<void> swipe(double dx) async {
      await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
      await tester.pump();
      await tester.drag(row, Offset(dx, 0));
      await _settle(tester);
    }

    // Hacia la izquierda: abre el editor y la fila sigue en la lista.
    await swipe(-300);
    expect(find.text('Editar rutina'), findsOneWidget);
    container.read(routerProvider).go('/fuerza');
    await _settle(tester);

    // Hacia la derecha: elimina, y "Deshacer" la devuelve.
    await swipe(300);
    expect(container.read(strengthDataProvider).value!.routines.any((r) => r.name == 'Rutina de pecho'), isFalse);
    expect(find.text('Rutina «Rutina de pecho» eliminada'), findsOneWidget);
    await _tap(tester, find.text('Deshacer'));
    expect(container.read(strengthDataProvider).value!.routines.any((r) => r.name == 'Rutina de pecho'), isTrue);
    expect(row, findsOneWidget);

    // Borrar desde el editor ya no deja la pantalla vacía: vuelve a Fuerza.
    await _go(tester, container, '/fuerza/rutinas/demo-pecho');
    await _tap(tester, find.byTooltip('Eliminar rutina'));
    expect(container.read(routerProvider).routerDelegate.currentConfiguration.uri.path, '/fuerza');
    expect(find.text('Rutina no encontrada.'), findsNothing);
    expect(find.text('Rutina «Rutina de pecho» eliminada'), findsOneWidget);
  });

  testWidgets('el GPS de la pantalla de inicio se apaga al salir de la app y vuelve al regresar', (tester) async {
    final gps = _FakeLocation();
    final container = await _boot(tester, location: gps, withSampleData: false);
    await _go(tester, container, '/cardio');
    expect(gps.listening, isTrue);
    // Misma configuración que la grabación: el GPS de iOS es un stream compartido
    // y la grabación que empieza encima recibe la del calentamiento.
    expect(gps.background, [true]);

    Future<void> lifecycle(List<AppLifecycleState> states) async {
      for (final s in states) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await _settle(tester);
    }

    await lifecycle([AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]);
    expect(gps.listening, isFalse);
    await lifecycle([AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]);
    expect(gps.listening, isTrue);

    // Solo la grabación sigue con la app en segundo plano (el calentamiento se apagó arriba).
    await _tap(tester, find.bySemanticsLabel(RegExp('^Iniciar')));
    expect(gps.background.last, isTrue);
    await tester.runAsync(() => container.read(recordingProvider.notifier).discard());
  });

  testWidgets('baja las actividades respaldadas y la grabación sobrevive a reiniciar', (tester) async {
    final container = await _boot(tester);
    // El teléfono empieza vacío: las rutas de ejemplo llegan desde la "nube".
    await tester.runAsync(() => container.read(cardioActivitiesProvider.notifier).sync());
    await _settle(tester);
    final list = container.read(cardioActivitiesProvider).value!;
    expect(list.map((a) => a.discipline), [Discipline.running, Discipline.cycling, Discipline.trekking]);
    expect(list.every((a) => a.syncState == SyncState.synced), isTrue);

    // Una grabación escrita en el teléfono se recupera al abrir la app.
    final store = container.read(cardioStoreProvider)!;
    final r = Recording(id: 'en-curso', discipline: Discipline.trekking, startedAt: DateTime.now().millisecondsSinceEpoch - 60000)..pause(DateTime.now().millisecondsSinceEpoch);
    await store.writeRecording(r);
    container.invalidate(recordingProvider);
    container.read(recordingProvider);
    await _settle(tester);
    expect(container.read(recordingProvider)?.recording.id, 'en-curso');
    await _go(tester, container, '/cardio');
    expect(find.text('Actividad sin guardar'), findsOneWidget);
  });

  testWidgets('hace un entrenamiento desde la rutina y lo guarda', (tester) async {
    final container = await _boot(tester);
    await _go(tester, container, '/fuerza');
    await _tap(tester, find.bySemanticsLabel(RegExp('^Empezar Rutina de pecho')));
    expect(find.text('Terminar'), findsOneWidget);

    // Marca la primera serie: toma los valores de la sesión anterior.
    await _tap(tester, find.bySemanticsLabel('Marcar serie C como hecha').first);
    expect(find.text('1 serie'), findsOneWidget);

    await _tap(tester, find.text('Terminar'));
    await _tap(tester, find.text('Terminar').last); // confirma las series sin marcar
    expect(find.text('¿Qué tan duro fue el entrenamiento?'), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel(RegExp('^Esfuerzo 7')));
    expect(find.text('¡Entrenamiento terminado!'), findsOneWidget);
    expect(container.read(activeWorkoutProvider), isNull);
    final saved = container.read(workoutsProvider).value!.first;
    expect(saved.rpe, 7);
    expect(find.text('7/10'), findsOneWidget);

    // El esfuerzo se puede cambiar después desde el detalle.
    await _tap(tester, find.text('7/10'));
    await _tap(tester, find.bySemanticsLabel(RegExp('^Esfuerzo 5')));
    expect(container.read(workoutsProvider).value!.first.rpe, 5);
    expect(find.text('5/10'), findsOneWidget);
  });

  testWidgets('CU-05: una sesión de fuerza y una ruta pegadas generan un aviso que se responde una vez', (tester) async {
    final container = await _boot(tester, withSampleData: false);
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
    await _go(tester, container, '/fuerza');
    expect(find.text('Poco tiempo entre fuerza y cardio'), findsOneWidget);
    await _tap(tester, find.text('Poco tiempo entre fuerza y cardio'));
    expect(find.textContaining('con 2 h entre una y otra'), findsOneWidget);
    await _tap(tester, find.text('Entendido'));
    expect(find.text('No te volveremos a mostrar este aviso.'), findsOneWidget);
    final responses = await tester.runAsync(() => container.read(backendProvider).profile.watchSuggestionResponses(demoUser.uid).first);
    expect(responses!.values.single.response, ResponseKind.dismissed);

    await _go(tester, container, '/carga');
    expect(find.text('Poco tiempo entre fuerza y cardio'), findsNothing);
    expect(find.text('Avisar desde'), findsOneWidget);
  });

  testWidgets('CU-12: responde el cuestionario, ve el plan sugerido y lo acepta', (tester) async {
    final container = await _boot(tester, withSampleData: false);
    await _go(tester, container, '/fuerza');
    await _tap(tester, find.text('¿No sabes qué entrenar?'));
    expect(find.text('Paso 1 de 3'), findsOneWidget);

    // Sin responder no avanza.
    await _tap(tester, find.text('Continuar'));
    expect(find.text('Responde todas las preguntas para continuar.'), findsOneWidget);
    await _tap(tester, find.text('6 meses a 2 años'));
    await _tap(tester, find.text('Fuerza y resistencia por igual'));
    await _tap(tester, find.text('Continuar'));

    await _tap(tester, find.text('5 días'));
    await _tap(tester, find.text('Gimnasio completo'));
    await _tap(tester, find.text('Ciclismo'));
    await _tap(tester, find.text('Continuar'));

    await tester.enterText(find.widgetWithText(TextField, 'Edad (años)'), '29');
    await tester.enterText(find.widgetWithText(TextField, 'Estatura (cm)'), '178');
    await tester.enterText(find.widgetWithText(TextField, 'Peso (kg)'), '82');
    await _tap(tester, find.text('Hombre'));
    await _tap(tester, find.text('Ver mi plan'));

    // Se guardaron las respuestas y los datos corporales.
    final athlete = container.read(athleteProfileProvider).value!;
    expect(athlete.goal, AthleteGoal.hybrid);
    expect(athlete.disciplines, {Discipline.cycling});
    final profileRepo = container.read(backendProvider).profile;
    final body = await tester.runAsync(() => profileRepo.watchBodyProfile(demoUser.uid).first);
    final weights = await tester.runAsync(() => profileRepo.watchWeights(demoUser.uid).first);
    expect(body!.heightCm, 178);
    expect(weights!.last.kg, 82);

    expect(find.text('Nivel intermedio · Orientación equilibrada'), findsOneWidget);
    expect(find.text('¿Por qué este plan?'), findsOneWidget);
    await _tap(tester, find.text('Aceptar el plan'));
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
    await _settle(tester);
    expect(await tester.runAsync(() => strengthRepo.watchRoutines(demoUser.uid).first), hasLength(routines.length));

    await _tap(tester, find.text('Empezar'));
    expect(find.textContaining(RegExp('Hoy en tu plan|Hoy descansas')), findsOneWidget);

    // Quien tiene su propio entrenamiento puede dejar el plan (y su programa).
    await _tap(tester, find.byTooltip('Opciones del plan'));
    await _tap(tester, find.text('Dejar el plan sugerido'));
    await _tap(tester, find.text('Dejar el plan'));
    expect(await tester.runAsync(() => profileRepo.watchWeeklyPlan(demoUser.uid).first), isNull);
    expect((await tester.runAsync(() => profileRepo.watchTrainingPlan(demoUser.uid).first))!.programId, isNull);
    expect(find.textContaining(RegExp('Hoy en tu plan|Hoy descansas')), findsNothing);
    // Y no se le vuelve a sugerir.
    expect(find.text('¿No sabes qué entrenar?'), findsNothing);
    expect(await tester.runAsync(() => strengthRepo.watchRoutines(demoUser.uid).first), hasLength(routines.length));
  });

  testWidgets('Fuerza sin intrusiones: guía de gestos una vez, sugerencia al final y carga en su pestaña', (tester) async {
    final container = await _boot(tester);
    await _go(tester, container, '/fuerza');

    // La primera vez se explica cómo usar la lista; "Entendido" la quita para siempre.
    expect(find.text('Tus rutinas, como una lista de canciones'), findsOneWidget);
    await _tap(tester, find.text('Entendido'));
    expect(find.text('Tus rutinas, como una lista de canciones'), findsNothing);
    expect(container.read(localFlagProvider(UiFlag.routineGesturesSeen)), isTrue);

    // Ya entrena: la sugerencia va discreta al final y se puede cerrar.
    expect(find.text('Contar mi sesión'), findsNothing);
    expect(find.text('Carga y fatiga cruzada'), findsNothing);
    expect(find.text('¿No sabes qué entrenar?'), findsOneWidget);
    await _tap(tester, find.byTooltip('No mostrar más'));
    expect(find.text('¿No sabes qué entrenar?'), findsNothing);

    // El botón + ofrece crear desde cero, contar la sesión o tomar un programa.
    await _tap(tester, find.byTooltip('Nueva rutina'));
    expect(find.text('Rutina desde cero'), findsOneWidget);
    expect(find.text('Desde un programa'), findsOneWidget);
    await _tap(tester, find.text('Rutina desde cero'));
    expect(find.text('Nueva rutina'), findsWidgets);

    // Carga y fatiga: pestaña con rayo en Fuerza (y en Cardio).
    await _go(tester, container, '/fuerza/carga');
    expect(find.text('Carga y fatiga cruzada'), findsOneWidget);
    expect(find.bySemanticsLabel('Carga'), findsOneWidget);
    await _go(tester, container, '/cardio/carga');
    expect(find.text('Lo que dice el asistente'), findsOneWidget);
  });

  testWidgets('al terminar sugiere corregir un peso anotado en kg en una máquina en libras', (tester) async {
    final container = await _boot(tester);
    const bench = 'Barbell_Bench_Press_-_Medium_Grip';
    final last = container.read(workoutsProvider).value!.first.exercises.firstWhere((e) => e.exerciseId == bench);
    final kg = last.sets.last.kg!;
    // Escribe los números de una máquina en libras sin cambiar la unidad (sigue en kg).
    final lb = plainEs(displayWeight(kg, WeightUnit.lb, decimals: 0));
    container.read(activeWorkoutProvider.notifier).set(ActiveWorkout(name: 'Pecho', startedAt: DateTime.now().millisecondsSinceEpoch, exercises: [
      DraftExercise(key: 'b', exerciseId: bench, sets: [DraftSet(key: '1', kg: lb, reps: '8', done: true), DraftSet(key: '2', kg: lb, reps: '8', done: true)]),
    ]));
    await _go(tester, container, '/fuerza/entrenar');
    expect(find.text('KG'), findsOneWidget);

    await _tap(tester, find.text('Terminar'));
    expect(find.text('¿Revisamos las unidades?'), findsOneWidget);
    await _tap(tester, find.text('Corregir y seguir'));
    expect(container.read(activeWorkoutProvider)!.exercises.single.unit, WeightUnit.lb);
    await _tap(tester, find.bySemanticsLabel(RegExp('^Esfuerzo 7')));

    final saved = container.read(workoutsProvider).value!.first.exercises.single;
    expect(saved.unit, WeightUnit.lb);
    expect(saved.sets.first.kg, closeTo(kg, 0.5));
    // El detalle lo muestra en libras, como se anotó.
    expect(find.text('$lb lb × 8'), findsNWidgets(2));
  });

  testWidgets('el menú del ejercicio cambia a libras y abre la calculadora de discos', (tester) async {
    final container = await _boot(tester);
    await _go(tester, container, '/fuerza');
    await _tap(tester, find.bySemanticsLabel(RegExp('^Empezar Rutina de pecho')));
    await _tap(tester, find.byTooltip('Opciones de Press de banca con barra'));
    await _tap(tester, find.text('Anotar en libras (lb)'));
    final ex = container.read(activeWorkoutProvider)!.exercises.first;
    expect(ex.unit, WeightUnit.lb);
    expect(find.text('LB'), findsOneWidget);
    expect(find.text('En lb'), findsOneWidget);

    await _tap(tester, find.byTooltip('Opciones de Press de banca con barra'));
    await _tap(tester, find.text('Calcular discos'));
    expect(find.text('Discos por lado'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Peso total (lb)'), '225');
    await _settle(tester);
    expect(find.text('2 × 45'), findsOneWidget);
  });

  testWidgets('al marcar una serie empieza el descanso y se agregan drop sets desde las opciones', (tester) async {
    final container = await _boot(tester);
    await _go(tester, container, '/fuerza');
    await _tap(tester, find.bySemanticsLabel(RegExp('^Empezar Rutina de pecho')));

    await _tap(tester, find.bySemanticsLabel('Marcar serie C como hecha').first);
    final rest = container.read(activeWorkoutProvider)!.rest!;
    expect(rest.seconds, defaultRestSec);
    expect(find.text('Saltar'), findsOneWidget);
    await _tap(tester, find.text('+15'));
    expect(container.read(activeWorkoutProvider)!.rest!.endsAt, rest.endsAt + 15000);
    await _tap(tester, find.text('Saltar'));
    expect(container.read(activeWorkoutProvider)!.rest, isNull);
    expect(find.text('Saltar'), findsNothing);

    // Drop set a la serie 1 del primer ejercicio: queda justo después, como "D".
    await _tap(tester, find.byTooltip('Opciones de la serie 1').first);
    await _tap(tester, find.text('Agregar drop set'));
    final sets = container.read(activeWorkoutProvider)!.exercises.first.sets;
    final drop = sets.indexWhere((s) => s.type == SetType.drop);
    expect(sets[drop - 1].type, SetType.normal);
    expect(find.text('D'), findsOneWidget);

    // Sin descanso en el ejercicio, marcar no lo inicia.
    await _tap(tester, find.bySemanticsLabel(RegExp('^Descanso entre series')).first);
    await _tap(tester, find.text('Sin descanso'));
    expect(container.read(activeWorkoutProvider)!.exercises.first.restSec, 0);
    await _tap(tester, find.bySemanticsLabel('Marcar serie 1 como hecha').first);
    expect(container.read(activeWorkoutProvider)!.rest, isNull);

    // Terminar también está al final de la lista.
    expect(find.text('Terminar entrenamiento'), findsOneWidget);
  });

  testWidgets('cerrar la pregunta del esfuerzo no termina el entrenamiento', (tester) async {
    final container = await _boot(tester);
    await _go(tester, container, '/fuerza');
    await _tap(tester, find.bySemanticsLabel(RegExp('^Empezar Rutina de pecho')));
    await _tap(tester, find.bySemanticsLabel('Marcar serie C como hecha').first);
    await _tap(tester, find.text('Terminar'));
    await _tap(tester, find.text('Terminar').last);
    await tester.tapAt(const Offset(200, 40)); // fuera de la hoja
    await _settle(tester);
    expect(container.read(activeWorkoutProvider), isNotNull);

    await _tap(tester, find.text('Terminar'));
    await _tap(tester, find.text('Terminar').last);
    await _tap(tester, find.text('Guardar sin indicar'));
    expect(find.text('¡Entrenamiento terminado!'), findsOneWidget);
    expect(container.read(workoutsProvider).value!.first.rpe, isNull);
    expect(find.text('Estimada (sin esfuerzo)'), findsOneWidget);
  });
}
