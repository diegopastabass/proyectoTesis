/// Modelo del módulo de nutrición. Mismos campos que los documentos de Firestore
/// de la versión web, para que ambas apps compartan los datos.
library;

enum MacroKey { kcal, protein, carbs, fat, fiber }

class Macros {
  const Macros({this.kcal = 0, this.protein = 0, this.carbs = 0, this.fat = 0, this.fiber = 0});

  /// Construye cada macro con `f`.
  factory Macros.generate(double Function(MacroKey k) f) =>
      Macros(kcal: f(MacroKey.kcal), protein: f(MacroKey.protein), carbs: f(MacroKey.carbs), fat: f(MacroKey.fat), fiber: f(MacroKey.fiber));

  /// Completa con ceros los datos guardados antes de existir la fibra (o parciales).
  factory Macros.fromMap(Object? data) {
    final m = data is Map ? data : const {};
    double v(String k) => (m[k] as num?)?.toDouble() ?? 0;
    return Macros(kcal: v('kcal'), protein: v('protein'), carbs: v('carbs'), fat: v('fat'), fiber: v('fiber'));
  }

  static const zero = Macros();

  final double kcal;
  final double protein;
  final double carbs;
  final double fat;
  final double fiber;

  double operator [](MacroKey k) => switch (k) {
        MacroKey.kcal => kcal,
        MacroKey.protein => protein,
        MacroKey.carbs => carbs,
        MacroKey.fat => fat,
        MacroKey.fiber => fiber,
      };

  Macros withFiber(double fiber) => Macros(kcal: kcal, protein: protein, carbs: carbs, fat: fat, fiber: fiber);

  Map<String, double> toMap() => {for (final k in MacroKey.values) k.name: this[k]};

  @override
  bool operator ==(Object other) => other is Macros && MacroKey.values.every((k) => other[k] == this[k]);

  @override
  int get hashCode => Object.hashAll(MacroKey.values.map((k) => this[k]));

  @override
  String toString() => 'Macros(${toMap()})';
}

class Portion {
  const Portion({required this.name, required this.grams});

  factory Portion.fromMap(Map<String, dynamic> m) =>
      Portion(name: m['name'] as String? ?? '', grams: (m['grams'] as num?)?.toDouble() ?? 0);

  /// Nombre de la porción: "unidad", "mediano", "taza", "rebanada"...
  final String name;
  final double grams;

  Map<String, dynamic> toMap() => {'name': name, 'grams': grams};
}

enum FoodSourceType { usda, off, chileTable, user, manual }

const _sourceCodes = {
  FoodSourceType.usda: 'USDA',
  FoodSourceType.off: 'OFF',
  FoodSourceType.chileTable: 'CHILE_TABLE',
  FoodSourceType.user: 'USER',
  FoodSourceType.manual: 'MANUAL',
};

class FoodSource {
  const FoodSource({required this.type, this.ref, this.license});

  factory FoodSource.fromMap(Object? data) {
    if (data is! Map) return userSource;
    final code = data['type'] as String?;
    final type = _sourceCodes.entries.where((e) => e.value == code).map((e) => e.key).firstOrNull ?? FoodSourceType.user;
    return FoodSource(type: type, ref: data['ref'] as String?, license: data['license'] as String?);
  }

  static const userSource = FoodSource(type: FoodSourceType.user);

  final FoodSourceType type;
  final String? ref;
  final String? license;

  Map<String, dynamic> toMap() => {'type': _sourceCodes[type], 'ref': ref, 'license': license};
}

/// Cómo se llama en inglés un alimento del catálogo base.
class EnglishName {
  const EnglishName(this.name, [this.aliases = const []]);

  final String name;
  final List<String> aliases;
}

class Food {
  const Food({
    required this.id,
    required this.name,
    this.aliases = const [],
    this.brand,
    this.barcode,
    required this.per100g,
    this.portions = const [],
    this.density,
    this.source = FoodSource.userSource,
    this.verified = false,
    required this.createdBy,
    this.fiberMissing = false,
    this.english,
    this.otherNames = const [],
  });

  final String id;
  final String name;
  final List<String> aliases;
  final String? brand;

  /// GTIN normalizado (ver core/nutrition/barcode).
  final String? barcode;
  final Macros per100g;
  final List<Portion> portions;

