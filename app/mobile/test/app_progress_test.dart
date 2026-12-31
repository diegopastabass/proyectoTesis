// Resúmenes, imágenes para compartir, comparación y línea de tiempo (R27, R28, CU-43).

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:asistente_deportivo/app/progress_providers.dart';
import 'package:asistente_deportivo/core/progress/period.dart';
import 'package:asistente_deportivo/core/progress/summary.dart';
import 'package:asistente_deportivo/features/nutrition/progress_photos.dart' show galleryProvider;
import 'package:asistente_deportivo/features/share/card_face.dart';
import 'package:asistente_deportivo/features/share/share_image.dart';
import 'package:asistente_deportivo/features/share/share_page.dart';
import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderContainer;
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

String _at(ProviderContainer c) => c.read(routerProvider).state.uri.path;

List<String> _texts(WidgetTester tester) => [for (final t in tester.widgetList<Text>(find.byType(Text))) t.data ?? t.textSpan?.toPlainText() ?? ''];

/// Una foto de un solo color.
Future<Uint8List> _photo() async {
  final r = ui.PictureRecorder();
  Canvas(r).drawRect(const Rect.fromLTWH(0, 0, 40, 60), Paint()..color = const Color(0xFF336699));
  final image = await r.endRecording().toImage(40, 60);
  return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}

