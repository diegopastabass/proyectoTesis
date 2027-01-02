// Cómo se abre y se cierra cada pantalla: la transición del iPhone, el gesto de volver y lo que
// queda debajo.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:asistente_deportivo/app/navigation.dart';
import 'package:asistente_deportivo/features/awards/awards_page.dart';
import 'package:asistente_deportivo/features/muscles/muscle_page.dart';
import 'package:asistente_deportivo/features/muscles/muscles_page.dart';
import 'package:asistente_deportivo/features/settings/settings_page.dart';
import 'package:asistente_deportivo/features/strength/routine_preview_page.dart';
import 'package:asistente_deportivo/ui/widgets.dart';

import 'support/app_harness.dart';

void main() {
  /// Desliza desde el borde izquierdo hasta soltar en `to`.
  Future<void> swipeBack(WidgetTester tester, {double to = 320}) async {
    final finger = await tester.startGesture(const Offset(4, 420));
    for (var x = 4.0; x < to; x += 40) {
      await finger.moveBy(const Offset(40, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await finger.up();
    await settle(tester);
  }

  testWidgets('todas las rutas abren con AppPage: con `builder` no habría transición ni gesto de volver', (tester) async {
    final container = await bootApp(tester);
    final direct = <String>[];
    void check(List<RouteBase> routes) {
      for (final r in routes) {
        if (r case GoRoute(:final path, builder: _?)) direct.add(path);
        if (r case StatefulShellRoute(builder: _?)) direct.add('marco');
        check(r.routes);
      }
    }

    check(container.read(routerProvider).configuration.routes);
    expect(direct, isEmpty);
  });

  testWidgets('una pantalla entra deslizándose y se devuelve desde el borde', (tester) async {
    final container = await bootApp(tester);
    final router = container.read(routerProvider);
    for (final (from, to, page) in [('/', '/ajustes', SettingsPage), ('/progreso/musculos', '/progreso/musculos/chest', MusclePage)]) {
      await go(tester, container, from);
      router.push(to).ignore();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final arriving = tester.getTopLeft(find.byType(page)).dx;
      expect(arriving, greaterThan(20), reason: '$to no se desliza');
      // Viene completa: sus bloques no aparecen de a poco mientras se mueve.
      final blocks = find.descendant(of: find.byType(page), matching: find.byType(Entrance));
      expect(blocks, findsWidgets);
      for (final block in blocks.evaluate()) {
        expect(tester.widget<Opacity>(find.descendant(of: find.byWidget(block.widget), matching: find.byType(Opacity)).first).opacity, 1);
      }
      await settle(tester);
      expect(tester.getTopLeft(find.byType(page)).dx, 0);

      // Si se suelta antes de la mitad, se queda.
      await swipeBack(tester, to: 60);
      expect(find.byType(page), findsOneWidget);
      await swipeBack(tester);
      expect(find.byType(page), findsNothing);
      expect(router.state.uri.path, from);
    }
  });

  testWidgets('al taparse, la pantalla de abajo no se dibuja de nuevo', (tester) async {
    final container = await bootApp(tester);
    final router = container.read(routerProvider);
    // Con y sin partes que cambian según la dirección.
    for (final from in ['/progreso/cuerpo', '/diario', '/progreso/musculos']) {
      await go(tester, container, from);
      final below = find.byType(PageBody).evaluate().toSet();
      expect(below, isNotEmpty);
      final redrawn = <Element>{};
      debugOnRebuildDirtyWidget = (e, _) => redrawn.add(e);
      router.push('/ajustes/creditos').ignore();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await settle(tester);
      router.pop();
      await settle(tester);
      debugOnRebuildDirtyWidget = null;
      expect(redrawn, isNotEmpty);
      expect(redrawn.intersection(below), isEmpty, reason: from);
      expect(below.every((e) => e.mounted), isTrue);
    }
  });

  testWidgets('una sección abierta encima de otra pantalla trae su título y cómo volver', (tester) async {
    final container = await bootApp(tester, historyWeeks: 6);
    await go(tester, container, '/fuerza/historial/demo-w1');
    await tap(tester, find.text('Puntos de rango'));
    expect(find.byType(AwardsPage), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Logros'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.text('Puntos de rango'), findsOneWidget);
  });

  testWidgets('desde la vista previa se consultan los músculos y se vuelve a ella', (tester) async {
    final container = await bootApp(tester, historyWeeks: 6);
    final router = container.read(routerProvider);
    await go(tester, container, '/fuerza/previa/demo-pecho');
    tester.element(find.byType(RoutinePreviewPage)).openDetail('/progreso/musculos?capa=recovery');
    await settle(tester);
    expect(find.widgetWithText(AppBar, 'Músculos'), findsOneWidget);
    final row = find.descendant(of: find.byType(MusclesPage), matching: find.text('Pecho'));
    await tap(tester, row.last);
    expect(find.byType(MusclePage), findsOneWidget);
    router.pop();
    await settle(tester);
    router.pop();
    await settle(tester);
    expect(find.byType(RoutinePreviewPage), findsOneWidget);
  });

  testWidgets('cancelar sin una pantalla debajo no falla: abre la que corresponde', (tester) async {
    final container = await bootApp(tester);
    final router = container.read(routerProvider);
    await go(tester, container, '/ajustes/datos/eliminar');
    await tap(tester, find.text('Cancelar'));
    expect(router.state.uri.path, '/ajustes/datos');
    await go(tester, container, '/premium');
    await tap(tester, find.text('Seguir con el plan gratuito'));
    expect(router.state.uri.path, '/ajustes');
  });
}
