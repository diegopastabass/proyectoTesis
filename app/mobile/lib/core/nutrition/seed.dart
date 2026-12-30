import 'models.dart';

import '../../l10n/l10n.dart';

/// Alimentos de la semilla (assets/data/foods.seed.json) listos para guardar.
List<Food> seedFoodsFromJson(Map<String, dynamic> json, String createdBy) {
  final source = FoodSource.fromMap(json['source']);
  return [
    for (final f in (json['foods'] as List).cast<Map<String, dynamic>>())
      Food(
        id: f['id'] as String,
        name: f['name'] as String,
        aliases: (f['aliases'] as List? ?? const []).cast<String>(),
        per100g: Macros.fromMap(f['per100g']),
        portions: [for (final p in (f['portions'] as List? ?? const [])) Portion.fromMap((p as Map).cast<String, dynamic>())],
        density: (f['density'] as num?)?.toDouble(),
        source: source,
        createdBy: createdBy,
        english: switch (f['en']) {
          final Map<String, dynamic> en => EnglishName(en['name'] as String, (en['aliases'] as List? ?? const []).cast<String>()),
          _ => null,
        },
      ),
  ];
}

/// Completa con el catálogo base la fibra de los alimentos que se guardaron antes de
/// existir ese dato. Así cuenta al registrar, sin esperar a corregir lo guardado ni
/// importar quién creó el alimento.
List<Food> withSeedFiber(List<Food> foods, List<Food> seed) {
  if (!foods.any((f) => f.fiberMissing)) return foods;
  final base = {for (final f in seed) f.id: f.per100g.fiber};
  return [
    for (final f in foods)
      if (f.fiberMissing && base.containsKey(f.id)) f.withFiber(base[f.id]!) else f,
  ];
}

/// Palabras del inglés que en español nombran otra comida: la tuna es una fruta.
const _falseFriends = {'tuna'};

/// Alimentos del catálogo base con su nombre en el idioma de la app, y con el del otro
/// idioma para encontrarlos al escribir. Si la persona les cambió el nombre, queda el suyo.
List<Food> withSeedNames(List<Food> foods, Map<String, Food> seed) => [for (final f in foods) _named(f, seed[f.id])];

Food _named(Food food, Food? base) {
  final en = base?.english;
  if (en == null) return food;
  final spanish = l10n.language == AppLanguage.es;
  return food.copyWith(
    name: seedName(food.id, food.name, {food.id: base!}),
    otherNames: spanish ? [for (final n in [en.name, ...en.aliases]) if (!_falseFriends.contains(n)) n] : [base.name, ...en.aliases],
  );
}

/// Un nombre guardado (en el diario, en los recientes…) en el idioma de la app, si es el
/// de un alimento del catálogo base. Lo que escribió la persona queda igual.
String seedName(String id, String saved, Map<String, Food> seed) {
  final base = seed[id];
  final en = base?.english;
  if (en == null || (saved != base!.name && saved != en.name)) return saved;
  return l10n.language == AppLanguage.es ? base.name : en.name;
}

class SeedPlan {
  const SeedPlan({required this.missing, required this.fiberPatches});

  /// Alimentos de la semilla que aún no existen en el catálogo.
  final List<Food> missing;

  /// Alimentos de la semilla creados por este usuario que aún no tienen fibra.
  final List<Food> fiberPatches;

  int get pending => missing.length + fiberPatches.length;
}

SeedPlan seedPlan(List<Food> existing, List<Food> seed, String uid) {
  final byId = {for (final f in existing) f.id: f};
  return SeedPlan(
    missing: seed.where((f) => !byId.containsKey(f.id)).toList(),
    fiberPatches: seed.where((f) {
      final current = byId[f.id];
      return current != null && current.createdBy == uid && current.fiberMissing && f.per100g.fiber > 0;
    }).toList(),
  );
}
