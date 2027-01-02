/// Las comidas del diario, en su orden: lo registrado se corrige con un toque y cada comida
/// tiene su «+» (R24.1, R24.2). Las vacías ocupan una línea y proponen lo de siempre.
library;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/meal_providers.dart';
import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/sim_providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/macros.dart';
import '../../core/nutrition/models.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/macros.dart';
import '../../ui/widgets.dart';
import 'entry_sheet.dart';
import 'saved_meals.dart';

/// Texto corto con los primeros nombres: "Avena, Leche y 2 más".
String mealPreview(Iterable<String> names) {
  final list = names.toList();
  final first = list.take(2).join(', ');
  return list.length > 2 ? l10n.nutrition.andMore(first, list.length - 2) : first;
}

/// Cantidad de un registro: "2 porc. · 300 g"; vacío si solo se anotaron calorías.
String entryAmountText(DiaryEntry e) =>
    [if (e.servings != null) l10n.nutrition.servingsShort(plainNumber(e.servings!)), if (e.grams > 0) '${plainNumber(round1(e.grams))} g'].join(' · ');

/// Todas las comidas de un día. `previous`: lo del día anterior, para repetirlo.
class DiaryMeals extends ConsumerWidget {
  const DiaryMeals({super.key, required this.date, required this.entries, required this.previous});

  final String date;
  final List<DiaryEntry> entries;
  final List<DiaryEntry> previous;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final route = [for (final e in entries) if (e.fromRoute) e];
    final cards = <Widget>[];
    var empty = <MealSlot>[];
    void flush() {
      if (empty.isEmpty) return;
      cards.add(CardList(children: [for (final slot in empty) _EmptyMeal(date: date, slot: slot, previous: [for (final e in previous) if (e.meal == slot && !e.fromRoute) e])]));
      empty = [];
    }

    for (final slot in MealSlot.values) {
      final items = [for (final e in entries) if (e.meal == slot && !e.fromRoute) e];
      if (items.isEmpty) {
        empty.add(slot);
      } else {
        flush();
        cards.add(_MealCard(slot: slot, date: date, items: items));
      }
    }
    flush();
    if (route.isNotEmpty) cards.add(_MealCard(slot: MealSlot.snack, date: date, items: route, route: true));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, card) in cards.indexed) ...[if (i > 0) const SizedBox(height: 12), card],
    ]);
  }
}

/// Una comida sin registros: el «+» y, si la hay, la de siempre o la del día anterior.
class _EmptyMeal extends ConsumerWidget {
  const _EmptyMeal({required this.date, required this.slot, required this.previous});

  final String date;
  final MealSlot slot;
  final List<DiaryEntry> previous;

  Future<void> _repeat(BuildContext context, WidgetRef ref, List<NewDiaryEntry> entries) async {
    final actions = ref.read(nutritionActionsProvider);
    var added = const <DiaryEntry>[];
    final ok = await runGuarded(context, () async => added = await actions.addEntries(date, entries));
    if (ok && context.mounted) showUndo(context, l10n.meals.addedMany(added.length), () => actions.deleteEntries(date, added).ignore(), icon: Icons.check_circle_outline);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.meals;
    final ctx = ref.watch(nutritionDataProvider).value?.ctx;
    final usual = ref.watch(frequentMealsProvider).where((f) => f.slot == slot).firstOrNull;
    final (entries, label) = ctx == null
        ? (const <NewDiaryEntry>[], '')
        : usual != null
            ? ([for (final i in usual.items) i.toEntry(slot, foods: ctx.foods, recipes: ctx.recipes)], t.usualHere)
            : ([for (final e in previous) e.copyWith()], date == ref.watch(todayProvider) ? t.yesterday : shortDate(addDays(date, -1)));
    final name = slot.label.toLowerCase();
    final open = TapArea(
      onTap: () => context.openLog(date: date, meal: slot),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 3, 4, 3),
        child: Row(children: [
          Icon(slot.icon, size: 20, color: c.muted),
          const SizedBox(width: 10),
          Expanded(child: Text(slot.label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong))),
          IconButton(
            tooltip: t.addTo(name),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 44),
            onPressed: () => context.openLog(date: date, meal: slot),
            icon: Icon(Icons.add_circle_outline, color: c.primary),
          ),
        ]),
      ),
    );
    if (entries.isEmpty) return open;
    final total = sumMacros(entries.map((e) => e.macros));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      open,
      Padding(
        padding: const EdgeInsets.fromLTRB(44, 0, 12, 10),
        child: SideBySide(
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$label · ${mealFigure(total)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.muted, fontFeatures: tabular)),
            ShortText(mealPreview(entries.map((e) => e.name)), largeLines: 4, style: TextStyle(fontSize: 13, height: 1.3, color: c.fg)),
          ]),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(72, 44)),
            onPressed: () => _repeat(context, ref, entries),
            child: Text(t.repeat, semanticsLabel: t.repeatIn(name)),
          ),
          gap: 10,
        ),
      ),
    ]);
  }
}

