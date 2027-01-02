import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/meal_providers.dart';
import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/goals.dart';
import '../../core/nutrition/models.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/macros.dart';
import '../../ui/widgets.dart';

/// Rango diario de cada nutriente: contra ellos se mide el ritmo del día. Primero las metas
/// sugeridas, con su motivo; el ajuste a mano queda plegado (R24.9).
class GoalsPage extends ConsumerWidget {
  const GoalsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncView(ref.watch(goalsProvider), builder: (goals) {
      final suggested = ref.watch(suggestedGoalsProvider);
      final same = suggested != null && sameRanges(suggested.goals, goals);
      return PageBody(gap: 12, children: [
        SectionTitle(l10n.nutrition.dailyGoals),
        if (!same) _Suggested(current: goals),
        _RangesCard(
          title: l10n.meals.yourGoals,
          goals: goals,
          footer: same ? _Why(tdee: suggested.tdee, goal: l10n.body.goalVerb(suggested.goal), check: true) : null,
        ),
        _GoalsEditor(key: ValueKey(goals.toMap().toString()), goals: goals),
        Text(l10n.nutrition.goalsHint, style: TextStyle(fontSize: 12.5, color: context.colors.muted, height: 1.45)),
      ]);
    });
  }
}

/// Las mismas metas en los cinco nutrientes.
bool sameRanges(Goals a, Goals b) => MacroKey.values.every((k) => a.range(k) == b.range(k));

/// Las metas de una persona en filas: nombre a la izquierda, rango a la derecha.
class _RangesCard extends StatelessWidget {
  const _RangesCard({required this.title, required this.goals, this.footer});

  final String title;
  final Goals goals;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    String n(double v) => formatNumber(v, maxFractionDigits: 0);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
        const SizedBox(height: 6),
        for (final k in shownMacros)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: c.macro(k), shape: BoxShape.circle)),
              const SizedBox(width: 10),
              Expanded(
                child: SideBySide(
                  Text(k.label, style: TextStyle(fontSize: 14.5, color: c.fg)),
                  Text(
                    '${n(goals.range(k).min)}–${n(goals.range(k).max)} ${k.unit}',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.fgStrong, fontFeatures: tabular),
                  ),
                  gap: 8,
                ),
              ),
            ]),
          ),
        if (footer != null) ...[const SizedBox(height: 8), footer!],
      ]),
    );
  }
}

/// De dónde salen las metas sugeridas.
class _Why extends StatelessWidget {
  const _Why({required this.tdee, required this.goal, this.check = false});

  final int tdee;
  final String goal;

  /// Son las que ya se usan.
  final bool check;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TapArea(
      onTap: () => context.push('/perfil'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(check ? Icons.check_circle : Icons.calculate_outlined, size: 18, color: c.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              [if (check) l10n.meals.usingSuggested, shown.kcal ? l10n.meals.suggestedWhy(formatNumber(tdee, maxFractionDigits: 0), goal) : l10n.tracking.proposalWhy(goal)].join(' '),
              style: TextStyle(fontSize: 13, height: 1.35, color: c.muted),
            ),
          ),
          Icon(Icons.chevron_right, size: 18, color: c.faint),
        ]),
      ),
    );
  }
}

class _Suggested extends ConsumerStatefulWidget {
  const _Suggested({required this.current});

  final Goals current;

  @override
  ConsumerState<_Suggested> createState() => _SuggestedState();
}

class _SuggestedState extends ConsumerState<_Suggested> {
  bool _saving = false;

  Future<void> _use(Goals goals) async {
    final previous = widget.current;
    final actions = ref.read(nutritionActionsProvider);
    setState(() => _saving = true);
    final ok = await runGuarded(context, () => actions.saveGoals(goals));
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) showUndo(context, l10n.nutrition.goalsSaved, () => actions.saveGoals(previous).ignore(), icon: Icons.check_circle_outline);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.meals;
    final s = ref.watch(suggestedGoalsProvider);
    if (s == null) {
      return AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(t.suggested, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
          const SizedBox(height: 4),
          Text(t.needProfile, style: TextStyle(fontSize: 14, height: 1.35, color: c.fg)),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => context.push('/perfil'), child: Text(t.completeProfile)),
        ]),
      );
    }
    return _RangesCard(
      title: t.suggested,
      goals: s.goals,
      footer: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Why(tdee: s.tdee, goal: l10n.body.goalVerb(s.goal)),
        const SizedBox(height: 8),
        FilledButton(onPressed: _saving ? null : () => _use(s.goals), child: Text(t.useSuggested)),
      ]),
    );
  }
}