  /// Gramos por mililitro, para convertir ml → g. Por defecto 1.
  final double? density;
  final FoodSource source;
  final bool verified;
  final String createdBy;

  /// No se sabe cuánta fibra tiene: la ficha no la trae o se guardó antes de existir
  /// ese dato. En `per100g` queda en 0, y las pantallas lo muestran como "sin dato".
  final bool fiberMissing;

  /// Nombre en inglés, si es del catálogo base (solo lo trae la semilla; no se guarda).
  final EnglishName? english;

  /// Cómo se llama en el otro idioma: sirve para encontrarlo al escribir, no se guarda.
  final List<String> otherNames;

  Food copyWith({String? id, String? name, Macros? per100g, List<String>? otherNames, FoodInput? input, bool? fiberMissing}) => Food(
        id: id ?? this.id,
        name: name ?? input?.name ?? this.name,
        aliases: input?.aliases ?? aliases,
        brand: input != null ? input.brand : brand,
        barcode: input != null ? input.barcode : barcode,
        per100g: per100g ?? input?.per100g ?? this.per100g,
        portions: input?.portions ?? portions,
        density: input != null ? input.density : density,
        source: source,
        verified: verified,
        createdBy: createdBy,
        fiberMissing: fiberMissing ?? input?.fiberMissing ?? this.fiberMissing,
        english: english,
        otherNames: otherNames ?? this.otherNames,
      );

  /// El mismo alimento, ya con su fibra por 100 g.
  Food withFiber(double fiber) => copyWith(per100g: per100g.withFiber(fiber), fiberMissing: false);
}

/// Campos que el usuario edita en el formulario de alimento.
class FoodInput {
  const FoodInput({
    required this.name,
    this.aliases = const [],
    this.brand,
    this.barcode,
    required this.per100g,
    this.portions = const [],
    this.density,
    this.fiberMissing = false,
  });

  final String name;
  final List<String> aliases;
  final String? brand;
  final String? barcode;
  final Macros per100g;
  final List<Portion> portions;
  final double? density;

  /// La etiqueta no trae la fibra: se guarda sin ese dato, no como 0.
  final bool fiberMissing;

  FoodInput named(String name) => FoodInput(
        name: name,
        aliases: aliases,
        brand: brand,
        barcode: barcode,
        per100g: per100g,
        portions: portions,
        density: density,
        fiberMissing: fiberMissing,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'aliases': aliases,
        'brand': brand,
        'barcode': barcode,
        'per100g': {
          for (final e in per100g.toMap().entries)
            if (!(fiberMissing && e.key == MacroKey.fiber.name)) e.key: e.value,
        },
        'portions': portions.map((p) => p.toMap()).toList(),
        'density': density,
      };
}

class RecipeIngredient {
  const RecipeIngredient({required this.foodId, required this.grams});

  factory RecipeIngredient.fromMap(Map<String, dynamic> m) =>
      RecipeIngredient(foodId: m['foodId'] as String? ?? '', grams: (m['grams'] as num?)?.toDouble() ?? 0);

  final String foodId;
  final double grams;

  Map<String, dynamic> toMap() => {'foodId': foodId, 'grams': grams};
}

class Recipe {
  const Recipe({
    required this.id,
    required this.ownerId,
    required this.name,
    this.aliases = const [],
    required this.servings,
    required this.ingredients,
    required this.totalGrams,
    required this.totals,
    required this.perServing,
  });

  final String id;
  final String ownerId;
  final String name;
  final List<String> aliases;
  final double servings;
  final List<RecipeIngredient> ingredients;
  final double totalGrams;
  final Macros totals;
  final Macros perServing;

  Recipe copyWith({String? id, double? totalGrams, Macros? totals, Macros? perServing}) => Recipe(
        id: id ?? this.id,
        ownerId: ownerId,
        name: name,
        aliases: aliases,
        servings: servings,
        ingredients: ingredients,
        totalGrams: totalGrams ?? this.totalGrams,
        totals: totals ?? this.totals,
        perServing: perServing ?? this.perServing,
      );

