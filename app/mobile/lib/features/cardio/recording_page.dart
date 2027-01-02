import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/cardio_providers.dart';
import '../../app/navigation.dart';
import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../core/cardio/geo.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';
import 'cardio_widgets.dart';
import 'fueling_widgets.dart';
import 'live_widgets.dart';
import 'outing_options.dart';
import 'route_photos.dart';

/// Pantalla de grabación: tiempo grande, métricas de la disciplina y el mapa.
class RecordingPage extends ConsumerStatefulWidget {
  const RecordingPage({super.key});

  @override
  ConsumerState<RecordingPage> createState() => _RecordingPageState();
}

class _RecordingPageState extends ConsumerState<RecordingPage> {
  Timer? _tick;
  bool _locked = false;

  @override
  void initState() {
    super.initState();
    // El tiempo avanza aunque no lleguen puntos (detenido en un semáforo).
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _finish() async {
    HapticFeedback.mediumImpact();
    await ref.read(recordingProvider.notifier).stop();
    if (mounted) context.pushReplacement('/cardio/guardar');
  }

  void _lap() {
    HapticFeedback.mediumImpact();
    final inPlan = ref.read(recordingProvider)?.recording.step != null;
    final lap = ref.read(recordingProvider.notifier).markLap();
    if (lap == null || inPlan) return;
    final n = ref.read(recordingProvider)!.recording.marks.length;
    showToast(context, l10n.route.lapDone(n, formatClockDuration(lap.seconds.toDouble()), lap.distanceM < 1000 ? formatMeters(lap.distanceM) : formatKm(lap.distanceM)), icon: Icons.flag_outlined);
  }

  Future<void> _photo() async {
    final bytes = await takeRoutePhoto(context, ref);
    if (bytes == null || !mounted) return;
    await runGuarded(context, () => ref.read(recordingProvider.notifier).addPhoto(bytes), success: l10n.route.photoSaved);
  }

  Future<void> _goal(Recording r) async {
    final choice = await showGoalSheet(context, discipline: r.discipline, current: r.plan);
    if (choice != null) ref.read(recordingProvider.notifier).setPlan(choice.plan);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final snap = ref.watch(recordingProvider);
    if (snap == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/cardio');
      });
      return const Scaffold(body: LoadingView());
    }
    final r = snap.recording;
    final now = DateTime.now().millisecondsSinceEpoch;
    final stats = r.stats(now);
    final fix = snap.fix;
    final fresh = fix != null && now - fix.at.millisecondsSinceEpoch < 10000;
    final currentSpeed = fresh ? (fix.speed ?? 0) : 0.0;
    final paused = r.paused;
    final ctrl = ref.read(recordingProvider.notifier);

    final live = switch (r.discipline) {
      Discipline.running || Discipline.other => [
        Metric(l10n.common.distance, formatKm(stats.distanceM)),
        Metric(l10n.cardio.averagePace, formatPace(stats.paceSPerKm)),
        Metric(l10n.cardio.currentPace, currentSpeed > 0.5 ? formatPace(1000 / currentSpeed) : '–'),
        Metric(l10n.cardio.elevationShort, formatMeters(stats.gainM)),
      ],
      Discipline.cycling => [
        Metric(l10n.common.distance, formatKm(stats.distanceM)),
        Metric(l10n.cardio.speed, formatSpeed(currentSpeed)),
        Metric(l10n.cardio.avgSpeedShort, formatSpeed(stats.avgSpeedMs)),
        Metric(l10n.cardio.elevationShort, formatMeters(stats.gainM)),
      ],
      Discipline.trekking => [
        Metric(l10n.common.distance, formatKm(stats.distanceM)),
        Metric(l10n.cardio.elevationShort, formatMeters(stats.gainM)),
        Metric(l10n.cardio.altitude, fix?.altitude == null ? '–' : formatMeters(fix!.altitude!)),
        Metric(l10n.cardio.averagePace, formatPace(stats.paceSPerKm)),
      ],
    };

