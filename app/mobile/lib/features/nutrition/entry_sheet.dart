/// Cantidad, comida y día de un registro: al agregar algo y al corregir lo ya anotado
/// (R24.1). También las calorías sueltas, sin elegir un alimento (R24.8).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/amounts.dart';
import '../../core/nutrition/food_search.dart';
import '../../core/nutrition/macros.dart';
import '../../core/nutrition/matcher.dart';
import '../../core/nutrition/models.dart';
import '../../core/nutrition/quick_foods.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/macros.dart';
import '../../ui/widgets.dart';
import 'food_form_page.dart';
import 'food_picker.dart';

/// Lo que se hizo y cómo deshacerlo.
typedef _Done = ({String message, VoidCallback undo, IconData icon});

Future<bool> _open(BuildContext context, Widget child) async {
  final done = await showModalBottomSheet<_Done>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => child,
  );
  if (done == null) return false;
  if (context.mounted) showUndo(context, done.message, done.undo, icon: done.icon);
  return true;
}

/// Agrega un resultado de la búsqueda eligiendo la cantidad. Devuelve si se agregó.
Future<bool> addWithAmount(BuildContext context, {required FoodHit hit, required String date, required MealSlot slot}) =>
    _open(context, _EntryForm(date: date, slot: slot, hit: hit));

/// Registra una receta desde su ficha o desde la lista, eligiendo las porciones (R24.6).
Future<void> logRecipe(BuildContext context, WidgetRef ref, Recipe recipe) =>
    addWithAmount(context, hit: FoodHit(recipe: recipe, amount: startingAmount(EntryKind.recipe, recipe: recipe)), date: ref.read(todayProvider), slot: mealForNow());

/// Corrige un registro del diario.
Future<bool> editEntry(BuildContext context, {required DiaryEntry entry, required String date}) =>
    _open(context, entry.isFree ? _FreeForm(date: date, slot: entry.meal, entry: entry) : _EntryForm(date: date, slot: entry.meal, entry: entry));

/// Anota calorías y macros sin elegir un alimento.
Future<bool> addFree(BuildContext context, {required String date, required MealSlot slot}) => _open(context, _FreeForm(date: date, slot: slot));

/// Marco común de las hojas: título, contenido que se desplaza y botón siempre a la vista
/// sobre el teclado.
class SheetFrame extends StatelessWidget {
  const SheetFrame({super.key, required this.title, required this.children, required this.action, this.trailing});

  final Widget title;
  final Widget? trailing;
  final List<Widget> children;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: title), ?trailing]),
              ...children,
            ]),
          ),
        ),
        SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12), child: action)),
      ]),
    );
  }
}

/// En qué comida y qué día se comió.
class WhenEaten extends StatelessWidget {
  const WhenEaten({super.key, required this.date, required this.slot, required this.onDate, required this.onSlot});

  final String date;
  final MealSlot slot;
  final ValueChanged<String> onDate;
  final ValueChanged<MealSlot> onSlot;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SideBySide(
          Text(l10n.meals.when, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.colors.muted)),
          DateNav(date: date, onChanged: onDate),
        ),
        const SizedBox(height: 4),
        ChoicePills<MealSlot>(options: MealSlot.values, selected: slot, onSelected: onSlot, label: (m) => m.label),
      ]);
}

class _EntryForm extends ConsumerStatefulWidget {
  const _EntryForm({required this.date, required this.slot, this.entry, this.hit});

  final String date;
  final MealSlot slot;
  final DiaryEntry? entry;
  final FoodHit? hit;

