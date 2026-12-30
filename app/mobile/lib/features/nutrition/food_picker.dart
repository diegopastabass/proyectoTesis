import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../app/today_providers.dart';
import '../../core/nutrition/food_search.dart';
import '../../core/nutrition/matcher.dart';
import '../../core/nutrition/models.dart';
import '../../core/nutrition/resolve.dart';
import '../../l10n/l10n.dart';
import '../../ui/macros.dart';
import '../../ui/widgets.dart';

/// Resultado del buscador: un candidato elegido o la orden de crear un alimento.
sealed class PickResult {
  const PickResult();
}

class Picked extends PickResult {
  const Picked(this.candidate);

  final Candidate candidate;
}

class CreateRequested extends PickResult {
  const CreateRequested(this.name);

  final String name;
}

/// Hoja para elegir un alimento o una receta: busca mientras se escribe y, sin nada escrito,
/// muestra lo que se usa seguido. Si `allowCreate`, ofrece crear el alimento buscado.
Future<PickResult?> showFoodPicker(
  BuildContext context, {
  required ResolveContext ctx,
  String? title,
  String initialQuery = '',
  bool allowCreate = true,
  bool onlyFoods = false,
}) {
  return showSheet<PickResult>(
    context,
    title: title ?? l10n.nutrition.pickFood,
    builder: (context) => _FoodPicker(ctx: ctx, initialQuery: initialQuery, allowCreate: allowCreate, onlyFoods: onlyFoods),
  );
}

class _FoodPicker extends ConsumerStatefulWidget {
  const _FoodPicker({required this.ctx, required this.initialQuery, required this.allowCreate, required this.onlyFoods});

  final ResolveContext ctx;
  final String initialQuery;
  final bool allowCreate;

  /// Sin recetas (los ingredientes de una receta).
  final bool onlyFoods;

  @override
  ConsumerState<_FoodPicker> createState() => _FoodPickerState();
}

class _FoodPickerState extends ConsumerState<_FoodPicker> {
  late final _query = TextEditingController(text: widget.initialQuery);

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final q = _query.text.trim();
    final quick = ref.watch(knownFoodsProvider);
    final search = FoodSearch(ctx: widget.ctx, recent: quick.recent, favorites: quick.favorites, uid: ref.watch(sessionUserProvider)?.uid, now: DateTime.now().millisecondsSinceEpoch);
    final results = [
      for (final h in q.isEmpty ? search.browse(FoodFilter.all, slot: MealSlot.snack) : search.search(q))
        if (!widget.onlyFoods || h.recipe == null) h,
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: TextField(
          controller: _query,
          autofocus: true,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: l10n.nutrition.searchCatalog),
        ),
      ),
      Expanded(
        child: ListView(children: [
          for (final h in results)
            ListTile(
              onTap: () => Navigator.pop(context, Picked(Candidate(kind: h.kind, id: h.id, name: h.name, confidence: 1))),
              leading: Icon(h.recipe != null ? Icons.menu_book_outlined : h.favorite ? Icons.star_rounded : Icons.restaurant, size: 20, color: h.recipe != null ? c.primary : h.favorite ? c.warning : c.faint),
              title: ShortText(h.food?.brand == null ? h.name : '${h.name} · ${h.food!.brand}'),
              subtitle: Wrap(spacing: 8, children: [
                Text(h.food != null ? '100 g' : l10n.meals.oneServing, style: TextStyle(fontSize: 12, color: c.muted)),
                MacroInline(h.food?.per100g ?? h.recipe!.perServing, fontSize: 12, fiberMissing: h.fiberMissing),
              ]),
            ),
          if (q.isNotEmpty && results.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l10n.nutrition.noMatches, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: c.muted)),
            ),
        ]),
      ),
      if (widget.allowCreate && q.isNotEmpty)
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: OutlinedButton.icon(
              onPressed: () => Navigator.pop(context, CreateRequested(q)),
              icon: const Icon(Icons.add),
              label: ShortText(l10n.nutrition.createNamed(q)),
            ),
          ),
        ),
    ]);
  }
}
