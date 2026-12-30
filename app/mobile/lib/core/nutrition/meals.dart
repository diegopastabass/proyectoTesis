/// Comidas completas: las guardadas como plantilla (R24.4), las que la persona repite y las
/// que calzan con lo que falta en el día (R24.10). Lógica pura.
library;

import 'dart:math' as math;

import 'copy.dart';
import 'macros.dart';
import 'models.dart';
import 'pace.dart';

/// Un alimento dentro de una comida guardada, con su cantidad.
class MealItem {
  const MealItem({required this.kind, required this.refId, required this.name, required this.grams, this.servings, required this.macros});

  factory MealItem.fromMap(Map<dynamic, dynamic> m) => MealItem(
        kind: m['kind'] == 'recipe' ? EntryKind.recipe : EntryKind.food,
        refId: m['refId'] as String? ?? '',
        name: m['name'] as String? ?? '',
        grams: (m['grams'] as num?)?.toDouble() ?? 0,
        servings: (m['servings'] as num?)?.toDouble(),
        macros: Macros.fromMap(m['macros']),
      );

  factory MealItem.of(NewDiaryEntry e) => MealItem(kind: e.kind, refId: e.refId, name: e.name, grams: e.grams, servings: e.servings, macros: e.macros);

  final EntryKind kind;
  final String refId;
  final String name;
  final double grams;
  final double? servings;

  /// Lo que aportaba al guardarla: se usa si el alimento ya no está en el catálogo.
  final Macros macros;

  String get key => '${kind.name}:$refId';

  Map<String, dynamic> toMap() => {'kind': kind.name, 'refId': refId, 'name': name, 'grams': grams, 'servings': ?servings, 'macros': macros.toMap()};

  /// Como registro del diario, con los valores actuales del catálogo. `factor`: media
  /// comida, doble…
  NewDiaryEntry toEntry(MealSlot meal, {required Map<String, Food> foods, required Map<String, Recipe> recipes, double factor = 1}) {
    final scaled = NewDiaryEntry(
      kind: kind,
      refId: refId,
      name: name,
      grams: grams * factor,
      servings: servings == null ? null : servings! * factor,
      macros: roundMacros(scaleMacros(macros, factor)),
      meal: meal,
    );
    return refreshEntry(scaled, foods, recipes);
  }
}

class SavedMeal {
  const SavedMeal({required this.id, required this.name, required this.items, this.slot, this.uses = 0, this.lastAt = 0});

  factory SavedMeal.fromMap(Map<dynamic, dynamic> m) => SavedMeal(
        id: m['id'] as String? ?? '',
        name: m['name'] as String? ?? '',
        items: [for (final i in m['items'] as List? ?? const []) if (i is Map) MealItem.fromMap(i)],
        slot: MealSlot.values.where((s) => s.name == m['slot']).firstOrNull,
        uses: (m['uses'] as num?)?.toInt() ?? 0,
        lastAt: (m['lastAt'] as num?)?.toInt() ?? 0,
      );

  final String id;
  final String name;
  final List<MealItem> items;

  /// Comida del día en que se suele registrar.
  final MealSlot? slot;
  final int uses;

  /// Última vez que se registró (ms).
  final int lastAt;

  SavedMeal copyWith({String? id, String? name, List<MealItem>? items, MealSlot? slot, int? uses, int? lastAt}) => SavedMeal(
        id: id ?? this.id,
        name: name ?? this.name,
        items: items ?? this.items,
        slot: slot ?? this.slot,
        uses: uses ?? this.uses,
        lastAt: lastAt ?? this.lastAt,
      );

  /// Sus registros, con los valores actuales del catálogo.
  List<NewDiaryEntry> entries(MealSlot meal, {required Map<String, Food> foods, required Map<String, Recipe> recipes, double factor = 1}) =>
      [for (final i in items) i.toEntry(meal, foods: foods, recipes: recipes, factor: factor)];

  Macros macros({required Map<String, Food> foods, required Map<String, Recipe> recipes, double factor = 1}) =>
      sumMacros(entries(slot ?? MealSlot.almuerzo, foods: foods, recipes: recipes, factor: factor).map((e) => e.macros));

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'items': [for (final i in items) i.toMap()],
        'slot': ?slot?.name,
        'uses': uses,
        'lastAt': lastAt,
      };
}

/// Vasos y botellas de partida para anotar agua con un toque (ml).
const defaultWaters = [250, 500];

/// Cuántos botones de agua se pueden tener.
const maxWaters = 4;

