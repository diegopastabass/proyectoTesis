// Barra sobre el teclado numérico: pasar de campo y cerrarlo sin buscar dónde tocar.
import 'package:asistente_deportivo/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

const _iphone = TargetPlatformVariant({TargetPlatform.iOS});

/// Lo que tapa el teclado, en puntos.
void _keyboard(WidgetTester tester, double height) {
  tester.view.viewInsets = FakeViewPadding(bottom: height * tester.view.devicePixelRatio);
  addTearDown(tester.view.resetViewInsets);
}

Finder _field(String label) => find.ancestor(of: find.text(label), matching: find.byType(NumberField));

bool _editing(WidgetTester tester, String label) => tester.widget<EditableText>(find.descendant(of: _field(label), matching: find.byType(EditableText))).focusNode.hasFocus;

void main() {
  testWidgets('pasa por los campos en el orden en que se leen y termina con «Listo»', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/cardio/manual');
    expect(find.text('Listo'), findsNothing);

    await tester.tap(_field('Horas'));
    _keyboard(tester, 300);
    await settle(tester);
    for (final next in ['Minutos', 'Segundos', 'Distancia, km (opcional)', 'Desnivel, m (opcional)']) {
      await tester.tap(find.text('Siguiente'));
      await settle(tester);
      expect(_editing(tester, next), isTrue, reason: next);
      // Lo que se escribe queda sobre la barra, no debajo.
      expect(tester.getRect(_field(next)).bottom, lessThanOrEqualTo(tester.getRect(find.text('Listo')).top), reason: next);
    }
    await tester.tap(find.text('Listo'));
    _keyboard(tester, 0);
    await settle(tester);
    expect(_editing(tester, 'Desnivel, m (opcional)'), isFalse);
    expect(find.text('Listo'), findsNothing);
  }, variant: _iphone);

  testWidgets('en el último campo solo queda «Listo»', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/ajustes/gimnasios');
    showDialog<void>(context: tester.element(find.text('Agregar gimnasio')), builder: (_) => const AlertDialog(content: NumberField(label: 'Peso'))).ignore();
    await settle(tester);
    await tester.tap(_field('Peso'));
    _keyboard(tester, 300);
    await settle(tester);
    expect((find.text('Siguiente').evaluate().length, find.text('Listo').evaluate().length), (0, 1));
  }, variant: _iphone);

  testWidgets('no aparece con el teclado de letras ni con uno externo', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/retos/nuevo');
    await tester.tap(find.widgetWithText(TextField, 'Nombre del reto'));
    _keyboard(tester, 300);
    await settle(tester);
    expect(find.text('Listo'), findsNothing, reason: 'ese teclado ya tiene su tecla');

    await go(tester, container, '/cardio/manual');
    _keyboard(tester, 0);
    await tester.tap(_field('Horas'));
    await settle(tester);
    expect(find.text('Listo'), findsNothing, reason: 'sin teclado en la pantalla no hay nada que cerrar');
  }, variant: _iphone);
}