    final page = Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
              child: Row(
                children: [
                  IconButton(tooltip: l10n.cardio.minimizeRecording, onPressed: () => context.backOr('/cardio'), icon: const Icon(Icons.keyboard_arrow_down)),
                  Expanded(
                    child: Center(
                      child: DisciplinePicker(value: r.discipline, onChanged: ctrl.setDiscipline, compact: true),
                    ),
                  ),
                  if (r.plan == null)
                    IconButton(tooltip: l10n.route.goalTitle, onPressed: () => _goal(r), icon: Icon(Icons.flag_outlined, size: 20, color: c.muted)),
                  if (r.fuel == null)
                    IconButton(
                      tooltip: l10n.cardio.turnOnFueling,
                      onPressed: () => showFuelPlanSheet(context, discipline: r.discipline, live: true),
                      icon: Icon(Icons.restaurant_outlined, size: 20, color: c.muted),
                    ),
                  Icon(Icons.gps_fixed, size: 16, color: !fresh ? c.danger : (fix.accuracy != null && fix.accuracy! <= 20 ? c.success : c.warning)),
                  const SizedBox(width: 4),
                  Text(!fresh ? l10n.cardio.noSignal : '±${fix.accuracy?.round() ?? '?'} m', style: TextStyle(fontSize: 11, color: c.muted)),
                ],
              ),
            ),
            // El aviso de pausa aparece y se va estirando el espacio, sin saltos.
            AnimatedSize(
              duration: Motion.standardDuration,
              curve: Motion.standard,
              child: paused
                  ? Container(
                      width: double.infinity,
                      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      decoration: ShapeDecoration(color: c.warning.withValues(alpha: 0.18), shape: const StadiumBorder()),
                      child: Text(
                        r.autoPaused ? l10n.route.autoPaused : l10n.cardio.pausedCaps,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: c.warning),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                children: [
                  Text(
                    l10n.cardio.timeCaps,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1, color: c.faint),
                  ),
                  Text(
                    formatClockDuration(stats.durationS),
                    style: TextStyle(fontSize: 56, fontWeight: FontWeight.w700, color: c.fgStrong, fontFeatures: tabular, height: 1.1),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: LayoutBuilder(
                builder: (context, box) => Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  runSpacing: 4,
                  children: [
                    for (final (i, m) in live.indexed)
                      SizedBox(
                        // Con letra grande, de a dos por fila.
                        width: box.maxWidth / (largeText(context) ? 2 : live.length),
                        child: Column(
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              // La distancia va primero y más grande.
                              child: Text(m.value, style: TextStyle(fontSize: i == 0 ? 20 : 17, fontWeight: FontWeight.w700, color: c.fgStrong, fontFeatures: tabular)),
                            ),
                            Text(m.label, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: c.muted)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (r.plan != null) PlanLiveCard(recording: r, now: now, onTap: () => _goal(r)),
            if (r.fuel case final fuel?) FuelLiveBar(session: fuel, activeS: r.activeMs(now) ~/ 1000, discipline: r.discipline),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: LayoutBuilder(
                  builder: (_, box) => Stack(children: [
                    RouteMap(
                      segments: [
                        for (final s in r.segments) [for (final p in s) p.latLng],
                      ],
                      current: fix == null ? null : LatLng(fix.latitude, fix.longitude),
                      follow: true,
                      height: box.maxHeight,
                    ),
                    Positioned(
                      right: 8,
                      top: 8,
                      child: IconButton(
                        style: IconButton.styleFrom(backgroundColor: c.card, foregroundColor: c.fgStrong),
                        tooltip: l10n.route.takePhoto,
                        onPressed: _photo,
                        icon: const Icon(Icons.photo_camera_outlined, size: 22),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
              // Pausar se transforma en Reanudar / Terminar con un resorte (interrumpible).
              child: AnimatedSwitcher(
                duration: Motion.standardDuration,
                switchInCurve: Motion.standard,
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: ScaleTransition(scale: Tween(begin: 0.9, end: 1.0).animate(a), child: child),
                ),
                child: paused
                    ? Row(
                        key: const ValueKey('paused'),
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                              onPressed: ctrl.resume,
                              icon: const Icon(Icons.play_arrow),
                              label: Text(l10n.cardio.resume),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56), foregroundColor: c.fgStrong),
                              onPressed: _finish,
                              icon: const Icon(Icons.stop),
                              label: Text(l10n.common.finish),
                            ),
                          ),
                        ],
                      )
                    : Row(
                        key: const ValueKey('recording'),
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Expanded(
                            child: Center(
                              child: r.step == null
                                  ? RoundAction(icon: Icons.outlined_flag, label: l10n.route.lap, hint: l10n.route.markLap, onPressed: _lap)
                                  : RoundAction(icon: Icons.skip_next, label: l10n.route.nextStep, hint: l10n.route.nextStepHint, onPressed: _lap),
                            ),
                          ),
                        Semantics(
                          container: true,
                          button: true,
                          label: l10n.cardio.pause,
                          excludeSemantics: true,
                          child: Pressable(
                            scale: 0.9,
                            child: Material(
                              type: MaterialType.transparency,
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  ctrl.pause();
                                },
                                child: Ink(
                                  width: 76,
                                  height: 76,
                                  decoration: BoxDecoration(
                                    color: c.surface2,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: c.borderStrong),
                                  ),
                                  child: Icon(Icons.pause, size: 36, color: c.fgStrong),
                                ),
                              ),
                            ),
                          ),
                        ),
                          Expanded(
                            child: Center(
                              child: RoundAction(
                                icon: Icons.lock_outline,
                                label: l10n.route.lockShort,
                                hint: l10n.route.lock,
                                onPressed: () {
                                  HapticFeedback.mediumImpact();
                                  setState(() => _locked = true);
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            if (stats.distanceM == 0 && !paused)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  l10n.cardio.canLock,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: c.faint),
                ),
              ),
          ],
        ),
      ),
    );
    // Bloqueada, tampoco se sale deslizando desde el borde.
    return PopScope(
      canPop: !_locked,
      child: Stack(children: [
        page,
        if (_locked) Positioned.fill(child: Material(type: MaterialType.transparency, child: TouchLock(onUnlock: () => setState(() => _locked = false)))),
      ]),
    );
  }
}
