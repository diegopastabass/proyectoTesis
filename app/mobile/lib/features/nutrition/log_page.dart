/// Registrar comida (R24.3): se busca mientras se escribe, en una sola lista, y un toque
/// anota lo elegido con su cantidad de siempre. También con código de barras, foto,
/// palabras, una lista o solo las calorías.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/meal_providers.dart';
import '../../app/navigation.dart';
import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/amounts.dart';
import '../../core/nutrition/food_search.dart';
import '../../core/nutrition/models.dart';
import '../../core/nutrition/open_food_facts.dart';
import '../../core/nutrition/quick_foods.dart';
import '../../core/nutrition/rule_parser.dart';
import '../../data/ai/ai_service.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/macros.dart';
import '../../ui/widgets.dart';
import 'barcode_scanner_page.dart';
import 'entry_sheet.dart';
import 'food_form_page.dart';
import 'list_log.dart';
import 'saved_meals.dart';

class LogPage extends ConsumerStatefulWidget {
  const LogPage({super.key, this.initialDate, this.initialMeal, this.returnTo, this.request, this.demo});

  final String? initialDate;

  /// Comida elegida al llegar desde un recordatorio; si no, se propone según la hora.
  final MealSlot? initialMeal;

  /// Pantalla a la que se vuelve al terminar (desde el «+»); si no, se ve el diario.
  final String? returnTo;

  /// Salto que pidió ese día y esa comida (ver `newRequest`).
  final int? request;

  /// lista o escaneo: deja el registro analizado de ejemplo (lo usa el modo de capturas).
  final String? demo;

  @override
  ConsumerState<LogPage> createState() => _LogPageState();
}

class _LogPageState extends ConsumerState<LogPage> {
  late String _date = isDateKey(widget.initialDate) ? widget.initialDate! : todayKey();
  late MealSlot _meal = widget.initialMeal ?? mealForNow();
  final _query = TextEditingController();
  final _focus = FocusNode();
  final _list = ListDraft();

  /// Se está escribiendo una lista en vez de buscar.
  bool _listMode = false;
  FoodFilter _filter = FoodFilter.all;
  bool _saving = false;
  bool _demoDone = false;

  /// Búsqueda en Open Food Facts: para qué texto, y lo que trajo (null = buscando).
  String? _onlineFor;
  List<OffDraft>? _online;
  String? _onlineError;

  /// Salto ya atendido y si la pestaña está a la vista.
  late int? _request = widget.request;
  late String? _returnTo = widget.returnTo;
  bool _visible = true;

  /// Hay algo escrito que todavía no se guarda.
  bool get _inProgress => _query.text.trim().isNotEmpty || _list.inProgress;

  /// Hoy y la comida de esta hora: de ahí se parte cuando no hay nada a medias.
  void _resetWhen() {
    _date = ref.read(todayProvider);
    _meal = mealForNow();
  }

  /// Día y comida que pidió el último salto a esta pestaña.
  void _applyRequest() {
    if (_request == widget.request) return;
    _request = widget.request;
    _returnTo = widget.returnTo;
    if (isDateKey(widget.initialDate)) _date = widget.initialDate!;
    _meal = widget.initialMeal ?? _meal;
  }