/// Las comidas guardadas y las aguas propias, como se guardan en la cuenta.
class MealBook {
  const MealBook({this.meals = const [], this.waters = defaultWaters});

  factory MealBook.fromMap(Map<String, dynamic> m) {
    final waters = {for (final v in m['waters'] as List? ?? const []) if (v is num && v > 0) v.toInt()}.toList()..sort();
    return MealBook(
      meals: [for (final x in m['meals'] as List? ?? const []) if (x is Map) SavedMeal.fromMap(x)],
      waters: waters.isEmpty ? defaultWaters : waters,
    );
  }

  final List<SavedMeal> meals;

  /// De menor a mayor (ml).
  final List<int> waters;

  Map<String, dynamic> toMap() => {'meals': [for (final m in meals) m.toMap()], 'waters': waters};

  /// Agrega la comida o reemplaza la que tiene el mismo id.
  MealBook save(SavedMeal meal) => MealBook(
        meals: meals.any((m) => m.id == meal.id) ? [for (final m in meals) m.id == meal.id ? meal : m] : [...meals, meal],
        waters: waters,
      );

  MealBook remove(String id) => MealBook(meals: [for (final m in meals) if (m.id != id) m], waters: waters);

  /// Anota que se usó, para que quede arriba la próxima vez.
  MealBook used(String id, MealSlot slot, int now) =>
      MealBook(meals: [for (final m in meals) m.id == id ? m.copyWith(uses: m.uses + 1, lastAt: now, slot: slot) : m], waters: waters);

  MealBook withWaters(Iterable<int> values) {
    final list = ({for (final v in values) if (v > 0) v}.toList()..sort()).take(maxWaters).toList();
    return MealBook(meals: meals, waters: list.isEmpty ? defaultWaters : list);
  }
}

// ---------------------------------------------------------------------------
// Lo que se repite
// ---------------------------------------------------------------------------

/// Una comida que la persona ha repetido.
class FrequentMeal {
  const FrequentMeal({required this.slot, required this.items, required this.times});

  factory FrequentMeal.fromMap(Map<dynamic, dynamic> m) => FrequentMeal(
        slot: MealSlot.values.where((s) => s.name == m['slot']).firstOrNull ?? MealSlot.snack,
        items: [for (final i in m['items'] as List? ?? const []) if (i is Map) MealItem.fromMap(i)],
        times: (m['times'] as num?)?.toInt() ?? 0,
      );

  final MealSlot slot;

  /// Con las cantidades de la última vez.
  final List<MealItem> items;

  /// Días en que se comió, de los que se miraron.
  final int times;

  Set<String> get keys => {for (final i in items) i.key};

  Map<String, dynamic> toMap() => {'slot': slot.name, 'items': [for (final i in items) i.toMap()], 'times': times};
}

/// Dos comidas son la misma si comparten al menos esta parte de sus alimentos.
const _sameMeal = 0.75;

double _shared(Set<String> a, Set<String> b) => a.isEmpty || b.isEmpty ? 0 : a.intersection(b).length / a.union(b).length;

/// Comidas de dos o más alimentos hechas al menos dos veces, de la más repetida a la menos.
/// `days` va del día más reciente al más antiguo.
List<FrequentMeal> frequentMeals(Iterable<List<DiaryEntry>> days) {
  final found = <FrequentMeal>[];
  for (final day in days) {
    for (final slot in MealSlot.values) {
      final items = [
        for (final e in day)
          if (e.meal == slot && !e.fromRoute && e.refId.isNotEmpty) MealItem.of(e),
      ];
      final keys = {for (final i in items) i.key};
      if (keys.length < 2) continue;
      final at = found.indexWhere((f) => f.slot == slot && _shared(f.keys, keys) >= _sameMeal);
      if (at < 0) {
        found.add(FrequentMeal(slot: slot, items: items, times: 1));
      } else {
        // Se queda la versión más reciente, que es la primera que se vio.
        found[at] = FrequentMeal(slot: slot, items: found[at].items, times: found[at].times + 1);
      }
    }
  }
  return found.where((f) => f.times >= 2).toList()..sort((a, b) => b.times.compareTo(a.times));
}

// ---------------------------------------------------------------------------
// Qué calza con lo que falta
// ---------------------------------------------------------------------------

enum IdeaKind { recipe, saved, frequent }

/// Algo para comer que calza con lo que queda del día.
class MealIdea {
  const MealIdea({required this.kind, required this.name, required this.entries, required this.macros, this.id});

