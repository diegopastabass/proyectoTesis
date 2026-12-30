import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/privacy.dart';
import '../app/theme.dart';
import '../core/common/date.dart';
import '../core/nutrition/models.dart';
import '../l10n/l10n.dart';
import 'format.dart';
import 'widgets.dart';

/// Los nutrientes que se muestran: sin las calorías si la persona las ocultó.
List<MacroKey> get shownMacros => [for (final k in MacroKey.values) if (shown.kcal || k != MacroKey.kcal) k];

/// La cifra que resume una comida: sus calorías o, si están ocultas, su proteína.
String mealFigure(Macros m) =>
    shown.kcal ? '${formatMacro(MacroKey.kcal, m.kcal)} kcal' : l10n.tracking.proteinFigure(formatMacro(MacroKey.protein, m.protein));

/// "520 kcal · P 30 · C 60 · G 12 · Fib 4" con el color de cada macro.
class MacroInline extends StatelessWidget {
  const MacroInline(this.macros, {super.key, this.fontSize = 12, this.bold = false, this.fiberMissing = false});

  final Macros macros;

  /// No se sabe la fibra: se muestra un guion en vez de 0.
  final bool fiberMissing;
  final double fontSize;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final spans = <InlineSpan>[];
    for (final k in shownMacros) {
      if (spans.isNotEmpty) spans.add(TextSpan(text: '  ', style: TextStyle(color: c.faint)));
      if (k == MacroKey.fiber && fiberMissing) {
        spans.add(TextSpan(text: '${k.short} –', semanticsLabel: l10n.common.noFiberData, style: TextStyle(color: c.macro(k))));
        continue;
      }
      final value = formatMacro(k, macros[k]);
      spans.add(TextSpan(
        text: k == MacroKey.kcal ? '$value kcal' : '${k.short} $value',
        style: TextStyle(color: c.macro(k)),
      ));
    }
    return Text.rich(
      TextSpan(children: spans),
      style: TextStyle(fontSize: fontSize, fontFeatures: tabular, fontWeight: bold ? FontWeight.w600 : null),
    );
  }
}

/// Barra con la zona objetivo marcada y el consumo actual.
class MacroBar extends StatelessWidget {
  const MacroBar({super.key, required this.macro, required this.value, required this.range});

  final MacroKey macro;
  final double value;
  final Range range;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final scale = math.max(math.max(range.max * 1.25, value), 1.0);
    double pct(double n) => math.min(1, n / scale);
    final inRange = value >= range.min && value <= range.max;
    final color = c.macro(macro);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(macro.label, maxLines: 1, style: TextStyle(fontSize: 12, color: c.muted)),
        const SizedBox(width: 6),
        // El nombre siempre se lee completo; las cifras se achican si no caben.
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: formatMacro(macro, value), style: TextStyle(fontWeight: FontWeight.w600, color: inRange ? c.fgStrong : color)),
                  TextSpan(text: ' / ${formatMacro(macro, range.min)}–${formatMacro(macro, range.max)} ${macro.unit}', style: TextStyle(color: c.faint)),
                ]),
                style: const TextStyle(fontSize: 12, fontFeatures: tabular),
              ),
            ),
          ),
        ),
      ]),
      const SizedBox(height: 4),
      Semantics(
        label: l10n.common.macroStatus(macro.label, formatMacro(macro, value), formatMacro(macro, range.min), formatMacro(macro, range.max), macro.unit),
        child: SizedBox(
          height: 8,
          child: LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth;
            return Stack(children: [
              Container(decoration: BoxDecoration(color: c.bgHard, borderRadius: BorderRadius.circular(4))),
              Positioned(
                left: w * pct(range.min),
                width: math.max(0, w * (pct(range.max) - pct(range.min))),
                top: 0,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: c.primarySoft,
                    border: Border.all(color: c.primary.withValues(alpha: 0.4)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: pct(value)),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (context, t, _) => Container(
                  width: w * t,
                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
                ),
              ),
            ]);
          }),
        ),
      ),
    ]);
  }
}

/// Selector de día: ‹ Hoy · lun, 27 oct › [ir a hoy]
class DateNav extends StatelessWidget {
  const DateNav({super.key, required this.date, required this.onChanged, this.past = false});

  final String date;
  final ValueChanged<String> onChanged;

  /// Solo días pasados u hoy: una medida o una foto no se anotan en el futuro.
  final bool past;

  @override
  Widget build(BuildContext context) {
    final today = todayKey();
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(
        visualDensity: VisualDensity.compact,
        onPressed: () => onChanged(addDays(date, -1)),
        icon: const Icon(Icons.chevron_left),
        tooltip: l10n.common.previousDay,
      ),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(capitalize(dateLabel(date, today)),
              maxLines: 1, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: context.colors.fgStrong)),
        ),
      ),
      IconButton(
        visualDensity: VisualDensity.compact,
        onPressed: past && date.compareTo(today) >= 0 ? null : () => onChanged(addDays(date, 1)),
        icon: const Icon(Icons.chevron_right),
        tooltip: l10n.common.nextDay,
      ),
      if (date != today)
        IconButton.filledTonal(
          visualDensity: VisualDensity.compact,
          onPressed: () => onChanged(today),
          icon: const Icon(Icons.today, size: 18),
          tooltip: l10n.common.goToToday,
        ),
    ]);
  }
}