  @override
  ConsumerState<_EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends ConsumerState<_EntryForm> {
  late EntryKind _kind = widget.entry?.kind ?? widget.hit!.kind;
  late String _id = widget.entry?.refId ?? widget.hit!.id;
  late String _name = widget.entry?.name ?? widget.hit!.name;
  late String _date = widget.date;
  late MealSlot _slot = widget.slot;

  /// Alimento recién creado, que todavía no llega al catálogo.
  Food? _created;
  late List<Measure> _measures;
  late Measure _measure;
  late final _quantity = TextEditingController();
  bool _saving = false;

  /// El alimento ya no es el del registro: lo de antes no sirve para calcular.
  late bool _same = widget.entry != null;

  Food? get _food => _kind == EntryKind.food ? (_created?.id == _id ? _created : ref.read(nutritionDataProvider).value?.ctx.foods[_id]) : null;
  Recipe? get _recipe => _kind == EntryKind.recipe ? ref.read(nutritionDataProvider).value?.ctx.recipes[_id] : null;

  @override
  void initState() {
    super.initState();
    final grams = widget.entry?.grams ?? widget.hit!.amount.grams;
    _setMeasures(grams);
  }

  /// Medidas del alimento elegido. Parte en la que deja un número redondo: "1 unidad" se lee
  /// mejor que "50 g", y "137 g" mejor que "2,74 unidades".
  void _setMeasures(double grams) {
    _measures = measuresOf(food: _food, recipe: _recipe);
    // "2 rebanadas" o "1,5 tazas" se dicen; "7,5 cucharadas", no.
    bool natural(Measure m) {
      if (m.kind == MeasureKind.ml || m.kind == MeasureKind.grams) return false;
      final q = quantityIn(m, grams);
      return q > 0 && (q % 1 == 0 ? q <= 6 : (q * 2) % 1 == 0 && q <= 2.5);
    }

    _measure = _measures.where(natural).firstOrNull ?? _measures.firstWhere((m) => m.kind == MeasureKind.grams);
    _write(quantityIn(_measure, grams));
  }

  void _write(double q) => _quantity.text = plainNumber(q);

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  double? get _typed => switch (parseNum(_quantity.text)) { final v? when v > 0 => v, _ => null };

  ({double grams, double? servings, Macros macros})? get _amount {
    final q = _typed;
    return q == null ? null : entryAmount(_measure, q, food: _food, recipe: _recipe, before: _same ? widget.entry : null);
  }

  void _step(int sign) {
    final step = _measure.step;
    final now = _typed ?? 0;
    // Al siguiente múltiplo: 137 g sube a 140, no a 147.
    final next = sign > 0 ? ((now / step) + 0.001).floor() * step + step : ((now / step) - 0.001).ceil() * step - step;
    if (next <= 0) return;
    HapticFeedback.selectionClick();
    setState(() => _write(round2(next)));
  }

  void _setMeasure(Measure m) {
    final grams = _amount?.grams ?? 0;
    setState(() {
      _measure = m;
      final q = quantityIn(m, grams);
      // Una porción se elige entera: "1 taza" y no "0,83 tazas".
      _write(m.kind == MeasureKind.grams || m.kind == MeasureKind.ml ? round1(q) : (q * 2).round().clamp(1, 200) / 2);
    });
  }

  Future<void> _change() async {
    final data = ref.read(nutritionDataProvider).value;
    if (data == null) return;
    final picked = await showFoodPicker(context, ctx: data.ctx, title: l10n.meals.changeFood);
    if (!mounted) return;
    Food? created;
    if (picked case CreateRequested(:final name)) {
      created = await openFoodForm(context, initialName: name);
      if (created == null || !mounted) return;
    }
    final next = switch (picked) {
      Picked(:final candidate) => candidate,
      CreateRequested() => Candidate(kind: EntryKind.food, id: created!.id, name: created.name, confidence: 1),
      null => null,
    };
    if (next == null) return;
    final grams = _amount?.grams ?? 0;
    setState(() {
      _created = created;
      _kind = next.kind;
      _id = next.id;
      _name = next.name;
      _same = false;
      final start = startingAmount(_kind, food: _food, recipe: _recipe);
      // Entre alimentos se conserva el peso; una receta parte en una porción.
      _setMeasures(grams > 0 && _kind == EntryKind.food ? grams : start.grams);
    });
  }

  Future<void> _save() async {
    final a = _amount;
    if (a == null) return;
    final before = widget.entry;
    final actions = ref.read(nutritionActionsProvider);
    final fresh = NewDiaryEntry(
      kind: _kind,
      refId: _id,
      name: _name,
      grams: a.grams,
      servings: a.servings,
      macros: a.macros,
      meal: _slot,
      rawInput: _same ? before?.rawInput : null,
      source: before?.source,
      activityId: before?.activityId,
    );
    setState(() => _saving = true);
    late _Done done;
    final ok = await runGuarded(context, () async {
      if (before == null) {
        final added = await actions.addEntries(_date, [fresh]);
        done = (message: l10n.meals.added(_name), undo: () => actions.deleteEntries(_date, added).ignore(), icon: Icons.check_circle_outline);
      } else {
        final after = DiaryEntry.of(fresh, id: before.id, createdAt: before.createdAt);
        final from = widget.date, to = _date;
        await actions.updateEntry(from, before, after, to: to);
        done = (
          message: from == to ? l10n.meals.changesSaved : l10n.meals.movedTo(shortDate(to)),
          undo: () => actions.updateEntry(to, after, before, to: from).ignore(),
          icon: Icons.check_circle_outline,
        );
      }
    });
    if (!mounted) return;
    ok ? Navigator.pop(context, done) : setState(() => _saving = false);
  }

  Future<void> _delete() async {
    final entry = widget.entry!;
    final actions = ref.read(nutritionActionsProvider);
    final ok = await runGuarded(context, () => actions.deleteEntry(widget.date, entry));
    if (!ok || !mounted) return;
    final _Done done = (message: l10n.nutrition.entryDeleted(entry.name), undo: () => actions.restoreEntry(widget.date, entry).ignore(), icon: Icons.delete_outline);
    Navigator.pop(context, done);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.meals;
    final a = _amount;
    final editing = widget.entry != null;
    final missing = _food == null && _recipe == null;
    final favorite = ref.watch(quickFoodsProvider).isFavorite('${_kind.name}:$_id');
    final fiberMissing = ref.watch(nutritionDataProvider).value?.ctx.lacksFiber(_kind, _id) ?? false;
    String nameOf(Measure m) => t.measure(m, l10n.terms.portion);

    return SheetFrame(
      title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (editing) Text(t.editEntry, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
        Text(_name, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, height: 1.2, color: c.fgStrong)),
        TextButton.icon(
          style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(44, 44)),
          onPressed: _change,
          icon: const Icon(Icons.swap_horiz, size: 18),
          label: Text(t.changeFood),
        ),
      ]),
      trailing: missing
          ? null
          : IconButton(
              tooltip: favorite ? l10n.nutrition.removeFavorite : l10n.nutrition.addFavorite,
              onPressed: () {
                HapticFeedback.selectionClick();
                ref.read(quickFoodsProvider.notifier).toggleFavorite(QuickFood(kind: _kind, refId: _id, name: _name, grams: a?.grams ?? 0));
              },
              icon: Icon(favorite ? Icons.star_rounded : Icons.star_outline_rounded, color: favorite ? c.warning : c.muted),
            ),
      action: Row(children: [
        if (editing) ...[
          IconButton.outlined(
            tooltip: l10n.nutrition.deleteEntry(_name),
            style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
            onPressed: _saving ? null : _delete,
            icon: Icon(Icons.delete_outline, color: c.danger),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: a == null || _saving ? null : _save,
            child: Text(editing ? t.saveChanges : t.addEntry),
          ),
        ),
      ]),
      children: [
        const SizedBox(height: 4),
        Row(children: [
          _StepButton(icon: Icons.remove, label: t.less, onPressed: () => _step(-1)),
          const SizedBox(width: 10),
          Expanded(
            child: NumberField(
              controller: _quantity,
              textAlign: TextAlign.center,
              label: '${t.amount} (${nameOf(_measure)})',
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 10),
          _StepButton(icon: Icons.add, label: t.more, onPressed: () => _step(1)),
        ]),
        if (_measures.length > 1) ...[
          const SizedBox(height: 10),
          ChoicePills<Measure>(options: _measures, selected: _measure, onSelected: _setMeasure, label: nameOf),
        ],
        if (_measure.kind != MeasureKind.grams) ...[
          const SizedBox(height: 6),
          Text(t.weighs(nameOf(_measure), plainNumber(round1(_measure.grams))), style: TextStyle(fontSize: 12, color: c.muted)),
        ],
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (shown.kcal) ...[
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: formatMacro(MacroKey.kcal, a?.macros.kcal ?? 0), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: c.fgStrong)),
                  TextSpan(text: ' kcal', style: TextStyle(fontSize: 14, color: c.muted)),
                  if (a != null && _measure.kind != MeasureKind.grams) TextSpan(text: '  ·  ${plainNumber(a.grams)} g', style: TextStyle(fontSize: 14, color: c.muted)),
                ]),
                style: const TextStyle(fontFeatures: tabular),
              ),
              const SizedBox(height: 6),
            ],
            _MacroWords(a?.macros ?? Macros.zero, fiberMissing: fiberMissing),
            if (missing) ...[
              const SizedBox(height: 6),
              Text(t.notInCatalog, style: TextStyle(fontSize: 12, height: 1.3, color: c.muted)),
            ],
          ]),
        ),
        const SizedBox(height: 12),
        WhenEaten(date: _date, slot: _slot, onDate: (d) => setState(() => _date = d), onSlot: (m) => setState(() => _slot = m)),
      ],
    );
  }
}

