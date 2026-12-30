import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/sim_providers.dart';
import '../../app/theme.dart';
import '../../app/today_providers.dart';
import '../../core/common/date.dart';
import '../../core/nutrition/copy.dart';
import '../../core/nutrition/goals.dart';
import '../../core/nutrition/macros.dart';
import '../../core/nutrition/models.dart';
import '../../core/common/numbers.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/macros.dart';
import '../../ui/sim_widgets.dart';
import '../../ui/widgets.dart';
import '../activity/steps_card.dart';
import 'pace_card.dart';
import 'water_card.dart';

/// Diario del día: ritmo, nutrientes contra sus rangos y comidas registradas.
class DiaryPage extends ConsumerStatefulWidget {
  const DiaryPage({super.key, this.initialDate, this.request});

  final String? initialDate;

  /// Salto que pidió ese día (ver `newRequest`).
  final int? request;

  @override
  ConsumerState<DiaryPage> createState() => _DiaryPageState();
}

class _DiaryPageState extends ConsumerState<DiaryPage> {
  late String _date = isDateKey(widget.initialDate) ? widget.initialDate! : ref.read(todayProvider);

  @override
  void didUpdateWidget(DiaryPage old) {
    super.didUpdateWidget(old);
    final asked = widget.request != old.request || widget.initialDate != old.initialDate;
    if (asked && isDateKey(widget.initialDate)) _date = widget.initialDate!;
  }

  @override
  Widget build(BuildContext context) {
    // Si se miraba "hoy", al cambiar el día se pasa al nuevo hoy: si no, lo que se
    // registra en la mañana quedaba anotado en el día anterior.
    ref.listen(todayProvider, (before, today) {
      if (_date == before) setState(() => _date = today);
    });
    final c = context.colors;
    final goals = ref.watch(dayGoalsProvider(_date)) ?? defaultGoals;
    final bonus = ref.watch(routeBonusKcalProvider(_date));
    final entries = ref.watch(dayEntriesProvider(_date));
    final list = entries.value;
    final totals = sumMacros((list ?? const <DiaryEntry>[]).map((e) => e.macros));
    final ctx = ref.watch(nutritionDataProvider).value?.ctx;
    final withoutFiber = ctx == null ? 0 : (list ?? const <DiaryEntry>[]).where((e) => ctx.lacksFiber(e.kind, e.refId)).length;
    final isEmpty = list != null && list.isEmpty;
    final previous = addDays(_date, -1);
    final previousList = ref.watch(dayEntriesProvider(previous)).value;
    // Lo comido en una ruta no se repite: era de ese día.
    final previousMeals = previousList?.where((e) => !e.fromRoute).toList();
    final repeat = list != null && previousMeals != null ? mealsToRepeat(previousMeals, list) : const <MealSlot>[];
    final routeItems = list?.where((e) => e.fromRoute).toList() ?? const <DiaryEntry>[];

    return PageBody(children: [
      Row(children: [
        Expanded(child: Align(alignment: Alignment.centerLeft, child: DateNav(date: _date, onChanged: (d) => setState(() => _date = d)))),
        IconButton(
          tooltip: l10n.nutrition.copyFromDay,
          onPressed: () => showSheet<void>(context, title: l10n.nutrition.copyMeals, builder: (_) => CopyMealsSheet(target: _date)),
          icon: const Icon(Icons.content_copy),
        ),
        IconButton.filled(
          tooltip: l10n.nutrition.logMeal,
          onPressed: () => context.openLog(date: _date),
          icon: const Icon(Icons.playlist_add),
        ),
      ]),
      _DayCard(
        date: _date,
        totals: totals,
        goals: goals,
        note: switch (withoutFiber) {
          0 => null,
          1 => l10n.nutrition.oneWithoutFiber,
          _ => l10n.nutrition.someWithoutFiber(withoutFiber),
        },
      ),
      if (bonus > 0) RouteBonusNote(date: _date, kcal: bonus),
      if (ref.watch(previewEnabledProvider) && _date == todayKey())
        EntryCard(icon: Icons.track_changes, title: l10n.nutrition.todaysTargets, subtitle: l10n.nutrition.targetsHint, onTap: () => context.push('/metas')),
      StepsCard(date: _date),
      WaterCard(date: _date),
      if (entries is AsyncError) ErrorView(entries.error!),
      if (list == null && entries is! AsyncError) const LoadingView(),
      if (repeat.isNotEmpty)
        _RepeatCard(
          title: _date == todayKey() ? l10n.nutrition.repeatYesterday : l10n.nutrition.repeatFrom(weekdayDate(previous)),
          meals: repeat,
          source: previousMeals!,
          onCopy: (slots) => _copy(previousMeals.where((e) => slots.contains(e.meal)).toList()),
        ),
      if (isEmpty)
        AppCard(
          child: EmptyState(
            icon: Icons.restaurant_menu,
            title: l10n.nutrition.noEntriesDay,
            message: l10n.nutrition.noEntriesHint,
          ),
        ),
      if (list != null)
        for (final slot in MealSlot.values)
          if (list.any((e) => e.meal == slot && !e.fromRoute))
            _MealCard(
              slot: slot,
              date: _date,
              preview: ref.watch(previewEnabledProvider),
              items: list.where((e) => e.meal == slot && !e.fromRoute).toList(),
              onDelete: _delete,
            ),
      if (routeItems.isNotEmpty) _MealCard(slot: MealSlot.snack, route: true, items: routeItems, onDelete: _delete),
      if (list != null && list.isNotEmpty)
        Text(l10n.nutrition.dayTotal(formatMacro(MacroKey.kcal, totals.kcal)), textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: c.faint)),
    ]);
  }

  Future<void> _delete(DiaryEntry e) async {
    final actions = ref.read(nutritionActionsProvider);
    final date = _date;
    if (await runGuarded(context, () => actions.deleteEntry(date, e)) && mounted) {
      showUndo(context, l10n.nutrition.entryDeleted(e.name), () => actions.restoreEntry(date, e).ignore());
    }
  }

  Future<void> _copy(List<DiaryEntry> source) async {
    var n = 0;
    await runGuarded(context, () async => n = await ref.read(nutritionActionsProvider).repeatEntries(_date, source));
    if (mounted && n > 0) showToast(context, copiedText(n));
  }
}