class _MealCard extends ConsumerWidget {
  const _MealCard({required this.slot, required this.date, required this.items, this.route = false});

  final MealSlot slot;
  final String date;
  final List<DiaryEntry> items;

  /// Lo comido en rutas: se guarda como colación, pero va aparte y no se le agrega nada.
  final bool route;

  Future<void> _delete(BuildContext context, WidgetRef ref, List<DiaryEntry> gone, String message) async {
    final actions = ref.read(nutritionActionsProvider);
    if (!await runGuarded(context, () => actions.deleteEntries(date, gone)) || !context.mounted) return;
    showUndo(context, message, () {
      for (final e in gone) {
        actions.restoreEntry(date, e).ignore();
      }
    });
  }

  Future<void> _copyToToday(BuildContext context, WidgetRef ref) async {
    var n = 0;
    final today = ref.read(todayProvider);
    await runGuarded(context, () async => n = await ref.read(nutritionActionsProvider).repeatEntries(today, items));
    if (context.mounted && n > 0) showToast(context, l10n.nutrition.entriesCopied(n));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.meals;
    final name = route ? l10n.nutrition.onTheGo : slot.label;
    final today = date == ref.watch(todayProvider);
    final preview = !route && ref.watch(previewEnabledProvider);
    // Lo que no es un alimento del catálogo no sirve para una comida guardada.
    final foods = [for (final e in items) if (!e.isFree) e];
    return CardList(
      header: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: preview ? () => context.push('/diario/comida/${slot.name}?d=$date') : null,
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 8, route ? 14 : 2, 6),
          child: Row(children: [
            Icon(route ? Icons.route : slot.icon, size: 20, color: c.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
                MacroInline(sumMacros(items.map((i) => i.macros))),
              ]),
            ),
            if (!route) ...[
              IconButton(
                tooltip: t.addTo(name.toLowerCase()),
                onPressed: () => context.openLog(date: date, meal: slot),
                icon: Icon(Icons.add_circle_outline, color: c.primary),
              ),
              PopupMenuButton<void>(
                tooltip: t.mealOptions(name.toLowerCase()),
                icon: Icon(Icons.more_vert, color: c.muted),
                itemBuilder: (_) => [
                  if (foods.isNotEmpty) PopupMenuItem(onTap: () => saveAsMeal(context, slot: slot, entries: foods), child: Text(t.saveAsMeal)),
                  if (!today) PopupMenuItem(onTap: () => _copyToToday(context, ref), child: Text(t.copyToToday)),
                  PopupMenuItem(
                    onTap: () => _delete(context, ref, items, t.mealDeleted(name)),
                    child: Text(t.deleteMeal, style: TextStyle(color: c.danger)),
                  ),
                ],
              ),
            ],
          ]),
        ),
      ),
      children: [
        for (final e in items)
          _EntryRow(
            key: ValueKey(e.id),
            entry: e,
            onOpen: () => editEntry(context, entry: e, date: date),
            onDelete: () => _delete(context, ref, [e], l10n.nutrition.entryDeleted(e.name)),
          ),
      ],
    );
  }
}

/// Un registro: tocarlo abre la corrección y deslizarlo lo borra (con «Deshacer»).
class _EntryRow extends StatelessWidget {
  const _EntryRow({super.key, required this.entry, required this.onOpen, required this.onDelete});

  final DiaryEntry entry;
  final VoidCallback onOpen;
  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = entry;
    final amount = entryAmountText(e);
    return Dismissible(
      key: ValueKey('borrar-${e.id}'),
      direction: DismissDirection.endToStart,
      // La fila se va cuando el registro ya no está en los datos, no antes.
      confirmDismiss: (_) async {
        await onDelete();
        return false;
      },
      background: Container(
        color: c.danger,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Icon(Icons.delete_outline, color: c.onPrimary),
      ),
      child: Semantics(
        container: true,
        button: true,
        hint: l10n.meals.editEntry,
        customSemanticsActions: {CustomSemanticsAction(label: l10n.nutrition.deleteEntry(e.name)): () => onDelete().ignore()},
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
            child: Row(children: [
              if (e.kind == EntryKind.recipe) ...[Icon(Icons.menu_book_outlined, size: 15, color: c.primary), const SizedBox(width: 6)],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ShortText(e.name, style: TextStyle(fontSize: 14.5, color: c.fg)),
                  const SizedBox(height: 2),
                  Wrap(spacing: 8, children: [
                    if (amount.isNotEmpty) Text(amount, style: TextStyle(fontSize: 12, color: c.muted, fontFeatures: tabular)),
                    MacroInline(e.macros),
                  ]),
                ]),
              ),
              Icon(Icons.chevron_right, size: 20, color: c.faint),
            ]),
          ),
        ),
      ),
    );
  }
}
