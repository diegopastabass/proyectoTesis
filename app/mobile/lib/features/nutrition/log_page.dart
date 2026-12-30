import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/macros.dart';
import '../../core/nutrition/matcher.dart';
import '../../core/nutrition/models.dart';
import '../../core/nutrition/quick_foods.dart';
import '../../core/nutrition/units.dart';
import '../../core/nutrition/resolve.dart';
import '../../core/nutrition/rule_parser.dart';
import '../../ui/format.dart';
import '../../ui/macros.dart';
import '../../ui/widgets.dart';
import 'barcode_scanner_page.dart';
import 'food_form_page.dart';
import 'food_picker.dart';
import '../../data/ai/ai_service.dart';

/// Ejemplo de cómo se escribe la lista (texto gris del campo). Nunca se registra solo.
const _placeholder = 'Arroz 100g\n1 Tomate mediano\nHuevos x3\nAtún 150g';

/// Registrar: lista en lenguaje natural → alimentos con gramos y macros.
class LogPage extends ConsumerStatefulWidget {
  const LogPage({super.key, this.initialDate, this.initialMeal, this.request, this.demo});

  final String? initialDate;

  /// Comida elegida al llegar desde un recordatorio; si no, se propone según la hora.
  final MealSlot? initialMeal;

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
  final _text = TextEditingController();
  List<ResolvedItem>? _items;

  /// Texto con que se armó la lista: si cambió, faltan líneas por analizar.
  String _analyzed = '';

  /// Al guardar se sumó lo que faltaba analizar: se avisa junto al total.
  bool _addedPending = false;
  bool _saving = false;
  bool _demoDone = false;

  /// Salto ya atendido y si la pestaña está a la vista.
  late int? _request = widget.request;
  bool _visible = true;

  /// Hay algo escrito o elegido que todavía no se guarda.
  bool get _inProgress => _text.text.trim().isNotEmpty || (_items?.isNotEmpty ?? false);

  /// Hoy y la comida de esta hora: de ahí se parte cuando no hay nada a medias.
  void _resetWhen() {
    _date = ref.read(todayProvider);
    _meal = mealForNow();
  }

  /// Día y comida que pidió el último salto a esta pestaña.
  void _applyRequest() {
    if (_request == widget.request) return;
    _request = widget.request;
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
    _text.dispose();
    super.dispose();
  }

  /// Hay líneas escritas (o cambiadas) después del último análisis.
  bool get _pendingText => _text.text.trim() != _analyzed.trim();

  /// Lee la lista. Lo agregado con un toque o con un código, y lo corregido a mano, se conserva.
  void _analyze(ResolveContext ctx) {
    FocusScope.of(context).unfocus();
    setState(() {
      _items = reanalyze(_text.text, _items ?? const [], ctx);
      _analyzed = _text.text;
      _addedPending = false;
    });
  }

  /// Quita un ítem y, si venía del texto, también su línea: si no, volvería al analizar otra vez.
  void _remove(ResolvedItem item) => setState(() {
        _items = [for (final it in _items ?? const <ResolvedItem>[]) if (it.key != item.key) it];
        if (!item.typed) return;
        _text.text = withoutItem(_text.text, item.parsed.raw);
        _analyzed = withoutItem(_analyzed, item.parsed.raw);
      });

  void _update(String key, ResolvedItem Function(ResolvedItem) fn) =>
      setState(() => _items = [for (final it in _items ?? const <ResolvedItem>[]) it.key == key ? fn(it) : it]);

  Candidate _forced(Food food) => Candidate(kind: EntryKind.food, id: food.id, name: food.name, confidence: 1);

  /// Agrega un reciente o favorito con su última cantidad.
  void _addQuick(QuickFood q, ResolveContext ctx) {
    final exists = q.kind == EntryKind.food ? ctx.foods.containsKey(q.refId) : ctx.recipes.containsKey(q.refId);
    if (!exists) {
      showToast(context, '${q.name} ya no está en el catálogo', error: true);
      return;
    }
    HapticFeedback.selectionClick();
    final parsed = ParsedItem(raw: '${q.name} ${plainEs(q.grams)} g', query: q.name, quantity: q.grams, unit: Unit.g);
    final candidate = Candidate(kind: q.kind, id: q.refId, name: q.name, confidence: 1);
    final item = withGrams(resolveItem(parsed, ctx, 'quick-${q.key}-${DateTime.now().microsecondsSinceEpoch}', forced: candidate), q.grams, ctx);
    setState(() => _items = [...?_items, item]);
  }

