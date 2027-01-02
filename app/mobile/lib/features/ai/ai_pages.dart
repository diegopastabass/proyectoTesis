/// Registro con ayuda del asistente de IA (Gemini): CU-07 (comida con foto),
/// CU-16 (comida con palabras) y CU-02 (sesión de fuerza con palabras).
///
/// El asistente propone y el usuario siempre revisa antes de guardar. Los macros
/// de los alimentos salen del catálogo cuando están en él (`core/ai/estimate.dart`),
/// y lo que el asistente no tiene claro (confianza bajo 70 %) se debe revisar.
/// Si el asistente falla o no está configurado, se ofrece el registro manual.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation.dart';
import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/ai/ai_models.dart';
import '../../core/ai/estimate.dart';
import '../../core/ai/session_time.dart';
import '../../core/ai/strength_import.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/matcher.dart';
import '../../core/nutrition/models.dart';
import '../../core/nutrition/resolve.dart';
import '../../data/ai/ai_service.dart';
import '../../data/simulated/sim_data.dart' show SimStat;
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/macros.dart';
import '../../ui/sim_widgets.dart';
import '../../ui/widgets.dart';
import '../nutrition/food_form_page.dart';
import '../nutrition/food_picker.dart';
import '../strength/exercise_picker.dart';
import 'photo_picker.dart';

/// Etapas de los flujos: escribir o sacar la foto, esperar al asistente y revisar.
enum _Step { input, working, review }

String _errorText(Object e) => e is AiException ? e.message : l10n.ai.failed;

class _Working extends StatelessWidget {
  const _Working(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: 44, height: 44, child: CircularProgressIndicator(strokeWidth: 3.5, color: c.primary)),
        const SizedBox(height: 16),
        Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.ai.canReview,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: c.muted),
        ),
      ],
    );
  }
}

/// Qué se envía y a quién (y si es un ejemplo).
class _PrivacyNote extends ConsumerWidget {
  const _PrivacyNote({required this.what});

  /// "La foto", "El texto"…
  final String what;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final ai = ref.watch(aiServiceProvider);
    final text = switch (ai.mode) {
      AiMode.gemini =>
        l10n.ai.whatIsSent(what),
      AiMode.demo => l10n.ai.demoFixed,
      AiMode.off => '',
    };
    if (text.isEmpty) return const SizedBox.shrink();
    return Text(text, style: TextStyle(fontSize: 11, height: 1.35, color: c.faint));
  }
}

/// Sin asistente configurado: se explica y se ofrece lo manual.
class _AiOff extends StatelessWidget {
  const _AiOff({required this.manual, required this.manualRoute});

  final String manual;
  final String manualRoute;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PageBody(
      children: [
        InfoNote(
          icon: Icons.auto_awesome,
          color: c.warning,
          title: l10n.ai.unavailable,
          text: l10n.ai.unavailableHint(manual),
        ),
        FilledButton(onPressed: () => context.go(manualRoute), child: Text(capitalize(manual))),
      ],
    );
  }
}

/// Campo para escribir (o dictar con el teclado de iOS), compartido por CU-02 y CU-16.
class _TypeHere extends StatelessWidget {
  const _TypeHere({required this.controller, required this.hint, required this.onChanged});

