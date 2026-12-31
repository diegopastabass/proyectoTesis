import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/cardio_providers.dart';
import '../../app/plan_providers.dart';
import '../../app/providers.dart' show todayProvider;
import '../../app/sim_providers.dart';
import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../core/cardio/geo.dart';
import '../../core/suggestions/week_plan.dart';
import '../../core/suggestions/weekly_plan.dart';
import '../../l10n/l10n.dart';
import '../../platform/capability.dart';
import '../../platform/platform_providers.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import '../race/race_widgets.dart';
import 'cardio_widgets.dart';
import 'outing_options.dart';

/// Inicio de cardio: elegir disciplina y un botón grande para empezar a grabar.
/// Mientras está abierta, el GPS ya busca señal para que "Iniciar" sea inmediato.
class CardioHomePage extends ConsumerStatefulWidget {
  const CardioHomePage({super.key});

  @override
  ConsumerState<CardioHomePage> createState() => _CardioHomePageState();
}

class _CardioHomePageState extends ConsumerState<CardioHomePage> {
  Discipline get _discipline => ref.read(cardioDisciplineProvider);
  bool _starting = false;

  void _pick(Discipline d) => ref.read(cardioDisciplineProvider.notifier).set(d);

  Future<void> _start() async {
    if (ref.read(recordingProvider) != null) {
      context.push('/cardio/grabar');
      return;
    }
    setState(() => _starting = true);
    HapticFeedback.mediumImpact();
    final fuel = ref.read(fuelPrefsProvider(_discipline)).enabled ? ref.read(fuelSuggestionProvider(_discipline)).plan : null;
    final plan = ref.read(nextPlanProvider(_discipline));
    final status = await ref.read(recordingProvider.notifier).start(_discipline, fuel: fuel, plan: plan);
    if (!mounted) return;
    setState(() => _starting = false);
    if (status.usable) {
      // La meta vale para esta salida; la próxima parte sin meta.
      ref.read(nextPlanProvider(_discipline).notifier).set(null);
      context.push('/cardio/grabar');
    } else {
      showToast(context, l10n.cardio.noLocation, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    ref.watch(cardioDisciplineProvider);
    final status = ref.watch(locationStatusProvider).value;
    final recording = ref.watch(recordingProvider);
    // El GPS solo busca señal con la pestaña a la vista y sin una grabación en curso
    // (que ya lo usa).
    final warmup = recording == null && TickerMode.valuesOf(context).enabled;
    final fix = warmup ? ref.watch(gpsWarmupProvider).value : recording?.fix;
    final recent = ref.watch(cardioActivitiesProvider).value ?? const [];

    final (gpsText, gpsColor) = switch (status) {
      CapabilityStatus.granted when fix == null => (l10n.cardio.searchingGps, c.warning),
      CapabilityStatus.granted => (l10n.cardio.gpsReady(fix!.accuracy?.round() ?? '?'), fix.accuracy != null && fix.accuracy! <= 20 ? c.success : c.warning),
      CapabilityStatus.notDetermined => (l10n.cardio.locationWillAsk, c.muted),
      CapabilityStatus.denied => (l10n.cardio.locationOff, c.danger),
      CapabilityStatus.unsupported || CapabilityStatus.notImplemented => (l10n.cardio.gpsOnIphone, c.muted),
      null => (l10n.cardio.checkingGps, c.muted),
    };

    return PageBody(
      children: [
        RouteMap(segments: const [], current: fix == null ? null : LatLng(fix.latitude, fix.longitude), follow: true, height: 176),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.gps_fixed, size: 14, color: gpsColor),
            const SizedBox(width: 6),
            Flexible(
              child: Text(gpsText, style: TextStyle(fontSize: 12, color: gpsColor)),
            ),
            if (status == CapabilityStatus.denied) TextButton(onPressed: () => launchUrl(Uri.parse('app-settings:')), child: Text(l10n.nav.settings)),
          ],
        ),
        Center(
          child: DisciplinePicker(value: recording?.recording.discipline ?? _discipline, onChanged: recording == null ? _pick : (_) {}),
        ),
        if (recording == null)
          if (_todayOuting(ref) case final due?) _TodayOuting(due),
        if (recording == null) OutingOptions(discipline: _discipline),
        Center(
          child: Semantics(
            container: true,
            button: true,
            label: recording != null ? l10n.cardio.backToRecording : l10n.cardio.startSport(_discipline.label.toLowerCase()),
            excludeSemantics: true,
            // La sombra va por fuera: dentro del Material se recortaría a su rectángulo y se vería un recuadro.
            child: Pressable(
              scale: 0.93,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: c.primary.withValues(alpha: 0.35), blurRadius: 24, spreadRadius: 2)],
                ),
                // Material circular propio: recorta el degradado y el efecto del toque al círculo, y evita que el
                // Ink se pinte en el Material del marco (se vería bajo otras pantallas).
                child: Material(
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  color: Colors.transparent,
                  child: Ink(
                    width: 128,
                    height: 128,
                    decoration: BoxDecoration(gradient: c.gradient),
                    child: InkWell(
                      onTap: _starting ? null : _start,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(recording != null ? Icons.fiber_manual_record : Icons.play_arrow_rounded, size: 52, color: c.onPrimary),
                          Text(
                            recording != null ? l10n.cardio.continueCaps : l10n.cardio.startCaps,
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: c.onPrimary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Center(
          child: TextButton.icon(onPressed: () => context.push('/cardio/manual'), icon: const Icon(Icons.edit_note), label: Text(l10n.route.byHand)),
        ),
        if (ref.watch(previewEnabledProvider))
          ButtonRow(children: [
            for (final (icon, label, route) in [
              (Icons.watch_outlined, l10n.cardio.fromWatch, '/cardio/reloj'),
              (Icons.upload_file, l10n.cardio.file, '/cardio/archivo'),
            ])
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), minimumSize: const Size(0, 42)),
                onPressed: () => context.push(route),
                icon: Icon(icon, size: 17),
                label: Text(label, style: const TextStyle(fontSize: 13)),
              ),
          ]),
        const RaceEntry(),
        if (recent.isNotEmpty) ...[
          SectionTitle(
            l10n.cardio.latestActivities,
            trailing: TextButton(onPressed: () => context.go('/cardio/historial'), child: Text(l10n.common.seeAll)),
          ),
          for (final a in recent.take(2)) ActivityTile(activity: a),
        ],
      ],
    );
  }
}