  /// Estrella de un ítem de la lista: lo guarda como favorito con la cantidad escrita.
  void _toggleFavorite(ResolvedItem item) {
    final m = item.match;
    if (m == null) return;
    final fav = ref.read(quickFoodsProvider.notifier).toggleFavorite(QuickFood(kind: m.kind, refId: m.id, name: m.name, grams: item.grams));
    HapticFeedback.selectionClick();
    showToast(context, fav ? '${m.name} en favoritos (${plainEs(item.grams)} g)' : '${m.name} quitado de favoritos');
  }

  /// Agrega un alimento escaneado con su porción por defecto, para que el usuario la ajuste.
  void _addScanned(Food food, String code, ResolveContext ctx) {
    final parsed = ParsedItem(raw: 'Código $code', query: food.name);
    final item = resolveItem(parsed, ctx.withFood(food), 'scan-$code-${DateTime.now().millisecondsSinceEpoch}', forced: _forced(food));
    setState(() => _items = [...?_items, item.withStatus(item.assumed ? ItemStatus.review : ItemStatus.ok)]);
    showToast(context, '${food.name}: ajusta la porción');
  }

  Future<void> _scan(ResolveContext ctx) async {
    final code = await scanBarcode(context);
    if (code == null || !mounted) return;
    final match = ctx.foods.values.where((f) => f.barcode == code).firstOrNull;
    if (match != null) {
      _addScanned(match, code, ctx);
      return;
    }
    // Código que no está en el catálogo: se abre el formulario para crearlo.
    final created = await openFoodForm(context, initialBarcode: code, autoLookup: true);
    if (created != null && mounted) _addScanned(created, code, ctx);
  }

  Future<void> _create(ResolvedItem item, String name, ResolveContext ctx) async {
    final food = await openFoodForm(context, initialName: name);
    // Se asigna sin esperar a que el alimento llegue al catálogo.
    if (food != null && mounted) _update(item.key, (it) => resolveItem(it.parsed, ctx.withFood(food), it.key, forced: _forced(food)));
  }

