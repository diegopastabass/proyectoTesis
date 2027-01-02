import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/pages.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/normalize.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/barcode.dart';
import '../../core/nutrition/macros.dart';
import '../../core/nutrition/models.dart';
import '../../core/nutrition/open_food_facts.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'barcode_scanner_page.dart';
import '../../data/ai/ai_service.dart';
import '../../l10n/l10n.dart';
import '../ai/photo_picker.dart';

/// Abre el formulario de alimento a pantalla completa. Devuelve el alimento guardado.
Future<Food?> openFoodForm(BuildContext context, {Food? food, String initialName = '', String initialBarcode = '', bool autoLookup = false, OffDraft? draft}) {
  return Navigator.of(context, rootNavigator: true).push(AppPageRoute<Food>(
    FoodFormPage(food: food, initialName: initialName, initialBarcode: draft?.barcode ?? initialBarcode, autoLookup: autoLookup, draft: draft),
    fullScreen: true,
  ));
}

/// Medidas que la lista en lenguaje natural sabe interpretar, con el nombre con que se
/// guardan. "ml" guarda la densidad.
const _measures = ['unidad', 'pequeño', 'mediano', 'grande', 'taza', 'vaso', 'cda', 'cdta', 'rebanada', 'lata', 'scoop', 'porción', 'ml'];

/// Tolerancia para avisar que las kcal no calzan con los macros.
const _kcalTolerance = 0.2;

sealed class _Lookup {
  const _Lookup();
}

class _Idle extends _Lookup {
  const _Idle();
}

class _Loading extends _Lookup {
  const _Loading();
}

class _NotFound extends _Lookup {
  const _NotFound();
}

class _Found extends _Lookup {
  const _Found(this.url);

  final String url;
}

class _Failed extends _Lookup {
  const _Failed(this.message);

  final String message;
}

class _Row {
  _Row(this.name, String grams) : grams = TextEditingController(text: grams);

  final String name;
  final TextEditingController grams;
}

bool _sameName(String a, String b) => normalize(a) == normalize(b);

class FoodFormPage extends ConsumerStatefulWidget {
  const FoodFormPage({super.key, this.food, this.initialName = '', this.initialBarcode = '', this.autoLookup = false, this.draft});

  final Food? food;
  final String initialName;
  final String initialBarcode;

  /// Busca el código inicial en Open Food Facts al abrir.
  final bool autoLookup;

  /// Producto elegido en la búsqueda de Open Food Facts: llega con sus datos.
  final OffDraft? draft;

  @override
  ConsumerState<FoodFormPage> createState() => _FoodFormPageState();
}