  final TextEditingController controller;
  final String hint;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: controller,
            onChanged: (_) => onChanged(),
            minLines: 5,
            maxLines: 9,
            decoration: InputDecoration(hintText: hint),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.mic_none, size: 16, color: c.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(l10n.ai.dictateHint, style: TextStyle(fontSize: 12, color: c.muted)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Revisión de una comida estimada (CU-07 y CU-16)
// ---------------------------------------------------------------------------

/// Día y comida elegidos en Registrar: lo que diga el asistente se guarda ahí.
typedef MealTarget = ({String? date, MealSlot? meal});

/// La lista de Registrar, con el mismo día y la misma comida.
String _logRoute(MealTarget target) => Uri(path: '/registrar', queryParameters: {'d': ?target.date, 'm': ?target.meal?.name}).toString();

class _MealReview extends ConsumerStatefulWidget {
  const _MealReview({required this.items, required this.via, required this.target, this.leading, this.note});

  final List<EstimatedItem> items;

  /// Lo que se propone al abrir; se puede cambiar aquí mismo antes de guardar.
  final MealTarget target;

  /// Cómo se registró (queda en el diario: "IA: foto", "IA: texto").
  final String via;
  final Widget? leading;

  /// Aviso del asistente.
  final String? note;

  @override
  ConsumerState<_MealReview> createState() => _MealReviewState();
}

class _MealReviewState extends ConsumerState<_MealReview> {
  late List<EstimatedItem> _items = [...widget.items];
  late String _date = isDateKey(widget.target.date) ? widget.target.date! : todayKey();
  late MealSlot _meal = widget.target.meal ?? mealForNow();
  bool _saving = false;

  ResolveContext? get _ctx => ref.read(nutritionDataProvider).value?.ctx;

  void _setGrams(int i, String text) {
    final g = parseNum(text);
    final ctx = _ctx;
    if (g == null || g <= 0 || ctx == null) return;
    setState(() => _items[i] = _items[i].withGrams(g, ctx));
  }

  /// Cambia un alimento por otro del catálogo, con los mismos gramos, o agrega uno (R24.5).
  Future<void> _pick([int? at]) async {
    final ctx = _ctx;
    if (ctx == null) return;
    final old = at == null ? null : _items[at];
    final picked = await showFoodPicker(context, ctx: ctx, title: old == null ? l10n.meals.addFood : l10n.meals.replace(old.name), initialQuery: old?.name ?? '');
    if (!mounted) return;
    EstimatedItem? item;
    switch (picked) {
      case Picked(:final candidate):
        item = estimateFromPick(candidate, ctx, grams: old?.grams);
      case CreateRequested(:final name):
        final food = await openFoodForm(context, initialName: name);
        if (food == null || !mounted) return;
        item = estimateFromPick(Candidate(kind: EntryKind.food, id: food.id, name: food.name, confidence: 1), ctx.withFood(food), grams: old?.grams);
      case null:
        return;
    }
    if (item == null) return;
    setState(() => _items = at == null ? [..._items, item!] : [for (final (i, e) in _items.indexed) i == at ? item! : e]);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final date = _date;
    final entries = [for (final e in _items) e.toEntry(_meal, via: widget.via)];
    final ok = await runGuarded(context, () => ref.read(nutritionActionsProvider).addEntries(date, entries), success: l10n.ai.mealSaved);
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) context.openDiary(date);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final total = totalOf(_items);
    final pending = _items.where((e) => e.needsReview).length;
    return Scaffold(
      appBar: AppBar(title: BarTitle(l10n.ai.checkMeal)),
      bottomNavigationBar: BottomActions(
        children: [
          FilledButton(
            onPressed: _items.isEmpty || pending > 0 || _saving ? null : _save,
            child: Text(pending > 0 ? l10n.ai.foodsToReview(pending) : l10n.ai.saveToDiary),
          ),
        ],
      ),
      body: PageBody(
        children: [
          ?widget.leading,
          if (widget.note != null) InfoNote(icon: Icons.info_outline, text: widget.note!),
          AppCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.ai.mealEstimate,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted),
                ),
                const SizedBox(height: 8),
                StatRow([
                  if (shown.kcal) SimStat(l10n.common.calories, '${total.kcal.round()} kcal'),
                  SimStat(l10n.common.protein, '${total.protein.round()} g'),
                  SimStat(l10n.common.carbs, '${total.carbs.round()} g'),
                  SimStat(l10n.common.fat, '${total.fat.round()} g'),
                ]),
              ],
            ),
          ),
          if (pending > 0)
            InfoNote(
              icon: Icons.warning_amber_rounded,
              color: c.warning,
              title: l10n.ai.checkMarked,
              text: l10n.ai.notSure(pending),
            ),
          if (_items.isEmpty)
            AppCard(
              child: EmptyState(
                icon: Icons.no_food_outlined,
                title: l10n.ai.noFoods,
                message: l10n.ai.noFoodsHint,
              ),
            ),
          CardList(
            header: _items.isEmpty ? null : CardHeader(l10n.ai.detectedFoods, icon: Icons.restaurant),
            children: [
              for (var i = 0; i < _items.length; i++) _itemTile(i, c),
              TextButton.icon(
                style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: _pick,
                icon: const Icon(Icons.add, size: 18),
                label: Text(l10n.meals.addFood),
              ),
            ],
          ),
          Text(
            l10n.ai.whenEaten,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong),
          ),
          DateNav(date: _date, onChanged: (d) => setState(() => _date = d)),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in MealSlot.values)
                ChoiceChip(
                  avatar: Icon(m.icon, size: 16, color: m == _meal ? c.onPrimary : c.muted),
                  label: Text(m.label),
                  selected: m == _meal,
                  onSelected: (_) => setState(() => _meal = m),
                ),
            ],
          ),
          Text(
            l10n.ai.macrosSource,
            style: TextStyle(fontSize: 11, color: c.faint),
          ),
        ],
      ),
    );
  }

  Widget _itemTile(int i, AppColors c) {
    final e = _items[i];
    final review = e.needsReview;
    final origin = switch (e.source) {
      EstimateSource.catalog => l10n.ai.fromCatalog,
      EstimateSource.rules => l10n.ai.fromList,
      EstimateSource.model => l10n.ai.estimatedByAi,
    };
    return ListTile(
      key: ValueKey('$i-${e.name}'),
      dense: true,
      leading: review
          ? IconButton(
              tooltip: l10n.ai.confirm(e.name),
              onPressed: () => setState(() => _items[i] = e.copyWith(confirmed: true)),
              icon: Icon(Icons.help_outline, color: c.warning),
            )
          : Icon(Icons.check_circle_outline, size: 20, color: c.success),
      // Tocar el nombre lo cambia por otro del catálogo.
      onTap: () => _pick(i),
      title: Text.rich(
        TextSpan(children: [
          TextSpan(text: e.name),
          WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: const EdgeInsets.only(left: 6), child: Icon(Icons.swap_horiz, size: 16, color: c.muted, semanticLabel: l10n.meals.changeFood))),
        ]),
        style: TextStyle(fontSize: 14, color: c.fgStrong),
      ),
      subtitle: Text(
        l10n.ai.estimate(shown.kcal ? e.macros.kcal.round() : null, e.macros.protein.round(), e.macros.carbs.round(), e.macros.fat.round(), origin) +
            (review ? l10n.ai.confidence(e.confidence.round()) : ''),
        style: TextStyle(fontSize: 12, color: review ? c.warning : c.muted),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          NumberField(
            initialValue: plainNumber(e.grams.round()),
            spoken: l10n.common.gramsOf(e.name),
            width: 58,
            dense: true,
            textAlign: TextAlign.center,
            decimal: false,
            onChanged: (v) => _setGrams(i, v),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text('g', style: TextStyle(fontSize: 13, color: c.muted)),
          ),
          IconButton(
            tooltip: l10n.ai.remove(e.name),
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _items = [..._items]..removeAt(i)),
            icon: Icon(Icons.close, size: 18, color: c.faint),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// CU-07: comida con una foto
// ---------------------------------------------------------------------------

class AiPhotoPage extends ConsumerStatefulWidget {
  const AiPhotoPage({super.key, this.estado, this.target = (date: null, meal: null)});

  /// 'analizando' o 'revision': empieza con la foto de ejemplo (capturas del documento).
  final String? estado;

  /// Dónde se guarda lo que reconozca.
  final MealTarget target;

  @override
  ConsumerState<AiPhotoPage> createState() => _AiPhotoPageState();
}

class _AiPhotoPageState extends ConsumerState<AiPhotoPage> {
  _Step _step = _Step.input;
  Uint8List? _photo;
  AiMeal? _meal;
  Object? _error;

  @override
  void initState() {
    super.initState();
    if (widget.estado != null && ref.read(aiServiceProvider).mode == AiMode.demo) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _analyze(Uint8List(0), stayWorking: widget.estado == 'analizando'));
    }
  }

  Future<void> _take() async {
    final photo = await ref.read(photoSourceProvider)(context, title: l10n.ai.platePhoto);
    if (photo != null && mounted) await _analyze(photo);
  }

  Future<void> _analyze(Uint8List photo, {bool stayWorking = false}) async {
    setState(() {
      _photo = photo;
      _step = _Step.working;
      _error = null;
    });
    if (stayWorking) return;
    try {
      final meal = await ref.read(aiServiceProvider).mealFromPhoto(photo);
      if (mounted) {
        setState(() {
          _meal = meal;
          _step = _Step.review;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _step = _Step.input;
        });
      }
    }
  }

  Widget _photoView({double height = 120}) {
    final p = _photo;
    if (p == null || p.isEmpty) return SimPhoto(icon: Icons.restaurant, tone: 0, height: height);
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image.memory(
        p,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => SimPhoto(icon: Icons.restaurant, tone: 0, height: height),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ai = ref.watch(aiServiceProvider);
    if (ai.mode == AiMode.off) {
      return Scaffold(
        appBar: AppBar(title: BarTitle(l10n.ai.mealWithPhoto)),
        body: _AiOff(manual: l10n.ai.logWithList, manualRoute: _logRoute(widget.target)),
      );
    }
    final data = ref.watch(nutritionDataProvider).value;
    if (_step == _Step.review && _meal != null && data != null) {
      return _MealReview(
        items: [for (final f in _meal!.items) estimateFromAi(f, data.ctx)],
        via: l10n.ai.sourcePhoto,
        target: widget.target,
        note: _meal!.note ?? (_meal!.items.isEmpty ? l10n.ai.noFoodsInPhoto : null),
        leading: _photoView(),
      );
    }
    return Scaffold(
      appBar: AppBar(title: BarTitle(_step == _Step.working ? l10n.ai.analyzingPhoto : l10n.ai.mealWithPhoto)),
      bottomNavigationBar: _step == _Step.input
          ? BottomActions(
              children: [FilledButton.icon(onPressed: _take, icon: const Icon(Icons.photo_camera_outlined), label: Text(l10n.ai.takeOrChoose))],
            )
          : null,
      body: switch (_step) {
        _Step.working => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [_photoView(height: 210), const SizedBox(height: 22), _Working(l10n.ai.lookingAtPlate)],
            ),
          ),
        ),
        _ => PageBody(
          children: [
            if (_error != null) InfoNote(icon: Icons.error_outline, color: c.danger, title: l10n.ai.couldntUse, text: _errorText(_error!)),
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Icon(Icons.restaurant, size: 40, color: c.primary),
                  const SizedBox(height: 10),
                  Text(
                    l10n.ai.framePlate,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.fgStrong),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.ai.framePlateHint,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, height: 1.35, color: c.muted),
                  ),
                ],
              ),
            ),
            _PrivacyNote(what: l10n.ai.thePhoto),
            // Se vuelve a la lista como quedó (o se abre, si se llegó por otro camino).
            if (_error != null)
              OutlinedButton(
                onPressed: () => context.backOr(_logRoute(widget.target)),
                child: Text(l10n.ai.logWithMyList),
              ),
          ],
        ),
      },
    );
  }
}