  Future<void> _pick(ResolvedItem item, ResolveContext ctx) async {
    final result = await showFoodPicker(context, matcher: ctx.matcher, ctx: ctx, title: 'Elegir alimento o receta', initialQuery: item.parsed.query);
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

  Future<void> _save(ResolveContext ctx) async {
    // Lo escrito después de analizar también cuenta: se muestra antes de guardar.
    if (_pendingText) {
      _analyze(ctx);
      setState(() => _addedPending = true);
      return;
    }
    final items = _items;
    if (items == null) return;
    final entries = [
      for (final it in items)
        NewDiaryEntry(
          kind: it.match!.kind,
          refId: it.match!.id,
          name: it.match!.name,
          grams: it.grams,
          servings: it.servings,
          macros: it.macros,
          meal: _meal,
          rawInput: it.parsed.raw,
        ),
    ];
    setState(() => _saving = true);
    final ok = await runGuarded(
      context,
      () => ref.read(nutritionActionsProvider).addEntries(_date, entries),
      success: '${entries.length} ${entries.length == 1 ? 'alimento registrado' : 'alimentos registrados'}',
    );
    if (!mounted) return;
    if (!ok) {
      setState(() => _saving = false);
      return;
    }
    context.openDiary(_date);
    // Guardado: la próxima vez se parte de cero.
    setState(() {
      _saving = false;
      _items = null;
      _analyzed = '';
      _addedPending = false;
      _text.clear();
      _resetWhen();
    });
  }

  @override
  Widget build(BuildContext context) {
    // Al cambiar el día, lo que se dejó a medias sigue siendo del día en que se escribió.
    ref.listen(todayProvider, (before, today) {
      if (_date == before && !_inProgress) setState(_resetWhen);
    });
    final c = context.colors;
    final data = ref.watch(nutritionDataProvider);
    final ctx = data.value?.ctx;
    final items = _items;
    final counts = {for (final s in ItemStatus.values) s: items?.where((i) => i.status == s).length ?? 0};
    final totals = sumMacros((items ?? const <ResolvedItem>[]).where((i) => i.match != null).map((i) => i.macros));
    final canSave = items != null && items.isNotEmpty && counts[ItemStatus.missing] == 0 && !_saving;
    if (widget.demo != null && ctx != null && !_demoDone) {
      _demoDone = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.demo == 'escaneo') {
          final food = ctx.foods.values.where((f) => f.name.startsWith('Atún en lata al agua')).firstOrNull ?? ctx.foods.values.first;
          _addScanned(food, '7802900123456', ctx);
        } else {
          _text.text = _placeholder;
          _analyze(ctx);
        }
      });
    }

    return PageBody(children: [
      DateNav(date: _date, onChanged: (d) => setState(() => _date = d)),
      Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
        for (final m in MealSlot.values)
          ChoiceChip(
            avatar: Icon(mealMeta[m]!.icon, size: 16, color: m == _meal ? c.onPrimary : c.muted),
            label: Text(mealMeta[m]!.label),
            selected: m == _meal,
            onSelected: (_) => setState(() => _meal = m),
          ),
      ]),
      if (ref.watch(aiServiceProvider).mode != AiMode.off)
        Row(children: [
          // El día y la comida elegidos aquí viajan con el registro.
          for (final (i, (icon, label, route)) in const [
            (Icons.photo_camera_outlined, 'Con foto', '/ia/foto'),
            (Icons.auto_awesome, 'Con palabras', '/ia/comida'),
          ].indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => context.push('$route?d=$_date&m=${_meal.name}'),
                icon: Icon(icon, size: 18),
                label: Text(label),
              ),
            ),
          ],
        ]),
      if (data is AsyncError) ErrorView(data.error!),
      AppCard(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.enter, meta: true): () => ctx != null && _pendingText ? _analyze(ctx) : null,
              const SingleActivator(LogicalKeyboardKey.enter, control: true): () => ctx != null && _pendingText ? _analyze(ctx) : null,
            },
            child: TextField(
              controller: _text,
              minLines: 5,
              maxLines: 12,
              autocorrect: false,
              enableSuggestions: false,
              keyboardType: TextInputType.multiline,
              // Con el teclado abierto, «Analizar» queda a la vista.
              scrollPadding: const EdgeInsets.only(top: 20, bottom: 200),
              style: const TextStyle(fontFamily: 'Menlo', fontSize: 14, height: 1.5),
              decoration: InputDecoration(
                hintText: _placeholder,
                helperText: 'Una línea por alimento',
                helperStyle: TextStyle(fontSize: 11, color: c.faint),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            IconButton.filledTonal(
              tooltip: 'Escanear código de barras',
              onPressed: ctx == null ? null : () => _scan(ctx),
              icon: const Icon(Icons.qr_code_scanner),
            ),
            const SizedBox(width: 6),
            // Sin nada escrito no hay qué analizar.
            Flexible(
              child: ListenableBuilder(
                listenable: _text,
                builder: (_, _) => FilledButton.icon(
                  onPressed: ctx == null || _text.text.trim().isEmpty ? null : () => _analyze(ctx),
                  icon: const Icon(Icons.document_scanner_outlined, size: 18),
                  label: const Text('Analizar'),
                ),
              ),
            ),
          ]),
        ]),
      ),
      if (ctx != null) _QuickAdd(onAdd: (q) => _addQuick(q, ctx)),
      if (items != null && ctx != null)
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text('No se reconocieron ítems en el texto.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.muted)),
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
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (_addedPending) ...[
                        Text('Sumamos lo que escribiste. Revísalo y guarda.', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, height: 1.3, color: c.fgStrong)),
                        const SizedBox(height: 4),
                      ],
                      MacroInline(totals, fontSize: 13),
                      const SizedBox(height: 2),
                      Text(
                        '${counts[ItemStatus.ok]} ok · ${counts[ItemStatus.review]} revisar · ${counts[ItemStatus.missing]} faltan'
                        '${counts[ItemStatus.missing]! > 0 ? ' — crea o busca los faltantes para guardar' : ''}',
                        style: TextStyle(fontSize: 11, color: c.faint),
                      ),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(onPressed: canSave ? () => _save(ctx) : null, icon: const Icon(Icons.check), label: const Text('Guardar')),
                ]),
              ),
            ],
          ]),
        ),
    ]);
  }
}

/// Recientes y favoritos: un toque agrega el alimento con su última cantidad;
/// mantener presionado lo marca o desmarca como favorito.
class _QuickAdd extends ConsumerWidget {
  const _QuickAdd({required this.onAdd});

  final ValueChanged<QuickFood> onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quick = ref.watch(quickFoodsProvider);
    final recent = recentsWithoutFavorites(quick.recent, quick.favorites);
    if (quick.favorites.isEmpty && recent.isEmpty) return const SizedBox.shrink();
    final c = context.colors;

