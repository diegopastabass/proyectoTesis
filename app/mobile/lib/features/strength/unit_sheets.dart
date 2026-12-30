/// Hojas de unidades de peso: cambiar kg/lb en un ejercicio, calcular discos y
/// revisar al terminar los ejercicios que parecen anotados en la otra unidad.
library;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../core/common/units.dart';
import '../../core/strength/gyms.dart';
import '../../core/strength/unit_check.dart';
import '../../core/strength/weights.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'set_options.dart';

/// Equipos que se cargan con discos en una barra.
bool usesPlates(String? equipment) => equipment == 'barbell' || equipment == 'e-z curl bar';

/// Pregunta qué hacer con los pesos ya escritos al cambiar de unidad.
/// true = convertirlos; false = mantener los números; null = cancelar.
Future<bool?> askUnitSwitch(BuildContext context, {required WeightUnit to}) {
  final c = context.colors;
  return compactSheet<bool>(context, title: l10n.strength.logInUnits(to.plural), children: (sheet) => [
    Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Text(l10n.strength.alreadyTyped, style: TextStyle(fontSize: 13, color: c.muted, height: 1.3)),
    ),
    ListTile(
      leading: Icon(Icons.pin_outlined, color: c.primary),
      title: Text(l10n.strength.keepNumbers),
      subtitle: Text(l10n.strength.keepNumbersHint(to.plural), style: TextStyle(fontSize: 12, color: c.muted)),
      onTap: () => Navigator.pop(sheet, false),
    ),
    ListTile(
      leading: Icon(Icons.swap_horiz, color: c.primary),
      title: Text(l10n.strength.convertThem),
      subtitle: Text(l10n.strength.convertHint, style: TextStyle(fontSize: 12, color: c.muted)),
      onTap: () => Navigator.pop(sheet, true),
    ),
  ]);
}

/// Revisión al terminar: los ejercicios que parecen anotados en la otra unidad, con una
/// casilla cada uno. `selected` son los que se corrigen.
class UnitReview extends StatelessWidget {
  const UnitReview({super.key, required this.suspicions, required this.selected, required this.nameOf, required this.onChanged});

  final List<UnitSuspicion> suspicions;
  final Set<String> selected;
  final String Function(String exerciseId) nameOf;
  final void Function(String exerciseKey, {required bool fix}) onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l10n.strength.checkUnits, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
      const SizedBox(height: 2),
      Text(suspicions.length == 1 ? l10n.strength.checkUnitsOne : l10n.strength.checkUnitsMany, style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.3)),
      for (final s in suspicions)
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: selected.contains(s.exerciseKey),
          onChanged: (v) => onChanged(s.exerciseKey, fix: v == true),
          title: Text(nameOf(s.exerciseId), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
          subtitle: Text(
            l10n.strength.checkUnitDetail(plainNumber(round1(s.typical)), s.entered.symbol, formatWeight(s.referenceKg, s.entered), s.likely.plural, formatWeight(s.correctedKg, s.likely), formatWeight(s.correctedKg, s.entered)),
            style: TextStyle(fontSize: 12, color: c.muted, height: 1.3),
          ),
        ),
    ]);
  }
}

/// Calculadora de discos: qué poner a cada lado de la barra para llegar a un peso. Usa las
/// barras y los discos del gimnasio elegido (R22.13).
Future<void> showPlateCalculator(BuildContext context, {required WeightUnit unit, double? initial, Gym? gym}) =>
    compactSheet<void>(context, title: l10n.strength.platesPerSide, children: (sheet) => [_PlateCalculator(unit: unit, initial: initial, gym: gym)]);

class _PlateCalculator extends StatefulWidget {
  const _PlateCalculator({required this.unit, this.initial, this.gym});

  final WeightUnit unit;
  final double? initial;
  final Gym? gym;

  @override
  State<_PlateCalculator> createState() => _PlateCalculatorState();
}

class _PlateCalculatorState extends State<_PlateCalculator> {
  late WeightUnit _unit = widget.unit;
  late double _bar = _bars.first;
  late final _total = TextEditingController(text: widget.initial == null || widget.initial! <= 0 ? '' : plainNumber(widget.initial!));