  final IdeaKind kind;

  /// Receta o comida guardada (null si es una comida que repite).
  final String? id;
  final String name;

  /// Lo que se registraría.
  final List<NewDiaryEntry> entries;
  final Macros macros;
}

/// Con menos calorías que estas ya no vale la pena proponer una comida.
const _worthIt = 150.0;

/// Lo más que se le pide a una sola comida, como parte de las calorías del día: si queda casi
/// todo por comer y ya es tarde, no se busca una comida de 2.000 kcal.
const _biggestMeal = 0.4;

/// Propone recetas (una porción), comidas guardadas y comidas repetidas que caben en lo que
/// queda del día, de la que mejor calza a la que menos.
///
/// Se busca acercarse a lo que toca en esta comida (la parte de sus calorías según el
/// reparto habitual, entre las comidas que quedan) y cubrir el nutriente que va más atrás o,
/// si ninguno va atrasado, la proteína.
List<MealIdea> mealIdeas({
  required DayPace pace,
  required Macros eaten,
  required Goals goals,
  required MealSlot slot,
  required Set<MealSlot> done,
  required UsualSplit split,
  required Map<String, Food> foods,
  required Map<String, Recipe> recipes,
  List<SavedMeal> saved = const [],
  List<FrequentMeal> frequent = const [],
  int limit = 3,
}) {
  final open = pace.status == PaceStatus.empty || pace.status == PaceStatus.behind || pace.status == PaceStatus.onPace || pace.status == PaceStatus.ahead;
  if (!open || pace.leftMax < _worthIt) return const [];

  // Parte que toca ahora, entre las comidas que faltan desde esta.
  final left = [for (final m in MealSlot.values) if (m == slot || (m != MealSlot.snack && m.index > slot.index && !done.contains(m))) m];
  final total = left.fold(0.0, (a, m) => a + (split.share[m] ?? 0));
  final rest = (pace.leftMin + pace.leftMax) / 2;
  final part = math.min(total <= 0 ? 1.0 : (split.share[slot] ?? 0) / total, _biggestMeal * goals.range(MacroKey.kcal).max / math.max(1.0, rest));
  final aim = math.max(_worthIt, rest * part);
  final key = pace.gap?.key ?? MacroKey.protein;
  final missing = math.max(0.0, goals.range(key).min - eaten[key]) * part;

  final candidates = <MealIdea>[
    for (final m in saved)
      MealIdea(kind: IdeaKind.saved, id: m.id, name: m.name, entries: m.entries(slot, foods: foods, recipes: recipes), macros: m.macros(foods: foods, recipes: recipes)),
    for (final f in frequent)
      if (f.slot == slot)
        () {
          final entries = [for (final i in f.items) i.toEntry(slot, foods: foods, recipes: recipes)];
          return MealIdea(kind: IdeaKind.frequent, name: f.items.map((i) => i.name).join(', '), entries: entries, macros: sumMacros(entries.map((e) => e.macros)));
        }(),
    for (final r in recipes.values)
      if (r.servings > 0)
        MealIdea(
          kind: IdeaKind.recipe,
          id: r.id,
          name: r.name,
          entries: [
            refreshEntry(
              NewDiaryEntry(kind: EntryKind.recipe, refId: r.id, name: r.name, grams: r.totalGrams / r.servings, servings: 1, macros: r.perServing, meal: slot),
              foods,
              recipes,
            ),
          ],
          macros: r.perServing,
        ),
  ];

  final scored = <(MealIdea, double)>[];
  final seen = <String>{};
  for (final idea in candidates) {
    final kcal = idea.macros.kcal;
    if (kcal < 60 || kcal > pace.leftMax) continue;
    // La misma comida guardada y repetida se propone una sola vez.
    final what = (idea.entries.map((e) => '${e.kind.name}:${e.refId}').toList()..sort()).join('|');
    if (!seen.add(what)) continue;
    final fits = 1 - math.min(1.0, (kcal - aim).abs() / aim);
    final covers = missing <= 0 ? 0.0 : math.min(1.0, idea.macros[key] / missing);
    final habit = idea.kind == IdeaKind.recipe ? 0.0 : 0.1;
    final score = 0.5 * fits + 0.5 * covers + habit;
    if (score >= 0.3) scored.add((idea, score));
  }
  scored.sort((a, b) => b.$2.compareTo(a.$2));
  return [for (final (idea, _) in scored.take(limit)) idea];
}