// ---------------------------------------------------------------------------
// CU-16: comida con mis palabras
// ---------------------------------------------------------------------------

class AiMealTextPage extends ConsumerStatefulWidget {
  const AiMealTextPage({super.key, this.estado, this.initialText, this.target = (date: null, meal: null)});

  /// 'revision': empieza con un ejemplo ya estimado (capturas del documento).
  final String? estado;

  /// Texto que viene de la lista ("lo que las reglas no entendieron").
  final String? initialText;

  /// Dónde se guarda lo que estime.
  final MealTarget target;

  @override
  ConsumerState<AiMealTextPage> createState() => _AiMealTextPageState();
}

class _AiMealTextPageState extends ConsumerState<AiMealTextPage> {
  _Step _step = _Step.input;
  late final _text = TextEditingController(
    text: widget.initialText ?? (widget.estado == null ? '' : l10n.ai.mealExample),
  );
  List<EstimatedItem>? _items;
  String? _note;
  Object? _error;

  @override
  void initState() {
    super.initState();
    if (widget.estado == 'revision' && ref.read(aiServiceProvider).mode == AiMode.demo) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _estimate());
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _estimate() async {
    FocusScope.of(context).unfocus();
    final data = ref.read(nutritionDataProvider).value;
    if (data == null) {
      showToast(context, l10n.ai.loadingFoods);
      return;
    }
    setState(() {
      _step = _Step.working;
      _error = null;
    });
    // Primero las reglas (sin red, sin costo); al asistente solo va lo que no entendieron.
    final split = splitByRules(_text.text, data.ctx);
    try {
      AiMeal? meal;
      if (split.pending.isNotEmpty) meal = await ref.read(aiServiceProvider).mealFromText(split.pending.join('\n'));
      if (!mounted) return;
      setState(() {
        _items = [...split.resolved, for (final f in meal?.items ?? const <AiFood>[]) estimateFromAi(f, data.ctx)];
        _note = meal?.note;
        _step = _Step.review;
      });
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _step = _Step.input;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ai = ref.watch(aiServiceProvider);
    // Mantiene cargado el catálogo para cruzar lo que diga el asistente.
    ref.watch(nutritionDataProvider);
    if (ai.mode == AiMode.off) {
      return Scaffold(
        appBar: AppBar(title: BarTitle(l10n.ai.describeMeal)),
        body: _AiOff(manual: l10n.ai.logWithList, manualRoute: _logRoute(widget.target)),
      );
    }
    if (_step == _Step.review && _items != null) {
      return _MealReview(
        items: _items!,
        via: l10n.ai.sourceText,
        target: widget.target,
        note: _note,
        leading: AppCard(
          padding: const EdgeInsets.all(12),
          child: Text(
            '«${_text.text.trim()}»',
            style: TextStyle(fontSize: 13, height: 1.4, fontStyle: FontStyle.italic, color: c.muted),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: BarTitle(l10n.ai.describeMeal)),
      bottomNavigationBar: _step == _Step.input
          ? BottomActions(
              children: [
                FilledButton.icon(
                  onPressed: _text.text.trim().isEmpty ? null : _estimate,
                  icon: const Icon(Icons.auto_awesome),
                  label: Text(l10n.ai.estimateWithAssistant),
                ),
              ],
            )
          : null,
      body: _step == _Step.working
          ? Center(
              child: Padding(padding: const EdgeInsets.all(24), child: _Working(l10n.ai.estimatingMeal)),
            )
          : PageBody(
              children: [
                if (_error != null) InfoNote(icon: Icons.error_outline, color: c.danger, title: l10n.ai.couldntUse, text: _errorText(_error!)),
                InfoNote(
                  icon: Icons.auto_awesome,
                  text: l10n.ai.describeMealHint,
                ),
                _TypeHere(controller: _text, hint: l10n.ai.describeMealExample, onChanged: () => setState(() {})),
                _PrivacyNote(what: l10n.ai.theRest),
              ],
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// CU-02: sesión de fuerza con mis palabras
// ---------------------------------------------------------------------------

class AiStrengthPage extends ConsumerStatefulWidget {
  const AiStrengthPage({super.key, this.estado});

  /// 'analizando' o 'revision': empieza con el ejemplo (capturas del documento).
  final String? estado;

  @override
  ConsumerState<AiStrengthPage> createState() => _AiStrengthPageState();
}

class _AiStrengthPageState extends ConsumerState<AiStrengthPage> {
  _Step _step = _Step.input;
  late final _text = TextEditingController(text: widget.estado == null ? '' : l10n.ai.strengthExample);
  List<ImportedExercise>? _items;
  Object? _error;

  /// Cuándo fue: el día que dice el texto ("ayer") o hoy, la hora de término si no fue
  /// recién (minutos desde medianoche) y cuánto duró, si se sabe (R32.3).
  String _day = todayKey();
  int? _minutes;
  int? _length;
  bool _whenFromText = false;

  /// Hora de término (ms); null = recién, y termina al guardar.
  int? get _endedAt {
    final now = DateTime.now();
    if (_minutes == null && _day == todayKey(now)) return null;
    final d = fromDateKey(_day);
    final minutes = _minutes ?? now.hour * 60 + now.minute;
    final end = DateTime(d.year, d.month, d.day, minutes ~/ 60, minutes % 60);
    return (end.isAfter(now) ? now : end).millisecondsSinceEpoch;
  }

  @override
  void initState() {
    super.initState();
    if (widget.estado != null && ref.read(aiServiceProvider).mode == AiMode.demo) {
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.estado == 'analizando' ? setState(() => _step = _Step.working) : _organize());
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _organize() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _step = _Step.working;
      _error = null;
    });
    try {
      final parsed = await ref.read(aiServiceProvider).strengthFromText(_text.text);
      if (!mounted) return;
      // El catálogo ya está cargado (la pantalla lo escucha); si no, se espera.
      final index = ref.read(exercisesProvider).value?.index ?? ExerciseCatalog(await ref.read(exerciseCatalogProvider.future)).index;
      if (!mounted) return;
      setState(() {
        _items = matchExercises(parsed, index);
        final said = mentionedDay(_text.text, todayKey());
        final time = mentionedTime(_text.text);
        _day = said ?? todayKey();
        _length = time.minutes;
        _minutes = time.endWith(estimatedMinutes(_items!));
        _whenFromText = said != null || !time.isEmpty;
        _step = _Step.review;
      });
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _step = _Step.input;
        });
      }
    }
  }

  Future<void> _pick(int i) async {
    final e = await pickExercise(context);
    if (e != null && mounted) setState(() => _items![i] = _items![i].pick(e));
  }

  Future<void> _pickHour() async {
    final now = DateTime.now();
    final m = await pickTime(context, minutes: _minutes ?? now.hour * 60 + now.minute, title: l10n.common.whenDidYouFinish);
    if (m != null && mounted) setState(() => _minutes = m);
  }

  Future<void> _pickLength() async {
    final m = await pickDuration(context, minutes: _length ?? estimatedMinutes(_items!), title: l10n.ai.howLong);
    if (m != null && mounted) setState(() => _length = m);
  }

  Future<void> _continue() async {
    final items = _items!;
    if (ref.read(activeWorkoutProvider) != null &&
        !await confirm(context, l10n.ai.replaceWorkout, accept: l10n.ai.replace, destructive: true)) {
      return;
    }
    if (!mounted) return;
    ref.read(activeWorkoutProvider.notifier).set(workoutFromImport(items, now: DateTime.now().millisecondsSinceEpoch, endedAt: _endedAt, minutes: _length));
    showToast(context, l10n.ai.reviewAndFinish);
    context.go('/fuerza/entrenar');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ai = ref.watch(aiServiceProvider);
    if (ai.mode == AiMode.off) {
      return Scaffold(
        appBar: AppBar(title: BarTitle(l10n.ai.describeSession)),
        body: _AiOff(manual: l10n.ai.logWithForm, manualRoute: '/fuerza'),
      );
    }
    // Mantiene cargado el catálogo de ejercicios para cruzar lo que diga el asistente.
    ref.watch(exercisesProvider);
    final items = _items;
    final unknown = items?.where((i) => !i.recognized).length ?? 0;
    return Scaffold(
      appBar: AppBar(title: BarTitle(_step == _Step.review ? l10n.ai.checkSession : l10n.ai.describeSession)),
      bottomNavigationBar: switch (_step) {
        _Step.input => BottomActions(
          children: [
            FilledButton.icon(
              onPressed: _text.text.trim().isEmpty ? null : _organize,
              icon: const Icon(Icons.auto_awesome),
              label: Text(l10n.ai.sortOut),
            ),
            OutlinedButton(onPressed: () => context.go('/fuerza'), child: Text(l10n.ai.useForm)),
          ],
        ),
        _Step.working => null,
        _Step.review => BottomActions(
          children: [
            FilledButton(
              onPressed: items == null || items.isEmpty || unknown > 0 ? null : _continue,
              child: Text(unknown > 0 ? l10n.ai.exercisesToPick(unknown) : l10n.ai.reviewAndSave),
            ),
          ],
        ),
      },
      body: switch (_step) {
        _Step.input => PageBody(
          children: [
            if (_error != null) InfoNote(icon: Icons.error_outline, color: c.danger, title: l10n.ai.couldntUse, text: _errorText(_error!)),
            InfoNote(
              icon: Icons.auto_awesome,
              text: l10n.ai.describeSessionHint,
            ),
            _TypeHere(controller: _text, hint: l10n.ai.describeSessionExample, onChanged: () => setState(() {})),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _text.text = l10n.ai.strengthExample),
                icon: const Icon(Icons.lightbulb_outline, size: 18),
                label: Text(l10n.ai.seeExample),
              ),
            ),
            _PrivacyNote(what: l10n.ai.theText),
          ],
        ),
        _Step.working => Center(
          child: Padding(padding: const EdgeInsets.all(24), child: _Working(l10n.ai.sortingSession)),
        ),
        _Step.review => PageBody(
          children: [
            AppCard(
              padding: const EdgeInsets.all(12),
              child: Text(
                '«${_text.text.trim()}»',
                style: TextStyle(fontSize: 13, height: 1.4, fontStyle: FontStyle.italic, color: c.muted),
              ),
            ),
            if (items != null && items.isEmpty)
              AppCard(
                child: EmptyState(
                  icon: Icons.fitness_center,
                  title: l10n.ai.noExercises,
                  message: l10n.ai.noExercisesHint,
                ),
              ),
            if (unknown > 0)
              InfoNote(
                icon: Icons.help_outline,
                color: c.warning,
                title: unknown == 1 ? l10n.ai.oneToConfirm : l10n.ai.someToConfirm(unknown),
                text: unknown == 1 ? l10n.ai.oneUnknown : l10n.ai.someUnknown,
              ),
            if (items != null && items.isNotEmpty)
              AppCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.ai.whenTrained,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong),
                    ),
                    if (_whenFromText) Text(l10n.ai.whenFromText, style: TextStyle(fontSize: 12, color: c.muted)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        DateNav(
                          date: _day,
                          // Una sesión contada ya pasó: no hay días futuros.
                          onChanged: (d) {
                            if (d.compareTo(todayKey()) <= 0) setState(() => _day = d);
                          },
                        ),
                        OutlinedButton.icon(
                          onPressed: _pickHour,
                          icon: const Icon(Icons.schedule, size: 18),
                          label: Text(switch (_endedAt) {
                            final end? => l10n.ai.finishedAt(clockAt(end)),
                            null => l10n.ai.justFinished,
                          }),
                        ),
                        OutlinedButton.icon(
                          onPressed: _pickLength,
                          icon: const Icon(Icons.timer_outlined, size: 18),
                          label: Text(_length == null ? l10n.ai.lastedAbout(formatDuration(estimatedMinutes(items))) : l10n.ai.lasted(formatDuration(_length!))),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            for (var i = 0; i < (items?.length ?? 0); i++) _ExerciseCard(item: items![i], onPick: () => _pick(i)),
            Text(
              l10n.ai.opensAsWorkout,
              style: TextStyle(fontSize: 11, color: c.faint),
            ),
          ],
        ),
      },
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({required this.item, required this.onPick});

  final ImportedExercise item;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pending = !item.recognized;
    final s = item.source;
    return AppCard(
      padding: const EdgeInsets.all(12),
      borderColor: pending ? c.warning : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(pending ? Icons.help_outline : Icons.check_circle, size: 18, color: pending ? c.warning : c.success),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.exercise?.name ?? (s.name.isEmpty ? s.written : s.name),
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong),
                    ),
                    if (s.written.isNotEmpty) Text(l10n.ai.youWrote(s.written), style: TextStyle(fontSize: 11, color: c.faint)),
                  ],
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: onPick,
                child: Text(pending ? l10n.ai.choose : l10n.common.change),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < s.sets.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: ShapeDecoration(color: c.surface2.withValues(alpha: 0.7), shape: smoothShape(9)),
                  child: Text(
                    '${s.sets[i].warmup ? l10n.strength.warmupLetter : '${i + 1}.'}  ${setLabel(s.sets[i], item.unit)}',
                    style: TextStyle(fontSize: 12, color: c.fg, fontFeatures: tabular),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
