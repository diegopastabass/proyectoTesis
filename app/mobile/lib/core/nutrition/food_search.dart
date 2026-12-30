/// Búsqueda mientras se escribe (R24.3): una sola lista con lo reciente, los favoritos, las
/// comidas guardadas, las recetas, los alimentos propios y los productos. Entiende la misma
/// forma de escribir que la lista: "arroz 150g", "huevos x3". Lógica pura.
library;

import 'dart:math' as math;

import '../common/fuzzy.dart';
import '../common/normalize.dart';
import 'amounts.dart';
import 'macros.dart';
import 'matcher.dart';
import 'meals.dart';
import 'models.dart';
import 'quantity.dart';
import 'quick_foods.dart';
import 'resolve.dart';
import 'rule_parser.dart';

enum FoodFilter { all, favorites, meals, recipes, own }

/// Un resultado, con la cantidad que se anotaría con un toque.
class FoodHit {
  const FoodHit({this.food, this.recipe, this.meal, required this.amount, this.favorite = false, this.recent = false, this.own = false, this.typedAmount = false, this.fiberMissing = false});

  final Food? food;
  final Recipe? recipe;

  /// Una comida guardada: se anota completa.
  final SavedMeal? meal;

  final Amount amount;
  final bool favorite;

  /// Se ha registrado hace poco.
  final bool recent;

  /// Alimento creado por la persona.
  final bool own;

  /// La cantidad viene de lo escrito ("150g").
  final bool typedAmount;
  final bool fiberMissing;

  EntryKind get kind => recipe != null ? EntryKind.recipe : EntryKind.food;
  String get id => meal?.id ?? recipe?.id ?? food!.id;
  String get name => meal?.name ?? recipe?.name ?? food!.name;
  String get key => meal != null ? 'meal:$id' : '${kind.name}:$id';

  /// Lo que se guarda en el diario al agregarlo tal como está.
  NewDiaryEntry entry(MealSlot slot, {String? raw}) =>
      NewDiaryEntry(kind: kind, refId: id, name: name, grams: amount.grams, servings: amount.servings, macros: amount.macros, meal: slot, rawInput: raw);
}

/// Qué tan bien calza lo escrito con un nombre del catálogo (0 = no calza). La última
/// palabra puede estar a medio escribir, y se perdona un error de tipeo en las largas.
double typedScore(String query, String term) {
  if (query.isEmpty || term.isEmpty) return 0;
  if (term == query) return 100;
  final t = term.split(' ');
  final all = query.split(' ');
  if (term.startsWith(query)) {
    // Mejor mientras menos falte por escribir: con "lech", leche antes que lechuga.
    final missing = all.length <= t.length ? t[all.length - 1].length - all.last.length : 0;
    return 85 - math.min(15, (t.length - all.length) * 3.0) - math.min(4.0, math.max(0, missing) * 0.8);
  }
  // Las preposiciones no se buscan, salvo que sean lo último que se está escribiendo.
  final q = [for (final (i, w) in all.indexed) if (i == all.length - 1 || keyTokens(w).isNotEmpty) w];
  var sum = 0.0;
  for (final (i, w) in q.indexed) {
    final last = i == q.length - 1;
    var best = 0.0;
    for (final (j, x) in t.indexed) {
      var s = 0.0;
      if (x == w || singularizeWord(w) == x) {
        s = 1;
      } else if (x.startsWith(w) && (last || w.length >= 3)) {
        s = 0.88;
      } else if (w.length >= 4) {
        s = math.max(tokenSimilarity(w, x), last && x.length > w.length ? tokenSimilarity(w, x.substring(0, w.length)) : 0) * 0.65;
      }
      // Calza mejor al comienzo del nombre: "leche" antes que "café con leche".
      if (s > 0 && j == 0) s += 0.06;
      best = math.max(best, s);
    }
    if (best == 0) return 0;
    sum += best;
  }
  return 62 * sum / q.length - math.min(12, math.max(0, t.length - q.length) * 2.5);
}

class FoodSearch {
  const FoodSearch({required this.ctx, this.meals = const [], this.recent = const [], this.favorites = const [], this.uid, this.now = 0});

  final ResolveContext ctx;
  final List<SavedMeal> meals;
  final List<QuickFood> recent;
  final List<QuickFood> favorites;

  /// Para reconocer los alimentos propios.
  final String? uid;
  final int now;

  bool _own(Food f) => f.createdBy == uid && f.source.type == FoodSourceType.user;

  FoodHit? _hit(EntryKind kind, String id, {ParsedItem? typed}) {
    final food = kind == EntryKind.food ? ctx.foods[id] : null;
    final recipe = kind == EntryKind.recipe ? ctx.recipes[id] : null;
    if (food == null && recipe == null) return null;
    final key = '${kind.name}:$id';
    final fav = favorites.where((q) => q.key == key).firstOrNull;
    final used = recent.where((q) => q.key == key).firstOrNull;
    final explicit = typed != null && (typed.quantity != null || typed.size != null);
    return FoodHit(
      food: food,
      recipe: recipe,
      amount: explicit
          ? (food != null ? foodAmount(typed, food) : recipeAmount(typed, recipe!))
          : startingAmount(kind, food: food, recipe: recipe, usual: used?.grams ?? fav?.grams),
      favorite: fav != null,
      recent: used != null,
      own: food != null && _own(food),
      typedAmount: explicit,
      fiberMissing: ctx.lacksFiber(kind, id),
    );
  }

