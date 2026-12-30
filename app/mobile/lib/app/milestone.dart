import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/activity/streak.dart';
import '../l10n/l10n.dart';
import 'providers.dart';
import 'theme.dart';

/// Celebra un hito de la racha. Se marca como celebrado antes de mostrarlo para
/// que no se repita (tampoco en otro dispositivo).
void celebrateMilestone(BuildContext context, WidgetRef ref, int milestone) {
  final streak = ref.read(streakProvider).value;
  if (streak?.start == null) return;
  ref.read(nutritionActionsProvider).markStreakCelebrated(StreakCelebration(start: streak!.start!, milestone: milestone)).ignore();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    HapticFeedback.heavyImpact();
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: l10n.nav.close,
      barrierColor: Colors.black54,
      transitionDuration: Motion.bouncyDuration,
      pageBuilder: (_, _, _) => _MilestoneDialog(milestone: milestone, onCalendar: () => context.go('/progreso/calendario')),
      // Una celebración puede rebotar (amortiguación 0,75); con "Reducir movimiento", solo fundido.
      transitionBuilder: (ctx, a, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: Motion.reduced(ctx) ? child : ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(CurvedAnimation(parent: a, curve: Motion.bouncy)), child: child),
      ),
    );
  });
}

class _MilestoneDialog extends StatelessWidget {
  const _MilestoneDialog({required this.milestone, required this.onCalendar});

  final int milestone;
  final VoidCallback onCalendar;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final next = nextStreakMilestone(milestone);
    return AlertDialog(
      icon: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.4, end: 1),
        duration: Motion.bouncyDuration,
        curve: Motion.bouncy,
        builder: (_, v, child) => Transform.scale(scale: v, child: child),
        child: Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(gradient: c.gradient, shape: BoxShape.circle, boxShadow: [BoxShadow(color: c.primary.withValues(alpha: 0.4), blurRadius: 24)]),
          child: Icon(Icons.local_fire_department, size: 42, color: c.onPrimary),
        ),
      ),
      title: Text(streakMilestoneTitle(milestone), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.4)),
      content: Text(
        l10n.common.milestoneText(milestone, next),
        textAlign: TextAlign.center,
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            onCalendar();
          },
          child: Text(l10n.common.seeCalendar),
        ),
        FilledButton(onPressed: () => Navigator.pop(context), child: Text(l10n.common.letsGo)),
      ],
    );
  }
}
