// Mapa de músculos, recuperación, rangos y medallas en la app completa (R18 a R21).
import 'package:asistente_deportivo/app/awards_providers.dart';
import 'package:asistente_deportivo/app/shell_header.dart';
import 'package:asistente_deportivo/core/awards/ranks.dart';
import 'package:asistente_deportivo/core/training/recovery.dart';
import 'package:asistente_deportivo/data/repositories.dart';
import 'package:asistente_deportivo/ui/body_map.dart';
import 'package:asistente_deportivo/ui/otter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

const _bench = 'Barbell_Bench_Press_-_Medium_Grip';

String _at(ProviderContainer container) => container.read(routerProvider).state.uri.path;

/// El dibujo del cuerpo se lee de los assets, fuera del reloj simulado.
Future<ProviderContainer> _boot(WidgetTester tester, {bool samples = true, int weeks = 0}) async {
  final container = await bootApp(tester, withSampleData: samples, historyWeeks: weeks);
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await settle(tester);
  return container;
}

/// Una sesión recién hecha con `sets` series de banca, guardada.
Future<String> _train(WidgetTester tester, ProviderContainer container, {int sets = 10}) async {
  final now = DateTime.now().millisecondsSinceEpoch;
  final id = await container.read(strengthActionsProvider).saveWorkout(NewWorkout(
        routineId: null,
        name: 'Pecho',
        date: todayKey(),
        startedAt: now - 3600000,
        finishedAt: now,
        rpe: 9,
        exercises: [WorkoutExercise(exerciseId: _bench, name: 'Press de banca', sets: [for (var i = 0; i < sets; i++) const StrengthSet(kg: 60, reps: 8)])],
      ));
  await settle(tester);
  return id;
}