  FoodHit _meal(SavedMeal m) => FoodHit(
        meal: m,
        amount: Amount(grams: m.items.fold(0.0, (a, i) => a + i.grams), macros: m.macros(foods: ctx.foods, recipes: ctx.recipes), assumed: false, label: ''),
      );

  /// Sin nada escrito: lo que más probablemente se va a anotar en esa comida.
  List<FoodHit> browse(FoodFilter filter, {required MealSlot slot, int limit = 30}) {
    final saved = [...meals]..sort((a, b) {
        final here = (b.slot == slot ? 1 : 0) - (a.slot == slot ? 1 : 0);
        return here != 0 ? here : b.lastAt.compareTo(a.lastAt);
      });
    List<FoodHit> quick(List<QuickFood> list) => [for (final q in list) ?_hit(q.kind, q.refId)];
    return switch (filter) {
      FoodFilter.all => [
          for (final m in saved.where((m) => m.slot == null || m.slot == slot).take(3)) _meal(m),
          ...quick(favorites),
          ...quick(recentsWithoutFavorites(recent, favorites)),
        ].take(limit).toList(),
      FoodFilter.favorites => quick(favorites),
      FoodFilter.meals => [for (final m in saved) _meal(m)],
      FoodFilter.recipes => [for (final r in ctx.recipes.values) ?_hit(EntryKind.recipe, r.id)]..sort((a, b) => a.name.compareTo(b.name)),
      FoodFilter.own => [for (final f in ctx.foods.values) if (_own(f)) ?_hit(EntryKind.food, f.id)]..sort((a, b) => a.name.compareTo(b.name)),
    };
  }

  /// Resultados de lo escrito, del que mejor calza al que menos.
  List<FoodHit> search(String text, {FoodFilter filter = FoodFilter.all, int limit = 40}) {
    final typed = parseLine(text);
    final query = typed?.query ?? normalize(text);
    if (query.isEmpty) return const [];
    final scored = <(FoodHit, double)>[];

    final used = {for (final q in recent) q.key: q};
    final fav = {for (final q in favorites) q.key};
    double habit(String key) {
      final q = used[key];
      final fresh = q == null || now <= 0 ? 0.0 : math.max(0.0, 5 - (now - q.lastAt) / Duration.millisecondsPerDay / 6);
      return (fav.contains(key) ? 10 : 0) + (q == null ? 0 : math.min(8, q.uses * 1.5) + fresh);
    }

    if (filter != FoodFilter.meals) {
      final found = <String>{};
      for (final e in ctx.matcher.entries) {
        if (filter == FoodFilter.recipes && e.kind != EntryKind.recipe) continue;
        if (filter == FoodFilter.favorites && !fav.contains(e.key)) continue;
        final food = e.kind == EntryKind.food ? ctx.foods[e.id] : null;
        if (filter == FoodFilter.own && (food == null || !_own(food))) continue;
        var best = 0.0;
        for (final t in e.terms) {
          best = math.max(best, typedScore(query, t));
        }
        // La marca también cuenta: "yogur colun".
        if (food?.brand case final brand? when best < 60) best = math.max(best, typedScore(query, '${normalize(food!.name)} ${normalize(brand)}') - 4);
        if (best <= 0) continue;
        final hit = _hit(e.kind, e.id, typed: typed);
        if (hit == null) continue;
        found.add(e.key);
        scored.add((hit, best + habit(e.key) + (hit.own || hit.recipe != null ? 3 : 0)));
      }
      // Con muy poco que mostrar se prueba la búsqueda tolerante a errores.
      if (scored.length < 3 && query.length >= 4 && filter == FoodFilter.all) {
        for (final Candidate c in ctx.matcher.search(query, limit: 6)) {
          final key = '${c.kind.name}:${c.id}';
          if (c.confidence < 0.55 || !found.add(key)) continue;
          if (_hit(c.kind, c.id, typed: typed) case final hit?) scored.add((hit, 40 * c.confidence));
        }
      }
    }
    if (filter == FoodFilter.all || filter == FoodFilter.meals) {
      for (final m in meals) {
        final byName = typedScore(query, normalize(m.name));
        final byItem = m.items.fold(0.0, (a, i) => math.max(a, typedScore(query, normalize(i.name)))) * 0.6;
        final best = math.max(byName, byItem);
        if (best > 0) scored.add((_meal(m), best + math.min(8, m.uses * 1.5) + 4));
      }
    }

    scored.sort((a, b) {
      final byScore = b.$2.compareTo(a.$2);
      if (byScore != 0) return byScore;
      final byLength = a.$1.name.length.compareTo(b.$1.name.length);
      return byLength != 0 ? byLength : a.$1.name.compareTo(b.$1.name);
    });
    return [for (final (hit, _) in scored.take(limit)) hit];
  }
}

/// Cuántos alimentos hay en lo escrito: con dos o más conviene leerlo como lista.
int itemsIn(String text) => parseText(text).length;

/// Lo que aportan varios resultados o registros.
Macros totalOfEntries(Iterable<NewDiaryEntry> entries) => sumMacros(entries.map((e) => e.macros));
