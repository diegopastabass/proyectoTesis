import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/awards_providers.dart';
import '../../app/cardio_providers.dart';
import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../core/cardio/fueling.dart';
import '../../core/training/load.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/rpe.dart';
import '../../ui/widgets.dart';
import '../awards/award_widgets.dart';
import 'cardio_widgets.dart';
import 'gear_page.dart';
import 'route_charts.dart';
import 'route_photos.dart';
import '../share/share_page.dart';

/// Detalle de una actividad: mapa, métricas de su disciplina, parciales y perfil de altura.
class ActivityDetailPage extends ConsumerWidget {
  const ActivityDetailPage({super.key, required this.id});

  final String id;

  Future<void> _edit(BuildContext context, WidgetRef ref, CardioActivity a) async {
    final title = TextEditingController(text: a.title);
    final description = TextEditingController(text: a.description);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.cardio.editActivity),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: title,
              decoration: InputDecoration(labelText: l10n.common.title),
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: description,
              decoration: InputDecoration(labelText: l10n.common.description),
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.common.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.common.save)),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      final newTitle = title.text.trim().isEmpty ? a.title : title.text.trim();
      await runGuarded(context, () => ref.read(cardioActivitiesProvider.notifier).edit(a.copyWith(title: newTitle, description: description.text.trim())));
    }
    title.dispose();
    description.dispose();
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, CardioActivity a) async {
    if (!await confirm(context, l10n.cardio.deleteAsk(a.title), accept: l10n.common.delete, destructive: true)) return;
    if (!context.mounted) return;
    final ok = await runGuarded(context, () => ref.read(cardioActivitiesProvider.notifier).remove(a.id), success: l10n.cardio.activityDeleted);
    if (ok && context.mounted) context.go('/cardio/historial');
  }

  /// Cambia la disciplina al instante, con "Deshacer": es fácil tocarla sin querer.
  Future<void> _changeDiscipline(BuildContext context, CardioActivity a, Discipline d) async {
    if (d == a.discipline) return;
    // El aviso puede durar más que esta pantalla: no depende de ella.
    final container = ProviderScope.containerOf(context, listen: false);
    Future<void> change(Discipline to) async {
      final now = container.read(cardioActivitiesProvider).value?.where((x) => x.id == a.id).firstOrNull;
      if (now != null) await container.read(cardioActivitiesProvider.notifier).edit(now.copyWith(discipline: to));
    }

    if (await runGuarded(context, () => change(d)) && context.mounted) {
      showUndo(context, l10n.cardio.nowIs(d.label.toLowerCase()), () => change(a.discipline).ignore(), icon: Icons.swap_horiz);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return AsyncView(
      ref.watch(cardioActivitiesProvider),
      builder: (list) {
        final a = list.where((x) => x.id == id).firstOrNull;
        if (a == null) return LoadingView(text: l10n.cardio.activityNotFound);
        final track = ref.watch(cardioTrackProvider(id)).value;
        final kg = ref.watch(weightsProvider).value?.lastOrNull?.kg;
        final medals = ref.watch(wonMedalsProvider(id));
        final hasRoute = !a.manual && track != null && track.points.length > 1;
        final profile = track == null ? const <(double, double)>[] : elevationProfile(track);
        final start = DateTime.fromMillisecondsSinceEpoch(a.startedAt);
        final load = cardioSessionLoad(a);

        return PageBody(
          gap: 12,
          children: [
            PageHeader(
              title: a.title,
              subtitle: '${capitalize(weekdayDateYear(a.date))} · ${start.hour}:${start.minute.toString().padLeft(2, '0')}',
              onBack: () => context.backOr('/cardio/historial'),
              actions: [
                ShareButton(ShareKind.ruta, id),
                PopupMenuButton<String>(
                  tooltip: l10n.cardio.options,
                  onSelected: (v) => switch (v) {
                    'edit' when a.manual => context.push('/cardio/manual?id=${a.id}'),
                    'edit' => _edit(context, ref, a),
                    'compare' => context.push('/progreso/comparar?ruta=${a.id}'),
                    _ => _delete(context, ref, a),
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'edit', child: Text(a.manual ? l10n.route.editByHand : l10n.cardio.editTitleAndDescription)),
                    PopupMenuItem(value: 'compare', child: Text(l10n.progress.compare)),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(l10n.common.delete, style: TextStyle(color: c.danger)),
                    ),
                  ],
                ),
              ],
            ),
            if (a.manual)
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(activityIcon(a), size: 20, color: c.primary),
                const SizedBox(width: 8),
                Flexible(child: Text('${a.sportLabel} · ${l10n.route.manual}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fg))),
              ])
            else
              Center(
                child: DisciplinePicker(
                  value: a.discipline,
                  onChanged: (d) => _changeDiscipline(context, a, d),
                ),
              ),
            if (a.description.isNotEmpty) Text(a.description, style: TextStyle(fontSize: 14, color: c.fg, height: 1.4)),
            if (hasRoute) RouteMapCard(activity: a, track: track) else if (!a.manual) const RouteMap(segments: []),
            MetricGrid(activityMetrics(a.discipline, a.stats, kcal: activityKcal(a, kg), manual: a.manual)),
            if (kg == null) Text(l10n.cardio.weightForCalories, style: TextStyle(fontSize: 11, color: c.faint)),
            TileGrid(children: [
              StatTile(
                icon: Icons.speed,
                label: l10n.common.effort,
                value: a.rpe == null ? l10n.common.set : '${a.rpe}/10',
                caption: a.rpe == null ? l10n.cardio.estimatedEffort(load.rpe) : rpeLabel(a.rpe!),
                onTap: () async {
                  final answer = await askSessionRpe(context, title: l10n.cardio.howHard, initial: a.rpe, allowSkip: false);
                  final rpe = answer?.rpe;
                  if (rpe == null || rpe == a.rpe || !context.mounted) return;
                  await runGuarded(context, () => ref.read(cardioActivitiesProvider.notifier).edit(a.copyWith(rpe: rpe)));
                },
              ),
              StatTile(
                icon: Icons.bolt,
                label: l10n.cardio.load,
                value: formatLoad(load.load),
                caption: load.estimated ? l10n.cardio.estimatedFromSpeed : l10n.cardio.loadFormula,
                tooltip: l10n.cardio.loadHint,
              ),
            ]),
            if (medals.isNotEmpty) MedalsWonCard(medals),
            if (a.efforts?.isNotEmpty ?? false) EffortsCard(activity: a),
            if (hasRoute) RoutePhotosCard(activity: a, track: track),
            if (GearTile.applies(ref, a)) GearTile(activity: a),
            if (a.fueling case final f?)
              CardList(
                header: CardHeader(l10n.cardio.fueling, icon: Icons.restaurant, trailing: Text(f.plan.summary, style: TextStyle(fontSize: 11, color: c.faint))),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        l10n.cardio.fuelLine(f.totalMacros.carbs.round(), f.carbsPerHourEaten(a.stats.durationS).round()) +
                            (f.events.isEmpty ? '' : l10n.cardio.ateTimes(f.eaten.length, f.events.length)),
                        style: TextStyle(fontSize: 13, color: c.fgStrong, fontFeatures: tabular),
                      ),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 6, children: [
                        for (final feel in FuelFeeling.values)
                          ChoiceChip(
                            label: Text(feel.label),
                            selected: f.feeling == feel,
                            onSelected: (on) => runGuarded(
                              context,
                              () => ref.read(cardioActivitiesProvider.notifier).edit(a.copyWith(fueling: on ? f.copyWith(feeling: feel) : f.copyWith(clearFeeling: true))),
                            ),
                          ),
                      ]),
                      if (f.logged) Text(l10n.cardio.addedToDiary, style: TextStyle(fontSize: 11, color: c.faint)),
                    ]),
                  ),
                ],
              ),
            if (profile.length > 1)
              CardList(
                header: CardHeader(l10n.cardio.elevationProfile, icon: Icons.terrain),
                children: [Padding(padding: const EdgeInsets.all(12), child: ElevationChart(profile))],
              ),
            if (a.laps.length > 1) LapsCard(activity: a),
            if (hasRoute && a.stats.distanceM >= 100) SplitsCard(discipline: a.discipline, track: track, distanceM: a.stats.distanceM),
            if (!a.manual)
              FilledButton.icon(
                onPressed: () => context.push(sharePath(ShareKind.ruta, id)),
                icon: const Icon(Icons.ios_share),
                label: Text(l10n.cardio.shareStory),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  a.syncState == SyncState.synced ? Icons.cloud_done_outlined : Icons.cloud_upload_outlined,
                  size: 14,
                  color: a.syncState == SyncState.synced ? c.success : c.warning,
                ),
                const SizedBox(width: 6),
                Text(
                  a.syncState == SyncState.synced ? l10n.cardio.backedUp : l10n.cardio.savedOnPhone,
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
