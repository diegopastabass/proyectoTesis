/// Ritmo del día (R24.7): cómo va la comida, qué falta y con qué completarlo. Se ve igual
/// en «Hoy» y en el Diario. No pone nota ni usa rojo: pasarse un día es un dato, no una falta.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../app/today_providers.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/models.dart';
import '../../core/nutrition/pace.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';

String _kcal(num n) => formatNumber(jsRound(n / 10) * 10, maxFractionDigits: 0);

/// Estado en pocas palabras y su ícono.
(String, IconData, Color) paceStyle(PaceStatus status, AppColors c, {required bool today}) {
  final t = l10n.pace;
  return switch (status) {
    PaceStatus.empty => (t.empty, Icons.restaurant_menu, c.muted),
    PaceStatus.behind => (t.behind, Icons.schedule, c.primary),
    PaceStatus.onPace => (t.onPace, Icons.check_circle, c.primary),
    PaceStatus.ahead => (t.ahead, Icons.trending_up, c.primary),
    PaceStatus.inRange => (today ? t.inRangeToday : t.inRange, Icons.verified, c.primary),
    PaceStatus.over => (t.over, Icons.info, c.warning),
    PaceStatus.under => (t.under, Icons.info, c.muted),
    PaceStatus.incomplete => (t.incomplete, Icons.edit_note, c.muted),
  };
}

/// La frase que sigue al estado: lo que queda, lo que sobra o por qué no se evalúa.
String paceDetail(DayPace p, {required bool today}) {
  final t = l10n.pace;
  return switch (p.status) {
    PaceStatus.empty => today ? t.firstMeal : '',
    PaceStatus.behind || PaceStatus.onPace || PaceStatus.ahead => t.left(_kcal(p.leftMin), _kcal(p.leftMax)),
    PaceStatus.inRange => today && p.leftMax >= 50 ? t.canAdd(_kcal(p.leftMax)) : '',
    PaceStatus.over => t.excess(_kcal(p.excess)),
    PaceStatus.under => t.short(_kcal(p.leftMin)),
    PaceStatus.incomplete => t.notJudged,
  };
}

/// El nutriente que falta y con qué completarlo. null si no hay nada que decir.
String? gapText(DayPace p, {required bool today}) {
  final gap = p.gap;
  if (gap == null) return null;
  final t = l10n.pace;
  String grams(double v) => '${formatNumber(v, maxFractionDigits: 0)} g';
  final nutrient = gap.key.label.toLowerCase();
  final missing = today ? t.missing(grams(gap.missing), nutrient) : t.missingOnDay(grams(gap.missing), nutrient);
  final food = gap.food;
  if (food == null) return missing;
  final adds = grams(food.macros[gap.key]);
  return '$missing ${food.kind == EntryKind.recipe ? t.recipeAdds(food.name, adds) : t.foodAdds(grams(food.grams), food.name, adds)}';
}

/// Estado, frase, barra de calorías y lo que falta. `children` va entre la barra y la
/// sugerencia (los nutrientes, distintos en cada pantalla).
class PaceSummary extends ConsumerWidget {
  const PaceSummary({super.key, required this.date, required this.pace, this.child});

