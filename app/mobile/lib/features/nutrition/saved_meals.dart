/// Comidas completas guardadas (R24.4): crearlas desde el diario, registrarlas y editarlas.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/meal_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/amounts.dart';
import '../../core/nutrition/macros.dart';
import '../../core/nutrition/meals.dart';
import '../../core/nutrition/models.dart';
import '../../l10n/l10n.dart';
import '../../ui/macros.dart';
import '../../ui/widgets.dart';
import 'entry_sheet.dart';
import 'food_form_page.dart';
import 'food_picker.dart';

Future<T?> _sheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => child,
    );

/// Nombre con que se propone guardar una comida: el de sus primeros alimentos.
String mealNameOf(Iterable<String> names) {
  final list = names.toList();
  return list.length > 3 ? l10n.nutrition.andMore(list.take(2).join(', '), list.length - 2) : l10n.format.list(list);
}

/// Guarda como plantilla lo que se registró en una comida.
Future<void> saveAsMeal(BuildContext context, {required MealSlot slot, required List<DiaryEntry> entries}) async {
  final items = [for (final e in entries) MealItem.of(e)];
  final saved = await _sheet<SavedMeal>(context, _MealForm(meal: SavedMeal(id: '', name: mealNameOf(items.map((i) => i.name)), items: items, slot: slot)));
  if (saved != null && context.mounted) showToast(context, l10n.meals.mealSaved(saved.name));
}

/// Registra una comida guardada y ofrece deshacer.
Future<void> logSavedMeal(BuildContext context, WidgetRef ref, SavedMeal meal, {required String date, required MealSlot slot, double factor = 1}) async {
  final actions = ref.read(nutritionActionsProvider);
  final meals = ref.read(mealActionsProvider);
  HapticFeedback.selectionClick();
  var added = const <DiaryEntry>[];
  final ok = await runGuarded(context, () async => added = await meals.log(meal, date, slot, factor: factor));
  if (ok && context.mounted) showUndo(context, l10n.meals.addedMany(added.length), () => actions.deleteEntries(date, added).ignore(), icon: Icons.check_circle_outline);
}

/// Ve una comida guardada: cuánto se comió, en qué comida, y registrarla.
Future<void> openSavedMeal(BuildContext context, WidgetRef ref, SavedMeal meal, {required String date, required MealSlot slot}) async {
  final choice = await _sheet<_LogChoice>(context, _MealSheet(id: meal.id, date: date, slot: slot));
  if (choice == null || !context.mounted) return;
  switch (choice) {
    case _LogMeal(:final meal, :final date, :final slot, :final factor):
      await logSavedMeal(context, ref, meal, date: date, slot: slot, factor: factor);
    case _RemoveMeal(:final meal):
      final actions = ref.read(mealActionsProvider);
      final ok = await runGuarded(context, () => actions.remove(meal.id));
      if (ok && context.mounted) showUndo(context, l10n.meals.mealRemoved(meal.name), () => actions.save(meal).ignore());
  }
}

sealed class _LogChoice {
  const _LogChoice(this.meal);

  final SavedMeal meal;
}

class _LogMeal extends _LogChoice {
  const _LogMeal(super.meal, this.date, this.slot, this.factor);

  final String date;
  final MealSlot slot;
  final double factor;
}

class _RemoveMeal extends _LogChoice {
  const _RemoveMeal(super.meal);
}

class _MealSheet extends ConsumerStatefulWidget {
  const _MealSheet({required this.id, required this.date, required this.slot});

  final String id;
  final String date;
  final MealSlot slot;

  @override
  ConsumerState<_MealSheet> createState() => _MealSheetState();
}

class _MealSheetState extends ConsumerState<_MealSheet> {
  late String _date = widget.date;
  late MealSlot _slot = widget.slot;
  double _factor = 1;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.meals;
    final meal = ref.watch(mealBookProvider).meals.where((m) => m.id == widget.id).firstOrNull;
    final ctx = ref.watch(nutritionDataProvider).value?.ctx;
    if (meal == null || ctx == null) return const SizedBox(height: 120);
    final entries = meal.entries(_slot, foods: ctx.foods, recipes: ctx.recipes, factor: _factor);
    final total = sumMacros(entries.map((e) => e.macros));
    return SheetFrame(
      title: Text(meal.name, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, height: 1.2, color: c.fgStrong)),
      trailing: PopupMenuButton<void>(
        tooltip: t.mealOptions(meal.name),
        icon: const Icon(Icons.more_vert),
        itemBuilder: (_) => [
          PopupMenuItem(onTap: () => _sheet<SavedMeal>(context, _MealForm(meal: meal)), child: Text(t.editMeal)),
          PopupMenuItem(onTap: () => Navigator.pop(context, _RemoveMeal(meal)), child: Text(t.removeMeal, style: TextStyle(color: c.danger))),
        ],
      ),
      action: FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        onPressed: entries.isEmpty ? null : () => Navigator.pop(context, _LogMeal(meal, _date, _slot, _factor)),
        child: Text(t.logMeal(entries.length)),
      ),
      children: [
        const SizedBox(height: 8),
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            MacroInline(total, fontSize: 14, bold: true),
            const SizedBox(height: 8),
            for (final e in entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(e.name, style: TextStyle(fontSize: 14, color: c.fg))),
                  const SizedBox(width: 8),
                  Text(e.grams > 0 ? '${plainNumber(round1(e.grams))} g' : mealFigure(e.macros), style: TextStyle(fontSize: 13, color: c.muted, fontFeatures: tabular)),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 14),
        Text(t.howMuch, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
        const SizedBox(height: 6),
        ChoicePills<double>(options: const [0.5, 1, 1.5, 2], selected: _factor, onSelected: (f) => setState(() => _factor = f), label: t.factor),
        const SizedBox(height: 12),
        WhenEaten(date: _date, slot: _slot, onDate: (d) => setState(() => _date = d), onSlot: (m) => setState(() => _slot = m)),
      ],
    );
  }
}