/// − y +: discretos, porque la cantidad es lo que importa.
class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.label, required this.onPressed});

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return IconButton.filledTonal(
      tooltip: label,
      style: IconButton.styleFrom(minimumSize: const Size(52, 52), backgroundColor: c.surface2, foregroundColor: c.fgStrong),
      onPressed: onPressed,
      icon: Icon(icon),
    );
  }
}

/// Los macros con su nombre completo, para leerlos sin conocer las siglas.
class _MacroWords extends StatelessWidget {
  const _MacroWords(this.macros, {this.fiberMissing = false});

  final Macros macros;
  final bool fiberMissing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(spacing: 14, runSpacing: 4, children: [
      for (final k in MacroKey.values)
        if (k != MacroKey.kcal)
          Text.rich(
            TextSpan(children: [
              TextSpan(text: '${k.label} ', style: TextStyle(color: c.muted)),
              TextSpan(text: k == MacroKey.fiber && fiberMissing ? '–' : '${formatMacro(k, macros[k])} g', style: TextStyle(fontWeight: FontWeight.w600, color: c.macro(k))),
            ]),
            style: const TextStyle(fontSize: 13, fontFeatures: tabular),
          ),
    ]);
  }
}

class _FreeForm extends ConsumerStatefulWidget {
  const _FreeForm({required this.date, required this.slot, this.entry});