  final String date;
  final DayPace pace;
  final Widget? child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final paceHidden = ref.watch(localFlagProvider(UiFlag.paceHidden));
    // El ritmo se mide en calorías: sin verlas quedan los nutrientes y qué falta.
    final hidden = paceHidden || !shown.kcal;
    final today = date == ref.watch(todayProvider);
    final (title, icon, color) = paceStyle(pace.status, c, today: today);
    final detail = paceDetail(pace, today: today);
    final gap = paceHidden ? null : gapText(pace, today: today);
    final split = ref.watch(usualSplitProvider).value;
    final usual = hidden || !today || pace.status == PaceStatus.inRange || pace.status == PaceStatus.over ? null : pace.usual;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!hidden) ...[
        Row(children: [
          Icon(icon, size: 22, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: AnimatedSwitcher(
              duration: Motion.medium,
              layoutBuilder: (current, previous) => Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
              child: Text(
                title,
                key: ValueKey(title),
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong),
              ),
            ),
          ),
        ]),
        if (detail.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(detail, style: TextStyle(fontSize: 14, height: 1.35, color: c.fg)),
        ],
        const SizedBox(height: 12),
      ],
      if (shown.kcal) PaceBar(pace: pace, usual: usual, plain: hidden),
      if (usual != null && usual.high > 0) ...[
        const SizedBox(height: 6),
        Row(children: [
          Container(width: 14, height: 3, decoration: BoxDecoration(color: c.muted, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              (split?.personal ?? false) ? l10n.pace.usualNow(_kcal(usual.low), _kcal(usual.high)) : l10n.pace.commonNow(_kcal(usual.low), _kcal(usual.high)),
              style: TextStyle(fontSize: 12, height: 1.3, color: c.muted),
            ),
          ),
        ]),
      ],
      if (child != null) ...[if (shown.kcal) const SizedBox(height: 14), child!],
      if (gap != null) ...[
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.lightbulb_outline, size: 18, color: c.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(gap, style: TextStyle(fontSize: 13, height: 1.35, color: c.fg))),
        ]),
      ],
    ]);
  }
}

/// Calorías del día sobre su rango: lo comido, la zona buscada y, debajo, lo que se suele
/// llevar a esta hora.
class PaceBar extends StatelessWidget {
  const PaceBar({super.key, required this.pace, this.usual, this.plain = false});

  final DayPace pace;
  final ({double low, double high})? usual;

  /// Sin evaluar: solo lo comido y el rango.
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = pace.range;
    final large = largeText(context);
    final goal = Text(
      l10n.pace.range(_kcal(r.min), _kcal(r.max)),
      textAlign: large ? TextAlign.left : TextAlign.right,
      style: TextStyle(fontSize: 12, color: c.muted, fontFeatures: tabular),
    );
    return Semantics(
      label: l10n.pace.barLabel(_kcal(pace.eaten), _kcal(r.min), _kcal(r.max)),
      excludeSemantics: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text(formatMacro(MacroKey.kcal, pace.eaten), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: c.fgStrong, fontFeatures: tabular)),
          Text(' kcal', style: TextStyle(fontSize: 14, color: c.muted)),
          if (!large) ...[const SizedBox(width: 8), Expanded(child: goal)],
        ]),
        if (large) goal,
        const SizedBox(height: 6),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: pace.eaten),
          duration: Motion.reduced(context) ? Duration.zero : const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (_, eaten, _) => CustomPaint(
            size: Size(double.infinity, usual == null ? 12 : 19),
            painter: _PacePainter(eaten: eaten, total: pace.eaten, range: r, usual: usual, plain: plain, c: c),
          ),
        ),
      ]),
    );
  }
}

class _PacePainter extends CustomPainter {
  _PacePainter({required this.eaten, required this.total, required this.range, required this.usual, required this.plain, required this.c});

  /// Lo que se dibuja (animado) y el valor final, que fija la escala.
  final double eaten;
  final double total;
  final Range range;
  final ({double low, double high})? usual;
  final bool plain;
  final AppColors c;

  static const _h = 12.0;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.max(math.max(range.max * 1.15, total * 1.04), 1.0);
    double x(double v) => size.width * (v / scale).clamp(0.0, 1.0);
    const radius = Radius.circular(_h / 2);
    final track = RRect.fromLTRBR(0, 0, size.width, _h, radius);
    canvas
      ..save()
      ..clipRRect(track)
      ..drawRRect(track, Paint()..color = c.bgHard)
      ..drawRect(Rect.fromLTRB(x(range.min), 0, x(range.max), _h), Paint()..color = c.primary.withValues(alpha: 0.22));
    if (eaten > 0) {
      final inside = math.min(eaten, range.max);
      canvas.drawRRect(RRect.fromLTRBR(0, 0, math.max(_h, x(inside)), _h, radius), Paint()..color = plain ? c.kcal : c.primary);
      // Lo que pasa del rango va en otro tono, sin rojo.
      if (eaten > range.max) canvas.drawRect(Rect.fromLTRB(x(range.max), 0, x(eaten), _h), Paint()..color = plain ? c.kcal : c.warning);
    }
    // Los límites del rango se ven también sobre lo comido.
    final edge = Paint()
      ..color = c.card
      ..strokeWidth = 2;
    for (final v in [range.min, range.max]) {
      canvas.drawLine(Offset(x(v), 0), Offset(x(v), _h), edge);
    }
    canvas.restore();
    if (usual case final u?) {
      canvas.drawRRect(RRect.fromLTRBR(x(u.low), 16, math.max(x(u.low) + 4, x(u.high)), 19, const Radius.circular(1.5)), Paint()..color = c.muted);
    }
  }

  @override
  bool shouldRepaint(_PacePainter old) => old.eaten != eaten || old.total != total || old.range != range || old.usual != usual || old.plain != plain || old.c != c;
}