class _FoodFormPageState extends ConsumerState<FoodFormPage> {
  late final _barcode = TextEditingController(text: widget.food?.barcode ?? widget.initialBarcode);
  late final _name = TextEditingController(text: widget.food?.name ?? capitalize(widget.initialName));
  late final _brand = TextEditingController(text: widget.food?.brand ?? '');
  late final _aliases = TextEditingController(text: widget.food?.aliases.join(', ') ?? '');
  late final Map<MacroKey, TextEditingController> _macros = {
    for (final k in MacroKey.values)
      k: TextEditingController(text: widget.food == null || (k == MacroKey.fiber && widget.food!.fiberMissing) ? '' : plainNumber(widget.food!.per100g[k])),
  };
  late final List<_Row> _rows = () {
    final f = widget.food;
    if (f == null) return [_Row('unidad', '')];
    return [
      for (final p in f.portions) _Row(p.name, plainNumber(p.grams)),
      if (f.density != null) _Row('ml', plainNumber(f.density!)),
    ];
  }();
  _Lookup _lookup = const _Idle();
  FoodSource? _offSource;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.draft case final draft?) {
      _applyDraft(draft);
      _lookup = _Found(draft.url);
    } else if (widget.autoLookup && widget.initialBarcode.isNotEmpty) {
      _searchOff(normalizeBarcode(widget.initialBarcode));
    }
  }

  @override
  void dispose() {
    for (final c in [_barcode, _name, _brand, _aliases, ..._macros.values, ..._rows.map((r) => r.grams)]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _num(MacroKey k) => parseNum(_macros[k]!.text);

  /// Completa solo los campos vacíos, para no pisar lo que el usuario ya escribió.
  void _applyDraft(OffDraft draft) {
    if (draft.name.isNotEmpty && _name.text.trim().isEmpty) _name.text = draft.name;
    if (draft.brand != null && _brand.text.trim().isEmpty) _brand.text = draft.brand!;
    final per100g = draft.per100g;
    if (per100g != null) {
      for (final k in MacroKey.values) {
        if (k == MacroKey.fiber && draft.fiberMissing) continue;
        if (_macros[k]!.text.trim().isEmpty) _macros[k]!.text = plainNumber(per100g[k]);
      }
    }
    if (draft.servingGrams != null && !_rows.any((r) => _sameName(r.name, 'porción'))) {
      _rows.removeWhere((r) => r.name == 'unidad' && r.grams.text.trim().isEmpty);
      _rows.add(_Row('porción', plainNumber(draft.servingGrams!)));
    }
    _offSource = FoodSource(type: FoodSourceType.off, ref: draft.barcode, license: 'ODbL');
  }

  /// Lectura de la etiqueta con el asistente: null = sin leer; '' = leyendo.
  String? _labelStatus;
  bool _labelError = false;

  /// Completa los campos vacíos con la tabla nutricional leída por el asistente.
  Future<void> _readLabel() async {
    final photo = await ref.read(photoSourceProvider)(context, title: l10n.nutrition.labelPhoto);
    if (photo == null || !mounted) return;
    setState(() {
      _labelStatus = '';
      _labelError = false;
    });
    try {
      final label = await ref.read(aiServiceProvider).labelFromPhoto(photo);
      if (!mounted) return;
      setState(() {
        if (!label.readable) {
          _labelStatus = l10n.nutrition.labelUnreadable;
          _labelError = true;
          return;
        }
        if (label.name != null && _name.text.trim().isEmpty) _name.text = label.name!;
        if (label.brand != null && _brand.text.trim().isEmpty) _brand.text = label.brand!;
        for (final k in MacroKey.values) {
          if (k == MacroKey.fiber && label.fiberMissing) continue;
          if (_macros[k]!.text.trim().isEmpty) _macros[k]!.text = plainNumber(round1(label.per100g![k]));
        }
        if (label.servingGrams != null && !_rows.any((r) => _sameName(r.name, 'porción'))) {
          _rows.removeWhere((r) => r.name == 'unidad' && r.grams.text.trim().isEmpty);
          _rows.add(_Row('porción', plainNumber(label.servingGrams!)));
        }
        _labelStatus = l10n.nutrition.labelRead;
      });
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _labelStatus = e is AiException ? e.message : l10n.nutrition.labelFailed;
          _labelError = true;
        });
      }
    }
  }

  Future<void> _searchOff(String code) async {
    setState(() => _lookup = const _Loading());
    try {
      final draft = await ref.read(lookupProvider).lookupBarcode(code);
      if (!mounted) return;
      setState(() {
        if (draft == null) {
          _lookup = const _NotFound();
        } else {
          _applyDraft(draft);
          _lookup = _Found(draft.url);
        }
      });
    } on Object catch (e) {
      if (mounted) setState(() => _lookup = _Failed(errorMessage(e)));
    }
  }

  Future<void> _scan() async {
    final code = await scanBarcode(context);
    if (code == null || !mounted) return;
    setState(() => _barcode.text = code);
    // Si el formulario aún está vacío, se intenta completar con Open Food Facts.
    if (_name.text.trim().isEmpty || MacroKey.values.every((k) => _macros[k]!.text.trim().isEmpty)) {
      await _searchOff(code);
    } else {
      setState(() => _lookup = const _Idle());
    }
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    final code = normalizeBarcode(_barcode.text);
    if (_barcode.text.trim().isNotEmpty && !isValidGtin(code)) {
      setState(() => _error = l10n.nutrition.badBarcode);
      return;
    }
    final p = _num(MacroKey.protein);
    final cb = _num(MacroKey.carbs);
    final f = _num(MacroKey.fat);
    final fiberMissing = _macros[MacroKey.fiber]!.text.trim().isEmpty;
    final values = <MacroKey, double>{};
    for (final k in MacroKey.values) {
      var v = _num(k);
      if (k == MacroKey.kcal && v == null && p != null && cb != null && f != null) v = estimateKcal(p, cb, f).toDouble();
      if (k == MacroKey.fiber && fiberMissing) v = 0;
      if (v == null || v < 0) {
        setState(() => _error = l10n.nutrition.checkValue(k.label.toLowerCase()));
        return;
      }
      values[k] = v;
    }
    if (values[MacroKey.protein]! + values[MacroKey.carbs]! + values[MacroKey.fat]! > 100) {
      setState(() => _error = l10n.nutrition.macrosOver100);
      return;
    }
    final ml = _rows.where((r) => r.name == 'ml').firstOrNull;
    final density = ml == null ? null : parseNum(ml.grams.text);
    final input = FoodInput(
      name: _name.text.trim(),
      brand: _brand.text.trim().isEmpty ? null : _brand.text.trim(),
      barcode: _barcode.text.trim().isEmpty ? null : code,
      aliases: _aliases.text.split(',').map((a) => a.trim()).where((a) => a.isNotEmpty).toList(),
      per100g: Macros.generate((k) => values[k]!),
      portions: [
        for (final r in _rows)
          if (r.name != 'ml' && (parseNum(r.grams.text) ?? 0) > 0) Portion(name: r.name.trim(), grams: parseNum(r.grams.text)!),
      ],
      density: density != null && density > 0 ? density : null,
      fiberMissing: fiberMissing,
    );
    setState(() => _saving = true);
    try {
      final actions = ref.read(nutritionActionsProvider);
      final saved = widget.food != null
          ? await actions.updateFood(widget.food!, input)
          : await actions.createFood(input, source: _offSource ?? FoodSource.userSource);
      if (!mounted) return;
      showToast(context, widget.food != null ? l10n.nutrition.foodUpdated : l10n.nutrition.foodCreated);
      Navigator.pop(context, saved);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _error = errorMessage(e);
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final foods = ref.watch(foodsProvider).value ?? const <Food>[];
    final code = normalizeBarcode(_barcode.text);
    final codeValid = isValidGtin(code);
    final duplicate = codeValid ? foods.where((x) => x.barcode == code && x.id != widget.food?.id).firstOrNull : null;
    final p = _num(MacroKey.protein);
    final cb = _num(MacroKey.carbs);
    final f = _num(MacroKey.fat);
    final canEstimate = p != null && cb != null && f != null;
    final estimated = canEstimate ? estimateKcal(p, cb, f) : null;
    final k = _num(MacroKey.kcal);
    final kcalMismatch = k != null && estimated != null && estimated > 0 && (k - estimated).abs() > (estimated * _kcalTolerance).clamp(25, double.infinity);
    final available = _measures.where((m) => !_rows.any((r) => _sameName(r.name, m))).toList();
    final small = TextStyle(fontSize: 11, color: c.faint, height: 1.4);

    return Scaffold(
      appBar: AppBar(
        title: BarTitle(widget.food != null ? l10n.nutrition.editFood : l10n.nutrition.newFood),
        actions: [
          TextButton(onPressed: _saving || _name.text.trim().isEmpty ? null : _submit, child: Text(l10n.common.save)),
          const SizedBox(width: 8),
        ],
      ),
      body: PageBody(children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l10n.nutrition.barcodeOptional, style: TextStyle(fontSize: 12, color: c.muted)),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _barcode,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() => _lookup = const _Idle()),
                decoration: InputDecoration(hintText: l10n.nutrition.scanOrType),
              ),
            ),
            const SizedBox(width: 6),
            IconButton.filledTonal(tooltip: l10n.nutrition.scanWithCamera, onPressed: _scan, icon: const Icon(Icons.qr_code_scanner)),
            if (ref.watch(aiServiceProvider).mode != AiMode.off)
              IconButton.filledTonal(
                tooltip: l10n.nutrition.readLabelPhoto,
                onPressed: _labelStatus == '' ? null : _readLabel,
                icon: const Icon(Icons.document_scanner_outlined),
              ),
            IconButton.filledTonal(
              tooltip: l10n.nutrition.searchOff,
              onPressed: codeValid && _lookup is! _Loading ? () => _searchOff(code) : null,
              icon: const Icon(Icons.travel_explore),
            ),
          ]),
          const SizedBox(height: 4),
          switch (_lookup) {
            _Loading() => Text(l10n.nutrition.searchingOff, style: TextStyle(fontSize: 11, color: c.muted)),
            _Found(:final url) => Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                Icon(Icons.check_circle, size: 14, color: c.success),
                const SizedBox(width: 4),
                Text(l10n.nutrition.offLoaded, style: TextStyle(fontSize: 11, color: c.muted)),
                Semantics(
                  container: true,
                  link: true,
                  child: GestureDetector(
                    onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                    child: Text(l10n.nutrition.seePage, style: TextStyle(fontSize: 11, color: c.primary, decoration: TextDecoration.underline)),
                  ),
                ),
              ]),
            _NotFound() => Text(l10n.nutrition.notInOff, style: TextStyle(fontSize: 11, color: c.muted)),
            _Failed(:final message) => Text(message, style: TextStyle(fontSize: 11, color: c.danger)),
            _Idle() => const SizedBox.shrink(),
          },
          if (duplicate != null)
            Text(l10n.nutrition.duplicateBarcode(duplicate.name), style: TextStyle(fontSize: 11, color: c.warning)),
        ]),
        TextField(
          controller: _name,
          autofocus: !widget.autoLookup && widget.food == null,
          maxLength: 120,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: l10n.common.name, counterText: ''),
        ),
        () {
          final brand = TextField(controller: _brand, decoration: InputDecoration(labelText: l10n.nutrition.brandOptional));
          final names = TextField(
            controller: _aliases,
            decoration: InputDecoration(labelText: l10n.common.otherNames, hintText: l10n.nutrition.aliasExample, helperText: l10n.common.commaSeparated, helperMaxLines: 3),
          );
          return largeText(context)
              ? Column(children: [brand, const SizedBox(height: 8), names])
              : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: brand), const SizedBox(width: 8), Expanded(child: names)]);
        }(),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(l10n.nutrition.per100, style: TextStyle(fontSize: 12, color: c.muted))),
            TextButton.icon(
              onPressed: canEstimate ? () => setState(() => _macros[MacroKey.kcal]!.text = '$estimated') : null,
              icon: const Icon(Icons.calculate_outlined, size: 18),
              label: Text(l10n.nutrition.kcalFromMacros, style: const TextStyle(fontSize: 12)),
            ),
          ]),
          if (_labelStatus != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                _labelStatus!.isEmpty ? l10n.nutrition.readingLabel : _labelStatus!,
                style: TextStyle(fontSize: 11, color: _labelError ? c.danger : c.muted),
              ),
            ),
          Row(children: [
            for (final key in MacroKey.values) ...[
              if (key != MacroKey.kcal) const SizedBox(width: 6),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(key == MacroKey.kcal ? 'kcal' : '${key.short} g', style: TextStyle(fontSize: 11, color: c.macro(key))),
                  const SizedBox(height: 2),
                  NumberField(
                    controller: _macros[key],
                    spoken: '${key.label} (${key.unit})',
                    textAlign: TextAlign.center,
                    dense: true,
                    hint: switch (key) {
                      MacroKey.kcal when estimated != null => '$estimated',
                      MacroKey.fiber => '–',
                      _ => '0',
                    },
                    onChanged: (_) => setState(() {}),
                  ),
                ]),
              ),
            ],
          ]),
          if (kcalMismatch) ...[
            const SizedBox(height: 6),
            Text(l10n.nutrition.kcalMismatch(estimated),
                style: TextStyle(fontSize: 11, color: c.warning, height: 1.4)),
          ],
          const SizedBox(height: 6),
          Text(l10n.nutrition.fiberHint,
              style: small),
        ]),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.nutrition.portionsOptional, style: TextStyle(fontSize: 12, color: c.muted)),
          const SizedBox(height: 4),
          Text(
            l10n.nutrition.portionsHint,
            style: small,
          ),
          const SizedBox(height: 8),
          for (final row in _rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                SizedBox(width: 110, child: Text('1 ${l10n.terms.portion(row.name)}', style: TextStyle(fontSize: 14, color: c.fg))),
                Text('=', style: TextStyle(color: c.faint)),
                const SizedBox(width: 8),
                NumberField(controller: row.grams, width: 90, spoken: l10n.common.gramsOf('1 ${l10n.terms.portion(row.name)}'), hint: row.name == 'ml' ? '1' : '0', dense: true),
                const SizedBox(width: 6),
                Text('g', style: TextStyle(fontSize: 12, color: c.faint)),
                const Spacer(),
                IconButton(
                  tooltip: l10n.nutrition.removePortion(l10n.terms.portion(row.name)),
                  onPressed: () => setState(() {
                    _rows.remove(row);
                    row.grams.dispose();
                  }),
                  icon: Icon(Icons.delete_outline, color: c.danger, size: 20),
                ),
              ]),
            ),
          if (available.isNotEmpty)
            Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(l10n.nutrition.addPortion, style: small),
              for (final m in available)
                Tooltip(
                  message: l10n.nutrition.measureHint(m),
                  child: ActionChip(
                    avatar: const Icon(Icons.add, size: 14),
                    label: Text(l10n.terms.portion(m)),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => _rows.add(_Row(m, ''))),
                  ),
                ),
            ]),
        ]),
        if (_error != null) Text(_error!, style: TextStyle(fontSize: 12, color: c.danger)),
        FilledButton.icon(
          onPressed: _saving || _name.text.trim().isEmpty ? null : _submit,
          icon: const Icon(Icons.check),
          label: Text(l10n.nutrition.saveFood),
        ),
      ]),
    );
  }
}
