// Seguimiento corporal en la app completa (R25): revisión de la semana, medidas por lado,
// fotos con pose, números ocultos y Face ID.
import 'dart:convert';

import 'package:asistente_deportivo/app/body_providers.dart';
import 'package:asistente_deportivo/app/privacy.dart';
import 'package:asistente_deportivo/core/body/measurements.dart';
import 'package:asistente_deportivo/core/body/photos.dart';
import 'package:asistente_deportivo/features/nutrition/progress_photos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

/// Un PNG de 1 × 1.
final _pixel = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

void main() {
  /// Cuatro semanas comiendo `kcal` por día, con el peso estable.
  Future<void> month(WidgetTester tester, ProviderContainer c, {double kcal = 2000, double kg = 78}) async {
    final actions = c.read(nutritionActionsProvider);
    await tester.runAsync(() async {
      for (var i = 1; i <= 28; i++) {
        final date = addDays(todayKey(), -i);
        await actions.addEntries(date, [
          for (final meal in [MealSlot.desayuno, MealSlot.almuerzo, MealSlot.cena])
            NewDiaryEntry(kind: EntryKind.food, refId: '', name: 'Comida', grams: 0, macros: Macros(kcal: kcal / 3, protein: 40, carbs: 70, fat: 20, fiber: 8), meal: meal),
        ]);
        if (i.isOdd) await actions.saveWeight(WeightEntry(date: date, kg: kg));
      }
    });
    await settle(tester);
  }

  /// Todo lo que se lee en la pantalla, incluido lo que solo dice VoiceOver.
  Iterable<String> texts(WidgetTester tester) sync* {
    for (final w in tester.allWidgets) {
      if (w is RichText) yield w.text.toPlainText();
      if (w is Semantics && w.properties.label != null) yield w.properties.label!;
    }
  }

  group('revisión de la semana', () {
    testWidgets('propone metas con el gasto medido, y solo cambian al aceptar', (tester) async {
      final container = await bootApp(tester, withSampleData: false);
      await month(tester, container);
      await tester.runAsync(() => container.read(nutritionActionsProvider).saveGoals(
            Goals(ranges: {for (final k in MacroKey.values) k: k == MacroKey.kcal ? const Range(2400, 2600) : defaultGoals.range(k)}, weights: defaultGoals.weights),
          ));
      await go(tester, container, '/progreso/cuerpo');
      expect(find.text('Revisión de la semana'), findsOneWidget);
      await tap(tester, find.text('Revisión de la semana'));
      expect(find.text('Te conviene comer un poco menos.'), findsOneWidget);
      expect(find.text('7 de 7 días anotados'), findsOneWidget);
      expect(find.text('Cerca de 2000 kcal'), findsOneWidget);
      // Nada cambió por entrar.
      expect(container.read(goalsProvider).value!.range(MacroKey.kcal), const Range(2400, 2600));

      await tap(tester, find.text('Usar las metas nuevas'));
      final kcal = container.read(goalsProvider).value!.range(MacroKey.kcal);
      expect((kcal.min + kcal.max) / 2, closeTo(2350, 10), reason: 'a lo más 150 kcal por semana');
      expect(find.text('Revisada: usas las metas nuevas'), findsOneWidget);
      expect(container.read(reviewPendingProvider), isFalse);

      await tester.tap(find.text('Deshacer'));
      await settle(tester);
      expect(container.read(goalsProvider).value!.range(MacroKey.kcal), const Range(2400, 2600));
      expect(find.text('Revisada: sigues con tus metas'), findsOneWidget);
    });

    testWidgets('con pocos datos dice qué falta y no propone nada', (tester) async {
      final container = await bootApp(tester, withSampleData: false);
      await tester.runAsync(() async {
        final actions = container.read(nutritionActionsProvider);
        await actions.saveWeight(WeightEntry(date: addDays(todayKey(), -8), kg: 80));
        await actions.addEntries(addDays(todayKey(), -8), [
          const NewDiaryEntry(kind: EntryKind.food, refId: '', name: 'Comida', grams: 0, macros: Macros(kcal: 1800, protein: 100, carbs: 200, fat: 60, fiber: 20), meal: MealSlot.almuerzo),
        ]);
      });
      await go(tester, container, '/progreso/revision');
      expect(find.text('Todavía no se puede medir'), findsOneWidget);
      expect(find.text('Faltan 13 días con comida anotada: llevas 1 de 14 en las últimas 4 semanas'), findsOneWidget);
      expect(find.text('Faltan 2 pesajes'), findsOneWidget);
      expect(find.text('Usar las metas nuevas'), findsNothing);
    });
  });

  testWidgets('medidas: fecha y lados, con el promedio y cada lado en el gráfico', (tester) async {
    final container = await bootApp(tester, withSampleData: false);
    await tester.runAsync(() => container.read(nutritionActionsProvider).saveMeasurement(MeasurementEntry.of(addDays(todayKey(), -30), const {}, {
          BodyMeasure.arm: {Side.left: 33, Side.right: 34},
        })));
    await go(tester, container, '/progreso/cuerpo');
    await tap(tester, find.widgetWithText(TextButton, 'Registrar'));
    // No se anota en el futuro.
    expect(tester.widget<IconButton>(find.ancestor(of: find.byIcon(Icons.chevron_right), matching: find.byType(IconButton)).last).onPressed, isNull);
    await tap(tester, find.byTooltip('Día anterior').last);
    final left = find.widgetWithText(TextField, 'Izquierda').first, right = find.widgetWithText(TextField, 'Derecha').first;
    await tester.ensureVisible(left);
    await tester.enterText(left, '34');
    await tester.enterText(right, '35');
    await tap(tester, find.text('Guardar').last);
    final saved = container.read(measurementsProvider).value!.last;
    expect(saved.date, addDays(todayKey(), -1));
    expect([saved.value(BodyMeasure.arm), saved.value(BodyMeasure.arm, Side.right)], [34.5, 35]);
    expect(find.textContaining('izq. 34 · der. 35'), findsOneWidget);
    await tap(tester, find.text('Derecha'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('fotos: la cámara muestra la silueta y la anterior, y se compara la misma pose', (tester) async {
    final device = FakeDevice(photo: _pixel);
    final container = await bootApp(tester, withSampleData: false, device: device);
    await go(tester, container, '/progreso/cuerpo');
    Future<void> shoot(String pose) async {
      await tap(tester, find.text('Agregar'));
      await tap(tester, find.text(pose));
      await tester.tap(find.text('Sacar foto'));
      // Dibujar la silueta y leer la foto ocurren fuera del reloj simulado.
      for (var i = 0; i < 40 && find.text('Guardar foto').evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await settle(tester);
      }
      await tester.tap(find.text('Guardar foto'));
      await settle(tester);
      // Que se vaya el aviso, que tapa lo de abajo.
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
    }

    await shoot('Lado');
    expect(find.text('Comparar antes y ahora'), findsNothing, reason: 'hace falta otra');
    await shoot('Frente');
    await shoot('Lado');
    expect(device.guides, [(guide: true, ghost: false), (guide: true, ghost: false), (guide: true, ghost: true)]);
    final photos = container.read(progressPhotosProvider).value!;
    expect([for (final p in photos) p.pose], [PhotoPose.side, PhotoPose.front, PhotoPose.side]);

    await tap(tester, find.text('Comparar antes y ahora'));
    final page = tester.widget<ComparePhotosPage>(find.byType(ComparePhotosPage));
    expect([page.before, page.after], [0, 2]);
    // Con VoiceOver el divisor se mueve de a 10 %.
    final handle = tester.ensureSemantics();
    final slider = find.bySemanticsLabel('Divisor entre antes y ahora');
    expect(tester.getSemantics(slider), isSemantics(isSlider: true, value: '50 % ahora', hasIncreaseAction: true, hasDecreaseAction: true));
    tester.semantics.increase(find.semantics.byLabel('Divisor entre antes y ahora'));
    await tester.pump();
    expect(tester.getSemantics(slider), isSemantics(value: '60 % ahora'));
    handle.dispose();
    await tester.drag(find.byType(PhotoSlider), const Offset(-120, 0));
    await tester.tap(find.byType(BackButton));
    await settle(tester);

    // Borrar y deshacer conserva la pose.
    await tap(tester, find.textContaining('· Lado').first);
    await tester.tap(find.byTooltip('Eliminar foto'));
    await settle(tester);
    expect(container.read(progressPhotosProvider).value, hasLength(2));
    await tester.tap(find.text('Deshacer'));
    await settle(tester);
    expect([for (final p in container.read(progressPhotosProvider).value!) p.pose].where((p) => p == PhotoPose.side), hasLength(2));
  });

  testWidgets('sin calorías ni peso a la vista, se sigue anotando', (tester) async {
    final container = await bootApp(tester, historyWeeks: 8);
    container.read(localFlagProvider(UiFlag.kcalHidden).notifier).set(true);
    container.read(localFlagProvider(UiFlag.weightHidden).notifier).set(true);
    await settle(tester);
    expect(shown, const Shown(kcal: false, weight: false));
    for (final route in ['/', '/diario', '/registrar', '/objetivos', '/recetas', '/progreso', '/progreso/cuerpo', '/progreso/resumenes', '/progreso/comparar', '/progreso/revision', '/perfil', '/cardio/historial/demo-running-1', '/pasos']) {
      await go(tester, container, route);
      final seen = texts(tester).where((t) => RegExp('kcal|calor[ií]as', caseSensitive: false).hasMatch(t) && !t.contains('gasto')).toList();
      expect(seen, isEmpty, reason: route);
    }
    await go(tester, container, '/progreso/cuerpo');
    expect(texts(tester).where((t) => RegExp(r'\d ?kg').hasMatch(t)), isEmpty);
    await tester.enterText(find.byType(TextField).first, '81,5');
    await settle(tester);
    await tap(tester, find.widgetWithIcon(IconButton, Icons.add).first);
    expect(container.read(weightsProvider).value!.last.kg, 81.5);
    expect(texts(tester).where((t) => t.contains('81,5')), isEmpty);
    // Se vuelve a mostrar desde la misma pantalla.
    await tap(tester, find.text('Mostrar'));
    expect(shown.weight, isTrue);
    expect(texts(tester).where((t) => t.contains('81,5 kg')), isNotEmpty);
  });

  testWidgets('Face ID: protege fotos y medidas, y vuelve a pedirlo al regresar', (tester) async {
    final device = FakeDevice(passcode: false);
    final container = await bootApp(tester, device: device);
    await go(tester, container, '/ajustes');
    await tap(tester, find.text('Proteger fotos y medidas'));
    expect(container.read(localFlagProvider(UiFlag.bodyLocked)), isFalse);
    expect(find.text('Este dispositivo no tiene un código configurado.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));

    device.passcode = true;
    await tap(tester, find.text('Proteger fotos y medidas'));
    expect(container.read(localFlagProvider(UiFlag.bodyLocked)), isTrue);
    await go(tester, container, '/progreso/cuerpo');
    expect(find.text('Medidas'), findsOneWidget, reason: 'se acaba de identificar');

    // Al volver a abrir la app parte bloqueado.
    container.invalidate(bodyLockProvider);
    await settle(tester);
    expect(find.text('Medidas'), findsNothing);
    expect(find.text('Fotos y medidas protegidas'), findsOneWidget);
    device.accepts = false;
    await tap(tester, find.text('Desbloquear'));
    expect(find.text('Medidas'), findsNothing);
    device.accepts = true;
    await tap(tester, find.text('Desbloquear'));
    expect(find.text('Medidas'), findsOneWidget);
    expect(device.asked, 3);

    // Apagarlo también pide Face ID.
    device.accepts = false;
    await go(tester, container, '/ajustes');
    await tap(tester, find.text('Proteger fotos y medidas'));
    expect(container.read(localFlagProvider(UiFlag.bodyLocked)), isTrue);
  });
}
