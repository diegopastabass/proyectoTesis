// Prueba de humo: arranca la app completa con el backend en memoria y recorre
// todas las pantallas. Falla si alguna lanza una excepción o se desborda
// (overflow) en un ancho de iPhone.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

/// "Hoy" de la prueba: parte en ayer y avanza un día.
class _Day extends Notifier<String> {
  @override
  String build() => addDays(todayKey(), -1);

  void next() => state = addDays(state, 1);
}

void main() {
  testWidgets('sin sesión muestra el ingreso y entra en modo demostración', (tester) async {
    await bootApp(tester, signedIn: false);
    await tap(tester, find.text('Ver la demostración'));
    expect(find.text('Entrenamiento'), findsOneWidget, reason: 'la app abre en «Hoy»');
  });

  testWidgets('recorre nutrición, fuerza, cardio y ajustes', (tester) async {
    final container = await bootApp(tester);
    final screens = {
      '/': 'Últimos 7 días',
      '/diario': 'Tu rango',
      '/alimentos': 'Arroz blanco cocido',
      '/recetas': 'Aún no tienes recetas',
      '/recetas/nueva': 'Nueva receta',
      '/progreso': 'Tus resúmenes',
      '/progreso/cuerpo': 'Registrar peso',
      '/progreso/resumenes': 'Meses',
      '/progreso/comparar': 'Períodos',
      '/objetivos': 'Objetivos diarios',
      '/fuerza': 'Rutina de pecho',
      '/fuerza/rutinas/demo-pecho': 'Editar rutina',
      '/fuerza/historial': 'Historial',
      '/fuerza/historial/demo-w2': 'Tus avances',
      '/progreso/fuerza': 'Constancia',
      '/fuerza/ejercicios': 'Ejercicios',
      '/fuerza/ejercicios/Barbell_Bench_Press_-_Medium_Grip': 'Press de banca con barra',
      '/cardio': 'INICIAR',
      '/cardio/historial': 'Carrera de la mañana',
      '/cardio/historial/demo-running-1': 'Parciales cada 1 km',
      '/cardio/historial/demo-trekking-6/exportar': 'Compartir imagen',
      '/ajustes': 'Integraciones del sistema',
      '/progreso/calendario': '12 días seguidos',
      '/ajustes/creditos': 'Ryan Graves',
      '/perfil': 'Gasto calórico estimado',
      '/notificaciones': 'Racha en riesgo',
      '/fuerza/programas': 'Sugeridos para ti',
    };
    // Nada escrito para quien desarrolla ni promesas de versiones futuras.
    final forDevelopers = RegExp(r'\benv/|\blib/|README|prototipo|\bUA\b|próxima versión|Próximamente|más adelante lo', caseSensitive: false);
    for (final MapEntry(key: location, value: text) in screens.entries) {
      await go(tester, container, location);
      expect(find.textContaining(text), findsWidgets, reason: location);
      expect(find.textContaining(forDevelopers), findsNothing, reason: location);
    }
  });

  testWidgets('la actividad invita a activar los recordatorios hasta que se elige algo', (tester) async {
    final container = await bootApp(tester);
    const invitation = 'Activa recordatorios para no olvidar registrar y entrenar.';
    await go(tester, container, '/actividad');
    expect(find.text(invitation), findsOneWidget);
    await tap(tester, find.text(invitation));
    await tap(tester, find.text('Activar los recordatorios sugeridos'));
    expect(container.read(reminderSettingsProvider).streak, isTrue);
    await go(tester, container, '/actividad');
    expect(find.text(invitation), findsNothing);
  });

  testWidgets('a la medianoche, con la app abierta, "hoy" pasa al día nuevo', (tester) async {
    final container = await bootApp(tester);
    final before = container.read(reminderClockProvider);
    final now = DateTime.now();
    await tester.pump(DateTime(now.year, now.month, now.day + 1).difference(now) + const Duration(seconds: 2));
    expect(container.read(reminderClockProvider), before + 1);
  });

  testWidgets('el diario sigue en "hoy" al cambiar el día, y Registrar parte en el día nuevo', (tester) async {
    final day = NotifierProvider<_Day, String>(_Day.new);
    final container = await bootApp(tester, overrides: [todayProvider.overrideWith((ref) => ref.watch(day))]);
    // La app se abrió ayer y quedó abierta en el diario.
    await go(tester, container, '/diario');
    expect(find.byTooltip('Opciones de desayuno'), findsOneWidget, reason: 'ayer tiene registros de ejemplo');
    container.read(day.notifier).next();
    await settle(tester);
    expect(find.byTooltip('Opciones de desayuno'), findsNothing);
    expect(find.byTooltip('Agregar a desayuno'), findsOneWidget);
  });

  testWidgets('la tarjeta de pasos abre el detalle: por hora, periodos, estadísticas y meta', (tester) async {
    final container = await bootApp(tester, health: StepsHealth());
    await go(tester, container, '/diario');
    await tap(tester, find.text('pasos hoy'));
    expect(find.text('Por hora'), findsOneWidget);
    expect(find.textContaining('Más activo entre las 18:00 y las 19:00'), findsOneWidget);
    expect(find.text('Promedio diario'), findsOneWidget);
    expect(find.text('Días con la meta'), findsOneWidget);
    await tap(tester, find.text('30 días'));
    expect(find.text('Últimos 30 días'), findsOneWidget);
    await tap(tester, find.text('10.000'));
    expect(container.read(stepsGoalProvider), 10000);
  });

  testWidgets('la sección de fatiga muestra las sesiones de la semana, y el asistente explica solo si se le pide', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/carga');
    await settle(tester);
    expect(find.text('Carga y fatiga cruzada'), findsOneWidget);
    expect(find.text('Lo que dice el asistente'), findsOneWidget);
    // Abrir la pantalla no envía nada.
    expect(find.text('Todavía estamos conociendo tu carga'), findsNothing);
    await tap(tester, find.text('Explicar mi semana'));
    expect(find.text('Todavía estamos conociendo tu carga'), findsOneWidget);
    expect(find.text('Explicar mi semana'), findsNothing);
    expect(find.text('Sesiones de la semana'), findsOneWidget);
  });

  testWidgets('recorre las pantallas de diseño con datos simulados', (tester) async {
    final container = await bootApp(tester);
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
      '/metas': 'Seguir mi entrenamiento',
      '/metas?dia=descanso': 'Día de descanso',
      '/cardio/manual?ejemplo=1': 'Datos de la sesión',
      '/cardio/reloj': 'Conectar con Salud',
      '/cardio/reloj?estado=conectado': 'Sesiones nuevas',
      '/cardio/archivo': 'Elige tu archivo',
      '/cardio/archivo?estado=error': 'No pudimos usar este archivo',
      '/cardio/archivo?estado=resumen': 'Potencia',
      '/bienvenida/terminos': 'Aceptaste la versión',
      '/bienvenida/terminos?estado=nuevo': 'Antes de empezar',
      '/bienvenida/listo': '¿Qué quieres registrar primero?',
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
      await go(tester, container, '/ajustes');
      await go(tester, container, location);
      expect(find.textContaining(text), findsWidgets, reason: location);
    }
  });

  testWidgets('el calendario abre el detalle de un día', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/actividad');
    final yesterday = addDays(todayKey(), -1);
    // El día 1, ayer está en el mes anterior.
    if (yesterday.substring(0, 7) != todayKey().substring(0, 7)) await tap(tester, find.byTooltip('Mes anterior'));
    await tap(tester, find.bySemanticsLabel(RegExp('^${longDate(yesterday)}, con registro')));
    expect(find.text('Abrir el diario'), findsOneWidget);
    expect(find.textContaining('kcal'), findsWidgets, reason: 'cada comida con lo que suma');
  });

  testWidgets('el perfil calcula el gasto y aplica los objetivos sugeridos', (tester) async {
    final container = await bootApp(tester);
    await container
        .read(backendProvider)
        .profile
        .saveBodyProfile(demoUser.uid, const BodyProfile(heightCm: 178, birthDate: '1990-01-01', sex: Sex.male, activity: ActivityLevel.high));
    await go(tester, container, '/perfil');
    expect(find.textContaining('Reposo'), findsOneWidget);
    await tap(tester, find.text('Aplicar a mis objetivos'));
    await tap(tester, find.text('Aplicar'));
    expect(find.text('Objetivos diarios'), findsOneWidget);
    final goals = container.read(goalsProvider).value!;
    expect(goals.range(MacroKey.kcal), isNot(defaultGoals.range(MacroKey.kcal)));
  });

  testWidgets('programa los recordatorios y abre la pantalla del aviso tocado', (tester) async {
    final fake = FakeNotifications();
    final container = await bootApp(tester, notifications: fake);
    expect(fake.scheduled.where((r) => r.kind != ReminderKind.recap), isEmpty, reason: 'solo el del resumen viene activado');
    container.read(reminderSettingsProvider.notifier).set(ReminderSettings.suggested);
    await settle(tester);
    expect(fake.scheduled.where((r) => r.kind == ReminderKind.meal), isNotEmpty);
    expect(fake.scheduled.where((r) => r.kind == ReminderKind.streak), isNotEmpty);

    fake.tap('/fuerza');
    await settle(tester);
    expect(container.read(routerProvider).state.uri.path, '/fuerza');

    // Desactivar todo cancela los avisos.
    container.read(reminderSettingsProvider.notifier).set(const ReminderSettings(fatigue: false, recap: false));
    await settle(tester);
    expect(fake.scheduled, isEmpty);
  });
}