    Widget chip(QuickFood q, {required bool favorite}) => Padding(
          padding: const EdgeInsets.only(right: 6),
          child: GestureDetector(
            onLongPress: () {
              final fav = ref.read(quickFoodsProvider.notifier).toggleFavorite(q);
              HapticFeedback.mediumImpact();
              showToast(context, fav ? '${q.name} en favoritos' : '${q.name} quitado de favoritos');
            },
            child: ActionChip(
              avatar: Icon(favorite ? Icons.star_rounded : (q.kind == EntryKind.recipe ? Icons.menu_book_outlined : Icons.history), size: 16, color: favorite ? c.warning : c.muted),
              label: Text('${q.name} · ${plainEs(q.grams)} g', overflow: TextOverflow.ellipsis),
              tooltip: 'Agregar ${q.name}, ${plainEs(q.grams)} g. Mantén presionado para ${favorite ? 'quitar de' : 'agregar a'} favoritos',
              onPressed: () => onAdd(q),
            ),
          ),
        );

    Widget row(String title, List<QuickFood> list, {required bool favorite}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.muted)),
          const SizedBox(height: 4),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [for (final q in list) chip(q, favorite: favorite)]),
          ),
        ]);

    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (quick.favorites.isNotEmpty) row('Favoritos', quick.favorites, favorite: true),
        if (quick.favorites.isNotEmpty && recent.isNotEmpty) const SizedBox(height: 10),
        if (recent.isNotEmpty) row('Recientes', recent, favorite: false),
        const SizedBox(height: 6),
        Text('Toca para agregar con la última cantidad · mantén presionado para marcar favorito', style: TextStyle(fontSize: 11, color: c.faint)),
      ]),
    );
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
      ItemStatus.ok => (Icons.check_circle_outline, c.success, 'Reconocido'),
      ItemStatus.review => (Icons.error_outline, c.warning, 'Revisar coincidencia o cantidad'),
      ItemStatus.missing => (Icons.help_outline, c.danger, 'No está en el catálogo'),
    };
    final match = item.match;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Tooltip(message: label, child: Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 18, color: color))),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.parsed.raw, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Menlo', fontSize: 11, color: c.faint)),
            if (match != null) ...[
              InkWell(
                onTap: onPick,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    if (match.kind == EntryKind.recipe) ...[Icon(Icons.menu_book_outlined, size: 14, color: c.primary), const SizedBox(width: 4)],
                    Flexible(child: Text(match.name, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: c.fg))),
                    const SizedBox(width: 6),
                    Text('${(match.confidence * 100).round()}%', style: TextStyle(fontSize: 10, color: c.faint)),
                    Icon(Icons.unfold_more, size: 14, color: c.faint),
                  ]),
                ),
              ),
              const SizedBox(height: 4),
              Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                _GramsInput(grams: item.grams, onCommit: onGrams),
                Text(item.label, style: TextStyle(fontSize: 11, color: item.assumed ? c.warning : c.faint)),
                MacroInline(item.macros, fontSize: 11, fiberMissing: fiberMissing),
              ]),
            ] else
              Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text('"${item.parsed.query}" no está en el catálogo', style: TextStyle(fontSize: 13, color: c.fg)),
                TextButton.icon(onPressed: onPick, icon: const Icon(Icons.search, size: 16), label: const Text('Buscar')),
                TextButton.icon(onPressed: onCreate, icon: const Icon(Icons.add, size: 16), label: const Text('Crear')),
              ]),
          ]),
        ),
        if (match != null && onFavorite != null)
          IconButton(
            tooltip: favorite ? 'Quitar de favoritos' : 'Agregar a favoritos',
            onPressed: onFavorite,
            icon: Icon(favorite ? Icons.star_rounded : Icons.star_outline_rounded, size: 20, color: favorite ? c.warning : c.muted),
          ),
        IconButton(tooltip: 'Quitar de la lista', onPressed: onRemove, icon: Icon(Icons.close, size: 18, color: c.muted)),
      ]),
    );
  }
}

/// Gramos editables; se aplican al salir del campo o con "listo".
class _GramsInput extends StatefulWidget {
  const _GramsInput({required this.grams, required this.onCommit});

  final double grams;
  final ValueChanged<double> onCommit;

  @override
  State<_GramsInput> createState() => _GramsInputState();
}

class _GramsInputState extends State<_GramsInput> {
  late final _controller = TextEditingController(text: plainEs(widget.grams));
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
    if (old.grams != widget.grams && !_focus.hasFocus) _controller.text = plainEs(widget.grams);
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
      _controller.text = plainEs(widget.grams);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      NumberField(controller: _controller, focusNode: _focus, width: 64, dense: true, textAlign: TextAlign.right, onSubmitted: (_) => _commit()),
      const SizedBox(width: 4),
      Text('g', style: TextStyle(fontSize: 12, color: context.colors.faint)),
    ]);
  }
}