void main() {
  /// El primer día de este mes: acaba de cerrar el anterior.
  final firstDay = Period.of(PeriodKind.month, todayKey()).from;

  group('resúmenes', () {
    testWidgets('«Hoy» avisa que cerró un período, se recorre entero y deja de avisar', (tester) async {
      final container = await bootApp(tester, historyWeeks: 20, recapNotice: true, overrides: [todayProvider.overrideWith((ref) => firstDay)]);
      final ready = container.read(recapReadyProvider)!;
      expect(ready.kind, firstDay.endsWith('-01-01') ? PeriodKind.year : PeriodKind.month);
      expect(find.text('Ya puedes ver cómo te fue'), findsOneWidget);
      await tap(tester, find.text('Ya puedes ver cómo te fue'));
      expect(_at(container), recapPath(ready));

      final cards = recapCards(ready, container.read(progressDataProvider)!, weightVisible: true);
      expect(cards, containsAll([RecapCard.cover, RecapCard.training, RecapCard.muscles, RecapCard.cardio, RecapCard.versus, RecapCard.next]));
      expect(find.bySemanticsLabel('Tarjeta 1 de ${cards.length}'), findsOneWidget);
      for (var i = 1; i < cards.length; i++) {
        await tester.tap(find.text('Siguiente'));
        await settle(tester);
        expect(tester.takeException(), isNull, reason: cards[i].name);
      }
      expect(find.text('Lo que sigue'), findsOneWidget);
      expect(find.text('Compartir'), findsNothing, reason: 'lo que sigue es para la persona');
      await tester.tap(find.text('Listo'));
      await settle(tester);
      expect(_at(container), '/');
      expect(find.text('Ya puedes ver cómo te fue'), findsNothing);
      expect(container.read(recapReadyProvider), anyOf(isNull, predicate<Period>((p) => p.to.compareTo(ready.to) > 0)), reason: 'no vuelve a avisar de lo que cerró con él');
    });

    testWidgets('la colección tiene los años, los meses y las semanas con registros', (tester) async {
      final container = await bootApp(tester, historyWeeks: 30);
      await go(tester, container, '/progreso');
      expect(find.text('Últimas 4 semanas'), findsOneWidget);
      await tap(tester, find.text('Todos'));
      expect(_at(container), '/progreso/resumenes');
      expect(find.text('Meses'), findsOneWidget);
      final last = Period.of(PeriodKind.month, todayKey()).previous;
      final name = l10n.progress.periodName(last);
      await tap(tester, find.text('${name[0].toUpperCase()}${name.substring(1)}'));
      expect(_at(container), recapPath(last));
      expect(find.text(l10n.progress.yours(last)), findsOneWidget);
    });

    testWidgets('un período sin registros lo dice, y una dirección mala vuelve a Progreso', (tester) async {
      final container = await bootApp(tester);
      await go(tester, container, '/progreso/resumen/month/2019-03-01');
      expect(find.text('Sin registros en este período'), findsOneWidget);
      await go(tester, container, '/progreso/resumen/siglo/2019-03-01');
      expect(_at(container), '/progreso');
    });

    testWidgets('con calorías y peso ocultos no aparecen en ninguna tarjeta', (tester) async {
      final container = await bootApp(tester, historyWeeks: 12);
      container.read(localFlagProvider(UiFlag.kcalHidden).notifier).set(true);
      container.read(localFlagProvider(UiFlag.weightHidden).notifier).set(true);
      final month = Period.of(PeriodKind.month, todayKey());
      for (final period in [month, month.previous]) {
        await go(tester, container, recapPath(period));
        while (find.text('Siguiente').evaluate().isNotEmpty) {
          expect(_texts(tester).where((t) => t.contains('kcal') || t == 'Tu peso'), isEmpty);
          await tester.tap(find.text('Siguiente'));
          await settle(tester);
        }
      }
    });
  });

  group('compartir', () {
    late List<Uint8List> sent;

    Future<ProviderContainer> boot(WidgetTester tester, {Uint8List? photo}) {
      sent = [];
      return bootApp(tester, historyWeeks: 12, overrides: [
        shareImageProvider.overrideWithValue((png, origin) async => sent.add(png)),
        galleryProvider.overrideWithValue(() async => photo),
      ]);
    }

    /// La imagen exportada, con el reloj de verdad: dibujarla no ocurre en el simulado.
    Future<ui.Image> export(WidgetTester tester) async {
      await Scrollable.ensureVisible(tester.element(find.widgetWithText(FilledButton, 'Compartir')), alignment: 0.5);
      await tester.pump();
      return (await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(FilledButton, 'Compartir'));
        for (var i = 0; i < 100 && sent.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        final codec = await ui.instantiateImageCodec(sent.last);
        return (await codec.getNextFrame()).image;
      }))!;
    }

    testWidgets('una sesión sale en historia y en cuadrado, con lo que la persona elige', (tester) async {
      final container = await boot(tester);
      await go(tester, container, '/fuerza/historial/${container.read(workoutsProvider).value!.last.id}');
      await tester.tap(find.byTooltip('Compartir').first);
      await settle(tester);
      expect(_at(container), startsWith('/compartir/sesion/'));
      final story = await export(tester);
      expect((story.width, story.height), (1080, 1920));
      sent.clear();
      await tap(tester, find.text('Cuadrada'));
      final square = await export(tester);
      expect((square.width, square.height), (1080, 1080));

      ShareImage image() => tester.widget(find.byType(ShareImage));
      expect(image().face.fields, containsAll([ShareField.date, ShareField.duration, ShareField.volume, ShareField.muscles, ShareField.exercises]));
      expect(find.descendant(of: find.byType(ShareImage), matching: find.text('volumen')), findsOneWidget);
      await tap(tester, find.widgetWithText(SwitchListTile, 'Volumen'));
      expect(find.descendant(of: find.byType(ShareImage), matching: find.text('volumen')), findsNothing);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('las calorías, el peso y los extremos de la ruta parten ocultos (R28.2)', (tester) async {
      expect(defaultFields.intersection({ShareField.kcal, ShareField.weight, ShareField.ends}), isEmpty);
      final container = await boot(tester);
      final month = Period.of(PeriodKind.month, todayKey()).previous;
      await go(tester, container, sharePath(ShareKind.resumen, 'month_${month.from}', card: RecapCard.body));
      final inside = find.byType(ShareImage);
      Iterable<String> texts() => [for (final t in tester.widgetList<Text>(find.descendant(of: inside, matching: find.byType(Text)))) t.data ?? ''];
      expect(texts().where((t) => t.contains('kg')), isEmpty);
      await tap(tester, find.widgetWithText(SwitchListTile, 'Mi peso'));
      expect(texts().where((t) => t.contains('kg')), isNotEmpty);

      await go(tester, container, sharePath(ShareKind.ruta, 'demo-running-1'));
      expect(tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Inicio y final')).value, isFalse);
      await tester.pump(const Duration(seconds: 5));
    });

    for (final (name, chosen) in [('una ruta se pega sobre una foto propia', true), ('sin elegir foto queda como estaba', false)]) {
      testWidgets(name, (tester) async {
        final container = await boot(tester, photo: chosen ? await tester.runAsync(_photo) : null);
        await go(tester, container, sharePath(ShareKind.ruta, 'demo-running-1'));
        ShareStyle style() => tester.widget<ShareImage>(find.byType(ShareImage)).style;
        expect(style(), ShareStyle.clear);
        await tap(tester, find.text('Tu foto'));
        expect(style(), chosen ? ShareStyle.photo : ShareStyle.clear);
        expect(find.text('Cambiar foto'), chosen ? findsOneWidget : findsNothing);
      });
    }

    testWidgets('marcas, medallas y mapa se comparten desde su pantalla', (tester) async {
      final container = await boot(tester);
      await go(tester, container, '/fuerza/ejercicios/Barbell_Bench_Press_-_Medium_Grip');
      await tester.tap(find.byTooltip(l10n.gym.exerciseOptions));
      await settle(tester);
      await tester.tap(find.text('Compartir mi marca'));
      await settle(tester);
      expect(find.text('Marca superada'), findsOneWidget);
      await go(tester, container, '/progreso/musculos?periodo=month');
      await tap(tester, find.byTooltip('Compartir'));
      expect(find.text('Lo que más trabajaste'), findsOneWidget);
      final medal = container.read(progressDataProvider)!.medals.first;
      await go(tester, container, sharePath(ShareKind.medalla, medal.id));
      expect(find.text(medal.title), findsOneWidget);
      await go(tester, container, '/compartir/medalla/ninguna');
      expect(find.text('Ya no existe lo que querías compartir'), findsOneWidget);
      await go(tester, container, '/cardio/historial/demo-running-1/exportar');
      expect(_at(container), '/compartir/ruta/demo-running-1');
    });
  });

  testWidgets('comparar parte de dos semanas completas y deja elegir otras sesiones', (tester) async {
    final container = await bootApp(tester, historyWeeks: 12);
    await go(tester, container, '/progreso/comparar');
    final last = Period.of(PeriodKind.week, todayKey()).previous;
    expect(find.text(l10n.progress.periodName(last)), findsOneWidget);
    expect(find.text(l10n.progress.periodName(last.previous)), findsOneWidget);
    expect(find.text('Sesiones'), findsOneWidget);
    await tester.tap(find.byTooltip('Anterior').first);
    await settle(tester);
    expect(find.text(l10n.progress.periodName(last.previous.previous)), findsOneWidget);

    await tap(tester, find.text('Fuerza').last);
    final workouts = container.read(workoutsProvider).value!;
    expect(find.text('Mejor serie de cada ejercicio'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.unfold_more).first);
    await settle(tester);
    expect(find.text('Elegir sesión'), findsOneWidget);
    await tester.tap(find.byType(ListTile).hitTestable().at(3));
    await settle(tester);
    expect(find.text('Elegir sesión'), findsNothing);
    await tap(tester, find.text('Cardio').last);
    expect(find.text('Distancia'), findsOneWidget);

    // Menos volumen no es peor: no se califica el cambio.
    for (final route in ['/progreso/comparar', '/progreso/comparar?sesion=${workouts.last.id}', '/progreso/comparar?ruta=demo-running-1']) {
      await go(tester, container, route);
      expect(_texts(tester).where((t) => RegExp('mejor que|peor|empeor|bajaste', caseSensitive: false).hasMatch(t)), isEmpty);
    }
  });

  testWidgets('la línea de tiempo del día junta lo que pasó y lleva a cada registro', (tester) async {
    final container = await bootApp(tester, historyWeeks: 8);
    await go(tester, container, '/progreso/calendario');
    final data = container.read(progressDataProvider)!;
    final workout = data.workouts.where((w) => w.date.startsWith(todayKey().substring(0, 7)) && data.cardio.any((a) => a.date == w.date)).lastOrNull;
    if (workout == null) return; // A comienzos de mes puede no haber un día con las dos cosas.
    final outing = data.cardio.firstWhere((a) => a.date == workout.date);
    await tap(tester, find.bySemanticsLabel(RegExp('^${longDate(workout.date)}, con registro')));
    expect(find.text('Abrir el diario'), findsOneWidget);
    expect(find.text(workout.name), findsWidgets);
    await tester.tap(find.text(outing.title).last);
    await settle(tester);
    expect(_at(container), '/cardio/historial/${outing.id}');
  });

  testWidgets('el mejor resultado de un período vacío no inventa una meta', (tester) async {
    final container = await bootApp(tester, withSampleData: false);
    await go(tester, container, '/progreso');
    expect(find.text('Aquí verás todo junto'), findsOneWidget);
    expect(container.read(recapReadyProvider), isNull);
    expect(PeriodStats.of(Period.of(PeriodKind.week, todayKey()), container.read(progressDataProvider)!).empty, isTrue);
  });
}
