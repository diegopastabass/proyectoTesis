import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/meal_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/meals.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';
import 'entry_sheet.dart';

String _liters(num ml) => '${formatNumber(ml / 1000, maxFractionDigits: 2)} L';

/// Anota agua y ofrece deshacer.
Future<void> logWater(BuildContext context, WidgetRef ref, String date, double ml) async {
  final actions = ref.read(nutritionActionsProvider);
  HapticFeedback.selectionClick();
  if (await runGuarded(context, () => actions.addWater(date, ml)) && context.mounted) {
    showUndo(context, l10n.quick.waterAdded('${ml.round()} ml'), () => actions.addWater(date, -ml).ignore(), icon: Icons.water_drop_outlined);
  }
}

/// Pide otra cantidad de agua; se puede dejar como botón (R24.11).
Future<void> logOtherWater(BuildContext context, WidgetRef ref, String date) async {
  final ml = await showModalBottomSheet<int>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => const _OtherWater(),
  );
  if (ml != null && context.mounted) await logWater(context, ref, date, ml.toDouble());
}

class _OtherWater extends ConsumerStatefulWidget {
  const _OtherWater();

  @override
  ConsumerState<_OtherWater> createState() => _OtherWaterState();
}

class _OtherWaterState extends ConsumerState<_OtherWater> {
  final _ml = TextEditingController();
  bool _keep = false;

  @override
  void dispose() {
    _ml.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n.meals;
    final c = context.colors;
    final waters = ref.watch(mealBookProvider).waters;
    final ml = parseNum(_ml.text)?.round() ?? 0;
    final valid = ml > 0 && ml <= 5000;
    final canKeep = waters.length < maxWaters && !waters.contains(ml);
    return SheetFrame(
      title: Text(t.otherAmount, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
      action: FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        onPressed: !valid
            ? null
            : () {
                if (_keep && canKeep) ref.read(mealActionsProvider).setWaters([...waters, ml]).ignore();
                Navigator.pop(context, ml);
              },
        child: Text(t.addEntry),
      ),
      children: [
        const SizedBox(height: 10),
        NumberField(controller: _ml, decimal: false, label: t.waterAmount, onChanged: (_) => setState(() {})),
        if (canKeep)
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _keep,
            onChanged: (v) => setState(() => _keep = v),
            title: Text(t.keepAsButton),
          ),
      ],
    );
  }
}

/// Meta diaria, botones propios y corregir lo anotado en el día.
class _WaterOptions extends ConsumerWidget {
  const _WaterOptions({required this.date});

  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.meals;
    final goal = ref.watch(waterGoalProvider);
    final waters = ref.watch(mealBookProvider).waters;
    final goals = {1500, 2000, 2500, 3000, 3500, goal}.toList()..sort();
    Widget title(String text, String hint) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(text, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.fgStrong)),
          const SizedBox(height: 2),
          Text(hint, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
          const SizedBox(height: 10),
        ]);
    return PageBody(gap: 20, children: [
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        title(l10n.nutrition.waterGoal, l10n.nutrition.waterGoalHint),
        ChoicePills<int>(options: goals, selected: goal, onSelected: (v) => ref.read(waterGoalProvider.notifier).set(v), label: _liters),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        title(t.waterButtons, t.waterButtonsHint),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final ml in waters)
            InputChip(
              label: Text('$ml ml'),
              deleteButtonTooltipMessage: t.removeWater(ml),
              onDeleted: waters.length == 1 ? null : () => ref.read(mealActionsProvider).setWaters([for (final w in waters) if (w != ml) w]).ignore(),
            ),
        ]),
        if (waters.length < maxWaters) ...[
          const SizedBox(height: 10),
          _AmountField(
            label: t.waterAmount,
            action: t.addEntry,
            accepts: (ml) => ml > 0 && !waters.contains(ml),
            onDone: (ml) => ref.read(mealActionsProvider).setWaters([...waters, ml]).ignore(),
          ),
        ],
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        title(t.fixWater, t.fixWaterHint(_liters(ref.watch(waterProvider(date)).value ?? 0))),
        _AmountField(
          label: t.waterTotal,
          action: l10n.common.save,
          accepts: (ml) => ml >= 0,
          onDone: (ml) {
            final now = ref.read(waterProvider(date)).value ?? 0;
            runGuarded(context, () => ref.read(nutritionActionsProvider).addWater(date, ml - now));
          },
        ),
      ]),
    ]);
  }
}

/// Un campo en mililitros con su botón.
class _AmountField extends StatefulWidget {
  const _AmountField({required this.label, required this.action, required this.accepts, required this.onDone});

  final String label;
  final String action;
  final bool Function(int ml) accepts;
  final ValueChanged<int> onDone;

  @override
  State<_AmountField> createState() => _AmountFieldState();
}

class _AmountFieldState extends State<_AmountField> {
  final _ml = TextEditingController();

  @override
  void dispose() {
    _ml.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ml = parseNum(_ml.text)?.round();
    final ok = ml != null && ml <= 10000 && widget.accepts(ml);
    return Row(children: [
      Expanded(child: NumberField(controller: _ml, decimal: false, label: widget.label, onChanged: (_) => setState(() {}))),
      const SizedBox(width: 10),
      FilledButton.tonal(
        style: FilledButton.styleFrom(minimumSize: const Size(72, 48)),
        onPressed: !ok
            ? null
            : () {
                FocusScope.of(context).unfocus();
                widget.onDone(ml);
                setState(_ml.clear);
              },
        child: Text(widget.action),
      ),
    ]);
  }
}

/// Agua del día: vasos propios de un toque y avance contra la meta.
class WaterCard extends ConsumerWidget {
  const WaterCard({super.key, required this.date});

  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.meals;
    final ml = ref.watch(waterProvider(date)).value ?? 0;
    final goal = ref.watch(waterGoalProvider);
    final waters = ref.watch(mealBookProvider).waters;
    final progress = goal <= 0 ? 0.0 : (ml / goal).clamp(0.0, 1.0);
    final large = largeText(context);

    Widget glass(int amount) => OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 6)),
          onPressed: () => logWater(context, ref, date, amount.toDouble()),
          child: FittedBox(child: Text('+$amount ml')),
        );
    final other = IconButton.outlined(
      tooltip: t.otherAmount,
      style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
      onPressed: () => logOtherWater(context, ref, date),
      icon: const Icon(Icons.edit_outlined, size: 18),
    );

    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 4, 4, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.water_drop_outlined, size: 20, color: c.primary),
          const SizedBox(width: 10),
          Expanded(
            child: SideBySide(
              Text(l10n.nutrition.water, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
              Text(l10n.nutrition.amountOf(_liters(ml), _liters(goal)), style: TextStyle(fontSize: 13, color: ml >= goal ? c.success : c.muted, fontFeatures: tabular)),
            ),
          ),
          IconButton(
            tooltip: t.waterOptions,
            onPressed: () => showSheet<void>(context, title: l10n.nutrition.water, builder: (_) => _WaterOptions(date: date)),
            icon: Icon(Icons.more_vert, color: c.muted),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: progress, minHeight: 8, backgroundColor: c.surface2, color: ml >= goal ? c.success : c.primary),
            ),
            const SizedBox(height: 10),
            if (large)
              Wrap(spacing: 8, runSpacing: 8, children: [for (final w in waters) IntrinsicWidth(child: glass(w)), other])
            else
              Row(children: [for (final w in waters) ...[Expanded(child: glass(w)), const SizedBox(width: 8)], other]),
          ]),
        ),
      ]),
    );
  }
}
