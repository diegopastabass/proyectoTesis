// «Hoy», la barra flotante, el menú del «+» y la bienvenida (R17, CU-28 y CU-29).
import 'package:asistente_deportivo/app/dock.dart';
import 'package:asistente_deportivo/app/language.dart';
import 'package:asistente_deportivo/app/today_providers.dart';
import 'package:asistente_deportivo/core/account/consent.dart';
import 'package:asistente_deportivo/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

/// Ruta que se está viendo.
String at(ProviderContainer container) => container.read(routerProvider).state.uri.path;

Finder get _page => find.descendant(of: find.byType(PageBody), matching: find.byType(Scrollable)).first;

/// Botón de un módulo en la barra (el encabezado también lleva su nombre).
Finder module(String label) => find.descendant(of: find.byType(FloatingDock), matching: find.bySemanticsLabel(label));

/// Toca algo de la barra, que no se desplaza.
Future<void> press(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settle(tester);
}

void main() {
  group('barra flotante', () {
    testWidgets('se recoge al bajar, vuelve al subir y se abre al tocar el botón', (tester) async {
      final container = await bootApp(tester);
      await go(tester, container, '/alimentos');
      Animation<double> collapse() => tester.widget<FloatingDock>(find.byType(FloatingDock)).collapse;
      expect(collapse().value, 0);

      await tester.drag(_page, const Offset(0, -600));
      await settle(tester);
      expect(collapse().value, 1);
      expect(find.bySemanticsLabel('Mostrar la barra. Estás en Nutrición'), findsOneWidget);
      expect(find.semantics.byLabel('Fuerza'), findsNothing, reason: 'recogida, solo queda el botón del módulo');

      await tester.drag(_page, const Offset(0, 200));
      await settle(tester);
      expect(collapse().value, 0, reason: 'vuelve al subir, sin llegar arriba');

      await tester.drag(_page, const Offset(0, -600));
      await settle(tester);
      await press(tester, find.bySemanticsLabel('Mostrar la barra. Estás en Nutrición'));
      expect(collapse().value, 0);
      await press(tester, module('Fuerza'));
      expect(at(container), '/fuerza');
    });

    testWidgets('cada módulo se retoma en su sección, y al tocarlo de nuevo vuelve al inicio', (tester) async {
      final container = await bootApp(tester);
      await go(tester, container, '/recetas');
      await press(tester, module('Cardio'));
      expect(at(container), '/cardio');
      await press(tester, module('Nutrición'));
      expect(at(container), '/recetas');
      await press(tester, module('Nutrición'));
      expect(at(container), '/diario');
    });

    testWidgets('las rutas anteriores llevan a su lugar nuevo', (tester) async {
      final container = await bootApp(tester);
      for (final MapEntry(key: before, value: now) in {
        '/actividad': '/progreso/calendario',
        '/carga': '/progreso/carga',
        '/fuerza/carga': '/progreso/carga',
        '/cardio/carga': '/progreso/carga',
        '/fuerza/progreso': '/progreso/fuerza',
      }.entries) {
        await go(tester, container, before);
        expect(at(container), now, reason: before);
      }
      // Una dirección que no existe abre «Hoy», no una pantalla de error.
      await go(tester, container, '/no-existe');
      expect(at(container), '/');
    });

    testWidgets('una sesión en curso acompaña en todos los módulos y se vuelve a ella de un toque', (tester) async {
      final container = await bootApp(tester);
      container.read(activeWorkoutProvider.notifier).set(workoutFromRoutine(container.read(routinesProvider).value!.first, DateTime.now().millisecondsSinceEpoch));
      await settle(tester);
      expect(find.text('Volver a la sesión'), findsOneWidget, reason: '«Hoy» la muestra en vez de sugerir otra');
      final pill = find.bySemanticsLabel(RegExp('^Entrenamiento en curso'));
      for (final route in ['/', '/diario', '/cardio', '/progreso', '/fuerza/historial']) {
        await go(tester, container, route);
        expect(pill, findsOneWidget, reason: route);
      }
      await press(tester, pill);
      expect(at(container), '/fuerza/entrenar');
    });
  });

  group('«+»', () {
    Future<void> openMenu(WidgetTester tester) => press(tester, find.bySemanticsLabel('Registrar algo'));

    testWidgets('sumar agua toma dos toques desde cualquier pantalla y se deshace', (tester) async {
      final container = await bootApp(tester);
      double water() => container.read(waterProvider(todayKey())).value!;
      for (final (i, route) in ['/', '/fuerza/historial', '/progreso/carga'].indexed) {
        await go(tester, container, route);
        await openMenu(tester);
        await press(tester, find.text('+250 ml'));
        expect(water(), 250.0 * (i + 1), reason: route);
        expect(at(container), route, reason: 'no saca de donde se estaba');
      }
      await press(tester, find.text('Deshacer'));
      expect(water(), 500);
    });

    testWidgets('comida: abre en la comida de la hora y al guardar vuelve a donde se estaba', (tester) async {
      final container = await bootApp(tester);
      await go(tester, container, '/progreso/carga');
      await openMenu(tester);
      await press(tester, find.text('Comida').last);
      expect(at(container), '/registrar');
      await analyze(tester, 'Arroz 100g');
      await tap(tester, find.text('Guardar'));
      expect(at(container), '/progreso/carga');
      expect(container.read(dayEntriesProvider(todayKey())).value!.map((e) => e.name), ['Arroz blanco cocido']);
    });

    testWidgets('peso: parte del último, se ajusta de a 100 g y queda en el registro de hoy', (tester) async {
      final container = await bootApp(tester);
      final before = container.read(weightsProvider).value!.last.kg;
      await openMenu(tester);
      await press(tester, find.text('Peso').last);
      expect(find.text('Peso de hoy'), findsOneWidget);
      await press(tester, find.byTooltip('Bajar 100 g'));
      await press(tester, find.byTooltip('Bajar 100 g'));
      await press(tester, find.text('Guardar'));
      final saved = container.read(weightsProvider).value!.last;
      expect(saved.date, todayKey());
      expect(saved.kg, closeTo(round1(before) - 0.2, 1e-9));
      await press(tester, find.text('Deshacer'));
      expect(container.read(weightsProvider).value!.last.date, isNot(todayKey()));
    });

    testWidgets('fuerza: empieza la rutina que toca; tocar fuera cierra el menú sin hacer nada', (tester) async {
      final container = await bootApp(tester);
      await openMenu(tester);
      await tester.tapAt(const Offset(40, 80));
      await settle(tester);
      expect(find.text('Sesión de fuerza'), findsNothing);
      expect(container.read(activeWorkoutProvider), isNull);
      await openMenu(tester);
      await press(tester, find.text('Sesión de fuerza'));
      expect(at(container), '/fuerza/previa/demo-pecho');
      expect(container.read(activeWorkoutProvider), isNull, reason: 'el tiempo corre desde «Empezar»');
      await press(tester, find.text('Empezar').last);
      expect(container.read(activeWorkoutProvider)?.name, 'Rutina de pecho');
      expect(at(container), '/fuerza/entrenar');
    });
  });

  group('«Hoy»', () {
    testWidgets('las tarjetas se ocultan, se ordenan y se conservan', (tester) async {
      final container = await bootApp(tester);
      await press(tester, find.byTooltip('Personalizar Hoy'));
      await press(tester, find.descendant(of: find.byKey(const ValueKey(TodayCard.streak)), matching: find.byType(Switch)));
      expect(container.read(todayLayoutProvider).visible, isNot(contains(TodayCard.streak)));
      container.read(todayLayoutProvider.notifier).move(0, 1);
      expect(container.read(todayLayoutProvider).order.take(3), [TodayCard.readiness, TodayCard.food, TodayCard.training]);
      container.invalidate(todayLayoutProvider);
      expect(container.read(todayLayoutProvider).order.first, TodayCard.readiness, reason: 'se guarda en el teléfono');
      expect(container.read(todayLayoutProvider).visible, isNot(contains(TodayCard.streak)));
    });

    testWidgets('el ritmo se oculta desde el diario y se recupera en Ajustes', (tester) async {
      final now = DateTime.now();
      final container = await bootApp(tester, overrides: [clockProvider.overrideWithValue(() => DateTime(now.year, now.month, now.day, 13))]);
      await go(tester, container, '/diario');
      expect(find.textContaining('A esta hora se suele llevar'), findsOneWidget);
      await press(tester, find.byTooltip('Opciones del ritmo'));
      await press(tester, find.text('Ocultar el ritmo'));
      expect(find.textContaining('A esta hora se suele llevar'), findsNothing);
      await go(tester, container, '/ajustes');
      await tap(tester, find.text('Ritmo del día'));
      expect(container.read(localFlagProvider(UiFlag.paceHidden)), isFalse);
    });

    testWidgets('las otras opciones de entrenamiento van plegadas', (tester) async {
      await bootApp(tester);
      expect(find.text('Rutina de pecho'), findsOneWidget);
      expect(find.text('Entrenamiento libre'), findsNothing);
      await tap(tester, find.textContaining(RegExp('^Otra')));
      expect(find.text('Entrenamiento libre'), findsOneWidget);
    });
  });

  group('bienvenida (CU-29)', () {
    testWidgets('una cuenta nueva acepta los términos antes de ver nada, y queda la versión y la fecha', (tester) async {
      final container = await bootApp(tester, withSampleData: false, consented: false);
      expect(find.text('Antes de empezar'), findsOneWidget);
      await go(tester, container, '/diario');
      expect(at(container), '/bienvenida/terminos', reason: 'no se entra por otro lado');

      // Rechazar explica por qué hacen falta, no guarda nada y permite salir.
      await tap(tester, find.text('No acepto'));
      expect(find.text('Son necesarios para continuar'), findsOneWidget);
      expect(container.read(consentProvider).value, isNull);
      expect(find.text('Salir de mi cuenta'), findsOneWidget);

      await tap(tester, find.textContaining('Leí y acepto los términos'));
      await tap(tester, find.textContaining('Entiendo el aviso legal'));
      await tap(tester, find.text('Aceptar y continuar'));
      final consent = container.read(consentProvider).value!;
      expect((consent.version, consent.date, consent.dataProcessing), (termsVersion, todayKey(), true));
      expect(find.text('Paso 1 de 3'), findsOneWidget);

      // El cuestionario se puede dejar para después: «Hoy» lo recuerda hasta que se cierra.
      await tap(tester, find.text('Lo haré después'));
      expect(find.text('¿Qué quieres registrar primero?'), findsOneWidget);
      await tap(tester, find.text('Ir a Hoy'));
      expect(find.text('Completa tu perfil'), findsOneWidget);
      await tap(tester, find.byTooltip('No mostrar más'));
      expect(find.text('Completa tu perfil'), findsNothing);
    });

    testWidgets('con el cuestionario: figura, plan, primer registro y avisos', (tester) async {
      final notifications = FakeNotifications();
      final container = await bootApp(tester, withSampleData: false, consented: false, notifications: notifications);
      await tap(tester, find.textContaining('Leí y acepto los términos'));
      await tap(tester, find.textContaining('Entiendo el aviso legal'));
      await tap(tester, find.text('Aceptar y continuar'));

      await tap(tester, find.text('Menos de 6 meses'));
      await tap(tester, find.text('Ganar músculo'));
      await tap(tester, find.text('Continuar'));
      await tap(tester, find.text('3 días'));
      await tap(tester, find.text('Gimnasio completo'));
      // Volver atrás no pierde lo respondido.
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('Paso 1 de 3'), findsOneWidget);
      await tap(tester, find.text('Continuar'));
      await tap(tester, find.text('Continuar'));
      expect(find.text('Paso 3 de 3'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Edad (años)'), '27');
      await tester.enterText(find.widgetWithText(TextField, 'Estatura (cm)'), '165');
      await tester.enterText(find.widgetWithText(TextField, 'Peso (kg)'), '60');
      await tap(tester, find.text('Mujer'));
      await tap(tester, find.text('Neutra'));
      await tap(tester, find.text('Ver mi plan'));
      final body = container.read(bodyProfileProvider).value!;
      expect((body.sex, body.figure), (Sex.female, BodyFigure.neutral), reason: 'la figura no depende del sexo');

      await tap(tester, find.text('Aceptar el plan'));
      expect(find.text('¿Qué quieres registrar primero?'), findsOneWidget);
      expect(find.text('Mi peso'), findsNothing, reason: 'ya se anotó en el cuestionario');
      await tap(tester, find.text('Una comida'));
      await analyze(tester, 'Arroz 100g');
      await tap(tester, find.text('Guardar'));
      expect(at(container), '/');

      await tap(tester, find.text('Activar avisos'));
      expect(container.read(reminderSettingsProvider).training, isTrue);
      expect(find.text('¿Te avisamos?'), findsNothing);
      expect(notifications.scheduled, isNotEmpty);
    });

    testWidgets('términos nuevos: los pide a quien ya usaba la app y lo devuelve a ella', (tester) async {
      final container = await bootApp(tester);
      await container.read(backendProvider).profile.saveConsent(demoUser.uid, const Consent(version: '0.9', date: '2026-01-01'));
      await settle(tester);
      expect(find.text('Actualizamos los términos'), findsOneWidget);
      await tap(tester, find.textContaining('Leí y acepto los términos'));
      await tap(tester, find.textContaining('Entiendo el aviso legal'));
      await tap(tester, find.text('Aceptar y continuar'));
      expect(at(container), '/');
    });
  });

  group('idioma (R33)', () {
    testWidgets('sigue al iPhone y se cambia en Ajustes sin cerrar la app', (tester) async {
      final container = await bootApp(tester, locales: const [Locale('pt', 'BR'), Locale('en', 'GB'), Locale('es', 'CL')]);
      expect(module('Nutrition'), findsOneWidget, reason: 'el primero de la lista que la app habla');
      expect(find.text('Muscles'), findsOneWidget);
      await go(tester, container, '/ajustes');
      await tap(tester, find.text('Español'));
      expect(find.text('Idioma'), findsOneWidget);
      await go(tester, container, '/');
      expect(find.text('Músculos'), findsOneWidget);
      expect(module('Nutrición'), findsOneWidget);
      container.invalidate(languageChoiceProvider);
      expect(container.read(languageProvider), AppLanguage.es, reason: 'la elección se conserva');
    });
  });
}