/// La salida que pide el plan para hoy; null si no hay, ya se hizo o ya es la meta.
PlannedSession? _todayOuting(WidgetRef ref) {
  final today = ref.watch(todayProvider);
  final progress = ref.watch(weekProgressProvider(ref.watch(thisMondayProvider)));
  if (progress == null) return null;
  final due = progress.week.sessions
      .where((s) => s.session.kind == SessionKind.cardio && progress.week.dateOf(s) == today && progress.statusOf(s) == SessionStatus.pending)
      .firstOrNull;
  if (due == null) return null;
  final s = progress.week.tuned(due);
  return ref.watch(cardioDisciplineProvider) == s.discipline && ref.watch(nextPlanProvider(s.discipline!)) != null ? null : s;
}

/// La salida que pide el plan para hoy, a un toque de quedar como meta.
class _TodayOuting extends ConsumerWidget {
  const _TodayOuting(this.session);

  final PlannedSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = session;
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      child: SideBySide(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l10n.adapt.todayInPlan, style: TextStyle(fontSize: 12.5, color: c.muted)),
          Text(s.title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
          Text(sessionDetail(s), style: TextStyle(fontSize: 13, height: 1.3, color: c.muted)),
        ]),
        TextButton(
          onPressed: () {
            ref.read(cardioDisciplineProvider.notifier).set(s.discipline!);
            ref.read(nextPlanProvider(s.discipline!).notifier).set(outingGoal(s));
          },
          child: Text(l10n.adapt.useAsGoal),
        ),
        gap: 8,
      ),
    );
  }
}

/// Fila del historial: miniatura de la ruta, título, fecha y métricas principales.
class ActivityTile extends StatelessWidget {
  const ActivityTile({super.key, required this.activity});

  final CardioActivity activity;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final a = activity;
    final route = decodePolyline(a.preview);
    return AppCard(
      padding: const EdgeInsets.all(10),
      onTap: () => context.push('/cardio/historial/${a.id}'),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: c.bgHard, borderRadius: BorderRadius.circular(12)),
            // Sin ruta (anotada a mano), el ícono de su deporte.
            child: route.isEmpty ? Icon(activityIcon(a), size: 28, color: c.muted) : CustomPaint(painter: RoutePainter([route], strokeWidth: 2.5)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(activityIcon(a), size: 15, color: c.primary),
                    const SizedBox(width: 4),
                    Expanded(
                      child: ShortText(
                        a.title,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong),
                      ),
                    ),
                    Icon(
                      a.syncState == SyncState.synced ? Icons.cloud_done_outlined : Icons.cloud_upload_outlined,
                      size: 15,
                      color: a.syncState == SyncState.synced ? c.faint : c.warning,
                      semanticLabel: a.syncState == SyncState.synced ? l10n.cardio.backedUpShort : l10n.cardio.pendingShort,
                    ),
                  ],
                ),
                Text(capitalize(weekdayDate(a.date)), style: TextStyle(fontSize: 11, color: c.faint)),
                const SizedBox(height: 4),
                ShortText(
                  headlineMetrics(a.discipline, a.stats).map((m) => m.value).join('  ·  '),
                  style: TextStyle(fontSize: 12, color: c.fg, fontFeatures: tabular),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
