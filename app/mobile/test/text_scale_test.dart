// RNF-18: con la letra normal y con la letra al doble (Ajustes de iOS › Texto más grande) ninguna
// pantalla se desborda en el ancho de un iPhone, corta un nombre o una cifra, ni parte una
// palabra en dos líneas.
import 'package:asistente_deportivo/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';
import 'support/routes.dart';

void main() {
  // 1,06 imita a San Francisco, la letra del iPhone, algo más ancha que Roboto.
  for (final (scale, language) in [for (final s in [1.06, 1.35, 2.0]) for (final l in ['es', 'en']) (s, l)]) {
    testWidgets('texto al ${(scale * 100).round()} % ($language)', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final container = await bootApp(tester, locales: [Locale(language)], location: FakeLocation());
      final problems = <String>{};
      var where = '';
      final previous = FlutterError.onError;
      FlutterError.onError = (d) => d.exceptionAsString().contains('overflowed') ? problems.add('$where: ${d.exceptionAsString().split('\n').first} ${_place(d)}') : previous!(d);

      Future<void> visit(String route) async {
        where = route;
        await go(tester, container, route);
        for (final (e, p) in _paragraphs()) {
          final text = p.text.toPlainText();
          if (p.didExceedMaxLines && !_mayBeCut(e)) problems.add('$where: se corta «$text»');
          if (_splitWord(p) case final word?) problems.add('$where: se parte «$word» en «$text»');
        }
      }

      // Primero al alto de un iPhone; después, tan alta que se arman las pantallas completas.
      for (final height in [844.0, 3000.0]) {
        tester.view.physicalSize = Size(390 * 3, height * 3);
        await settle(tester);
        for (final route in realRoutes) {
          await visit(route);
        }
      }
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      // Una sesión y una ruta en curso, que se abren desde otra pantalla.
      container.read(activeWorkoutProvider.notifier).set(workoutFromRoutine(container.read(routinesProvider).value!.first, DateTime.now().millisecondsSinceEpoch));
      await visit('/fuerza/entrenar');
      await visit('/fuerza');
      container.read(activeWorkoutProvider.notifier).set(null);
      await tester.runAsync(() => container.read(recordingProvider.notifier).start(Discipline.running));
      await visit('/cardio/grabar');
      await tester.runAsync(() => container.read(recordingProvider.notifier).discard());
      FlutterError.onError = previous;
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }
}

/// Archivo y línea del widget que se desbordó.
String _place(FlutterErrorDetails d) => RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch(d.toDiagnosticsNode().toStringDeep())?[0] ?? '';

Iterable<(Element, RenderParagraph)> _paragraphs() => [
      for (final e in find.byType(RichText).evaluate())
        if (e.renderObject case final RenderParagraph p when p.hasSize) (e, p),
    ];

/// Las pistas y los rótulos de los campos siempre van en una línea, y hay resúmenes que se
/// abrevian a propósito.
bool _mayBeCut(Element e) {
  var accepted = false;
  e.visitAncestorElements((a) {
    final w = a.widget;
    accepted = w is InputDecorator || (w is ShortText && w.largeLines != null);
    return !accepted;
  });
  return accepted;
}

/// La primera palabra o cifra que empieza en una línea y termina en otra.
String? _splitWord(RenderParagraph p) {
  final text = p.text.toPlainText();
  for (final m in RegExp(r'[\p{L}\p{N}]+', unicode: true).allMatches(text)) {
    final boxes = p.getBoxesForSelection(TextSelection(baseOffset: m.start, extentOffset: m.end));
    if (boxes.length > 1 && boxes.last.top > boxes.first.bottom - 2) return m[0];
  }
  return null;
}
