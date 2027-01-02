// R33: la app completa en inglés, y el cambio de idioma sin reiniciarla.
import 'package:asistente_deportivo/app/language.dart';
import 'package:asistente_deportivo/app/shell_header.dart';
import 'package:asistente_deportivo/platform/home_widget/home_widget_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';
import 'support/routes.dart';
import 'support/voice_over.dart';

const _english = [Locale('en', 'US')];

/// Lo que escribió la persona (los datos de ejemplo) queda en español, y el nombre del idioma.
final _written = [
  'Rutina de pecho', 'Carrera de la mañana', 'Ruta en bici de la mañana', 'Trekking de la mañana', 'Usuario de prueba', 'demo@local', 'Español',
  for (final p in simPosts) ...[p.title, p.text],
  for (final u in simUsers) ...[u.name, u.bio],
]..sort((a, b) => b.length.compareTo(a.length)); // Primero lo más largo: «Rutina de pecho y empuje» antes que «Rutina de pecho».

/// Lo que se escribe igual en los dos idiomas: nombres propios, palabras compartidas e iniciales.
final _shared = {
  'NutriApp', 'App Store', 'Open Food Facts', 'OpenStreetMap', 'FoodData Central', 'free-exercise-db', 'muscle_mapper', 'Ryan Graves', 'CC BY 4.0', 'ODbL', 'English',
  'Cardio', 'Running', 'Core', 'Premium', 'Snack', 'Total', 'Granola', 'Hummus', 'Kilos (kg)', 'KG', 'REPS',
  'M', 'S', 'U', 'ABCD-2345', for (final u in simUsers) u.initials,
};

/// Cantidades con su unidad ("232 pts", "10 reps").
final _amount = RegExp(r'\b(kcal|kg|g|mg|ml|l|km|m|cm|min|h|s|d|bpm|rpm|w|reps|pts)\b', caseSensitive: false);

/// Señales de español. Las palabras sueltas se eligieron porque no existen en inglés.
final _spanish = RegExp(r'[áéíóúñ¿¡]|\b(de|la|el|los|las|para|con|tu|tus|una|que|hoy|día|sin|por|del|agua|semana|series|rutina)\b', caseSensitive: false);

String _withoutWritten(String text) => _written.fold(text, (t, w) => t.replaceAll(w, ''));

/// Todo lo que se ve o lee VoiceOver en la pantalla.
Set<String> _texts(WidgetTester tester) {
  final out = <String>{};
  for (final e in find.byType(RichText).evaluate()) {
    out.add((e.widget as RichText).text.toPlainText());
  }
  void visit(SemanticsNode n) {
    out.addAll([n.label, n.hint, n.tooltip, n.value]);
    n.visitChildren((c) {
      visit(c);
      return true;
    });
  }

  final root = RendererBinding.instance.renderViews.first.owner?.semanticsOwner?.rootSemanticsNode;
  if (root != null) visit(root);
  return out..remove('');
}

void main() {
  testWidgets('ninguna pantalla mezcla los idiomas ni deja un control sin anunciar', (tester) async {
    final semantics = tester.ensureSemantics();
    final silent = <String>{};
    final container = await bootApp(tester, locales: _english);
    // Tan alta como para ver las pantallas completas, sin desplazarse.
    tester.view.physicalSize = const Size(390 * 3, 3000 * 3);

    /// Cada línea de cada pantalla, con la primera ruta donde aparece.
    Future<Map<String, String>> walk() async {
      final out = <String, String>{};
      for (final route in [...realRoutes, ...otherRoutes]) {
        await go(tester, container, route);
        silent.addAll([for (final p in voiceOverProblems().take(3)) '$route: $p']);
        for (final t in _texts(tester)) {
          for (final line in t.split('\n')) {
            out.putIfAbsent(line.trim(), () => route);
          }
        }
      }
      return out;
    }

    List<String> list(Map<String, String> texts, bool Function(String text) where) => [
          for (final MapEntry(key: text, value: route) in texts.entries)
            if (where(_withoutWritten(text))) '$route: $text',
        ];

    final english = await walk();
    for (final route in peopleRoutes) {
      await go(tester, container, route);
      silent.addAll([for (final p in voiceOverProblems().take(3)) '$route: $p']);
    }
    expect(silent, isEmpty, reason: silent.join('\n'));
    expect(list(english, _spanish.hasMatch), isEmpty, reason: 'español en un iPhone en inglés');

    // Lo que no cambia al pasar a español es un texto sin traducir o una clave interna a la vista.
    container.read(languageChoiceProvider.notifier).set(LanguageChoice.es);
    await settle(tester);
    final spanish = await walk();
    semantics.dispose();
    final equal = {for (final e in english.entries) if (spanish.containsKey(e.key) && !_shared.contains(e.key)) e.key: e.value};
    expect(list(equal, (t) => t.replaceAll(_amount, '').contains(RegExp('[A-Za-z]'))), isEmpty, reason: 'igual en los dos idiomas');
  });

  testWidgets('se cambia en Ajustes y vuelve a escribirse todo, sin reiniciar', (tester) async {
    final widgets = _Widgets();
    final container = await bootApp(tester, overrides: [homeWidgetServiceProvider.overrideWithValue(widgets)]);
    await go(tester, container, '/diario');
    final spanishLine = tester.getSize(find.byKey(SectionTabs.lineKey)).width;
    expect(find.text('Diario'), findsWidgets);

    container.read(languageChoiceProvider.notifier).set(LanguageChoice.en);
    await settle(tester);
    expect(find.text('Diary'), findsWidgets);
    expect(find.text('Diario'), findsNothing);
    // La línea bajo la sección se vuelve a medir con el texto nuevo.
    expect(tester.getSize(find.byKey(SectionTabs.lineKey)).width, isNot(spanishLine));
    expect(widgets.last?.language, 'en');

    // Queda guardado y se puede volver al idioma del iPhone.
    expect(container.read(localStoreProvider).language, 'en');
    container.read(languageChoiceProvider.notifier).set(LanguageChoice.system);
    await settle(tester);
    expect(find.text('Diario'), findsWidgets);
  });

  testWidgets('la lista en inglés encuentra los alimentos y los guarda con su nombre', (tester) async {
    final container = await bootApp(tester, locales: _english);
    await go(tester, container, '/registrar');
    await tester.enterText(find.byType(TextField).first, '1 cup of rice\n2 eggs\n1 medium tomato');
    await settle(tester);
    await tap(tester, find.text('Read as a list: 3 foods'));
    expect(find.text('Cooked white rice'), findsWidgets);
    expect(find.text('Tomato'), findsWidgets);
    expect(find.text('Arroz blanco cocido'), findsNothing);
  });

  testWidgets('las sesiones guardadas muestran los ejercicios del catálogo en inglés; las rutinas, como se escribieron', (tester) async {
    final container = await bootApp(tester, locales: _english);
    await go(tester, container, '/fuerza/historial/demo-w1');
    expect(find.textContaining('Bench Press', findRichText: true), findsWidgets);
    expect(find.textContaining('Press de banca', findRichText: true), findsNothing);
    expect(container.read(routinesProvider).value!.map((r) => r.name), contains('Rutina de pecho'));
  });
}

class _Widgets implements HomeWidgetService {
  HomeWidgetData? last;

  @override
  Future<void> update(HomeWidgetData data) async => last = data;
}
