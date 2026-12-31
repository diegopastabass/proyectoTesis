// Registro de comidas, recetas y progreso corporal en la app completa.
import 'dart:typed_data';

import 'package:asistente_deportivo/ui/macros.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

/// Día que muestra el selector de fecha de la pantalla visible.
String shownDay(WidgetTester tester) => tester.widget<Text>(find.descendant(of: find.byType(DateNav), matching: find.byType(Text))).data!;

String get yesterdayLabel => capitalize(weekdayDate(addDays(todayKey(), -1)));

void main() {
  testWidgets('registra una lista y la ve en el diario', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/diario');
    expect(find.byTooltip('Agregar a almuerzo'), findsOneWidget, reason: 'cada comida tiene su «+», también vacía');

    await go(tester, container, '/registrar');
    await analyze(tester);
    expect(find.text('Arroz blanco cocido'), findsOneWidget);
    expect(find.textContaining('4 ok · 0 revisar · 0 faltan'), findsOneWidget);

    await tap(tester, find.text('Guardar'));
    expect(find.textContaining('Tu rango'), findsOneWidget, reason: 'vuelve al diario');
    expect(find.text('Arroz blanco cocido'), findsOneWidget);
  });

  testWidgets('cambiar de pestaña conserva lo escrito, el día y la comida; guardar deja todo limpio', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/registrar');
    await tap(tester, find.widgetWithText(ActionChip, 'Lista'));
    final field = find.byType(TextField).first;
    String text() => tester.widget<TextField>(field).controller!.text;
    await tester.enterText(field, 'Arroz 100g');
    await tap(tester, find.byTooltip('Día anterior'));
    await pickMeal(tester, 'Cena');
    await tap(tester, find.bySemanticsLabel('Diario'));
    expect(find.textContaining('Tu rango'), findsOneWidget);
    await tap(tester, find.bySemanticsLabel('Registrar'));
    expect(text(), 'Arroz 100g');
    expect(shownDay(tester), yesterdayLabel);

    // Lo escrito sin analizar se suma antes de guardar, para poder revisarlo.
    await tap(tester, find.text('Analizar'));
    await tester.enterText(field, 'Arroz 100g\nHuevos x3');
    await settle(tester);
    await tap(tester, find.text('Guardar'));
    expect(find.text('Huevo entero'), findsOneWidget);
    expect(find.text('Sumamos lo que escribiste. Revísalo y guarda.'), findsOneWidget);
    expect(find.textContaining('Tu rango'), findsNothing, reason: 'todavía no se guarda');
    await tap(tester, find.text('Guardar'));

    final today = todayKey();
    final entries = await tester.runAsync(() => container.read(backendProvider).diary.watchDay(demoUser.uid, addDays(today, -1)).first);
    expect(entries!.where((e) => e.meal == MealSlot.cena).map((e) => e.name), ['Arroz blanco cocido', 'Huevo entero']);
    expect(shownDay(tester), yesterdayLabel, reason: 'el diario muestra el día en que se guardó');

    // Al volver a registrar se parte de cero y en hoy.
    await tap(tester, find.bySemanticsLabel('Registrar'));
    expect(text(), isEmpty);
    expect(shownDay(tester), startsWith('Hoy'));
    expect(find.text('Guardar'), findsNothing);
  });

  testWidgets('analizar otra vez no pierde los gramos corregidos ni lo agregado, y lo quitado no vuelve', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/registrar');
    await analyze(tester, 'Arroz 100g\nHuevos x3');
    final grams = find.descendant(of: find.byKey(ValueKey('linea-0-Arroz 100g')), matching: find.byType(TextField));
    await tester.enterText(grams, '250');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    await tap(tester, find.byTooltip(RegExp('^Quitar')).last);
    expect(find.text('Huevo entero'), findsNothing);
    expect(tester.widget<TextField>(find.byType(TextField).first).controller!.text.trim(), 'Arroz 100g');

    await tester.enterText(find.byType(TextField).first, 'Arroz 100g\nAtún 150g');
    await settle(tester);
    await tap(tester, find.text('Analizar'));
    expect(tester.widget<TextField>(grams).controller!.text, '250');
    expect(find.text('Huevo entero'), findsNothing);
    expect(find.textContaining('2 ok'), findsOneWidget);
  });

  testWidgets('con el asistente se guarda en el día y la comida que ya estaban elegidos', (tester) async {
    final container = await bootApp(tester, photo: Uint8List.fromList([1]));
    await go(tester, container, '/registrar');
    await tap(tester, find.byTooltip('Día anterior'));
    await pickMeal(tester, 'Cena');
    await tap(tester, find.widgetWithText(ActionChip, 'Foto'));
    await tap(tester, find.text('Sacar o elegir una foto'));
    await tap(tester, find.byTooltip(RegExp('^Confirmar')));
    await tap(tester, find.text('Guardar en mi diario'));
    final yesterday = addDays(todayKey(), -1);
    Future<List<DiaryEntry>?> day(String d) => tester.runAsync(() => container.read(backendProvider).diary.watchDay(demoUser.uid, d).first);
    expect((await day(yesterday))!.where((e) => e.rawInput == 'IA: foto').map((e) => e.meal).toSet(), {MealSlot.cena});
    expect((await day(todayKey()))!, isEmpty);
    expect(shownDay(tester), yesterdayLabel);
  });

  testWidgets('la receta avisa antes de perder cambios', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/recetas');
    await tap(tester, find.byTooltip('Nueva receta'));
    await tester.enterText(find.byType(TextField).first, 'Avena con leche');
    await settle(tester);
    await tap(tester, find.byTooltip('Volver'));
    expect(find.textContaining('Tienes cambios sin guardar'), findsOneWidget);
    await tap(tester, find.text('Cancelar'));
    expect(find.widgetWithText(TextField, 'Avena con leche'), findsOneWidget);
    await tap(tester, find.byTooltip('Volver'));
    await tap(tester, find.text('Salir sin guardar'));
    expect(find.text('Aún no tienes recetas'), findsOneWidget);
  });

  testWidgets('un alimento guardado antes de existir la fibra la toma del catálogo base', (tester) async {
    final container = await bootApp(tester, editFoods: (foods) => [
          for (final f in foods)
            if (f.id == 'avena-hojuelas')
              Food(id: f.id, name: f.name, aliases: f.aliases, per100g: f.per100g.withFiber(0), portions: f.portions, createdBy: 'otra-cuenta', fiberMissing: true)
            else if (f.id == 'palta-hass')
              // Con otro id no está en el catálogo base: su fibra no se sabe.
              Food(id: 'palta-propia', name: f.name, aliases: f.aliases, per100g: f.per100g.withFiber(0), portions: f.portions, createdBy: demoUser.uid, fiberMissing: true)
            else
              f,
        ]);
    await go(tester, container, '/registrar');
    await analyze(tester, 'Avena 100g\nPalta 100g');
    expect(find.textContaining('Fib 10,1'), findsWidgets);
    expect(find.textContaining('fibra sin dato'), findsOneWidget);
    await tap(tester, find.text('Guardar'));
    final entries = await tester.runAsync(() => container.read(backendProvider).diary.watchDay(demoUser.uid, todayKey()).first);
    expect(entries!.firstWhere((e) => e.refId == 'avena-hojuelas').macros.fiber, closeTo(10.1, 0.05));
    expect(find.text('Un alimento no trae su fibra: puede ser más.'), findsOneWidget);
  });

  testWidgets('CU-07: comida con foto, revisar lo dudoso y guardar en el diario', (tester) async {
    final container = await bootApp(tester, photo: Uint8List.fromList([1, 2, 3]));
    await go(tester, container, '/ia/foto');
    await tap(tester, find.text('Sacar o elegir una foto'));
    expect(find.text('Alimentos detectados'), findsOneWidget);
    // El aceite (confianza 45 %) se debe revisar antes de guardar.
    expect(find.text('Revisa 1 alimento para guardar'), findsOneWidget);
    await tap(tester, find.byTooltip(RegExp('^Confirmar')));
    expect(find.text('Guardar en mi diario'), findsOneWidget);
    await tap(tester, find.text('Guardar en mi diario'));
    final today = toDateKey(DateTime.now());
    final entries = await tester.runAsync(() => container.read(backendProvider).diary.watchDay(demoUser.uid, today).first);
    expect(entries!.where((e) => e.rawInput == 'IA: foto'), hasLength(4));
    // El arroz está en el catálogo: sus macros salen del catálogo, no del asistente.
    final rice = entries.firstWhere((e) => e.name.toLowerCase().contains('arroz'));
    expect(rice.refId.startsWith('ia:'), isFalse);
  });

  testWidgets('la foto de la etiqueta completa el formulario del alimento', (tester) async {
    final container = await bootApp(tester, photo: Uint8List.fromList([1]));
    await go(tester, container, '/alimentos');
    await tap(tester, find.byTooltip('Nuevo alimento'));
    await tap(tester, find.byTooltip('Leer la tabla nutricional con una foto'));
    expect(find.textContaining('Etiqueta leída por el asistente'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Yogur proteico natural'), findsOneWidget);
    expect(find.text('62'), findsOneWidget);
  });

  // CU-27: crear una receta. Sigue el curso normal y el alterno del capítulo 7.
  testWidgets('CU-27: crea una receta, avisa lo que falta y la deja disponible para publicar', (tester) async {
    final container = await bootApp(tester);
    FilledButton save() => tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Guardar'));

    // 1-2. Abre «Mis recetas» y pulsa Nueva receta: el formulario está vacío.
    await go(tester, container, '/recetas');
    expect(find.text('Aún no tienes recetas'), findsOneWidget);
    await tap(tester, find.byTooltip('Nueva receta'));
    expect(find.text('Nueva receta'), findsOneWidget);
    // Curso alterno: sin nombre ni ingredientes no se puede guardar, y la aplicación dice por qué.
    expect(save().onPressed, isNull);
    expect(find.text('Para guardar, escribe un nombre y agrega al menos un ingrediente.'), findsOneWidget);

    // 3. Escribe el nombre (las porciones parten en 1).
    await tester.enterText(find.byType(TextField).first, 'Avena con leche');
    await settle(tester);
    expect(find.text('Para guardar, agrega al menos un ingrediente.'), findsOneWidget);

    // 4-6. Agrega un ingrediente desde el catálogo.
    await tap(tester, find.byTooltip('Agregar ingrediente'));
    await tester.enterText(find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'Buscar en el catálogo…'), 'avena');
    await settle(tester);
    await tap(tester, find.text('Avena en hojuelas'));
    expect(find.text('Avena en hojuelas'), findsOneWidget);
    // 7. Muestra el total y lo que aporta cada porción.
    expect(find.textContaining('Por porción'), findsOneWidget);
    expect(save().onPressed, isNotNull);
    expect(find.textContaining('Para guardar'), findsNothing);

    // Curso alterno: un ingrediente en cero gramos impide guardar.
    await tester.enterText(find.widgetWithText(TextFormField, '100'), '0');
    await settle(tester);
    expect(save().onPressed, isNull);
    expect(find.text('Para guardar, indica los gramos de cada ingrediente.'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, '0'), '60');
    await settle(tester);

    // 8-9. Guarda: vuelve a la lista con la receta.
    await tap(tester, find.widgetWithText(FilledButton, 'Guardar'));
    final recipes = container.read(recipesProvider).value!;
    expect(recipes.map((r) => r.name), ['Avena con leche']);
    expect(recipes.single.ingredients.single.grams, 60);
    expect(find.text('Avena con leche'), findsOneWidget);

    // CU-09: la receta guardada se puede publicar, con sus ingredientes.
    await go(tester, container, '/comunidad/publicar?tipo=receta');
    expect(find.text('Avena con leche'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Mi desayuno de los días de pesas');
    await settle(tester);
    await tap(tester, find.widgetWithText(FilledButton, 'Publicar'));
    final post = container.read(simProvider).published.single;
    expect(post.kind, SimPostKind.recipe);
    expect(post.title, 'Avena con leche');
    expect(post.ingredients.single.grams, 60);
  });

  testWidgets('CU-09: sin recetas creadas no se puede publicar una receta', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/comunidad/publicar?tipo=receta');
    expect(find.text('Aún no tienes recetas'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Texto');
    await settle(tester);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Publicar')).onPressed, isNull);
  });

  testWidgets('repite el desayuno de ayer con un toque', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/diario');
    await tap(tester, find.bySemanticsLabel('Repetir en desayuno'));
    expect(find.text('Avena en hojuelas'), findsOneWidget);
    expect(find.bySemanticsLabel('Repetir en desayuno'), findsNothing);
    final today = await tester.runAsync(() => container.read(dayEntriesProvider(todayKey()).future));
    expect(today!.map((e) => e.name), ['Avena en hojuelas', 'Leche semidescremada']);
  });

  testWidgets('la racha suma el día al registrar y celebra el hito', (tester) async {
    final container = await bootApp(tester, withSampleData: false);
    // Cuatro días seguidos de entrenamiento antes de hoy.
    final strength = container.read(backendProvider).strength;
    for (var i = 4; i >= 1; i--) {
      final start = fromDateKey(addDays(todayKey(), -i)).add(const Duration(hours: 8)).millisecondsSinceEpoch;
      await strength.saveWorkout(demoUser.uid, NewWorkout(routineId: null, name: 'Libre', date: addDays(todayKey(), -i), startedAt: start, finishedAt: start + 3600000, exercises: const []));
    }
    await settle(tester);
    expect(find.bySemanticsLabel(RegExp(r'^Racha: 4 días')), findsOneWidget);

    await go(tester, container, '/registrar');
    await analyze(tester);
    await tap(tester, find.text('Guardar'));
    expect(find.text('¡5 días seguidos!'), findsOneWidget);
    await tap(tester, find.text('¡Vamos!'));
    expect(find.text('¡5 días seguidos!'), findsNothing);
    expect(find.bySemanticsLabel('Racha: 5 días'), findsOneWidget);
  });

  testWidgets('al llegar a la meta de peso pregunta si mantener y reajusta las calorías', (tester) async {
    final container = await bootApp(tester, withSampleData: false);
    final actions = container.read(nutritionActionsProvider);
    final today = todayKey();
    await tester.runAsync(() async {
      await container.read(backendProvider).profile
          .saveBodyProfile(demoUser.uid, const BodyProfile(heightCm: 178, birthDate: '1990-01-01', sex: Sex.male, activity: ActivityLevel.moderate));
      await actions.saveWeight(WeightEntry(date: addDays(today, -30), kg: 80));
      await actions.saveBodyGoal(BodyGoal(type: GoalType.lose, targetKg: 75, startDate: addDays(today, -30)));
    });
    await go(tester, container, '/progreso/cuerpo');
    expect(find.text('Para llegar a la meta'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, '74,6');
    await tap(tester, find.byTooltip('Registrar peso'));
    expect(find.text('¡Llegaste a tu meta!'), findsOneWidget);
    await tap(tester, find.text('Mantener'));

    final goal = container.read(bodyGoalProvider).value!;
    expect((goal.type, goal.targetKg, goal.startDate), (GoalType.maintain, 75, today));
    // Calorías de mantención (sin el 15 % de déficit), con el peso nuevo.
    final tdee = container.read(dailyExpenditureProvider)!;
    expect(container.read(goalsProvider).value!.range(MacroKey.kcal).min, closeTo(tdee * 0.95, 10));
    expect(find.textContaining('Tus objetivos se ajustaron'), findsOneWidget);
    expect(find.text('Diferencia con la meta'), findsOneWidget);
  });
}
