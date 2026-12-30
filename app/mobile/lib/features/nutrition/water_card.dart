import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';

/// Agua del día: vasos de un toque y avance contra la meta.
class WaterCard extends ConsumerWidget {
  const WaterCard({super.key, required this.date});

  final String date;

  static const _glass = 250.0;
  static const _bottle = 500.0;

  Future<void> _editGoal(BuildContext context, WidgetRef ref) async {
    final current = ref.read(waterGoalProvider);
    final picked = await showModalBottomSheet<int>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      builder: (sheet) {
        final c = sheet.colors;
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
            child: Text(l10n.nutrition.waterGoal, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.fgStrong)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(l10n.nutrition.waterGoalHint, style: TextStyle(fontSize: 12, color: c.muted)),
          ),
          for (final ml in const [1500, 2000, 2500, 3000, 3500])
            ListTile(
              title: Text('${formatNumber(ml / 1000, maxFractionDigits: 1)} L'),
              trailing: ml == current ? Icon(Icons.check, color: c.primary) : null,
              onTap: () => Navigator.pop(sheet, ml),
            ),
          const SizedBox(height: 8),
        ]);
      },
    );
    if (picked != null) ref.read(waterGoalProvider.notifier).set(picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final ml = ref.watch(waterProvider(date)).value ?? 0;
    final goal = ref.watch(waterGoalProvider);
    final progress = goal <= 0 ? 0.0 : (ml / goal).clamp(0.0, 1.0);
    final actions = ref.read(nutritionActionsProvider);

    Future<void> add(double amount) async {
      HapticFeedback.selectionClick();
      await runGuarded(context, () => actions.addWater(date, amount));
    }

    String liters(double v) => '${formatNumber(v / 1000, maxFractionDigits: 2)} L';

    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.water_drop_outlined, size: 18, color: c.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(l10n.nutrition.water, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong))),
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => _editGoal(context, ref),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(l10n.nutrition.amountOf(liters(ml), liters(goal.toDouble())),
                  style: TextStyle(fontSize: 13, color: ml >= goal ? c.success : c.muted, fontFeatures: const [FontFeature.tabularFigures()])),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: progress, minHeight: 8, backgroundColor: c.surface2, color: ml >= goal ? c.success : c.primary),
        ),
        const SizedBox(height: 8),
        Row(children: [
          IconButton(
            tooltip: l10n.nutrition.removeGlass,
            visualDensity: VisualDensity.compact,
            onPressed: ml <= 0 ? null : () => add(-_glass),
            icon: const Icon(Icons.remove_circle_outline),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => add(_glass),
              icon: const Icon(Icons.local_drink_outlined, size: 18),
              label: const FittedBox(child: Text('+250 ml')),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => add(_bottle),
              icon: const Icon(Icons.water_drop_outlined, size: 18),
              label: const FittedBox(child: Text('+500 ml')),
            ),
          ),
        ]),
      ]),
    );
  }
}
