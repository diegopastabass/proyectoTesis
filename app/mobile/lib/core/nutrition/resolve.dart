import '../common/numbers.dart';
import 'macros.dart';
import 'matcher.dart';
import 'models.dart';
import 'quantity.dart';
import 'rule_parser.dart';

/// Desde esta confianza el ítem se acepta sin revisión.
const acceptConfidence = 0.85;

/// Bajo esta confianza se considera que el alimento no está en el catálogo.
const missingConfidence = 0.6;

/// Si el segundo candidato está así de cerca del primero, se pide revisión.
const _ambiguityMargin = 0.03;

enum ItemStatus { ok, review, missing }

/// Prefijo de la clave de los ítems que salen del texto. Los demás se agregaron
/// con un toque (recientes, favoritos) o con un código de barras.
const _typedPrefix = 'linea-';

class ResolvedItem {
  const ResolvedItem({
    required this.key,
    required this.parsed,
    required this.match,
    required this.alternatives,
    required this.grams,
    required this.servings,
    required this.macros,
    required this.assumed,
    required this.label,
    required this.status,
    this.edited = false,
  });

  final String key;
  final ParsedItem parsed;
  final Candidate? match;
  final List<Candidate> alternatives;
  final double grams;
  final double? servings;
  final Macros macros;
  final bool assumed;
  final String label;
  final ItemStatus status;

  /// El usuario eligió el alimento o corrigió los gramos: no se pisa al analizar otra vez.
  final bool edited;

  /// Viene de una línea del texto.
  bool get typed => key.startsWith(_typedPrefix);

  ResolvedItem _copy({String? key, Amount? amount, ItemStatus? status, bool? edited}) => ResolvedItem(
        key: key ?? this.key,
        parsed: parsed,
        match: match,
        alternatives: alternatives,
        grams: amount?.grams ?? grams,
        servings: amount == null ? servings : amount.servings,
        macros: amount?.macros ?? macros,
        assumed: amount?.assumed ?? assumed,
        label: amount?.label ?? label,
        status: status ?? this.status,
        edited: edited ?? this.edited,
      );

  ResolvedItem withAmount(Amount a, {required ItemStatus status, bool? edited}) => _copy(amount: a, status: status, edited: edited);

  ResolvedItem withStatus(ItemStatus s) => _copy(status: s);

  ResolvedItem withKey(String key) => _copy(key: key);
}

/// Catálogo con el que se resuelven las listas.
class ResolveContext {
  ResolveContext({required this.matcher, required this.foods, required this.recipes});

  factory ResolveContext.build(List<Food> foods, List<Recipe> recipes) => ResolveContext(
        matcher: Matcher(buildCatalog(foods, recipes)),
        foods: {for (final f in foods) f.id: f},
        recipes: {for (final r in recipes) r.id: r},
      );

  final Matcher matcher;
  final Map<String, Food> foods;
  final Map<String, Recipe> recipes;

  /// No se sabe cuánta fibra tiene ese alimento, o alguno de los ingredientes de la receta.
  bool lacksFiber(EntryKind kind, String id) => switch (kind) {
        EntryKind.food => foods[id]?.fiberMissing ?? false,
        EntryKind.recipe => recipes[id]?.ingredients.any((i) => foods[i.foodId]?.fiberMissing ?? false) ?? false,
      };

  /// Copia con un alimento extra (recién creado, aún no llega del servidor).
  ResolveContext withFood(Food food) => ResolveContext(matcher: matcher, foods: {...foods, food.id: food}, recipes: recipes);
}

Amount? _amountFor(ParsedItem parsed, Candidate match, ResolveContext ctx) {
  if (match.kind == EntryKind.food) {
    final food = ctx.foods[match.id];
    return food != null ? foodAmount(parsed, food) : null;
  }
  final recipe = ctx.recipes[match.id];
  return recipe != null ? recipeAmount(parsed, recipe) : null;
}

ItemStatus _statusFor(Candidate? match, List<Candidate> alternatives, bool assumed, bool forced) {
  if (match == null) return ItemStatus.missing;
  if (forced) return ItemStatus.ok;
  final second = alternatives.where((c) => c.id != match.id || c.kind != match.kind).firstOrNull;
  final ambiguous = match.confidence < 1 && second != null && match.confidence - second.confidence <= _ambiguityMargin;
  if (match.confidence < acceptConfidence || ambiguous || assumed) return ItemStatus.review;
  return ItemStatus.ok;
}

/// Resuelve un ítem. `forced` = candidato elegido por el usuario.
ResolvedItem resolveItem(ParsedItem parsed, ResolveContext ctx, String key, {Candidate? forced}) {
  final alternatives = ctx.matcher.search(parsed.query, limit: 6);
  final best = forced ?? alternatives.firstOrNull;
  final match = best != null && (forced != null || best.confidence >= missingConfidence) ? best : null;
  final amount = (match != null ? _amountFor(parsed, match, ctx) : null) ?? Amount.zero;
  return ResolvedItem(
    key: key,
    parsed: parsed,
    match: match,
    alternatives: alternatives,
    grams: amount.grams,
    servings: amount.servings,
    macros: amount.macros,
    assumed: amount.assumed,
    label: amount.label,
    status: _statusFor(match, alternatives, amount.assumed, forced != null),
    edited: forced != null,
  );
}

List<ResolvedItem> resolveText(String text, ResolveContext ctx) {
  final parsed = parseText(text);
  return [for (var i = 0; i < parsed.length; i++) resolveItem(parsed[i], ctx, '$_typedPrefix$i-${parsed[i].raw}')];
}

/// Analiza el texto otra vez sin perder lo ya elegido: se quedan los ítems que no
/// vienen del texto y, en las líneas que no cambiaron, lo que corrigió el usuario.
List<ResolvedItem> reanalyze(String text, List<ResolvedItem> previous, ResolveContext ctx) {
  final before = <String, List<ResolvedItem>>{};
  for (final it in previous) {
    if (it.typed) before.putIfAbsent(it.parsed.raw, () => []).add(it);
  }
  ResolvedItem keep(ResolvedItem fresh) {
    // Si una línea se repite, cada una se compara con la que ocupaba su mismo turno.
    final same = before[fresh.parsed.raw];
    final old = same == null || same.isEmpty ? null : same.removeAt(0);
    return old != null && old.edited ? old.withKey(fresh.key) : fresh;
  }

  return [
    for (final it in resolveText(text, ctx)) keep(it),
    for (final it in previous)
      if (!it.typed) it,
  ];
}

/// Recalcula un ítem cuando el usuario corrige los gramos a mano.
ResolvedItem withGrams(ResolvedItem item, double grams, ResolveContext ctx) {
  final match = item.match;
  if (match == null || grams < 0) return item;
  if (match.kind == EntryKind.food) {
    final food = ctx.foods[match.id];
    if (food == null) return item;
    return item.withAmount(
      Amount(grams: grams, macros: macrosForGrams(food.per100g, grams), assumed: false, label: '${plainNumber(grams)} g'),
      status: ItemStatus.ok,
      edited: true,
    );
  }
  final recipe = ctx.recipes[match.id];
  if (recipe == null) return item;
  return item.withAmount(recipeAmountForGrams(recipe, grams), status: ItemStatus.ok, edited: true);
}