  /// Los discos del gimnasio solo sirven en su unidad.
  Gym? get _gym => widget.gym?.unit == _unit ? widget.gym : null;

  List<double> get _bars => _gym?.bars ?? standardBars[_unit]!;

  List<double> get _plates => _gym?.plates ?? standardPlates[_unit]!;

  @override
  void dispose() {
    _total.dispose();
    super.dispose();
  }

  void _setUnit(WeightUnit u) {
    final v = parseNum(_total.text);
    setState(() {
      if (v != null) _total.text = plainNumber(round1(convertWeight(v, _unit, u)));
      _unit = u;
      _bar = _bars.first;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final total = parseNum(_total.text);
    final load = total == null ? null : platesFor(total, _unit, bar: _bar, plates: _plates);
    final sym = _unit.symbol;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 8 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SideBySide(
          NumberField(controller: _total, label: l10n.strength.totalWeight(sym), hint: _unit == WeightUnit.kg ? '60' : '135', onChanged: (_) => setState(() {})),
          AppSegmented<WeightUnit>(
            value: _unit,
            segments: const {WeightUnit.kg: Text('kg'), WeightUnit.lb: Text('lb')},
            onChanged: _setUnit,
          ),
        ),
        const SizedBox(height: 12),
        Text(l10n.strength.bar, style: TextStyle(fontSize: 12, color: c.muted)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: [
          for (final b in _bars) ChoiceChip(label: Text('${plainNumber(b)} $sym'), selected: b == _bar, onSelected: (_) => setState(() => _bar = b)),
        ]),
        const SizedBox(height: 16),
        if (load == null)
          Text(l10n.strength.enterTotal, style: TextStyle(fontSize: 13, color: c.faint))
        else if (total! < _bar)
          Text(l10n.strength.belowBar(plainNumber(_bar), sym), style: TextStyle(fontSize: 13, color: c.warning))
        else ...[
          Text(platesLabel(load.perSide), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: c.fgStrong)),
          const SizedBox(height: 4),
          Text(
            load.exact
                ? l10n.strength.eachSide(plainNumber(load.loaded), sym, formatWeight(toKg(load.loaded, _unit), _unit.other))
                : l10n.strength.notExact(plainNumber(load.loaded), sym, plainNumber(load.missing), sym),
            style: TextStyle(fontSize: 12, color: load.exact ? c.muted : c.warning, height: 1.3),
          ),
          const SizedBox(height: 12),
          _PlatesBar(perSide: load.perSide, biggest: _plates.first),
        ],
        const SizedBox(height: 4),
        Text(
          _gym != null ? l10n.gym.platesOf(_gym!.name) : (widget.gym != null ? l10n.gym.platesOtherUnit(widget.gym!.name) : l10n.gym.platesStandard),
          style: TextStyle(fontSize: 11, height: 1.3, color: c.faint),
        ),
      ]),
    );
  }
}

/// Dibujo simple de un lado de la barra: discos más altos cuanto más pesan.
class _PlatesBar extends StatelessWidget {
  const _PlatesBar({required this.perSide, required this.biggest});

  final List<double> perSide;
  final double biggest;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ExcludeSemantics(
      child: SizedBox(
        height: 90,
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Container(width: 40, height: 8, decoration: BoxDecoration(color: c.faint, borderRadius: BorderRadius.circular(2))),
          for (final p in perSide)
            Container(
              margin: const EdgeInsets.only(left: 2),
              width: 16,
              height: 28 + 60 * (p / biggest).clamp(0, 1),
              decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.35 + 0.65 * (p / biggest).clamp(0, 1)), borderRadius: BorderRadius.circular(3)),
              alignment: Alignment.center,
              child: RotatedBox(quarterTurns: 3, child: Text(plainNumber(p), textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: c.onPrimary))),
            ),
          Expanded(child: Container(height: 8, color: c.faint.withValues(alpha: 0.5))),
        ]),
      ),
    );
  }
}
