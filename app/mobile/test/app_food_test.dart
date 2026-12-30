// Registrar comida en la app completa: buscar y anotar con un toque, corregir, comidas
// guardadas, ideas que calzan, recetas, metas sugeridas y agua propia (R24).
import 'dart:typed_data';

import 'package:asistente_deportivo/app/meal_providers.dart';
import 'package:asistente_deportivo/core/nutrition/macros.dart';
import 'package:asistente_deportivo/core/nutrition/meals.dart';
import 'package:asistente_deportivo/core/nutrition/open_food_facts.dart';
import 'package:asistente_deportivo/data/repositories.dart';
import 'package:asistente_deportivo/features/nutrition/goals_page.dart' show sameRanges;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

/// Open Food Facts simulado: cuenta cuántas veces se buscó.
class FakeLookup implements LookupRepository {
  final searches = <String>[];

  @override
  Future<OffDraft?> lookupBarcode(String code) async => null;

  @override
  Future<List<OffDraft>> searchProducts(String query) async {
    searches.add(query);
    return mapOffSearch({
      'products': [
        {
          'code': '7801234567890',
          'product_name': 'Galletas de prueba',
          'brands': 'Marca',
          'nutriments': {'energy-kcal_100g': 450, 'proteins_100g': 7, 'carbohydrates_100g': 65, 'fat_100g': 18, 'fiber_100g': 3},
        },
      ],
    });
  }

  @override
  Future<List<String>> exerciseInstructions(String exerciseId) async => const [];
}

