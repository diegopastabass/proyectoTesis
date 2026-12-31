/// Piezas de la pantalla de grabación: la meta o el paso en curso (R26.4), los botones y el
/// bloqueo de los toques (R26.5).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../core/cardio/coach.dart';
import '../../core/cardio/route_plan.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';
import 'cardio_widgets.dart';

/// Cuánto falta de la meta o del paso en curso, y qué sigue.
class PlanLiveCard extends StatelessWidget {
  const PlanLiveCard({super.key, required this.recording, required this.now, required this.onTap});

  final Recording recording;
  final int now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.route;
    final r = recording;
    final plan = r.plan;
    if (plan == null) return const SizedBox.shrink();
    final step = r.step;
    final gap = paceGap(r, now);
    final bike = r.discipline == Discipline.cycling;
    String clock(num seconds) => formatClockDuration(seconds.toDouble());

    final done = plan.kind == GoalKind.intervals ? step == null : r.goalDone;
    final (String title, String big, String? foot) = switch (plan.kind) {
      GoalKind.intervals when step == null => (t.intervalsDone, plan.summary(r.discipline), null),
      GoalKind.intervals => (
          t.stepOf(step!, plan.reps),
          step.target.meters != null ? formatMeters((r.stepLeft(now) / 10).ceil() * 10) : clock(r.stepLeft(now)),
          switch (r.nextStep) { final n? => t.then('${t.stepOf(n, plan.reps)}, ${t.target(n.target)}'), null => t.lastStep },
        ),
      GoalKind.distance || GoalKind.time when r.goalDone => (t.goalDone, plan.summary(r.discipline), null),
      GoalKind.distance => (t.goalPace(plan.summary(r.discipline)), t.left(formatKm(plan.meters! - r.metrics.distanceM)), null),
      GoalKind.time => (t.goalPace(plan.summary(r.discipline)), t.left(clock(plan.seconds! - r.activeMs(now) ~/ 1000)), null),
      GoalKind.pace => (t.goalPace(plan.summary(r.discipline)), gap == null ? t.paceSoon : t.paceGap(gap, speed: bike), null),
    };
    final progress = done ? 1.0 : goalProgress(r, now);
    final work = step?.kind == LapKind.work;
    return Semantics(
      container: true,
      button: true,
      label: [title, big, ?foot].join('. '),
      excludeSemantics: true,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: Material(
          color: work ? c.primarySoft : c.surface2,
          shape: smoothShape(16),
          clipBehavior: Clip.antiAlias,
          child: TapArea(
            onTap: onTap,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                child: Row(children: [
                  Icon(done ? Icons.check_circle : Icons.flag_outlined, size: 20, color: c.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      ShortText(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
                      FitText(big, style: TextStyle(fontSize: plan.kind == GoalKind.pace ? 17 : 22, fontWeight: FontWeight.w700, height: 1.2, color: c.fgStrong, fontFeatures: tabular)),
                      if (foot != null) ShortText(foot, style: TextStyle(fontSize: 12.5, color: c.muted)),
                    ]),
                  ),
                ]),
              ),
              if (progress != null) LinearProgressIndicator(value: progress, minHeight: 4, backgroundColor: c.border, color: c.primary),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Botón redondo de los costados de Pausar, con su nombre debajo.
class RoundAction extends StatelessWidget {
  const RoundAction({super.key, required this.icon, required this.label, required this.hint, required this.onPressed});

  final IconData icon;
  final String label;

  /// Para VoiceOver.
  final String hint;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      label: hint,
      excludeSemantics: true,
      onTap: onPressed,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
          style: IconButton.styleFrom(backgroundColor: c.surface2, foregroundColor: c.fgStrong, fixedSize: const Size.square(56)),
          onPressed: onPressed,
          icon: Icon(icon, size: 24),
        ),
        const SizedBox(height: 2),
        FitText(label, style: TextStyle(fontSize: 12, color: c.muted)),
      ]),
    );
  }
}

/// Con la pantalla bloqueada (la lluvia o el bolsillo tocan solos) nada responde, salvo
/// mantener apretado abajo.
class TouchLock extends StatefulWidget {
  const TouchLock({super.key, required this.onUnlock});

  final VoidCallback onUnlock;

  @override
  State<TouchLock> createState() => _TouchLockState();
}

class _TouchLockState extends State<TouchLock> with SingleTickerProviderStateMixin {
  late final _hold = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _unlock();
    });

  void _unlock() {
    HapticFeedback.mediumImpact();
    widget.onUnlock();
  }

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Stack(children: [
      // Recibe los toques de toda la pantalla y no hace nada con ellos.
      const Positioned.fill(child: ExcludeSemantics(child: AbsorbPointer(child: ColoredBox(color: Color(0x33000000))))),
      Align(
        alignment: Alignment.bottomCenter,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            // Con VoiceOver no hay toques por accidente: basta activarlo.
            child: Semantics(
              container: true,
              button: true,
              label: '${l10n.route.locked}. ${l10n.route.holdToUnlock}',
              excludeSemantics: true,
              onTap: _unlock,
              onLongPress: _unlock,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (_) => _hold.forward(from: 0),
                onTapUp: (_) => _hold.reverse(),
                onTapCancel: _hold.reverse,
                child: AnimatedBuilder(
                  animation: _hold,
                  builder: (context, _) => DecoratedBox(
                    decoration: ShapeDecoration(color: c.card, shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: c.borderStrong)), shadows: const [BoxShadow(color: Colors.black38, blurRadius: 18)]),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        SizedBox.square(
                          dimension: 40,
                          child: Stack(alignment: Alignment.center, children: [
                            CircularProgressIndicator(value: _hold.value, strokeWidth: 4, backgroundColor: c.border, color: c.primary),
                            Icon(Icons.lock_outline, size: 20, color: c.fgStrong),
                          ]),
                        ),
                        const SizedBox(width: 14),
                        Flexible(child: Text(l10n.route.holdToUnlock, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong))),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