  @override
  void didUpdateWidget(LogPage old) {
    super.didUpdateWidget(old);
    if (_visible) _applyRequest();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible && !_visible) {
      // La pestaña sigue viva mientras no se ve: sin nada a medias no debe quedar en el
      // día ni en la comida de la vez anterior.
      if (!_inProgress) _resetWhen();
      _applyRequest();
    }
    _visible = visible;
  }

  @override
  void dispose() {
    _query.dispose();
    _focus.dispose();
    _list.dispose();
    super.dispose();
  }

  void _clearQuery() {
    _query.clear();
    _onlineFor = null;
    _online = null;
    _onlineError = null;
  }

  /// Vuelve a donde se estaba, o al diario del día en que se anotó.
  void _finish() {
    _returnTo == null ? context.openDiary(_date) : context.go(_returnTo!);
    setState(() {
      _returnTo = null;
      _clearQuery();
      _listMode = false;
      _filter = FoodFilter.all;
      _resetWhen();
    });
  }

  /// Un toque: se anota con la cantidad que se ve. Se puede deshacer.
  Future<void> _add(FoodHit hit) async {
    if (hit.meal case final meal?) {
      await logSavedMeal(context, ref, meal, date: _date, slot: _meal);
      if (mounted) setState(_clearQuery);
      return;
    }
    HapticFeedback.selectionClick();
    final actions = ref.read(nutritionActionsProvider);
    final date = _date;
    final raw = _query.text.trim();
    var added = const <DiaryEntry>[];
    final ok = await runGuarded(context, () async => added = await actions.addEntries(date, [hit.entry(_meal, raw: raw.isEmpty ? null : raw)]));
    if (!ok || !mounted) return;
    setState(_clearQuery);
    showUndo(context, l10n.meals.added(hit.name), () => actions.deleteEntries(date, added).ignore(), icon: Icons.check_circle_outline);
  }

  /// Elegir la cantidad antes de anotar.
  Future<void> _open(FoodHit hit) async {
    FocusScope.of(context).unfocus();
    if (hit.meal case final meal?) return openSavedMeal(context, ref, meal, date: _date, slot: _meal);
    final added = await addWithAmount(context, hit: hit, date: _date, slot: _meal);
    if (added && mounted) setState(_clearQuery);
  }

  Future<void> _openFood(Food food) => _open(FoodHit(food: food, amount: startingAmount(EntryKind.food, food: food)));

  void _toggleFavorite(FoodHit hit) {
    if (hit.meal != null) return;
    final fav = ref.read(quickFoodsProvider.notifier).toggleFavorite(QuickFood(kind: hit.kind, refId: hit.id, name: hit.name, grams: hit.amount.grams));
    HapticFeedback.mediumImpact();
    showToast(context, fav ? l10n.nutrition.favoriteWithAmount(hit.name, plainNumber(hit.amount.grams)) : l10n.nutrition.unfavorited(hit.name));
  }

  Future<void> _scan() async {
    final code = await scanBarcode(context);
    if (code == null || !mounted) return;
    final match = ref.read(foodsProvider).value?.where((f) => f.barcode == code).firstOrNull;
    // Código que no está en el catálogo: se abre el formulario para crearlo.
    final food = match ?? await openFoodForm(context, initialBarcode: code, autoLookup: true);
    if (food != null && mounted) await _openFood(food);
  }

  Future<void> _create(String name) async {
    final food = await openFoodForm(context, initialName: name);
    if (food != null && mounted) await _openFood(food);
  }

  Future<void> _searchOnline(String query) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _onlineFor = query;
      _online = null;
      _onlineError = null;
    });
    try {
      final found = await ref.read(lookupProvider).searchProducts(query);
      if (mounted && _onlineFor == query) setState(() => _online = found);
    } on Object catch (e) {
      if (mounted && _onlineFor == query) setState(() => _onlineError = errorMessage(e));
    }
  }

  /// Un producto de Open Food Facts: si ya está en el catálogo se usa ese; si no, se revisa y se crea.
  Future<void> _pickOnline(OffDraft draft) async {
    final match = ref.read(foodsProvider).value?.where((f) => f.barcode == draft.barcode).firstOrNull;
    final food = match ?? await openFoodForm(context, draft: draft);
    if (food != null && mounted) await _openFood(food);
  }

  void _readAsList() {
    final ctx = ref.read(nutritionDataProvider).value?.ctx;
    if (ctx == null) return;
    FocusScope.of(context).unfocus();
    setState(() {
      final before = _list.text.text.trim();
      _list.text.text = [if (before.isNotEmpty) before, _query.text.trim()].join('\n');
      _list.analyze(ctx);
      _clearQuery();
      _listMode = true;
    });
  }

  Future<void> _saveList(List<NewDiaryEntry> entries) async {
    setState(() => _saving = true);
    final ok = await runGuarded(context, () => ref.read(nutritionActionsProvider).addEntries(_date, entries), success: l10n.nutrition.foodsLogged(entries.length));
    if (!mounted) return;
    setState(() => _saving = false);
    if (!ok) return;
    // Guardado: la próxima vez se parte de cero.
    _list.clear();
    _finish();
  }

  @override
  Widget build(BuildContext context) {
    // Al cambiar el día, lo que se dejó a medias sigue siendo del día en que se escribió.
    ref.listen(todayProvider, (before, today) {
      if (_date == before && !_inProgress) setState(_resetWhen);
    });
    final data = ref.watch(nutritionDataProvider);
    final search = ref.watch(foodSearchProvider);
    final ctx = data.value?.ctx;
    if (widget.demo != null && ctx != null && !_demoDone) {
      _demoDone = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.demo == 'escaneo') {
          _openFood(ctx.foods['atun-lata-agua'] ?? ctx.foods.values.first);
        } else {
          setState(() {
            _listMode = true;
            _list.text.text = l10n.nutrition.listExample;
            _list.analyze(ctx);
          });
        }
      });
    }

    return PageBody(gap: 12, children: [
      _Target(date: _date, meal: _meal, onDate: (d) => setState(() => _date = d), onMeal: (m) => setState(() => _meal = m)),
      if (data is AsyncError) ErrorView(data.error!),
      if (_listMode)
        ListLog(draft: _list, meal: _meal, saving: _saving, onSave: _saveList, onClose: () => setState(() => _listMode = false))
      else
        ..._searchView(search),
    ]);
  }

  List<Widget> _searchView(FoodSearch? search) {
    final c = context.colors;
    final t = l10n.meals;
    final text = _query.text.trim();
    final typing = text.isNotEmpty;
    final hits = search == null
        ? const <FoodHit>[]
        : typing
            ? search.search(text, filter: _filter)
            : search.browse(_filter, slot: _meal);
    final many = typing ? itemsIn(text) : 0;
    final query = parseLine(text)?.query ?? text;

    return [
      TextField(
        controller: _query,
        focusNode: _focus,
        // Varias líneas para poder pegar una lista completa; el teclado muestra «buscar».
        minLines: 1,
        maxLines: 3,
        keyboardType: TextInputType.text,
        textInputAction: TextInputAction.search,
        autocorrect: false,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => many >= 2 ? _readAsList() : null,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: t.searchHint,
          suffixIcon: typing
              ? IconButton(tooltip: t.clear, onPressed: () => setState(_clearQuery), icon: const Icon(Icons.cancel))
              : IconButton(tooltip: l10n.nutrition.scanBarcode, onPressed: search == null ? null : _scan, icon: const Icon(Icons.qr_code_scanner)),
        ),
      ),
      if (!typing) _OtherWays(onList: () => setState(() => _listMode = true), onFree: () => addFree(context, date: _date, slot: _meal), date: _date, meal: _meal),
      if (!typing) _SlotCard(date: _date, meal: _meal, onDone: _finish),
      if (many >= 2)
        FilledButton.icon(onPressed: _readAsList, icon: const Icon(Icons.format_list_bulleted, size: 18), label: Text(t.readAsList(many))),
      if (search == null)
        const LoadingView()
      else ...[
        if (!typing || _filter != FoodFilter.all)
          ChoicePills<FoodFilter>(options: FoodFilter.values, selected: _filter, onSelected: (f) => setState(() => _filter = f), label: t.filter, scrollable: true),
        if (hits.isNotEmpty)
          CardList(
            header: typing || _filter != FoodFilter.all ? null : CardHeader(t.usual, icon: Icons.history),
            children: [
              for (final h in hits)
                _HitRow(key: ValueKey(h.key), hit: h, onAdd: () => _add(h), onOpen: () => _open(h), onFavorite: () => _toggleFavorite(h)),
            ],
          )
        else if (!typing)
          AppCard(
            child: EmptyState(
              icon: _filter == FoodFilter.all ? Icons.search : Icons.bookmark_border,
              title: _filter == FoodFilter.all ? t.startTitle : t.filter(_filter),
              message: t.emptyFilter(_filter),
            ),
          )
        else if (many < 2)
          Text(l10n.nutrition.noMatches, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: c.muted)),
        if (typing && many < 2) ...[
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            OutlinedButton.icon(onPressed: () => _create(query), icon: const Icon(Icons.add, size: 18), label: ShortText(l10n.nutrition.createNamed(query))),
            if (query.length >= 3 && _onlineFor != query) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(onPressed: () => _searchOnline(query), icon: const Icon(Icons.travel_explore, size: 18), label: ShortText(t.searchOnline(query))),
              const SizedBox(height: 4),
              Text(t.searchOnlineHint, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.muted)),
            ],
          ]),
          if (_onlineFor == query) _OnlineResults(query: query, products: _online, error: _onlineError, onPick: _pickOnline),
        ],
      ],
    ];
  }
}

