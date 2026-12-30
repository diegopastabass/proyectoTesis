/// En qué se puede escribir la cantidad de un alimento: gramos, mililitros, sus porciones
/// ("unidad", "taza") o las porciones de una receta. Lógica pura.
library;

import '../common/numbers.dart';
import 'macros.dart';
import 'models.dart';
import 'quantity.dart';
import 'rule_parser.dart';
import 'units.dart';

enum MeasureKind { grams, ml, portion, serving }

class Measure {
  const Measure(this.kind, this.grams, {this.name});

  final MeasureKind kind;

  /// Cuánto pesa una (1 en gramos).
  final double grams;

  /// Nombre de la porción, como está guardado en el catálogo.
  final String? name;

  /// De cuánto en cuánto suben y bajan los botones.
  double get step => switch (kind) { MeasureKind.grams || MeasureKind.ml => 10, MeasureKind.portion || MeasureKind.serving => 0.5 };

  @override
  bool operator ==(Object other) => other is Measure && other.kind == kind && other.name == name;

  @override
  int get hashCode => Object.hash(kind, name);
}

const _gram = Measure(MeasureKind.grams, 1);

/// Medidas de un alimento o de una receta, con la más natural primero. Sin catálogo (un
/// alimento borrado o estimado por el asistente) solo quedan los gramos.
List<Measure> measuresOf({Food? food, Recipe? recipe}) {
  if (recipe != null) {
    final serving = recipe.servings > 0 ? recipe.totalGrams / recipe.servings : 0.0;
    return [if (serving > 0) Measure(MeasureKind.serving, serving), _gram];
  }
  if (food == null) return const [_gram];
  return [
    _gram,
    if (food.density case final d? when d > 0) Measure(MeasureKind.ml, d),
    for (final p in food.portions)
      if (p.grams > 0 && p.name.trim().isNotEmpty) Measure(MeasureKind.portion, p.grams, name: p.name),
  ];
}

/// Cuánto es en esa medida, con dos decimales como mucho.
double quantityIn(Measure m, double grams) => m.grams <= 0 ? 0 : round2(grams / m.grams);

/// La cantidad con que conviene partir: la última que se usó, o la porción típica.
Amount startingAmount(EntryKind kind, {Food? food, Recipe? recipe, double? usual}) {
  if (kind == EntryKind.recipe && recipe != null) {
    return usual != null && usual > 0 ? recipeAmountForGrams(recipe, usual) : recipeAmount(ParsedItem(raw: recipe.name, query: recipe.name, quantity: 1, unit: Unit.porcion), recipe);
  }
  if (food == null) return Amount.zero;
  if (usual != null && usual > 0) return Amount(grams: round1(usual), macros: macrosForGrams(food.per100g, usual), assumed: false, label: '${plainNumber(round1(usual))} g');
  return foodAmount(ParsedItem(raw: food.name, query: food.name), food);
}

/// Lo que aporta esa cantidad. `before` es el registro original: sirve para lo que ya no
/// está en el catálogo, que se ajusta en proporción a sus gramos.
({double grams, double? servings, Macros macros}) entryAmount(Measure m, double quantity, {Food? food, Recipe? recipe, NewDiaryEntry? before}) {
  final grams = round1(quantity * m.grams);
  if (recipe != null) {
    if (m.kind == MeasureKind.serving) return (grams: grams, servings: quantity, macros: roundMacros(scaleMacros(recipe.perServing, quantity)));
    final a = recipeAmountForGrams(recipe, grams);
    return (grams: a.grams, servings: a.servings, macros: a.macros);
  }
  if (food != null) return (grams: grams, servings: null, macros: macrosForGrams(food.per100g, grams));
  if (before == null || before.grams <= 0) return (grams: grams, servings: before?.servings, macros: before?.macros ?? Macros.zero);
  final ratio = grams / before.grams;
  return (grams: grams, servings: before.servings == null ? null : round1(before.servings! * ratio), macros: roundMacros(scaleMacros(before.macros, ratio)));
}