/// Proteína, carbohidratos, grasa y fibra en poco espacio: lo que se lleva y el mínimo.
class MacroMinis extends StatelessWidget {
  const MacroMinis({super.key, required this.totals, required this.goals});

  final Macros totals;
  final Goals goals;

  static const _keys = [MacroKey.protein, MacroKey.carbs, MacroKey.fat, MacroKey.fiber];

  @override
  Widget build(BuildContext context) {
    final tiles = [for (final k in _keys) _MacroMini(macro: k, value: totals[k], range: goals.range(k))];
    if (largeText(context)) return Column(children: [for (final (i, tile) in tiles.indexed) ...[if (i > 0) const SizedBox(height: 10), tile]]);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (i, tile) in tiles.indexed) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: tile)],
    ]);
  }
}

class _MacroMini extends StatelessWidget {
  const _MacroMini({required this.macro, required this.value, required this.range});

  final MacroKey macro;
  final double value;
  final Range range;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    String grams(double v) => formatNumber(v, maxFractionDigits: 0);
    final part = range.min <= 0 ? 1.0 : (value / range.min).clamp(0.0, 1.0);
    return Semantics(
      label: '${macro.label}: ${grams(value)} / ${grams(range.min)} g',
      excludeSemantics: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(macro.label, maxLines: 1, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: c.macro(macro))),
        ),
        const SizedBox(height: 1),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: grams(value), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.fgStrong)),
              TextSpan(text: '/${grams(range.min)} g', style: TextStyle(fontSize: 11.5, color: c.muted)),
            ]),
            maxLines: 1,
            style: const TextStyle(fontFeatures: tabular),
          ),
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(value: part, minHeight: 5, backgroundColor: c.bgHard, color: c.macro(macro)),
        ),
      ]),
    );
  }
}

/// Los siete días de la semana: cuáles quedaron en su rango. Los que quedaron fuera o a
/// medio anotar no se señalan.
class WeekInRange extends ConsumerWidget {
  const WeekInRange({super.key, required this.date});

  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final week = ref.watch(weekPaceProvider(date));
    final inRange = week.where((s) => s == PaceStatus.inRange).length;
    return Semantics(
      label: l10n.pace.daysInRange(inRange),
      excludeSemantics: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          for (final (i, status) in week.indexed)
            Expanded(
              child: Column(children: [
                Text(l10n.format.weekdayInitials[i], style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.muted)),
                const SizedBox(height: 4),
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: status == PaceStatus.inRange ? c.primary : null,
                    border: status == PaceStatus.inRange ? null : Border.all(color: status == null || status == PaceStatus.empty ? c.border : c.borderStrong, width: 1.5),
                  ),
                  child: switch (status) {
                    PaceStatus.inRange => Icon(Icons.check, size: 16, color: c.onPrimary),
                    null || PaceStatus.empty => null,
                    _ => Center(child: Container(width: 6, height: 6, decoration: BoxDecoration(color: c.borderStrong, shape: BoxShape.circle))),
                  },
                ),
              ]),
            ),
        ]),
        const SizedBox(height: 8),
        Text(l10n.pace.daysInRange(inRange), textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.muted)),
      ]),
    );
  }
}