void main() {
  Future<List<DiaryEntry>> day(WidgetTester tester, ProviderContainer c, [String? date]) async =>
      (await tester.runAsync(() => c.read(backendProvider).diary.watchDay(demoUser.uid, date ?? todayKey()).first))!;
  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField).first, text);
    await settle(tester);
  }

  Future<void> addOne(WidgetTester tester, ProviderContainer c, String refId, {double grams = 100, MealSlot meal = MealSlot.almuerzo, String? date}) async {
    final food = c.read(nutritionDataProvider).value!.ctx.foods[refId]!;
    await tester.runAsync(() => c.read(nutritionActionsProvider).addEntries(date ?? todayKey(), [
          NewDiaryEntry(kind: EntryKind.food, refId: refId, name: food.name, grams: grams, macros: roundMacros(macrosForGrams(food.per100g, grams)), meal: meal),
        ]));
    await settle(tester);
  }

  testWidgets('buscar y anotar con un toque: usa la cantidad escrita, se ve en la comida y se puede deshacer', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/registrar?m=almuerzo');
    await type(tester, 'arroz 150g');
    await tap(tester, find.byTooltip(RegExp(r'^Agregar Arroz blanco cocido, 150')));
    var list = await day(tester, container);
    expect((list.single.name, list.single.grams, list.single.meal), ('Arroz blanco cocido', 150, MealSlot.almuerzo));
    expect(find.text('Arroz blanco cocido agregado'), findsOneWidget);
    // La búsqueda queda vacía para lo siguiente, y lo anotado se ve sin salir.
    expect(tester.widget<TextField>(find.byType(TextField).first).controller!.text, isEmpty);
    expect(find.textContaining('1 alimento · '), findsOneWidget);

    await tester.tap(find.text('Deshacer'));
    await settle(tester);
    expect(await day(tester, container), isEmpty);

    // Al terminar se vuelve al diario.
    await type(tester, 'huevos x3');
    await tap(tester, find.byTooltip(RegExp(r'^Agregar Huevo entero')));
    await tap(tester, find.text('Listo'));
    expect(find.textContaining('Tu rango'), findsOneWidget);
    list = await day(tester, container);
    expect(list.single.name, 'Huevo entero');
  });

  testWidgets('al tocar un resultado se elige la cantidad, la comida y el día antes de anotar', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/registrar?m=cena');
    await type(tester, 'avena en');
    await tap(tester, find.text('Avena en hojuelas'));
    expect(find.text('Agregar'), findsOneWidget);
    await tester.tap(find.text('g'));
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Cantidad (g)'), '80');
    await settle(tester);
    await tester.tap(find.byTooltip('Más'));
    await settle(tester);
    await tester.tap(find.text('Agregar'));
    await settle(tester);
    final e = (await day(tester, container)).single;
    expect((e.name, e.grams, e.meal), ('Avena en hojuelas', 90, MealSlot.cena));
  });

  testWidgets('una lista pegada en la búsqueda se lee como lista', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/registrar');
    await type(tester, foodList);
    await tap(tester, find.text('Leer como lista: 4 alimentos'));
    expect(find.textContaining('4 ok'), findsOneWidget);
    await tap(tester, find.text('Guardar'));
    expect((await day(tester, container)).length, 4);
  });

  testWidgets('el «+» de cada comida abre registrar en esa comida', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/diario');
    await tap(tester, find.byTooltip('Agregar a cena').first);
    await type(tester, 'platano');
    await tap(tester, find.byTooltip(RegExp('^Agregar Plátano')).first);
    expect((await day(tester, container)).single.meal, MealSlot.cena);
  });

  testWidgets('corregir lo anotado: cantidad, comida y día; se puede deshacer', (tester) async {
    final container = await bootApp(tester, withSampleData: false);
    await addOne(tester, container, 'arroz-blanco-cocido', grams: 100);
    await go(tester, container, '/diario');
    await tap(tester, find.text('Arroz blanco cocido'));
    expect(find.text('Corregir registro'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Cantidad (g)'), '250');
    await settle(tester);
    await tester.ensureVisible(find.text('Cena').last);
    await tester.tap(find.text('Cena').last);
    await settle(tester);
    await tester.tap(find.text('Guardar cambios'));
    await settle(tester);
    var e = (await day(tester, container)).single;
    expect((e.grams, e.meal), (250, MealSlot.cena));
    expect(e.macros.kcal, closeTo(container.read(nutritionDataProvider).value!.ctx.foods['arroz-blanco-cocido']!.per100g.kcal * 2.5, 1));

    await tester.tap(find.text('Deshacer'));
    await settle(tester);
    e = (await day(tester, container)).single;
    expect((e.grams, e.meal), (100, MealSlot.almuerzo));

    // A otro día: se va de hoy y queda en ayer.
    await tap(tester, find.text('Arroz blanco cocido'));
    await tester.tap(find.byTooltip('Día anterior').last);
    await settle(tester);
    await tester.tap(find.text('Guardar cambios'));
    await settle(tester);
    expect(await day(tester, container), isEmpty);
    expect((await day(tester, container, addDays(todayKey(), -1))).single.name, 'Arroz blanco cocido');
  });

  testWidgets('cambiar el alimento de un registro conserva los gramos', (tester) async {
    final container = await bootApp(tester, withSampleData: false);
    await addOne(tester, container, 'arroz-blanco-cocido', grams: 180);
    await go(tester, container, '/diario');
    await tap(tester, find.text('Arroz blanco cocido'));
    await tester.tap(find.text('Cambiar alimento'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'avena en');
    await settle(tester);
    await tester.tap(find.text('Avena en hojuelas'));
    await settle(tester);
    await tester.tap(find.text('Guardar cambios'));
    await settle(tester);
    final e = (await day(tester, container)).single;
    expect((e.refId, e.grams), ('avena-hojuelas', 180));
  });

  testWidgets('borrar desde la corrección y deslizando, con deshacer', (tester) async {
    final container = await bootApp(tester, withSampleData: false);
    await addOne(tester, container, 'arroz-blanco-cocido');
    await go(tester, container, '/diario');
    await tap(tester, find.text('Arroz blanco cocido'));
    await tester.tap(find.byTooltip('Eliminar Arroz blanco cocido'));
    await settle(tester);
    expect(await day(tester, container), isEmpty);
    await tester.tap(find.text('Deshacer'));
    await settle(tester);
    expect((await day(tester, container)).length, 1);
    await Scrollable.ensureVisible(tester.element(find.text('Arroz blanco cocido')), alignment: 0.5);
    await tester.drag(find.text('Arroz blanco cocido'), const Offset(-350, 0));
    await settle(tester);
    expect(await day(tester, container), isEmpty);
  });

  testWidgets('solo calorías: basta el número; los macros las calculan y se puede corregir', (tester) async {
    final container = await bootApp(tester, withSampleData: false);
    await go(tester, container, '/registrar?m=almuerzo');
    await tap(tester, find.text('Solo calorías'));
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Agregar')).onPressed, isNull);
    await tester.enterText(find.widgetWithText(TextField, 'Calorías (kcal)'), '700');
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Agregar'));
    await settle(tester);
    var e = (await day(tester, container)).single;
    expect((e.name, e.macros.kcal, e.grams, e.refId), ('Comida', 700, 0, ''));
    expect(find.textContaining('0 g'), findsNothing, reason: 'no hay gramos que mostrar');

    await tap(tester, find.text('Comida'));
    await tester.enterText(find.widgetWithText(TextField, 'Calorías (kcal)'), '');
    await tester.enterText(find.widgetWithText(TextField, 'Proteína (g)'), '30');
    await tester.enterText(find.widgetWithText(TextField, 'Carbohidratos (g)'), '50');
    await tester.enterText(find.widgetWithText(TextField, 'Grasa (g)'), '10');
    await settle(tester);
    expect(find.text('Según los macros: 410 kcal'), findsOneWidget);
    await tester.tap(find.text('Guardar cambios'));
    await settle(tester);
    e = (await day(tester, container)).single;
    expect((e.macros.kcal, e.macros.protein), (410, 30));
  });

  testWidgets('guardar una comida completa y anotarla otro día con un toque', (tester) async {
    final container = await bootApp(tester, withSampleData: false);
    final yesterday = addDays(todayKey(), -1);
    await addOne(tester, container, 'avena-hojuelas', grams: 50, meal: MealSlot.desayuno, date: yesterday);
    await addOne(tester, container, 'platano', grams: 120, meal: MealSlot.desayuno, date: yesterday);
    await go(tester, container, '/diario?d=$yesterday');
    await tap(tester, find.byTooltip('Opciones de desayuno'));
    await tester.tap(find.text('Guardar como comida'));
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Nombre'), 'Mi desayuno');
    await settle(tester);
    await tester.tap(find.text('Guardar'));
    await settle(tester);
    expect(container.read(mealBookProvider).meals.single.items.length, 2);

    await go(tester, container, '/registrar?m=desayuno&d=${todayKey()}');
    await tap(tester, find.byTooltip('Agregar Mi desayuno, 2 alimentos'));
    final list = await day(tester, container);
    expect(list.map((e) => (e.refId, e.grams, e.meal)), [('avena-hojuelas', 50, MealSlot.desayuno), ('platano', 120, MealSlot.desayuno)]);
    expect(container.read(mealBookProvider).meals.single.uses, 1);

    // Tocarla abre el detalle: se puede anotar la mitad.
    await tap(tester, find.text('Mi desayuno'));
    await tester.tap(find.text('La mitad'));
    await settle(tester);
    await tester.tap(find.text('Registrar 2 alimentos'));
    await settle(tester);
    expect((await day(tester, container)).map((e) => e.grams), [50, 120, 25, 60]);
  });

  testWidgets('propone lo que calza con lo que falta y lo anota con un toque', (tester) async {
    final container = await bootApp(tester, withSampleData: false);
    const each = Macros(kcal: 520, protein: 40, carbs: 55, fat: 14, fiber: 8);
    await tester.runAsync(() async {
      await container.read(nutritionActionsProvider).saveRecipe(Recipe(id: '', ownerId: demoUser.uid, name: 'Bowl de pollo', servings: 2, ingredients: const [RecipeIngredient(foodId: 'arroz-blanco-cocido', grams: 400), RecipeIngredient(foodId: 'pechuga-pollo-cocida', grams: 400)], totalGrams: 800, totals: scaleMacros(each, 2), perServing: each));
      await container.read(mealActionsProvider).save(const SavedMeal(id: '', name: 'Banquete', items: [MealItem(kind: EntryKind.food, refId: 'x', name: 'Banquete', grams: 900, macros: Macros(kcal: 9000, protein: 1, carbs: 1, fat: 1, fiber: 0))]));
    });
    await go(tester, container, '/diario');
    expect(find.text('Calza con lo que te falta'), findsOneWidget);
    expect(find.byTooltip('Registrar Banquete'), findsNothing, reason: 'se pasa de lo que queda');
    await tap(tester, find.byTooltip('Registrar Bowl de pollo'));
    final e = (await day(tester, container)).single;
    expect((e.kind, e.servings, e.name), (EntryKind.recipe, 1, 'Bowl de pollo'));
  });

  testWidgets('una receta se registra desde su ficha eligiendo las porciones', (tester) async {
    final container = await bootApp(tester, withSampleData: false);
    const each = Macros(kcal: 400, protein: 30, carbs: 40, fat: 12, fiber: 5);
    await tester.runAsync(() => container.read(nutritionActionsProvider).saveRecipe(Recipe(id: '', ownerId: demoUser.uid, name: 'Guiso', servings: 4, ingredients: const [RecipeIngredient(foodId: 'arroz-blanco-cocido', grams: 1000)], totalGrams: 1000, totals: scaleMacros(each, 4), perServing: each)));
    await settle(tester);
    await go(tester, container, '/recetas');
    await tap(tester, find.text('Guiso'));
    await tap(tester, find.text('Registrar receta'));
    expect(find.widgetWithText(TextField, 'Cantidad (porción)'), findsOneWidget);
    await tester.tap(find.byTooltip('Más'));
    await settle(tester);
    await tester.tap(find.text('Agregar'));
    await settle(tester);
    final e = (await day(tester, container)).single;
    expect((e.servings, e.grams), (1.5, 375));
  });

  testWidgets('en la revisión de la foto se puede reemplazar y agregar alimentos', (tester) async {
    final container = await bootApp(tester, photo: Uint8List.fromList([1]));
    await go(tester, container, '/ia/foto');
    await tap(tester, find.text('Sacar o elegir una foto'));
    final before = tester.widgetList(find.byTooltip(RegExp('^Quitar '))).length;
    // El dudoso se cambia por otro: ya no queda nada que confirmar.
    final doubtful = tester.widget<IconButton>(find.byWidgetPredicate((w) => w is IconButton && (w.tooltip?.startsWith('Confirmar') ?? false))).tooltip!.replaceFirst('Confirmar ', '');
    await tap(tester, find.textContaining(doubtful, findRichText: true).first);
    await tester.enterText(find.byType(TextField).last, 'tomate');
    await settle(tester);
    await tester.tap(find.widgetWithText(ListTile, 'Tomate').last);
    await settle(tester);
    expect(find.byTooltip(RegExp('^Confirmar')), findsNothing);
    await tap(tester, find.text('Agregar alimento'));
    await tester.enterText(find.byType(TextField).last, 'platano');
    await settle(tester);
    await tester.tap(find.textContaining('Plátano').last);
    await settle(tester);
    expect(tester.widgetList(find.byTooltip(RegExp('^Quitar '))).length, before + 1);
    await tap(tester, find.text('Guardar en mi diario'));
    final list = await day(tester, container);
    expect(list.length, before + 1);
    expect(list.map((e) => e.name).where((n) => n.startsWith('Tomate') || n.startsWith('Plátano')).length, greaterThanOrEqualTo(2));
  });

  testWidgets('metas: propone las suyas con el motivo, y el ajuste a mano queda plegado', (tester) async {
    final container = await bootApp(tester, withSampleData: false);
    await go(tester, container, '/objetivos');
    expect(find.text('Completar mis datos'), findsOneWidget);
    await tester.runAsync(() async {
      await container.read(backendProvider).profile.saveBodyProfile(demoUser.uid, const BodyProfile(heightCm: 178, birthDate: '1990-01-01', sex: Sex.male, activity: ActivityLevel.moderate));
      await container.read(nutritionActionsProvider).saveWeight(WeightEntry(date: todayKey(), kg: 80));
    });
    await settle(tester);
    final before = container.read(goalsProvider).value!;
    expect(find.textContaining('Con tu gasto estimado de'), findsOneWidget);
    await tap(tester, find.text('Usar estas metas'));
    expect(sameRanges(container.read(goalsProvider).value!, container.read(suggestedGoalsProvider)!.goals), isTrue);
    expect(find.textContaining('Son las que usas'), findsOneWidget);
    await tester.tap(find.text('Deshacer'));
    await settle(tester);
    expect(sameRanges(container.read(goalsProvider).value!, before), isTrue);

    expect(find.text('Restaurar valores por defecto'), findsNothing);
    await tap(tester, find.text('Ajustar a mano'));
    expect(find.text('Restaurar valores por defecto'), findsOneWidget);
  });

  testWidgets('agua: otra cantidad, dejarla como botón y corregir el total', (tester) async {
    final container = await bootApp(tester, withSampleData: false);
    double water() => container.read(waterProvider(todayKey())).value!;
    await go(tester, container, '/diario');
    await tap(tester, find.text('+250 ml'));
    expect(water(), 250);
    await tap(tester, find.byTooltip('Otra cantidad'));
    await tester.enterText(find.byType(TextField).last, '330');
    await settle(tester);
    await tester.tap(find.text('Dejarla como botón'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Agregar'));
    await settle(tester);
    expect(water(), 580);
    expect(container.read(mealBookProvider).waters, [250, 330, 500]);
    expect(find.text('+330 ml'), findsOneWidget);

    await tap(tester, find.byTooltip('Opciones del agua'));
    await tester.enterText(find.widgetWithText(TextField, 'Total del día (ml)'), '400');
    await settle(tester);
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await settle(tester);
    expect(water(), 400);
  });

  testWidgets('Open Food Facts se consulta solo al pedirlo y el producto llega listo para revisar', (tester) async {
    final lookup = FakeLookup();
    final container = await bootApp(tester, withSampleData: false, lookup: lookup);
    await go(tester, container, '/registrar');
    await type(tester, 'galletas de prueba');
    expect(lookup.searches, isEmpty, reason: 'no se busca a cada letra');
    await tap(tester, find.textContaining('Buscar «galletas de prueba»'));
    expect(lookup.searches, ['galletas de prueba']);
    await tap(tester, find.textContaining('Galletas de prueba · Marca'));
    expect(find.widgetWithText(TextField, 'Galletas de prueba'), findsOneWidget);
    expect(find.widgetWithText(TextField, '450'), findsWidgets);
  });
}