  final String date;
  final MealSlot slot;
  final DiaryEntry? entry;

  @override
  ConsumerState<_FreeForm> createState() => _FreeFormState();
}

class _FreeFormState extends ConsumerState<_FreeForm> {
  late final _name = TextEditingController(text: widget.entry?.name == l10n.meals.freeDefault ? '' : widget.entry?.name ?? '');
  late final Map<MacroKey, TextEditingController> _fields = {
    for (final k in MacroKey.values) k: TextEditingController(text: (widget.entry?.macros[k] ?? 0) == 0 ? '' : plainNumber(widget.entry!.macros[k])),
  };
  late String _date = widget.date;
  late MealSlot _slot = widget.slot;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, ..._fields.values]) {
      c.dispose();
    }
    super.dispose();
  }

  double _of(MacroKey k) => parseNum(_fields[k]!.text) ?? 0;

  /// Calorías que salen de los macros (4/4/9); 0 si no hay.
  int get _estimated => estimateKcal(_of(MacroKey.protein), _of(MacroKey.carbs), _of(MacroKey.fat));

  Macros get _macros => Macros.generate((k) => k == MacroKey.kcal && _fields[k]!.text.trim().isEmpty ? _estimated.toDouble() : _of(k));

  Future<void> _save() async {
    final before = widget.entry;
    final actions = ref.read(nutritionActionsProvider);
    final name = _name.text.trim().isEmpty ? l10n.meals.freeDefault : _name.text.trim();
    final fresh = NewDiaryEntry(kind: EntryKind.food, refId: '', name: name, grams: 0, macros: _macros, meal: _slot);
    setState(() => _saving = true);
    late _Done done;
    final ok = await runGuarded(context, () async {
      if (before == null) {
        final added = await actions.addEntries(_date, [fresh]);
        done = (message: l10n.meals.added(name), undo: () => actions.deleteEntries(_date, added).ignore(), icon: Icons.check_circle_outline);
      } else {
        final after = DiaryEntry.of(fresh, id: before.id, createdAt: before.createdAt);
        final from = widget.date, to = _date;
        await actions.updateEntry(from, before, after, to: to);
        done = (message: l10n.meals.changesSaved, undo: () => actions.updateEntry(to, after, before, to: from).ignore(), icon: Icons.check_circle_outline);
      }
    });
    if (!mounted) return;
    ok ? Navigator.pop(context, done) : setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.meals;
    final large = largeText(context);
    Widget field(MacroKey k) => NumberField(controller: _fields[k], label: '${k.label} (${k.unit})', onChanged: (_) => setState(() {}));
    Widget pair(MacroKey a, MacroKey b) => large
        ? Column(children: [field(a), const SizedBox(height: 10), field(b)])
        : Row(children: [Expanded(child: field(a)), const SizedBox(width: 10), Expanded(child: field(b))]);
    final showEstimate = _estimated > 0 && _fields[MacroKey.kcal]!.text.trim().isEmpty;
    final ready = _macros.kcal > 0;

    return SheetFrame(
      title: Text(widget.entry == null ? t.freeTitle : t.editEntry, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
      action: FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        onPressed: ready && !_saving ? _save : null,
        child: Text(widget.entry == null ? t.addEntry : t.saveChanges),
      ),
      children: [
        const SizedBox(height: 2),
        Text(t.freeHint, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
        const SizedBox(height: 12),
        field(MacroKey.kcal),
        if (showEstimate) ...[
          const SizedBox(height: 4),
          Text(t.fromMacros(_estimated), style: TextStyle(fontSize: 12, color: c.primary)),
        ],
        const SizedBox(height: 10),
        pair(MacroKey.protein, MacroKey.carbs),
        const SizedBox(height: 10),
        pair(MacroKey.fat, MacroKey.fiber),
        const SizedBox(height: 10),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: t.freeName, hintText: t.freeNameExample),
        ),
        const SizedBox(height: 12),
        WhenEaten(date: _date, slot: _slot, onDate: (d) => setState(() => _date = d), onSlot: (m) => setState(() => _slot = m)),
      ],
    );
  }
}