/// Cómo va el día: ritmo, cada nutriente contra su rango y los días de la semana en rango.
class _DayCard extends ConsumerWidget {
  const _DayCard({required this.date, required this.totals, required this.goals, this.note});

  final String date;
  final Macros totals;
  final Goals goals;

  /// Aclaración bajo las barras, por ejemplo si falta la fibra de un alimento.
  final String? note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final pace = ref.watch(dayPaceProvider(date));
    final hidden = ref.watch(localFlagProvider(UiFlag.paceHidden));
    final bars = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final k in MacroKey.values)
        if (k != MacroKey.kcal) ...[
          if (k != MacroKey.protein) const SizedBox(height: 10),
          MacroBar(macro: k, value: totals[k], range: goals.range(k)),
        ],
      if (note != null) ...[
        const SizedBox(height: 6),
        Text(note!, style: TextStyle(fontSize: 12, height: 1.3, color: c.muted)),
      ],
    ]);
    if (pace == null) return AppCard(padding: const EdgeInsets.all(16), child: bars);
    return AppCard(
      child: Stack(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PaceSummary(date: date, pace: pace, child: bars),
            if (!hidden) ...[const SizedBox(height: 16), const Divider(), const SizedBox(height: 12), WeekInRange(date: date)],
          ]),
        ),
        if (!hidden)
          Positioned(
            right: 2,
            top: 4,
            child: PopupMenuButton<void>(
              tooltip: l10n.pace.options,
              icon: Icon(Icons.more_horiz, color: c.muted),
              itemBuilder: (_) => [
                PopupMenuItem(
                  onTap: () {
                    ref.read(localFlagProvider(UiFlag.paceHidden).notifier).set(true);
                    showToast(context, l10n.pace.hidden, icon: Icons.visibility_off_outlined);
                  },
                  child: Text(l10n.pace.hide),
                ),
              ],
            ),
          ),
      ]),
    );
  }
}

String copiedText(int n) => l10n.nutrition.entriesCopied(n);