/// En qué comida y qué día se anota: una sola línea, para dejarle el espacio a la búsqueda.
class _Target extends StatelessWidget {
  const _Target({required this.date, required this.meal, required this.onDate, required this.onMeal});

  final String date;
  final MealSlot meal;
  final ValueChanged<String> onDate;
  final ValueChanged<MealSlot> onMeal;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final slot = Semantics(container: true, button: true, child: PopupMenuButton<MealSlot>(
      tooltip: l10n.meals.target(meal.label.toLowerCase()),
      initialValue: meal,
      onSelected: onMeal,
      itemBuilder: (_) => [
        for (final m in MealSlot.values)
          PopupMenuItem(
            value: m,
            child: Row(children: [Icon(m.icon, size: 20, color: m == meal ? c.primary : c.muted), const SizedBox(width: 12), Text(m.label)]),
          ),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
        decoration: ShapeDecoration(color: c.primarySoft, shape: const StadiumBorder()),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(meal.icon, size: 20, color: c.primary),
          const SizedBox(width: 8),
          Flexible(child: Text(meal.label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong))),
          Icon(Icons.expand_more, size: 20, color: c.primary),
        ]),
      ),
    ));
    final day = DateNav(date: date, onChanged: onDate);
    if (largeText(context)) return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [slot, day]);
    return Row(children: [slot, const SizedBox(width: 4), Expanded(child: Align(alignment: Alignment.centerRight, child: day))]);
  }
}