class _Draft {
  _Draft(Range r)
      : min = TextEditingController(text: plainNumber(r.min)),
        max = TextEditingController(text: plainNumber(r.max));

  final TextEditingController min;
  final TextEditingController max;
}

/// Ajuste a mano del mínimo y el máximo, plegado hasta que se pide.
class _GoalsEditor extends ConsumerStatefulWidget {
  const _GoalsEditor({super.key, required this.goals});

  final Goals goals;

  @override
  ConsumerState<_GoalsEditor> createState() => _GoalsEditorState();
}

class _GoalsEditorState extends ConsumerState<_GoalsEditor> {
  late final Map<MacroKey, _Draft> _draft = {for (final k in MacroKey.values) k: _Draft(widget.goals.range(k))};
  bool _saving = false;

  @override
  void dispose() {
    for (final d in _draft.values) {
      d.min.dispose();
      d.max.dispose();
    }
    super.dispose();
  }

  void _reset() => setState(() {
        for (final k in MacroKey.values) {
          _draft[k]!.min.text = plainNumber(defaultGoals.range(k).min);
          _draft[k]!.max.text = plainNumber(defaultGoals.range(k).max);
        }
      });

  bool _invalid(MacroKey k) {
    final min = parseNum(_draft[k]!.min.text);
    final max = parseNum(_draft[k]!.max.text);
    return !(min != null && max != null && min >= 0 && max >= min);
  }

  Future<void> _save() async {
    final goals = Goals(
      ranges: {for (final k in MacroKey.values) k: Range(parseNum(_draft[k]!.min.text)!, parseNum(_draft[k]!.max.text)!)},
      weights: widget.goals.weights,
    );
    setState(() => _saving = true);
    await runGuarded(context, () => ref.read(nutritionActionsProvider).saveGoals(goals), success: l10n.nutrition.goalsSaved);
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasErrors = MacroKey.values.any(_invalid);
    final large = largeText(context);
    Widget row(MacroKey k) {
      Widget field(TextEditingController controller, String name) {
        final input = NumberField(controller: controller, spoken: name, width: large ? null : MediaQuery.textScalerOf(context).scale(76), dense: true, textAlign: TextAlign.right, error: _invalid(k), onChanged: (_) => setState(() {}));
        return large ? Expanded(child: input) : input;
      }

      final name = [
        Expanded(child: Text(k.label, style: TextStyle(fontSize: 14.5, color: c.fg))),
        Text(k.unit, style: TextStyle(fontSize: 12.5, color: c.muted)),
      ];
      final range = [
        field(_draft[k]!.min, l10n.common.lowest(k.label)),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text('–', style: TextStyle(color: c.faint))),
        field(_draft[k]!.max, l10n.common.highest(k.label)),
      ];
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
        child: large ? Column(children: [Row(children: name), const SizedBox(height: 6), Row(children: range)]) : Row(children: [...name, const SizedBox(width: 10), ...range]),
      );
    }

    return AppCard(
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        maintainState: true,
        title: Text(l10n.meals.fineTune, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
        subtitle: Text(l10n.meals.fineTuneHint, style: TextStyle(fontSize: 13, color: c.muted)),
        children: [
          for (final k in shownMacros) row(k),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: ButtonRow(children: [
              OutlinedButton(onPressed: _reset, child: FitText(l10n.nutrition.restoreDefaults)),
              FilledButton(onPressed: hasErrors || _saving ? null : _save, child: Text(l10n.common.save)),
            ]),
          ),
        ],
      ),
    );
  }
}
