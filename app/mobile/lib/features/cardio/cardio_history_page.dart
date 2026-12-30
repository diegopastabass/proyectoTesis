import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/cardio_providers.dart';
import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../core/common/date.dart';
import '../../core/strength/calendar.dart' show weekStart;
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';
import 'cardio_home_page.dart';
import 'cardio_widgets.dart';

/// Actividades guardadas, con el resumen de la semana.
class CardioHistoryPage extends ConsumerWidget {
  const CardioHistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return AsyncView(
      ref.watch(cardioActivitiesProvider),
      builder: (list) {
        final monday = weekStart(todayKey());
        final week = list.where((a) => a.date.compareTo(monday) >= 0).toList();
        final pending = list.where((a) => a.syncState == SyncState.pending).length;
        return RefreshIndicator.adaptive(
          onRefresh: () => ref.read(cardioActivitiesProvider.notifier).sync(),
          child: PageBody(
            rowCount: list.length,
            rowBuilder: (_, i) => Padding(padding: const EdgeInsets.only(top: 16), child: ActivityTile(activity: list[i])),
            children: [
              TileGrid(
                columns: 3,
                children: [
                  StatTile(icon: Icons.event_available, label: l10n.common.thisWeek, value: '${week.length}', caption: l10n.cardio.activities(week.length)),
                  StatTile(icon: Icons.straighten, label: l10n.common.distance, value: formatKm(week.fold(0, (s, a) => s + a.stats.distanceM))),
                  StatTile(icon: Icons.trending_up, label: l10n.common.elevation, value: formatMeters(week.fold(0, (s, a) => s + a.stats.gainM))),
                ],
              ),
              if (pending > 0)
                Row(
                  children: [
                    Icon(Icons.cloud_upload_outlined, size: 16, color: c.warning),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.cardio.pendingBackup(pending),
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                    ),
                  ],
                ),
              if (list.isEmpty)
                AppCard(
                  child: EmptyState(
                    icon: Icons.route,
                    title: l10n.cardio.noRoutesYet,
                    message: l10n.cardio.noRoutesHint,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
