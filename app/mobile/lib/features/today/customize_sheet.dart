import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/awards_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../app/today_providers.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';

/// Elegir qué tarjetas se ven en «Hoy» y en qué orden (R17.6).
Future<void> showCustomizeToday(BuildContext context) => showSheet<void>(context, title: l10n.today.customize, builder: (_) => const _CustomizeToday());

(String, IconData) _meta(TodayCard card) {
  final t = l10n.today;
  return switch (card) {
    TodayCard.food => (t.food, Icons.restaurant),
    TodayCard.readiness => (l10n.adapt.readiness, Icons.self_improvement),
    TodayCard.training => (t.training, Icons.fitness_center),
    TodayCard.muscles => (t.muscles, Icons.accessibility_new),
    TodayCard.groups => (l10n.groups.title, Icons.groups_outlined),
    TodayCard.steps => (t.steps, Icons.directions_walk),
    TodayCard.water => (t.water, Icons.water_drop_outlined),
    TodayCard.streak => (t.streak, Icons.local_fire_department),
    TodayCard.weight => (t.weight, Icons.monitor_weight_outlined),
  };
}

class _CustomizeToday extends ConsumerWidget {
  const _CustomizeToday();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final layout = ref.watch(todayLayoutProvider);
    final controller = ref.read(todayLayoutProvider.notifier);
    // La racha también se puede ocultar en toda la app (R20.10): encenderla aquí la vuelve a mostrar.
    final streak = ref.watch(streakVisibleProvider);
    void toggle(TodayCard card, bool on) {
      controller.setVisible(card, on);
      if (card == TodayCard.streak && on && !streak) ref.read(awardsActionsProvider).setShowStreak(true).ignore();
    }
    return ReorderableListView.builder(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.paddingOf(context).bottom),
      buildDefaultDragHandles: false,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
        child: Text(l10n.today.customizeHint, style: TextStyle(fontSize: 14, height: 1.35, color: c.muted)),
      ),
      footer: layout.isDefault
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton(onPressed: controller.reset, child: Text(l10n.today.restoreOrder)),
            ),
      itemCount: layout.order.length,
      onReorderStart: (_) => HapticFeedback.mediumImpact(),
      onReorderItem: controller.move,
      proxyDecorator: (child, _, _) => Material(type: MaterialType.transparency, child: child),
      itemBuilder: (context, i) {
        final card = layout.order[i];
        final (title, icon) = _meta(card);
        return Padding(
          key: ValueKey(card),
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            child: Row(children: [
              // VoiceOver lee la fila como un solo control: el nombre y si se ve. Para
              // moverla, la lista ya le ofrece las acciones de subir y bajar.
              ReorderableDragStartListener(
                index: i,
                child: Padding(padding: const EdgeInsets.all(14), child: Icon(Icons.drag_handle, color: c.muted)),
              ),
              Icon(icon, size: 20, color: c.primary),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: TextStyle(fontSize: 16, color: c.fgStrong))),
              Switch.adaptive(value: !layout.hidden.contains(card) && (card != TodayCard.streak || streak), onChanged: (on) => toggle(card, on)),
              const SizedBox(width: 10),
            ]),
          ),
        );
      },
    );
  }
}
