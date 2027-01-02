// Explora la app como alguien que no la conoce: en cada pantalla, a distintas alturas, toca lo que
// haya a la vista. Lo que falla al abrir, al cerrar o al combinar dos cosas no aparece con solo
// mostrarla. Los toques salen de una semilla: si algo falla, se repite igual.
import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';
import 'support/routes.dart';

/// Lo que se toca a la vista: su nombre y su centro.
List<(String, Offset)> _controls(WidgetTester tester) {
  final out = <(String, Offset)>[];
  final screen = Offset.zero & (tester.view.physicalSize / tester.view.devicePixelRatio);
  void visit(SemanticsNode n, Matrix4 outer) {
    final transform = n.transform == null ? outer : outer.multiplied(n.transform!);
    final data = n.getSemanticsData();
    final center = MatrixUtils.transformRect(transform, n.rect).center / tester.view.devicePixelRatio;
    if (data.hasAction(SemanticsAction.tap) && !data.flagsCollection.isHidden && screen.contains(center)) {
      out.add(((data.label.isNotEmpty ? data.label : data.tooltip).split('\n').first, center));
    }
    n.visitChildren((c) {
      visit(c, transform);
      return true;
    });
  }

  final root = RendererBinding.instance.renderViews.first.owner?.semanticsOwner?.rootSemanticsNode;
  if (root != null) visit(root, Matrix4.identity());
  return out;
}

void main() {
  Future<void> explore(WidgetTester tester, {required bool withData, required int seed}) async {
    final container = await bootApp(tester, historyWeeks: withData ? 6 : 0, withSampleData: withData);
    final random = Random(seed);
    final failures = <String>[];
    Future<void> frames(int n) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    void check(String where) {
      if (tester.takeException() case final e?) failures.add('$where: ${'$e'.split('\n').first}');
    }

    for (final (i, route) in [...realRoutes, ...otherRoutes, ...peopleRoutes].indexed) {
      // Cada pantalla, a una altura distinta con cada semilla.
      final height = [1.0, 0.45, 0.0][(i + seed) % 3];
      container.read(routerProvider).go('/');
      await frames(3);
      container.read(routerProvider).go(route);
      await frames(7);
      for (final e in find.byType(Scrollable).evaluate().toList()) {
        final position = ((e as StatefulElement).state as ScrollableState).position;
        if (position.axis == Axis.vertical && position.hasContentDimensions && position.maxScrollExtent.isFinite) position.jumpTo(position.maxScrollExtent * height);
      }
      await frames(2);
      check(route);
      final controls = _controls(tester);
      for (var k = 0; k < 2 && controls.isNotEmpty; k++) {
        final (name, center) = controls.removeAt(random.nextInt(controls.length));
        await tester.tapAt(center);
        await frames(6);
        check('$route, a ${(height * 100).round()} %, «$name»');
      }
    }
    await settle(tester);
    check('al terminar');
    expect(failures, isEmpty, reason: failures.join('\n'));
  }

  testWidgets('con historial', (tester) => explore(tester, withData: true, seed: 13));
  testWidgets('con una cuenta nueva', (tester) => explore(tester, withData: false, seed: 11));
}
