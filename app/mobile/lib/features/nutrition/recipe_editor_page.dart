import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/macros.dart';
import '../../core/nutrition/models.dart';
import '../../core/nutrition/recipe.dart';
import '../../l10n/l10n.dart';
import '../../ui/macros.dart';
import '../../ui/widgets.dart';
import 'entry_sheet.dart';
import 'food_form_page.dart';
import 'food_picker.dart';

class RecipeEditorPage extends ConsumerWidget {
  const RecipeEditorPage({super.key, required this.id, this.example = false});

  /// "nueva" para crear.
  final String id;

  /// Rellena una receta nueva con un ejemplo (lo usa el modo de capturas).
  final bool example;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncView(ref.watch(nutritionDataProvider), builder: (data) {
      final recipe = id == 'nueva' ? null : data.recipes.where((r) => r.id == id).firstOrNull;
      if (id != 'nueva' && recipe == null) return LoadingView(text: l10n.nutrition.recipeNotFound);
      return _RecipeEditor(key: ValueKey(recipe?.id ?? 'nueva'), recipe: recipe, data: data, example: example);
    });
  }
}

class _Row {
  _Row(this.foodId, String grams) : grams = TextEditingController(text: grams);

  final String foodId;
  final TextEditingController grams;
}

class _RecipeEditor extends ConsumerStatefulWidget {
  const _RecipeEditor({super.key, required this.recipe, required this.data, this.example = false});

  final Recipe? recipe;
  final NutritionData data;
  final bool example;

  @override
  ConsumerState<_RecipeEditor> createState() => _RecipeEditorState();
}

class _RecipeEditorState extends ConsumerState<_RecipeEditor> {
  bool get _filled => widget.example && widget.recipe == null;

  late final _name = TextEditingController(text: widget.recipe?.name ?? (_filled ? l10n.nutrition.recipeExample : ''));
  late final _aliases = TextEditingController(text: widget.recipe?.aliases.join(', ') ?? '');
  late final _servings = TextEditingController(text: plainNumber(widget.recipe?.servings ?? 1));
  late final List<_Row> _rows = [
    for (final i in widget.recipe?.ingredients ?? const <RecipeIngredient>[]) _Row(i.foodId, plainNumber(i.grams)),
    if (_filled) ...[_Row('avena-hojuelas', '60'), _Row('leche-semidescremada', '250'), _Row('platano', '100')],
  ];

  /// Alimentos creados aquí que aún no llegan al catálogo.
  final Map<String, Food> _created = {};
  bool _saving = false;

  /// Todo lo que se puede cambiar, como texto: si es igual a lo inicial, no hay nada que perder.
  String _snapshot() => jsonEncode([_name.text.trim(), _aliases.text.trim(), _servings.text.trim(), for (final r in _rows) [r.foodId, r.grams.text.trim()]]);

  late final String _initial = _snapshot();

  @override
  void initState() {
    super.initState();
    _initial; // se toma al abrir, antes de cualquier cambio
  }

  @override
  void dispose() {
    for (final c in [_name, _aliases, _servings, ..._rows.map((r) => r.grams)]) {
      c.dispose();
    }
    super.dispose();
  }

  void _addFood(String foodId) => setState(() => _rows.add(_Row(foodId, '100')));

  Future<void> _pick() async {
    final data = widget.data;
    final result = await showFoodPicker(context, ctx: data.ctx, title: l10n.nutrition.addIngredient, onlyFoods: true);
    if (!mounted) return;
    switch (result) {
      case Picked(:final candidate):
        _addFood(candidate.id);
      case CreateRequested(:final name):
        final food = await openFoodForm(context, initialName: name);
        if (food != null && mounted) {
          _created[food.id] = food;
          _addFood(food.id);
        }
      case null:
        break;
    }
  }