/// Las demás formas de registrar, en una fila.
class _OtherWays extends ConsumerWidget {
  const _OtherWays({required this.date, required this.meal, required this.onList, required this.onFree});

  final String date;
  final MealSlot meal;
  final VoidCallback onList;
  final VoidCallback onFree;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.meals;
    final ai = ref.watch(aiServiceProvider).mode != AiMode.off;
    // El día y la comida elegidos aquí viajan con el registro.
    void assistant(String route) => context.push('$route?d=$date&m=${meal.name}');
    return Semantics(
      label: t.otherWays,
      container: true,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (icon, label, onTap) in [
            if (ai) (Icons.photo_camera_outlined, t.photo, () => assistant('/ia/foto')),
            if (ai) (Icons.auto_awesome, t.words, () => assistant('/ia/comida')),
            (Icons.format_list_bulleted, t.list, onList),
            if (shown.kcal) (Icons.local_fire_department_outlined, t.onlyCalories, onFree),
          ])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(avatar: Icon(icon, size: 18, color: c.primary), label: Text(label), side: BorderSide(color: c.border), onPressed: onTap),
            ),
        ]),
      ),
    );
  }
}

/// Lo que ya se anotó en esa comida: confirma cada toque y deja corregirlo ahí mismo.
class _SlotCard extends ConsumerWidget {
  const _SlotCard({required this.date, required this.meal, required this.onDone});