/// Texto corto con los primeros nombres: "Avena, Leche y 2 más".
String _preview(List<DiaryEntry> items) {
  final names = items.map((e) => e.name).toList();
  final first = names.take(2).join(', ');
  return names.length > 2 ? l10n.nutrition.andMore(first, names.length - 2) : first;
}

/// Comidas del día anterior que hoy aún no tienen registros, para repetirlas con un toque.
class _RepeatCard extends StatelessWidget {
  const _RepeatCard({required this.title, required this.meals, required this.source, required this.onCopy});

  final String title;
  final List<MealSlot> meals;
  final List<DiaryEntry> source;
  final void Function(Set<MealSlot> meals) onCopy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return CardList(
      header: CardHeader(
        title,
        icon: Icons.replay,
        trailing: meals.length > 1
            ? TextButton(
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: () => onCopy(meals.toSet()),
                child: Text(l10n.nutrition.copyAll),
              )
            : null,
      ),
      children: [
        for (final slot in meals)
          () {
            final items = source.where((e) => e.meal == slot).toList();
            final kcal = sumMacros(items.map((e) => e.macros)).kcal;
            final copy = FilledButton.tonal(
              style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
              onPressed: () => onCopy({slot}),
              child: Text(l10n.nutrition.copy, semanticsLabel: l10n.nutrition.copySlot(slot.label.toLowerCase())),
            );
            return Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
              child: Row(children: [
                Icon(slot.icon, size: 18, color: c.muted),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${slot.label} · ${formatMacro(MacroKey.kcal, kcal)} kcal',
                        style: TextStyle(fontSize: 14, color: c.fgStrong, fontFeatures: tabular)),
                    ShortText(_preview(items), lines: 1, largeLines: 3, style: TextStyle(fontSize: 12, color: c.faint)),
                    if (largeText(context)) copy,
                  ]),
                ),
                if (!largeText(context)) copy,
              ]),
            );
          }(),
      ],
    );
  }
}

/// Copia comidas de cualquier día al día `target`, eligiendo cuáles.
class CopyMealsSheet extends ConsumerStatefulWidget {
  const CopyMealsSheet({super.key, required this.target});

  final String target;

  @override
  ConsumerState<CopyMealsSheet> createState() => _CopyMealsSheetState();
}

class _CopyMealsSheetState extends ConsumerState<CopyMealsSheet> {
  late String _source = addDays(widget.target, -1);

  /// Comidas desmarcadas (por defecto se copian todas).
  final _skipped = <MealSlot>{};
  bool _saving = false;

  Future<void> _copy(List<DiaryEntry> entries) async {
    setState(() => _saving = true);
    var n = 0;
    final ok = await runGuarded(context, () async => n = await ref.read(nutritionActionsProvider).repeatEntries(widget.target, entries));
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
      showToast(context, copiedText(n));
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final entries = ref.watch(dayEntriesProvider(_source));
    final list = entries.value;
    final meals = [for (final m in MealSlot.values) if (list?.any((e) => e.meal == m) ?? false) m];
    final selected = [for (final e in list ?? const <DiaryEntry>[]) if (!_skipped.contains(e.meal)) e];

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          Text(l10n.nutrition.from, style: TextStyle(fontSize: 12, color: c.muted)),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: DateNav(date: _source, onChanged: (d) => setState(() {
                    _source = d;
                    _skipped.clear();
                  })),
            ),
          ),
        ]),
      ),
      Expanded(
        child: PageBody(gap: 12, children: [
          if (entries is AsyncError) ErrorView(entries.error!),
          if (list == null && entries is! AsyncError) const LoadingView(),
          if (list != null && list.isEmpty)
            AppCard(child: EmptyState(icon: Icons.event_busy, title: l10n.nutrition.noEntriesThatDay, message: l10n.nutrition.pickAnotherDay)),
          for (final slot in meals)
            CardList(
              header: CardHeader(
                slot.label,
                icon: slot.icon,
                trailing: Checkbox(
                  value: !_skipped.contains(slot),
                  semanticLabel: l10n.nutrition.copySlot(slot.label.toLowerCase()),
                  onChanged: (v) => setState(() => v == true ? _skipped.remove(slot) : _skipped.add(slot)),
                ),
              ),
              children: [
                for (final e in list!.where((e) => e.meal == slot))
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(children: [
                      Expanded(child: ShortText(e.name, style: TextStyle(fontSize: 14, color: c.fg))),
                      Text('${e.grams.round()} g', style: TextStyle(fontSize: 12, color: c.faint, fontFeatures: tabular)),
                    ]),
                  ),
              ],
            ),
        ]),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: selected.isEmpty || _saving ? null : () => _copy(selected),
            icon: const Icon(Icons.content_copy, size: 18),
            label: Text(selected.isEmpty ? l10n.nutrition.nothingToCopy : l10n.nutrition.copyCount(selected.length, widget.target == todayKey() ? null : weekdayDate(widget.target))),
          ),
        ),
      ),
    ]);
  }
}

