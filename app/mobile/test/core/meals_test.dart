// Registrar comida: buscar mientras se escribe, cantidades, comidas guardadas, las que se
// repiten y las que calzan con lo que falta.
import 'dart:convert';
import 'dart:io';

import 'package:asistente_deportivo/core/activity/calendar.dart' show LoggedDay;
import 'package:asistente_deportivo/core/common/date.dart';
import 'package:asistente_deportivo/core/nutrition/amounts.dart';
import 'package:asistente_deportivo/core/nutrition/copy.dart';
import 'package:asistente_deportivo/core/nutrition/food_search.dart';
import 'package:asistente_deportivo/core/nutrition/goals.dart';
import 'package:asistente_deportivo/core/nutrition/macros.dart';
import 'package:asistente_deportivo/core/nutrition/matcher.dart';
import 'package:asistente_deportivo/core/nutrition/meals.dart';
import 'package:asistente_deportivo/core/nutrition/models.dart';
import 'package:asistente_deportivo/core/nutrition/open_food_facts.dart';
import 'package:asistente_deportivo/core/nutrition/pace.dart';
import 'package:asistente_deportivo/core/nutrition/quick_foods.dart';
import 'package:asistente_deportivo/core/nutrition/resolve.dart';
import 'package:asistente_deportivo/core/nutrition/seed.dart';
import 'package:asistente_deportivo/data/memory/memory_backend.dart';
import 'package:flutter_test/flutter_test.dart' hide Matcher;

final foods = {
  for (final f in seedFoodsFromJson(jsonDecode(File('assets/data/foods.seed.json').readAsStringSync()) as Map<String, dynamic>, 'base')) f.id: f,
  'mio': const Food(id: 'mio', name: 'Mezcla de la casa', per100g: Macros(kcal: 400, protein: 20, carbs: 40, fat: 15, fiber: 5), createdBy: 'yo'),
};

const perServing = Macros(kcal: 420, protein: 32, carbs: 45, fat: 12, fiber: 6);
final recipes = {
  'r1': Recipe(
    id: 'r1',
    ownerId: 'yo',
    name: 'Pollo con arroz',
    servings: 2,
    ingredients: const [],
    totalGrams: 700,
    totals: scaleMacros(perServing, 2),
    perServing: perServing,
  ),
};

final ctx = ResolveContext(matcher: Matcher(buildCatalog(foods.values, recipes.values)), foods: foods, recipes: recipes);

DiaryEntry entry(String refId, {double grams = 100, MealSlot meal = MealSlot.desayuno, String id = 'e', double? kcal, int at = 0}) => DiaryEntry(
      id: id,
      createdAt: at,
      kind: EntryKind.food,
      refId: refId,
      name: foods[refId]?.name ?? refId,
      grams: grams,
      macros: foods[refId] == null ? Macros(kcal: kcal ?? 100, protein: 5, carbs: 10, fat: 2, fiber: 0) : macrosForGrams(foods[refId]!.per100g, grams),
      meal: meal,
    );