  final String date;
  final MealSlot meal;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = [
      for (final e in ref.watch(dayEntriesProvider(date)).value ?? const <DiaryEntry>[])
        if (e.meal == meal && !e.fromRoute) e,
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    final total = totalOfEntries(items);
    return CardList(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
        child: SideBySide(
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(meal.label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
            Text('${l10n.meals.loggedHere(items.length)} · ${mealFigure(total)}', style: TextStyle(fontSize: 12, color: c.muted, fontFeatures: tabular)),
          ]),
          FilledButton.tonalIcon(onPressed: onDone, icon: const Icon(Icons.check, size: 18), label: Text(l10n.meals.done)),
        ),
      ),
      children: [
        for (final e in items)
          Semantics(
            container: true,
            button: true,
            label: l10n.meals.edit(e.name),
            child: InkWell(
              onTap: () => editEntry(context, entry: e, date: date),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                child: Row(children: [
                  Expanded(child: ShortText(e.name, style: TextStyle(fontSize: 14, color: c.fg))),
                  const SizedBox(width: 8),
                  Text(
                    [if (e.grams > 0) '${plainNumber(round1(e.grams))} g', mealFigure(e.macros)].join(' · '),
                    style: TextStyle(fontSize: 12.5, color: c.muted, fontFeatures: tabular),
                  ),
                ]),
              ),
            ),
          ),
      ],
    );
  }
}

class _HitRow extends StatelessWidget {
  const _HitRow({super.key, required this.hit, required this.onAdd, required this.onOpen, required this.onFavorite});

  final FoodHit hit;
  final VoidCallback onAdd;
  final VoidCallback onOpen;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final h = hit;
    final (icon, color) = h.meal != null
        ? (Icons.lunch_dining_outlined, c.primary)
        : h.favorite
            ? (Icons.star_rounded, c.warning)
            : h.recipe != null
                ? (Icons.menu_book_outlined, c.primary)
                : h.recent
                    ? (Icons.history, c.muted)
                    : h.own
                        ? (Icons.person_outline, c.muted)
                        : (Icons.restaurant, c.faint);
    final amount = h.meal != null ? l10n.meals.mealItems(h.meal!.items.length) : h.amount.label;
    final brand = h.food?.brand;
    return TapArea(
      onTap: onOpen,
      onLongPress: h.meal == null ? onFavorite : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
        child: Row(children: [
          SizedBox(width: 26, child: Icon(icon, size: 20, color: color)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ShortText(brand == null ? h.name : '${h.name} · $brand', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: c.fgStrong)),
              const SizedBox(height: 1),
              Wrap(spacing: 8, children: [
                Text(amount, style: TextStyle(fontSize: 12.5, fontWeight: h.typedAmount ? FontWeight.w600 : null, color: h.typedAmount ? c.fg : c.muted, fontFeatures: tabular)),
                MacroInline(h.amount.macros, fontSize: 12, fiberMissing: h.fiberMissing),
              ]),
            ]),
          ),
          IconButton(
            tooltip: l10n.meals.add(h.name, amount),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: onAdd,
            icon: Icon(Icons.add_circle, size: 28, color: c.primary),
          ),
        ]),
      ),
    );
  }
}

class _OnlineResults extends StatelessWidget {
  const _OnlineResults({required this.query, required this.products, required this.error, required this.onPick});

  final String query;

  /// null mientras se busca.
  final List<OffDraft>? products;
  final String? error;
  final ValueChanged<OffDraft> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.meals;
    Widget note(String text) => Padding(padding: const EdgeInsets.all(14), child: Text(text, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)));
    return CardList(header: CardHeader(t.onlineResults, icon: Icons.travel_explore), children: [
      if (error != null)
        note(error!)
      else if (products == null)
        const Padding(padding: EdgeInsets.all(20), child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))))
      else if (products!.isEmpty)
        note(t.nothingOnline(query))
      else ...[
        for (final p in products!)
          ListTile(
            onTap: () => onPick(p),
            title: ShortText(p.brand == null ? p.name : '${p.name} · ${p.brand}'),
            subtitle: Wrap(spacing: 8, children: [
              Text('100 g', style: TextStyle(fontSize: 12, color: c.muted)),
              MacroInline(p.per100g!, fontSize: 12, fiberMissing: p.fiberMissing),
            ]),
            trailing: Icon(Icons.chevron_right, color: c.faint),
          ),
        note(t.onlineReview),
      ],
    ]);
  }
}
