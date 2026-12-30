import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/awards_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/awards/ranks.dart';
import '../../core/strength/catalog.dart';
import '../../l10n/l10n.dart';
import '../../ui/otter.dart';
import '../../ui/widgets.dart';
import 'award_widgets.dart';

String _name(NewRank n) => n.key == generalKey ? l10n.awards.general : muscleGroups.firstWhere((g) => g.id == n.key).label;

/// Celebra los rangos que trajo una sesión (R20.7): todos juntos, una sola vez y con una
/// animación. Con los rangos ocultos no aparece nada. `quiet`: solo se marcan como vistos.
void celebrateRanks(BuildContext context, WidgetRef ref, SessionAwards awards, {bool quiet = false}) {
  if (awards.fresh.isEmpty) return;
  // Se marca antes de mostrarlo: si se cierra la app a la mitad, no se repite.
  ref.read(awardsActionsProvider).markSeen(awards.ranks).ignore();
  if (quiet || !ref.read(ranksVisibleProvider)) return;
  HapticFeedback.heavyImpact();
  showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: l10n.nav.close,
    barrierColor: Colors.black54,
    transitionDuration: Motion.bouncyDuration,
    pageBuilder: (_, _, _) => _RankDialog(fresh: awards.fresh, onSee: () => context.push('/progreso/logros')),
    // Con "Reducir movimiento", solo un fundido.
    transitionBuilder: (ctx, a, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
      child: Motion.reduced(ctx) ? child : ScaleTransition(scale: Tween(begin: 0.8, end: 1.0).animate(CurvedAnimation(parent: a, curve: Motion.bouncy)), child: child),
    ),
  );
}

class _RankDialog extends StatelessWidget {
  const _RankDialog({required this.fresh, required this.onSee});

  final List<NewRank> fresh;
  final VoidCallback onSee;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.awards;
    // El más alto en grande; el general gana los empates porque viene primero.
    final top = fresh.reduce((a, b) => b.rank.index > a.rank.index ? b : a);
    final rest = [for (final n in fresh) if (n != top) n];
    return AlertDialog(
      scrollable: true,
      icon: Center(child: MedalView(pose: poseOfPart(top.key), rank: top.rank, size: 168)),
      title: Text(fresh.length == 1 ? t.newRankTitle : t.newRanksTitle(fresh.length), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.4)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(
          top.key == generalKey ? t.newGeneral(top.rank) : t.newRank(_name(top), top.rank),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: c.fgStrong),
        ),
        for (final n in rest)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              MedalView(pose: poseOfPart(n.key), rank: n.rank, size: 40),
              const SizedBox(width: 10),
              Flexible(child: Text(n.key == generalKey ? t.newGeneral(n.rank) : t.newRank(_name(n), n.rank), style: TextStyle(fontSize: 15, color: c.fg))),
            ]),
          ),
      ]),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            onSee();
          },
          child: Text(t.seeRanks),
        ),
        FilledButton(onPressed: () => Navigator.pop(context), child: Text(t.great)),
      ],
    );
  }
}

/// Puntos de rango que dejó la sesión, en su resumen (R22.12). No aparece si están ocultos.
class SessionPointsCard extends ConsumerWidget {
  const SessionPointsCard({super.key, required this.workoutId, this.fresh = const []});

  final String workoutId;

  /// Rangos alcanzados con la sesión recién terminada.
  final List<NewRank> fresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final awards = ref.watch(sessionAwardsProvider(workoutId));
    if (awards == null || !ref.watch(ranksVisibleProvider)) return const SizedBox.shrink();
    final c = context.colors;
    final t = l10n.awards;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      onTap: () => context.push('/progreso/logros'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(t.earnedPoints, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong))),
          Icon(Icons.chevron_right, size: 20, color: c.faint),
        ]),
        const SizedBox(height: 8),
        if (fresh.isNotEmpty) ...[
          Text('${t.newInSession}: ${l10n.format.list([for (final n in fresh) t.newRank(_name(n), n.rank)])}.', style: TextStyle(fontSize: 14, height: 1.4, fontWeight: FontWeight.w500, color: c.primary)),
          const SizedBox(height: 10),
        ],
        if (awards.points.isEmpty)
          Text(t.noPointsYet, style: TextStyle(fontSize: 13.5, height: 1.4, color: c.muted))
        else
          Wrap(spacing: 16, runSpacing: 10, children: [
            for (final MapEntry(key: part, value: points) in awards.points.entries)
              Row(mainAxisSize: MainAxisSize.min, children: [
                MedalView(pose: poseOfPart(part), rank: awards.ranks.part(part).rank, size: 38, locked: awards.ranks.part(part).rank == Rank.none),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    t.earnedLine(muscleGroups.firstWhere((g) => g.id == part).label, pointsText(points)),
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: c.fg, fontFeatures: tabular),
                  ),
                ),
              ]),
          ]),
      ]),
    );
  }
}