class _MealCard extends StatelessWidget {
  const _MealCard({required this.slot, required this.items, required this.onDelete, this.date, this.preview = false, this.route = false});

  final MealSlot slot;

  /// Lo comido en rutas (se guarda como snack, pero va aparte).
  final bool route;
  final List<DiaryEntry> items;
  final void Function(DiaryEntry) onDelete;

  /// Fecha del día, para abrir el detalle de la comida (solo en modo demostración).
  final String? date;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return CardList(
      header: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: preview && !route ? () => context.push('/diario/comida/${slot.name}${date == null ? '' : '?d=$date'}') : null,
        child: CardHeader(route ? l10n.nutrition.onTheGo : slot.label, icon: route ? Icons.route : slot.icon, trailing: MacroInline(sumMacros(items.map((i) => i.macros)), fontSize: 11)),
      ),
      children: [
        for (final e in items)
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Row(children: [
              if (e.kind == EntryKind.recipe) ...[Icon(Icons.menu_book_outlined, size: 14, color: c.primary), const SizedBox(width: 6)],
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ShortText(e.name, style: TextStyle(fontSize: 14, color: c.fg)),
                    const SizedBox(height: 2),
                    Wrap(spacing: 8, children: [
                      Text([if (e.servings != null) l10n.nutrition.servingsShort(plainNumber(e.servings!)), '${e.grams.round()} g'].join(' · '),
                          style: TextStyle(fontSize: 12, color: c.faint, fontFeatures: tabular)),
                      MacroInline(e.macros),
                    ]),
                  ]),
                ),
              ),
              IconButton(
                tooltip: l10n.nutrition.deleteEntry(e.name),
                onPressed: () => onDelete(e),
                icon: Icon(Icons.delete_outline, size: 20, color: c.danger),
              ),
            ]),
          ),
      ],
    );
  }
}

/// La meta del día subió por una ruta: lo dice con tacto y explica por qué al tocarlo.
class RouteBonusNote extends ConsumerWidget {
  const RouteBonusNote({super.key, required this.date, required this.kcal});

  final String date;
  final int kcal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final routes = ref.watch(routeBonusesProvider)[date] ?? const [];
    final what = routes.length == 1 ? l10n.nutrition.yourOuting(l10n.terms.outing(routes.first.activity.discipline)) : l10n.nutrition.yourRoutes(routes.length);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      onTap: () => showSheet<void>(
        context,
        title: l10n.nutrition.targetWithRoute,
        builder: (_) => PageBody(gap: 12, children: [
          for (final r in routes)
            Row(children: [
              Icon(Icons.route, size: 18, color: c.primary),
              const SizedBox(width: 10),
              Expanded(child: Text(r.activity.title, style: TextStyle(fontSize: 14, color: c.fgStrong))),
              Text('+${formatNumber(r.kcal)} kcal', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong, fontFeatures: tabular)),
            ]),
          Text(
            l10n.nutrition.routeBonusHelp,
            style: TextStyle(fontSize: 13, color: c.fg, height: 1.5),
          ),
        ]),
      ),
      child: Row(children: [
        Icon(Icons.bolt, size: 18, color: c.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(l10n.nutrition.targetGoesUp(formatNumber(kcal), what), style: TextStyle(fontSize: 13, color: c.fgStrong)),
        ),
        Icon(Icons.info_outline, size: 18, color: c.faint),
      ]),
    );
  }
}
