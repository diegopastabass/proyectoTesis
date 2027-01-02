/// Registrar escribiendo una lista: "Arroz 100g, 1 tomate mediano, huevos x3". Se lee con
/// reglas, se revisa y se guarda todo junto.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/macros.dart';
import '../../core/nutrition/matcher.dart';
import '../../core/nutrition/models.dart';
import '../../core/nutrition/quick_foods.dart';
import '../../core/nutrition/resolve.dart';
import '../../core/nutrition/rule_parser.dart';
import '../../l10n/l10n.dart';
import '../../ui/macros.dart';
import '../../ui/widgets.dart';
import 'food_form_page.dart';
import 'food_picker.dart';

/// Lo escrito y lo reconocido. Vive en la pantalla: volver a la búsqueda no lo pierde.
class ListDraft {
  final text = TextEditingController();
  List<ResolvedItem>? items;

  /// Texto con que se armó la lista: si cambió, faltan líneas por analizar.
  String analyzed = '';

  /// Al guardar se sumó lo que faltaba analizar: se avisa junto al total.
  bool addedPending = false;

  bool get inProgress => text.text.trim().isNotEmpty || (items?.isNotEmpty ?? false);

  /// Hay líneas escritas (o cambiadas) después del último análisis.
  bool get pending => text.text.trim() != analyzed.trim();

  /// Lee la lista. Lo corregido a mano se conserva.
  void analyze(ResolveContext ctx) {
    items = reanalyze(text.text, items ?? const [], ctx);
    analyzed = text.text;
    addedPending = false;
  }

  void clear() {
    text.clear();
    items = null;
    analyzed = '';
    addedPending = false;
  }

  void dispose() => text.dispose();
}

class ListLog extends ConsumerStatefulWidget {
  const ListLog({super.key, required this.draft, required this.meal, required this.onSave, required this.onClose, this.saving = false});

  final ListDraft draft;
  final MealSlot meal;

  /// Guarda los registros ya revisados.
  final ValueChanged<List<NewDiaryEntry>> onSave;

  /// Volver a la búsqueda.
  final VoidCallback onClose;
  final bool saving;

  @override
  ConsumerState<ListLog> createState() => _ListLogState();
}

class _ListLogState extends ConsumerState<ListLog> {
  ListDraft get _d => widget.draft;

  void _analyze(ResolveContext ctx) {
    FocusScope.of(context).unfocus();
    setState(() => _d.analyze(ctx));
  }

  /// Quita un ítem y, si venía del texto, también su línea: si no, volvería al analizar otra vez.
  void _remove(ResolvedItem item) => setState(() {
        _d.items = [for (final it in _d.items ?? const <ResolvedItem>[]) if (it.key != item.key) it];
        if (!item.typed) return;
        _d.text.text = withoutItem(_d.text.text, item.parsed.raw);
        _d.analyzed = withoutItem(_d.analyzed, item.parsed.raw);
      });

  void _update(String key, ResolvedItem Function(ResolvedItem) fn) =>
      setState(() => _d.items = [for (final it in _d.items ?? const <ResolvedItem>[]) it.key == key ? fn(it) : it]);

  Candidate _forced(Food food) => Candidate(kind: EntryKind.food, id: food.id, name: food.name, confidence: 1);

  /// Estrella de un ítem de la lista: lo guarda como favorito con la cantidad escrita.
  void _toggleFavorite(ResolvedItem item) {
    final m = item.match;
    if (m == null) return;
    final fav = ref.read(quickFoodsProvider.notifier).toggleFavorite(QuickFood(kind: m.kind, refId: m.id, name: m.name, grams: item.grams));
    HapticFeedback.selectionClick();
    showToast(context, fav ? l10n.nutrition.favoriteWithAmount(m.name, plainNumber(item.grams)) : l10n.nutrition.unfavorited(m.name));
  }

  Future<void> _create(ResolvedItem item, String name, ResolveContext ctx) async {
    final food = await openFoodForm(context, initialName: name);
    // Se asigna sin esperar a que el alimento llegue al catálogo.
    if (food != null && mounted) _update(item.key, (it) => resolveItem(it.parsed, ctx.withFood(food), it.key, forced: _forced(food)));
  }

  Future<void> _pick(ResolvedItem item, ResolveContext ctx) async {
    final result = await showFoodPicker(context, ctx: ctx, title: l10n.nutrition.pickFoodOrRecipe, initialQuery: item.parsed.query);
    if (!mounted) return;
    switch (result) {
      case Picked(:final candidate):
        _update(item.key, (it) => resolveItem(it.parsed, ctx, it.key, forced: candidate));
      case CreateRequested(:final name):
        await _create(item, name, ctx);
      case null:
        break;
    }
  }