void main() {
  group('músculos', () {
    testWidgets('tocar un músculo del mapa abre su detalle, y cada capa tiene su lista', (tester) async {
      final container = await _boot(tester, weeks: 12);
      await go(tester, container, '/progreso/musculos');
      expect(find.text('Por músculo'), findsOneWidget);

      final front = find.byType(BodyMap).first;
      final box = tester.getRect(front);
      // El pecho está a un cuarto de la figura; un toque impreciso también vale.
      await tester.tapAt(Offset(box.center.dx - box.width * 0.12, box.top + box.height * 0.235));
      await settle(tester);
      expect(_at(container), '/progreso/musculos/chest');
      expect(find.text('Series por semana'), findsOneWidget);
      expect(find.text('Para agregar'), findsOneWidget);

      await go(tester, container, '/progreso/musculos');
      await tap(tester, find.text('Recuperación'));
      expect(find.textContaining('Es una estimación'), findsOneWidget);
      await tap(tester, find.text('Rangos'));
      expect(find.text('Por parte del cuerpo'), findsOneWidget);
    });

    testWidgets('sin series en el período ofrece uno más largo o empezar a entrenar', (tester) async {
      final container = await _boot(tester, samples: false);
      await go(tester, container, '/progreso/musculos');
      expect(find.text('Sin series en los últimos 7 días'), findsOneWidget);
      await tap(tester, find.text('Ver 30 días'));
      expect(find.text('Sin series en los últimos 30 días'), findsOneWidget);
      await tap(tester, find.text('Empezar una rutina'));
      expect(_at(container), '/fuerza');
    });

    testWidgets('corregir un músculo cambia su estado y lo que se sugiere, y se puede deshacer', (tester) async {
      final container = await _boot(tester);
      await go(tester, container, '/progreso/musculos/chest');
      await tap(tester, find.text('Lo siento cargado'));
      expect(container.read(recoveryProvider)['chest']!.state, RecoveryState.tired);
      expect(find.text('Corregido por ti'), findsOneWidget);

      await go(tester, container, '/fuerza');
      expect(find.text('Nos dijiste que sientes carga en pecho'), findsOneWidget, reason: 'la rutina de pecho dice qué la frena');

      await go(tester, container, '/progreso/musculos/chest');
      await tap(tester, find.text('Volver a la estimación'));
      expect(container.read(recoveryProvider)['chest']?.feel, isNull);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('agrega un ejercicio a una rutina desde el músculo', (tester) async {
      final container = await _boot(tester);
      await go(tester, container, '/progreso/musculos/chest');
      final before = container.read(routinesProvider).value!.firstWhere((r) => r.id == 'demo-pecho').exercises.length;
      await tap(tester, find.byTooltip(RegExp('^Agregar a una rutina: ')).first);
      await tester.tap(find.widgetWithText(ListTile, 'Rutina de pecho'));
      await settle(tester);
      expect(container.read(routinesProvider).value!.firstWhere((r) => r.id == 'demo-pecho').exercises, hasLength(before + 1));
      expect(find.textContaining('quedó en Rutina de pecho'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
    });
  });

  group('rangos', () {
    testWidgets('el primer rango se celebra una sola vez, con lo que sumó la sesión', (tester) async {
      final container = await _boot(tester, samples: false);
      final id = await _train(tester, container);
      await go(tester, container, '/fuerza/historial/$id?nuevo=1');
      expect(find.text('¡Rango nuevo!').evaluate().length + find.textContaining('rangos nuevos!').evaluate().length, 1);
      expect(find.byType(AlertDialog), findsOneWidget, reason: 'todos en una sola celebración');
      await tester.tap(find.text('¡Vamos!'));
      await settle(tester);
      expect(find.textContaining('Pecho +'), findsOneWidget);
      expect(find.textContaining('Rangos que alcanzaste hoy: '), findsOneWidget);

      await go(tester, container, '/fuerza');
      await go(tester, container, '/fuerza/historial/$id?nuevo=1');
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('con los rangos ocultos no se celebra nada ni aparecen en la app', (tester) async {
      final container = await _boot(tester, samples: false);
      await container.read(awardsActionsProvider).setShowRanks(false);
      final id = await _train(tester, container);
      await go(tester, container, '/fuerza/historial/$id?nuevo=1');
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Puntos de rango'), findsNothing);
      await go(tester, container, '/progreso/musculos');
      expect(find.text('Rangos'), findsNothing);
      await go(tester, container, '/progreso/logros');
      expect(find.text('Ocultaste los rangos y las medallas'), findsOneWidget);
      await tap(tester, find.text('Mostrar'));
      expect(find.text('Rango general'), findsOneWidget);
    });

    testWidgets('la primera vez explica cómo se calcularon y no los celebra como nuevos', (tester) async {
      final container = await _boot(tester, weeks: 20);
      await go(tester, container, '/progreso/logros');
      expect(find.text('Cómo los calculamos'), findsOneWidget);
      await tap(tester, find.text('Entendido'));
      expect(find.text('Cómo los calculamos'), findsNothing);
      final seen = container.read(awardOptionsProvider).requireValue.seen!;
      expect(newRanks(container.read(ranksProvider).requireValue.snapshot, seen), isEmpty);

      await tap(tester, find.text('Espalda'));
      expect(_at(container), '/progreso/logros/rango/espalda');
      expect(find.text('Qué lo sube'), findsOneWidget);
      expect(find.text('Qué lo sostiene'), findsOneWidget);
      expect(find.textContaining('tope'), findsOneWidget, reason: 'dice de dónde sale la comparación');
    });

    testWidgets('pausar la baja de puntos queda guardado con su fecha', (tester) async {
      final container = await _boot(tester);
      await go(tester, container, '/ajustes');
      await tap(tester, find.widgetWithText(SwitchListTile, 'Pausar la baja de puntos'));
      expect(container.read(awardOptionsProvider).requireValue.openPause!.from, todayKey());
      expect(find.textContaining('En pausa desde el '), findsOneWidget);
      await tap(tester, find.widgetWithText(SwitchListTile, 'Pausar la baja de puntos'));
      expect(container.read(awardOptionsProvider).requireValue.openPause, isNull);
    });
  });

  group('medallas, marcas y desafío', () {
    testWidgets('la vitrina se filtra y cada medalla dice cuándo y con qué se ganó', (tester) async {
      final container = await _boot(tester, weeks: 20);
      await go(tester, container, '/progreso/logros/medallas');
      expect(find.textContaining('Obtenidas ('), findsOneWidget);
      await tap(tester, find.bySemanticsLabel(RegExp(r'^Primeros 5 km\. La ganaste')).first);
      expect(find.byType(MedalView), findsWidgets);
      expect(find.textContaining('La ganaste el '), findsOneWidget);
      await tester.tap(find.text('Ver la sesión'));
      await settle(tester);
      expect(_at(container), startsWith('/cardio/historial/'));
    });

    testWidgets('una medalla abierta se puede compartir aunque la pantalla de abajo haya cambiado', (tester) async {
      final container = await _boot(tester, weeks: 20);
      await go(tester, container, '/progreso/logros');
      final medal = find.byType(MedalView).last;
      await tester.ensureVisible(medal);
      await settle(tester);
      await tester.tap(medal);
      await settle(tester);
      // Se guarda «ya vi cómo se calculan» y la lista de abajo se arma de nuevo.
      container.read(localFlagProvider(UiFlag.ranksIntroSeen).notifier).set(true);
      await settle(tester);
      await tester.tap(find.text('Compartir').last);
      await settle(tester);
      expect(_at(container), startsWith('/compartir/medalla/'));
    });

    testWidgets('la sesión y la ruta muestran las medallas que ganaron, salvo que estén ocultas', (tester) async {
      final container = await _boot(tester, samples: false);
      final now = DateTime.now().millisecondsSinceEpoch;
      await tester.runAsync(() => container.read(cardioActivitiesProvider.notifier).add(manualActivity(id: 'r1', discipline: Discipline.running, startedAt: now - 3600000, seconds: 1800, km: 5, rpe: 6, title: 'Trote', now: now)));
      await go(tester, container, '/cardio/historial/r1');
      expect(find.text('Medalla ganada'), findsOneWidget);
      await tap(tester, find.text('Primeros 5 km'));
      // Ya está en la ruta: no ofrece ir a verla.
      expect(find.textContaining('La ganaste el '), findsOneWidget);
      expect(find.text('Ver la sesión'), findsNothing);

      await tester.runAsync(() => container.read(awardsActionsProvider).setShowRanks(false));
      await go(tester, container, '/cardio');
      await go(tester, container, '/cardio/historial/r1');
      expect(find.text('Medalla ganada'), findsNothing);
    });

    testWidgets('las marcas se buscan por ejercicio y se filtran por parte', (tester) async {
      final container = await _boot(tester, weeks: 20);
      await go(tester, container, '/progreso/logros/marcas');
      expect(find.text('Running'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'sentadilla');
      await settle(tester);
      expect(find.text('Sentadilla con barra'), findsOneWidget);
      expect(find.text('Press de banca con barra'), findsNothing);
      expect(find.text('Running'), findsNothing);
      await tester.tap(find.byTooltip('Borrar la búsqueda'));
      await settle(tester);
      expect(find.text('Running'), findsOneWidget);
    });

    testWidgets('el desafío del mes se puede cambiar, aceptar y dejar', (tester) async {
      final container = await _boot(tester);
      await go(tester, container, '/progreso/logros');
      final first = container.read(monthlyChallengeProvider)!.goal;
      await tap(tester, find.text('Otro'));
      expect(find.text(first.title), findsNothing);
      await tap(tester, find.text('Acepto'));
      final accepted = container.read(monthlyChallengeProvider)!;
      expect(accepted.accepted, isTrue);
      expect(accepted.goal.kind, isNot(first.kind));
      await tap(tester, find.byTooltip('Dejar el desafío'));
      expect(container.read(monthlyChallengeProvider), isNull);
      expect(find.text('Desafío del mes'), findsNothing);
      expect(container.read(settingsDocProvider(SettingsDoc.challenge)).requireValue['month'], todayKey().substring(0, 7));
      await tester.pump(const Duration(seconds: 6));
    });
  });

  testWidgets('la racha se puede ocultar en toda la app', (tester) async {
    final container = await _boot(tester);
    await go(tester, container, '/');
    expect(find.text('Racha'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Racha: ')), findsWidgets);
    await container.read(awardsActionsProvider).setShowStreak(false);
    await settle(tester);
    expect(find.text('Racha'), findsNothing);
    expect(find.descendant(of: find.byType(StreakChip), matching: find.byType(Icon)), findsNothing);
    await go(tester, container, '/progreso/calendario');
    expect(find.textContaining('seguidos'), findsNothing);
    expect(container.read(homeWidgetDataProvider)!.streak, -1);
  });
}