void main() {
  FoodSearch search({List<SavedMeal> meals = const [], List<QuickFood> recent = const [], List<QuickFood> favorites = const [], int now = 0}) =>
      FoodSearch(ctx: ctx, meals: meals, recent: recent, favorites: favorites, uid: 'yo', now: now);
  List<String> names(List<FoodHit> hits) => [for (final h in hits) h.name];

  group('buscar mientras se escribe (R24.3)', () {
    test('encuentra con la palabra a medio escribir y pone primero el nombre que parte igual', () {
      final hits = names(search().search('arr'));
      expect(hits, isNotEmpty);
      expect(hits.first.toLowerCase(), startsWith('arroz'));
      expect(names(search().search('lech')).first.toLowerCase(), startsWith('leche'));
    });

    test('perdona un error de tipeo, tildes y mayúsculas', () {
      expect(names(search().search('PLATANO')).first, contains('látano'));
      expect(names(search().search('platno')).any((n) => n.contains('látano')), isTrue);
    });

    test('la cantidad escrita se usa tal cual', () {
      final hit = search().search('arroz 150g').first;
      expect(hit.amount.grams, 150);
      expect(hit.typedAmount, isTrue);
      final eggs = search().search('huevos x3').first;
      expect(eggs.name, contains('Huevo'));
      expect(eggs.amount.grams, greaterThan(100));
    });

    test('sin cantidad, propone la última que se anotó', () {
      const recent = [QuickFood(kind: EntryKind.food, refId: 'avena-hojuelas', name: 'Avena en hojuelas', grams: 65, uses: 4)];
      final hit = search(recent: recent).search('avena').firstWhere((h) => h.id == 'avena-hojuelas');
      expect(hit.amount.grams, 65);
      expect(hit.recent, isTrue);
    });

    test('lo que se usa seguido sube, sin tapar una coincidencia exacta', () {
      const fav = [QuickFood(kind: EntryKind.food, refId: 'mio', name: 'Mezcla de la casa', grams: 30)];
      expect(names(search(favorites: fav).search('mezcla')).first, 'Mezcla de la casa');
      expect(typedScore('arroz', 'arroz'), greaterThan(typedScore('arroz', 'arroz blanco cocido') + 0));
      expect(typedScore('zzz', 'arroz'), 0);
    });

    test('recetas, propios, favoritos y comidas se pueden ver aparte', () {
      final meal = SavedMeal(id: 'm', name: 'Desayuno de siempre', items: [MealItem.of(entry('avena-hojuelas', grams: 50))], slot: MealSlot.desayuno);
      final s = search(meals: [meal]);
      expect(names(s.search('pollo', filter: FoodFilter.recipes)), ['Pollo con arroz']);
      expect(names(s.search('casa', filter: FoodFilter.own)), ['Mezcla de la casa']);
      expect(names(s.search('siempre')), ['Desayuno de siempre']);
      expect(names(s.search('avena', filter: FoodFilter.meals)), ['Desayuno de siempre'], reason: 'también por lo que trae');
      expect(names(s.browse(FoodFilter.recipes, slot: MealSlot.cena)), ['Pollo con arroz']);
      expect(names(s.browse(FoodFilter.own, slot: MealSlot.cena)), ['Mezcla de la casa']);
      expect(names(s.browse(FoodFilter.all, slot: MealSlot.desayuno)), ['Desayuno de siempre']);
      expect(s.browse(FoodFilter.all, slot: MealSlot.cena), isEmpty, reason: 'es de otra comida');
    });

    test('una lista pegada se reconoce como varios alimentos', () {
      expect(itemsIn('arroz 100g, huevos x3'), 2);
      expect(itemsIn('arroz 100g'), 1);
    });

    test('mil búsquedas seguidas sobre el catálogo siguen siendo rápidas', () {
      final s = search();
      final watch = Stopwatch()..start();
      for (var i = 0; i < 60; i++) {
        s.search('pechuga de pol');
      }
      expect(watch.elapsedMilliseconds / 60, lessThan(40), reason: 'se calcula en cada letra');
    });
  });

  group('cantidades y medidas (R24.1)', () {
    test('un alimento con unidades se puede anotar en unidades, gramos o mililitros', () {
      const milk = Food(id: 'l', name: 'Leche', per100g: Macros(kcal: 50, protein: 3, carbs: 5, fat: 2, fiber: 0), portions: [Portion(name: 'taza', grams: 206)], density: 1.03, createdBy: 'x');
      final measures = measuresOf(food: milk);
      expect([for (final m in measures) m.kind], containsAll([MeasureKind.grams, MeasureKind.ml, MeasureKind.portion]));
      final cup = measures.firstWhere((m) => m.kind == MeasureKind.portion);
      final a = entryAmount(cup, 2, food: milk);
      expect(a.grams, 412);
      expect(a.macros.kcal, 206);
      final ml = measures.firstWhere((m) => m.kind == MeasureKind.ml);
      expect(entryAmount(ml, 200, food: milk).grams, closeTo(206, 0.1));
      expect(quantityIn(cup, 103), 0.5);
    });

    test('una receta se anota por porciones', () {
      final serving = measuresOf(recipe: recipes['r1']).firstWhere((m) => m.kind == MeasureKind.serving);
      final a = entryAmount(serving, 1.5, recipe: recipes['r1']);
      expect((a.grams, a.servings), (525, 1.5));
      expect(a.macros.kcal, closeTo(630, 0.5));
    });

    test('lo que ya no está en el catálogo se ajusta según lo anotado', () {
      final before = entry('borrado', grams: 200, kcal: 300);
      final a = entryAmount(const Measure(MeasureKind.grams, 1), 100, before: before);
      expect(a.macros.kcal, 150);
    });
  });

  group('comidas guardadas (R24.4)', () {
    final meal = SavedMeal(id: 'm1', name: 'Desayuno', items: [MealItem.of(entry('avena-hojuelas', grams: 50)), MealItem.of(entry('platano', grams: 120))], slot: MealSlot.desayuno);

    test('se guardan, se usan y se borran sin perder las demás', () {
      final book = const MealBook().save(meal).save(meal.copyWith(id: 'm2', name: 'Otra'));
      expect(book.meals.length, 2);
      final used = book.used('m1', MealSlot.cena, 99);
      expect((used.meals.first.uses, used.meals.first.lastAt, used.meals.first.slot), (1, 99, MealSlot.cena));
      expect([for (final m in used.remove('m1').meals) m.id], ['m2']);
      final back = MealBook.fromMap(jsonDecode(jsonEncode(book.toMap())) as Map<String, dynamic>);
      expect(back.meals.first.items.map((i) => (i.refId, i.grams)), [('avena-hojuelas', 50), ('platano', 120)]);
    });

    test('la mitad o el doble escala gramos y macros, con los valores de hoy del catálogo', () {
      final half = meal.entries(MealSlot.once, foods: foods, recipes: recipes, factor: 0.5);
      expect([for (final e in half) e.grams], [25, 60]);
      expect(half.first.meal, MealSlot.once);
      expect(half.first.macros.kcal, closeTo(foods['avena-hojuelas']!.per100g.kcal * 0.25, 0.6));
    });

    test('los vasos propios: ordenados, sin repetir y a lo más cuatro', () {
      expect(const MealBook().waters, defaultWaters);
      expect(const MealBook().withWaters([750, 250, 250, 0, 330, 500, 1000]).waters, [250, 330, 500, 750]);
      expect(const MealBook().withWaters(const []).waters, defaultWaters);
    });
  });

  group('lo que se repite y lo que calza (R24.10)', () {
    List<DiaryEntry> day({bool milk = true}) => [entry('avena-hojuelas', grams: 50), entry('platano', grams: 120), if (milk) entry('leche-semidescremada', grams: 200)];

    test('dos días con casi lo mismo cuentan como la misma comida; una vez no', () {
      final found = frequentMeals([day(), day(), [entry('pan-marraqueta')], [entry('platano', meal: MealSlot.snack)]]);
      expect(found.length, 1);
      expect((found.single.slot, found.single.times), (MealSlot.desayuno, 2));
      expect(found.single.items.length, 3);
      expect(frequentMeals([day()]), isEmpty);
    });

    DayPace pace(Macros eaten) => dayPace(totals: eaten, goals: defaultGoals, entries: 3, minuteOfDay: 13 * 60);
    List<MealIdea> ideas(Macros eaten, {List<SavedMeal> saved = const []}) => mealIdeas(
          pace: pace(eaten),
          eaten: eaten,
          goals: defaultGoals,
          slot: MealSlot.almuerzo,
          done: {MealSlot.desayuno},
          split: UsualSplit.common,
          foods: foods,
          recipes: recipes,
          saved: saved,
        );

    test('propone lo que cabe en lo que falta y nada cuando el día ya está completo', () {
      const breakfast = Macros(kcal: 450, protein: 20, carbs: 60, fat: 12, fiber: 6);
      final found = ideas(breakfast);
      expect(found.map((i) => i.name), contains('Pollo con arroz'));
      expect(found.first.entries.single.meal, MealSlot.almuerzo);
      final full = Macros(kcal: defaultGoals.range(MacroKey.kcal).max, protein: 200, carbs: 300, fat: 80, fiber: 40);
      expect(ideas(full), isEmpty);
    });

    test('no propone algo que se pasa de lo que queda', () {
      final huge = SavedMeal(id: 'h', name: 'Asado', items: [MealItem.of(entry('inventado', grams: 1000, kcal: 5000))]);
      const breakfast = Macros(kcal: 450, protein: 20, carbs: 60, fat: 12, fiber: 6);
      expect(ideas(breakfast, saved: [huge]).map((i) => i.name), isNot(contains('Asado')));
    });
  });

  group('corregir y mover registros en los datos', () {
    test('al corregir se ajusta el resumen del día; al mover, el de los dos', () async {
      final b = memoryBackend(seedFoods: foods.values.toList(), lookup: OfflineLookupRepository(), withSampleData: false);
      final today = todayKey(), yesterday = addDays(today, -1);
      final uid = demoUser.uid;
      final ids = await b.diary.addEntries(uid, today, [entry('avena-hojuelas', grams: 50), entry('platano', grams: 100)]);
      expect(ids.toSet().length, 2);
      var list = await b.diary.watchDay(uid, today).first;
      final oats = list.firstWhere((e) => e.refId == 'avena-hojuelas');

      // Otra cantidad: mismo lugar en la lista y mismo id.
      final more = DiaryEntry.of(entry('avena-hojuelas', grams: 100), id: 'otro', createdAt: 5);
      await b.diary.updateEntry(uid, today, oats, more, to: today);
      list = await b.diary.watchDay(uid, today).first;
      expect((list.first.id, list.first.grams, list.first.createdAt), (oats.id, 100, oats.createdAt));
      Future<Map<String, LoggedDay>> days() async => {for (final d in await b.diary.watchLoggedDays(uid).first) d.date: d};
      expect((await days())[today]!.kcal, closeTo(sumMacros(list.map((e) => e.macros)).kcal, 0.01));

      // A otro día: sale de uno y entra al otro.
      await b.diary.updateEntry(uid, today, list.first, list.first, to: yesterday);
      final index = await days();
      expect((index[today]!.entries, index[yesterday]!.entries), (1, 1));
      expect((await b.diary.watchDay(uid, yesterday).first).single.name, oats.name);
    });

    test('las calorías sueltas no apuntan a ningún alimento y no se pierden al repetirlas', () {
      const free = NewDiaryEntry(kind: EntryKind.food, refId: '', name: 'Almuerzo en el casino', grams: 0, macros: Macros(kcal: 700, protein: 30, carbs: 80, fat: 25, fiber: 0), meal: MealSlot.almuerzo);
      expect(free.isFree, isTrue);
      expect(refreshEntry(free, foods, recipes).macros.kcal, 700);
      expect(recordRecentFoods(const [], const [free], 1), isEmpty);
    });
  });

  test('en un teléfono nuevo, los alimentos de los días anteriores hacen de recientes', () {
    final learned = foodsOfDays([
      [entry('platano', grams: 90), entry('avena-hojuelas', grams: 60)],
      [entry('avena-hojuelas', grams: 40), entry('avena-hojuelas', grams: 30)],
    ]);
    expect([for (final q in learned) (q.refId, q.grams, q.uses)], [('avena-hojuelas', 60, 2), ('platano', 90, 1)]);
    const mine = [QuickFood(kind: EntryKind.food, refId: 'platano', name: 'Plátano', grams: 150, uses: 7)];
    expect([for (final q in mergeRecents(mine, learned)) (q.refId, q.grams)], [('platano', 150), ('avena-hojuelas', 60)]);
  });

  test('de Open Food Facts solo se muestran los productos con nombre y valores', () {
    final list = mapOffSearch({
      'products': [
        {
          'code': '7802900001234',
          'product_name': 'Yogur natural',
          'brands': 'Marca',
          'nutriments': {'energy-kcal_100g': 61, 'proteins_100g': 3.5, 'carbohydrates_100g': 4.7, 'fat_100g': 3.3},
        },
        {'code': '1', 'product_name': 'Sin valores'},
        {
          'code': '2',
          'product_name': '',
          'nutriments': {'energy-kcal_100g': 61, 'proteins_100g': 3.5, 'carbohydrates_100g': 4.7, 'fat_100g': 3.3},
        },
        'basura',
      ],
    });
    expect([for (final p in list) p.name], ['Yogur natural']);
  });
}