  void _save(ResolveContext ctx) {
    // Lo escrito después de analizar también cuenta: se muestra antes de guardar.
    if (_d.pending) {
      _analyze(ctx);
      setState(() => _d.addedPending = true);
      return;
    }
    widget.onSave([
      for (final it in _d.items ?? const <ResolvedItem>[])
        NewDiaryEntry(
          kind: it.match!.kind,
          refId: it.match!.id,
          name: it.match!.name,
          grams: it.grams,
          servings: it.servings,
          macros: it.macros,
          meal: widget.meal,
          rawInput: it.parsed.raw,
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ctx = ref.watch(nutritionDataProvider).value?.ctx;
    final items = _d.items;
    final counts = {for (final s in ItemStatus.values) s: items?.where((i) => i.status == s).length ?? 0};
    final totals = sumMacros((items ?? const <ResolvedItem>[]).where((i) => i.match != null).map((i) => i.macros));
    final canSave = items != null && items.isNotEmpty && counts[ItemStatus.missing] == 0 && !widget.saving;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppCard(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(l10n.meals.writeList, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong))),
            IconButton(tooltip: l10n.meals.backToSearch, onPressed: widget.onClose, icon: Icon(Icons.close, color: c.muted)),
          ]),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.enter, meta: true): () => ctx != null && _d.pending ? _analyze(ctx) : null,
                const SingleActivator(LogicalKeyboardKey.enter, control: true): () => ctx != null && _d.pending ? _analyze(ctx) : null,
              },
              child: TextField(
                controller: _d.text,
                minLines: 5,
                maxLines: 12,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: TextInputType.multiline,
                // Con el teclado abierto, «Analizar» queda a la vista.
                scrollPadding: const EdgeInsets.only(top: 20, bottom: 200),
                style: const TextStyle(fontFamily: 'Menlo', fontSize: 14, height: 1.5),
                decoration: InputDecoration(
                  hintText: l10n.nutrition.listExample,
                  helperText: l10n.nutrition.oneFoodPerLine,
                  helperStyle: TextStyle(fontSize: 11, color: c.faint),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Align(
              alignment: Alignment.centerRight,
              // Sin nada escrito no hay qué analizar.
              child: ListenableBuilder(
                listenable: _d.text,
                builder: (_, _) => FilledButton.icon(
                  onPressed: ctx == null || _d.text.text.trim().isEmpty ? null : () => _analyze(ctx),
                  icon: const Icon(Icons.document_scanner_outlined, size: 18),
                  label: Text(l10n.nutrition.analyze),
                ),
              ),
            ),
          ),
        ]),
      ),
      if (items != null && ctx != null) ...[
        const SizedBox(height: 16),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(l10n.nutrition.nothingRecognized, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.muted)),
              ),
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const Divider(),
              _ItemRow(
                key: ValueKey(items[i].key),
                item: items[i],
                fiberMissing: items[i].match != null && ctx.lacksFiber(items[i].match!.kind, items[i].match!.id),
                onPick: () => _pick(items[i], ctx),
                onCreate: () => _create(items[i], items[i].parsed.query, ctx),
                onGrams: (g) => _update(items[i].key, (x) => withGrams(x, g, ctx)),
                onRemove: () => _remove(items[i]),
                favorite: items[i].match != null && ref.watch(quickFoodsProvider).isFavorite('${items[i].match!.kind.name}:${items[i].match!.id}'),
                onFavorite: () => _toggleFavorite(items[i]),
              ),
            ],
            if (items.isNotEmpty) ...[
              const Divider(),
              Container(
                color: c.surface2.withValues(alpha: 0.5),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: SideBySide(
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (_d.addedPending) ...[
                      Text(l10n.nutrition.addedWhatYouTyped, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, height: 1.3, color: c.fgStrong)),
                      const SizedBox(height: 4),
                    ],
                    MacroInline(totals, fontSize: 13),
                    const SizedBox(height: 2),
                    Text(
                      l10n.nutrition.reviewCounts(counts[ItemStatus.ok], counts[ItemStatus.review], counts[ItemStatus.missing], anyMissing: counts[ItemStatus.missing]! > 0),
                      style: TextStyle(fontSize: 11, color: c.faint),
                    ),
                  ]),
                  FilledButton.icon(onPressed: canSave ? () => _save(ctx) : null, icon: const Icon(Icons.check), label: Text(l10n.common.save)),
                  gap: 8,
                ),
              ),
            ],
          ]),
        ),
      ],
    ]);
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    super.key,
    required this.item,
    required this.onPick,
    required this.onCreate,
    required this.onGrams,
    required this.onRemove,
    this.fiberMissing = false,
    this.favorite = false,
    this.onFavorite,
  });

  final bool fiberMissing;
  final bool favorite;
  final VoidCallback? onFavorite;

  final ResolvedItem item;
  final VoidCallback onPick;
  final VoidCallback onCreate;
  final ValueChanged<double> onGrams;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (icon, color, label) = switch (item.status) {
      ItemStatus.ok => (Icons.check_circle_outline, c.success, l10n.nutrition.recognized),
      ItemStatus.review => (Icons.error_outline, c.warning, l10n.nutrition.checkMatch),
      ItemStatus.missing => (Icons.help_outline, c.danger, l10n.nutrition.notInCatalog),
    };
    final match = item.match;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Tooltip(message: label, child: Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 18, color: color))),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ShortText(item.parsed.raw, style: TextStyle(fontFamily: 'Menlo', fontSize: 11, color: c.faint)),
            if (match != null) ...[
              TapArea(
                onTap: onPick,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    if (match.kind == EntryKind.recipe) ...[Icon(Icons.menu_book_outlined, size: 14, color: c.primary), const SizedBox(width: 4)],
                    Flexible(child: ShortText(match.name, style: TextStyle(fontSize: 14, color: c.fg))),
                    const SizedBox(width: 6),
                    Text('${(match.confidence * 100).round()}%', style: TextStyle(fontSize: 10, color: c.faint)),
                    Icon(Icons.unfold_more, size: 14, color: c.faint),
                  ]),
                ),
              ),
              const SizedBox(height: 4),
              Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                _GramsInput(name: match.name, grams: item.grams, onCommit: onGrams),
                Text(item.label, style: TextStyle(fontSize: 11, color: item.assumed ? c.warning : c.faint)),
                MacroInline(item.macros, fontSize: 11, fiberMissing: fiberMissing),
              ]),
            ] else
              Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(l10n.nutrition.queryNotInCatalog(item.parsed.query), style: TextStyle(fontSize: 13, color: c.fg)),
                TextButton.icon(onPressed: onPick, icon: const Icon(Icons.search, size: 16), label: Text(l10n.nutrition.search)),
                TextButton.icon(onPressed: onCreate, icon: const Icon(Icons.add, size: 16), label: Text(l10n.nutrition.create)),
              ]),
          ]),
        ),
        if (match != null && onFavorite != null)
          IconButton(
            tooltip: favorite ? l10n.nutrition.removeFavorite : l10n.nutrition.addFavorite,
            onPressed: onFavorite,
            icon: Icon(favorite ? Icons.star_rounded : Icons.star_outline_rounded, size: 20, color: favorite ? c.warning : c.muted),
          ),
        IconButton(tooltip: l10n.nutrition.removeFromList, onPressed: onRemove, icon: Icon(Icons.close, size: 18, color: c.muted)),
      ]),
    );
  }
}

/// Gramos editables; se aplican al salir del campo o con "listo".
class _GramsInput extends StatefulWidget {
  const _GramsInput({required this.name, required this.grams, required this.onCommit});

  final String name;
  final double grams;
  final ValueChanged<double> onCommit;

  @override
  State<_GramsInput> createState() => _GramsInputState();
}

class _GramsInputState extends State<_GramsInput> {
  late final _controller = TextEditingController(text: plainNumber(widget.grams));
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit();
    });
  }

  @override
  void didUpdateWidget(_GramsInput old) {
    super.didUpdateWidget(old);
    if (old.grams != widget.grams && !_focus.hasFocus) _controller.text = plainNumber(widget.grams);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _commit() {
    final g = parseNum(_controller.text);
    if (g != null && g >= 0 && g != widget.grams) {
      widget.onCommit(g);
    } else {
      _controller.text = plainNumber(widget.grams);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      NumberField(controller: _controller, focusNode: _focus, spoken: l10n.common.gramsOf(widget.name), width: 64, dense: true, textAlign: TextAlign.right, onSubmitted: (_) => _commit()),
      const SizedBox(width: 4),
      Text('g', style: TextStyle(fontSize: 12, color: context.colors.faint)),
    ]);
  }
}