class _Line {
  _Line(this.item) : grams = TextEditingController(text: item.grams > 0 ? plainNumber(item.grams) : '');

  MealItem item;
  final TextEditingController grams;
}

/// Nombre y cantidades de una comida guardada.
class _MealForm extends ConsumerStatefulWidget {
  const _MealForm({required this.meal});

  final SavedMeal meal;

  @override
  ConsumerState<_MealForm> createState() => _MealFormState();
}

class _MealFormState extends ConsumerState<_MealForm> {
  late final _name = TextEditingController(text: widget.meal.name);
  late final List<_Line> _lines = [for (final i in widget.meal.items) _Line(i)];
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    for (final l in _lines) {
      l.grams.dispose();
    }
    super.dispose();
  }

  Food? _food(MealItem i) => i.kind == EntryKind.food ? ref.read(nutritionDataProvider).value?.ctx.foods[i.refId] : null;
  Recipe? _recipe(MealItem i) => i.kind == EntryKind.recipe ? ref.read(nutritionDataProvider).value?.ctx.recipes[i.refId] : null;

  /// El alimento con los gramos que dice el campo.
  MealItem _read(_Line l) {
    final g = parseNum(l.grams.text);
    if (g == null || g <= 0 || g == l.item.grams) return l.item;
    final before = l.item.toEntry(MealSlot.snack, foods: const {}, recipes: const {});
    final a = entryAmount(const Measure(MeasureKind.grams, 1), g, food: _food(l.item), recipe: _recipe(l.item), before: before);
    return MealItem(kind: l.item.kind, refId: l.item.refId, name: l.item.name, grams: a.grams, servings: a.servings, macros: a.macros);
  }

  Future<void> _add() async {
    final data = ref.read(nutritionDataProvider).value;
    if (data == null) return;
    final picked = await showFoodPicker(context, ctx: data.ctx, title: l10n.meals.addFood);
    if (!mounted) return;
    MealItem? item;
    switch (picked) {
      case Picked(:final candidate):
        final food = candidate.kind == EntryKind.food ? data.ctx.foods[candidate.id] : null;
        final recipe = candidate.kind == EntryKind.recipe ? data.ctx.recipes[candidate.id] : null;
        final a = startingAmount(candidate.kind, food: food, recipe: recipe);
        item = MealItem(kind: candidate.kind, refId: candidate.id, name: candidate.name, grams: a.grams, servings: a.servings, macros: a.macros);
      case CreateRequested(:final name):
        final food = await openFoodForm(context, initialName: name);
        if (food == null) return;
        final a = startingAmount(EntryKind.food, food: food);
        item = MealItem(kind: EntryKind.food, refId: food.id, name: food.name, grams: a.grams, macros: a.macros);
      case null:
        return;
    }
    if (mounted) setState(() => _lines.add(_Line(item!)));
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final meal = widget.meal.copyWith(name: _name.text.trim(), items: [for (final l in _lines) _read(l)]);
    SavedMeal? saved;
    final ok = await runGuarded(context, () async => saved = await ref.read(mealActionsProvider).save(meal));
    if (!mounted) return;
    ok ? Navigator.pop(context, saved) : setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.meals;
    final ready = _name.text.trim().isNotEmpty && _lines.isNotEmpty && !_saving;
    return SheetFrame(
      title: Text(t.saveMealTitle, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
      action: FilledButton(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)), onPressed: ready ? _save : null, child: Text(l10n.common.save)),
      children: [
        const SizedBox(height: 2),
        Text(t.saveMealHint, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
        const SizedBox(height: 12),
        TextField(
          controller: _name,
          maxLength: 60,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: t.mealName, hintText: t.mealNameExample, counterText: ''),
        ),
        const SizedBox(height: 12),
        CardList(children: [
          for (final l in _lines)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
              child: Row(children: [
                Expanded(child: Text(l.item.name, style: TextStyle(fontSize: 14, color: c.fg))),
                const SizedBox(width: 8),
                if (l.item.grams > 0) ...[
                  NumberField(controller: l.grams, spoken: l10n.common.gramsOf(l.item.name), width: MediaQuery.textScalerOf(context).scale(66), dense: true, textAlign: TextAlign.right),
                  Padding(padding: const EdgeInsets.only(left: 4), child: Text('g', style: TextStyle(fontSize: 13, color: c.muted))),
                ],
                IconButton(
                  tooltip: l10n.ai.remove(l.item.name),
                  onPressed: () => setState(() => _lines.remove(l)),
                  icon: Icon(Icons.close, size: 18, color: c.muted),
                ),
              ]),
            ),
          TextButton.icon(
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: _add,
            icon: const Icon(Icons.add, size: 18),
            label: Text(t.addFood),
          ),
        ]),
      ],
    );
  }
}