  Future<void> _save(RecipeTotals totals, List<RecipeIngredient> ingredients, double servings) async {
    final uid = ref.read(sessionUserProvider)?.uid;
    if (uid == null) return;
    setState(() => _saving = true);
    final recipe = Recipe(
      id: widget.recipe?.id ?? '',
      ownerId: uid,
      name: _name.text.trim(),
      aliases: _aliases.text.split(',').map((a) => a.trim()).where((a) => a.isNotEmpty).toList(),
      servings: servings,
      ingredients: ingredients,
      totalGrams: totals.totalGrams,
      totals: totals.totals,
      perServing: totals.perServing,
    );
    final ok = await runGuarded(context, () => ref.read(nutritionActionsProvider).saveRecipe(recipe, id: widget.recipe?.id), success: l10n.nutrition.recipeSaved);
    if (!mounted) return;
    if (ok) {
      context.go('/recetas');
    } else {
      setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final recipe = widget.recipe!;
    final actions = ref.read(nutritionActionsProvider);
    final ok = await runGuarded(context, () => actions.deleteRecipe(recipe.id));
    if (!ok || !mounted) return;
    showUndo(context, l10n.nutrition.recipeDeleted(recipe.name), () => actions.saveRecipe(recipe, id: recipe.id).ignore());
    context.go('/recetas');
  }

  @override
  Widget build(BuildContext context) => UnsavedGuard(section: '/recetas', dirty: !_saving && _snapshot() != _initial, child: _body(context));

  Widget _body(BuildContext context) {
    final c = context.colors;
    final foods = {...widget.data.ctx.foods, ..._created};
    final ingredients = [for (final r in _rows) RecipeIngredient(foodId: r.foodId, grams: numOr(r.grams.text, 0).clamp(0, double.infinity).toDouble())];
    final servings = numOr(_servings.text, 0).clamp(0, double.infinity).toDouble();
    final totals = computeRecipe(ingredients, servings, foods);
    final valid = _name.text.trim().isNotEmpty && servings > 0 && ingredients.isNotEmpty && totals.missing.isEmpty && ingredients.every((i) => i.grams > 0);
    final large = largeText(context);
    final name = TextField(
      controller: _name,
      maxLength: 120,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(labelText: l10n.common.name, hintText: l10n.nutrition.recipeNameExample, helperText: l10n.nutrition.recipeNameHint, helperMaxLines: 3, counterText: ''),
    );
    final portions = NumberField(controller: _servings, label: l10n.common.servings, width: large ? null : MediaQuery.textScalerOf(context).scale(96), onChanged: (_) => setState(() {}));
    // Qué falta para poder guardar, dicho en una frase.
    final missing = [
      if (_name.text.trim().isEmpty) l10n.nutrition.needName,
      if (servings <= 0) l10n.nutrition.needServings,
      if (ingredients.isEmpty) l10n.nutrition.needIngredient else if (ingredients.any((i) => i.grams <= 0)) l10n.nutrition.needGrams,
      if (totals.missing.isNotEmpty) l10n.nutrition.needRemoveMissing,
    ];

    return PageBody(gap: 12, children: [
      PageHeader(
        title: widget.recipe != null ? l10n.nutrition.editRecipe : l10n.nutrition.newRecipe,
        onBack: () => Navigator.of(context).maybePop(),
        actions: [
          if (widget.recipe != null)
            IconButton(tooltip: l10n.nutrition.deleteRecipe, onPressed: _delete, icon: Icon(Icons.delete_outline, color: c.danger)),
          FilledButton(onPressed: valid && !_saving ? () => _save(totals, ingredients, servings) : null, child: Text(l10n.common.save)),
        ],
      ),
      if (widget.recipe case final recipe? when _snapshot() == _initial)
        FilledButton.tonalIcon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: () => logRecipe(context, ref, recipe),
          icon: const Icon(Icons.playlist_add, size: 20),
          label: Text(l10n.meals.logRecipe),
        ),
      AppCard(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          if (large) ...[name, const SizedBox(height: 8), portions] else Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: name), const SizedBox(width: 8), portions]),
          const SizedBox(height: 8),
          TextField(controller: _aliases, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: l10n.common.otherNames, hintText: l10n.nutrition.recipeAliasExample, helperText: l10n.common.commaSeparated, helperMaxLines: 3)),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CardHeader(l10n.nutrition.ingredients, trailing: IconButton(tooltip: l10n.nutrition.addIngredient, onPressed: _pick, icon: Icon(Icons.add, color: c.primary))),
          if (_rows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l10n.nutrition.addFromCatalog, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.muted)),
            ),
          for (final row in _rows) ...[
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ShortText(foods[row.foodId]?.name ?? l10n.nutrition.deletedFood,
                        style: TextStyle(fontSize: 14, color: foods[row.foodId] != null ? c.fg : c.danger)),
                    if (foods[row.foodId] case final food?)
                      MacroInline(macrosForGrams(food.per100g, numOr(row.grams.text, 0)), fontSize: 11, fiberMissing: food.fiberMissing),
                  ]),
                ),
                NumberField(controller: row.grams, width: 70, spoken: l10n.common.gramsOf(foods[row.foodId]?.name ?? l10n.nutrition.deletedFood), dense: true, textAlign: TextAlign.right, onChanged: (_) => setState(() {})),
                const SizedBox(width: 4),
                Text('g', style: TextStyle(fontSize: 12, color: c.faint)),
                IconButton(
                  tooltip: l10n.nutrition.removeIngredient,
                  onPressed: () => setState(() {
                    _rows.remove(row);
                    row.grams.dispose();
                  }),
                  icon: Icon(Icons.delete_outline, color: c.danger, size: 20),
                ),
              ]),
            ),
          ],
          if (_rows.isNotEmpty) ...[
            const Divider(),
            Container(
              color: c.surface2.withValues(alpha: 0.5),
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                Row(children: [
                  Expanded(child: Text(l10n.nutrition.totalGrams(plainNumber(round1(totals.totalGrams))), style: TextStyle(fontSize: 12, color: c.muted))),
                  MacroInline(totals.totals, fontSize: 11),
                ]),
                const SizedBox(height: 4),
                Row(children: [
                  Expanded(
                    child: Text(l10n.nutrition.perServingGrams(servings > 0 ? (totals.totalGrams / servings).round() : 0),
                        style: TextStyle(fontSize: 12, color: c.muted)),
                  ),
                  MacroInline(totals.perServing, fontSize: 11, bold: true),
                ]),
              ]),
            ),
          ],
        ]),
      ),
      if (!valid)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline, size: 16, color: c.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.nutrition.toSave(missing),
              style: TextStyle(fontSize: 12, height: 1.35, color: c.muted),
            ),
          ),
        ]),
    ]);
  }
}