  /// Campos guardados (sin id).
  Map<String, dynamic> toMap() => {
        'ownerId': ownerId,
        'name': name,
        'aliases': aliases,
        'servings': servings,
        'ingredients': ingredients.map((i) => i.toMap()).toList(),
        'totalGrams': totalGrams,
        'totals': totals.toMap(),
        'perServing': perServing.toMap(),
      };
}

class Range {
  const Range(this.min, this.max);

  factory Range.fromMap(Object? data, Range fallback) {
    if (data is! Map) return fallback;
    return Range((data['min'] as num?)?.toDouble() ?? fallback.min, (data['max'] as num?)?.toDouble() ?? fallback.max);
  }

  final double min;
  final double max;

  Map<String, double> toMap() => {'min': min, 'max': max};

  @override
  bool operator ==(Object other) => other is Range && other.min == min && other.max == max;

  @override
  int get hashCode => Object.hash(min, max);
}

class Goals {
  const Goals({required this.ranges, required this.weights});

  final Map<MacroKey, Range> ranges;

  /// Pesos del puntaje de la versión web. La app no los usa, pero los conserva al guardar.
  final Map<MacroKey, double> weights;

  Range range(MacroKey k) => ranges[k]!;

  Map<String, dynamic> toMap() => {
        'ranges': {for (final k in MacroKey.values) k.name: range(k).toMap()},
        'weights': {for (final k in MacroKey.values) k.name: weights[k]},
      };
}

enum MealSlot { desayuno, almuerzo, once, cena, snack }

enum EntryKind { food, recipe }

/// Origen de un registro. La web solo conoce las cinco comidas: lo comido en una
/// ruta se guarda como snack y se distingue con este campo.
enum EntrySource {
  route;

  static EntrySource? from(Object? name) => values.where((s) => s.name == name).firstOrNull;
}

class NewDiaryEntry {
  const NewDiaryEntry({
    required this.kind,
    required this.refId,
    required this.name,
    required this.grams,
    this.servings,
    required this.macros,
    required this.meal,
    this.rawInput,
    this.source,
    this.activityId,
  });

  final EntryKind kind;
  final String refId;
  final String name;
  final double grams;
  final double? servings;
  final Macros macros;
  final MealSlot meal;
  final String? rawInput;

  /// null = registro normal.
  final EntrySource? source;

  /// Actividad de cardio en que se comió (si `source` es ruta).
  final String? activityId;

  bool get fromRoute => source == EntrySource.route;

  /// Calorías y macros anotados sin elegir un alimento (R24.8).
  bool get isFree => refId.isEmpty;

  NewDiaryEntry copyWith({String? name, MealSlot? meal}) => NewDiaryEntry(
        kind: kind,
        refId: refId,
        name: name ?? this.name,
        grams: grams,
        servings: servings,
        macros: macros,
        meal: meal ?? this.meal,
        rawInput: rawInput,
        source: source,
        activityId: activityId,
      );

  Map<String, dynamic> toMap() => {
        'kind': kind.name,
        'refId': refId,
        'name': name,
        'grams': grams,
        'servings': servings,
        'macros': macros.toMap(),
        'meal': meal.name,
        'rawInput': rawInput,
        'source': ?source?.name,
        'activityId': ?activityId,
      };
}

class DiaryEntry extends NewDiaryEntry {
  /// El registro ya guardado con ese id y esa hora.
  factory DiaryEntry.of(NewDiaryEntry e, {required String id, required int createdAt}) => DiaryEntry(
        id: id,
        createdAt: createdAt,
        kind: e.kind,
        refId: e.refId,
        name: e.name,
        grams: e.grams,
        servings: e.servings,
        macros: e.macros,
        meal: e.meal,
        rawInput: e.rawInput,
        source: e.source,
        activityId: e.activityId,
      );

  const DiaryEntry({
    required this.id,
    required this.createdAt,
    required super.kind,
    required super.refId,
    required super.name,
    required super.grams,
    super.servings,
    required super.macros,
    required super.meal,
    super.rawInput,
    super.source,
    super.activityId,
  });

  final String id;

  /// Milisegundos desde epoch.
  final int createdAt;

  /// El mismo registro con otro nombre a la vista.
  DiaryEntry named(String name) => name == this.name ? this : DiaryEntry.of(copyWith(name: name), id: id, createdAt: createdAt);
}
