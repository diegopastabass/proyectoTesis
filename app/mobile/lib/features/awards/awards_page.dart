/// Rangos y medallas (R20): el rango general con su nutria, las siete partes del cuerpo, el
/// desafío del mes, lo último que se ganó y las marcas.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/awards_providers.dart';
import '../../app/group_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/awards/medals.dart';
import '../../core/awards/monthly.dart';
import '../../core/awards/options.dart';
import '../../core/awards/ranks.dart';
import '../../core/common/numbers.dart';
import '../../core/strength/catalog.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/otter.dart';
import '../../ui/widgets.dart';
import 'award_widgets.dart';

class AwardsPage extends ConsumerWidget {
  const AwardsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = l10n.awards;
    final options = ref.watch(awardOptionsProvider);
    final ranks = ref.watch(ranksProvider);
    final medals = ref.watch(medalsProvider);
    return AsyncView(
      combineAsync([options, ranks, medals], () => (options.requireValue, ranks.requireValue, medals.requireValue)),
      builder: (data) {
        final (options, ranks, medals) = data;
        final records = LinkRow(icon: Icons.emoji_events_outlined, title: t.records, subtitle: t.recordsHint, onTap: () => context.push('/progreso/logros/marcas'));
        final groups = LinkRow(
          icon: Icons.groups_outlined,
          title: l10n.groups.title,
          subtitle: switch (ref.watch(todayGroupsProvider).length) { 0 => l10n.groups.entryHint, final n => l10n.groups.active(n) },
          onTap: () => context.push('/retos'),
        );
        final settings = Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(onPressed: () => showAwardOptions(context), icon: const Icon(Icons.tune_rounded, size: 20), label: Text(t.options)),
        );
        if (!options.showRanks) {
          return PageBody(children: [
            AppCard(
              child: Column(children: [
                const SizedBox(height: 24),
                const Otter(OtterPose.sleep, size: 132),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 14, 24, 20),
                  child: Column(children: [
                    Text(t.hiddenTitle, textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.3, color: context.colors.fgStrong)),
                    const SizedBox(height: 6),
                    Text(t.hiddenText, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.4, color: context.colors.muted)),
                    const SizedBox(height: 14),
                    FilledButton(onPressed: () => runGuarded(context, () => ref.read(awardsActionsProvider).setShowRanks(true)), child: Text(t.show)),
                  ]),
                ),
              ]),
            ),
            groups,
            records,
          ]);
        }
        // La primera vez se explica de dónde salieron (R20.8).
        final intro = !ranks.isEmpty && !ref.watch(localFlagProvider(UiFlag.ranksIntroSeen));
        final showcase = Showcase.of(medals);
        return PageBody(children: [
          if (intro)
            _Intro(
              sessions: ranks.sessions,
              onClose: () {
                ref.read(localFlagProvider(UiFlag.ranksIntroSeen).notifier).set(true);
                // Lo que ya tenía no se celebra como nuevo.
                if (options.seen == null) ref.read(awardsActionsProvider).markSeen(ranks).ignore();
              },
            ),
          _GeneralCard(ranks: ranks),
          if (!ranks.isEmpty) _PartsCard(ranks: ranks),
          const MonthlyChallengeCard(),
          groups,
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              InkWell(
                onTap: () => context.push('/progreso/logros/medallas'),
                child: ListTile(
                  title: Text(t.medals, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: context.colors.fgStrong)),
                  subtitle: Text(t.earnedOf(showcase.earned.length, medals.length)),
                  trailing: Icon(Icons.chevron_right, color: context.colors.faint),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                // Lo último ganado o, si aún no hay nada, lo que está más cerca.
                child: showcase.earned.isEmpty
                    ? MedalGrid(medals: showcase.inProgress.isEmpty ? showcase.toDiscover.where((m) => m.level == 1).take(3).toList() : showcase.inProgress.take(3).toList(), showProgress: true)
                    : MedalGrid(medals: showcase.earned.take(largeText(context) ? 2 : 3).toList()),
              ),
            ]),
          ),
          records,
          settings,
        ]);
      },
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.sessions, required this.onClose});

  final int sessions;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.awards;
    return AppCard(
      borderColor: c.primary.withValues(alpha: 0.5),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t.howFirst, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
        const SizedBox(height: 4),
        Text(t.howFirstText(sessions), style: TextStyle(fontSize: 14, height: 1.4, color: c.fg)),
        Align(alignment: Alignment.centerRight, child: TextButton(onPressed: onClose, child: Text(t.gotIt))),
      ]),
    );
  }
}

class _GeneralCard extends StatelessWidget {
  const _GeneralCard({required this.ranks});

  final Ranks ranks;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.awards;
    final rank = ranks.general;
    final started = !ranks.isEmpty;
    final medal = MedalView(pose: rank == Rank.none ? OtterPose.sleep : OtterPose.cheer, rank: rank, size: 116);
    final text = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(started ? t.general : t.noRanksTitle, style: TextStyle(fontSize: started ? 13 : 17, fontWeight: FontWeight.w600, color: started ? c.muted : c.fgStrong)),
      if (started) ...[
        Text(t.otter(rank), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: c.fgStrong)),
        Text('${rank.label} · ${t.points(pointsText(ranks.score))}', style: TextStyle(fontSize: 14, color: c.fg, fontFeatures: tabular)),
        const SizedBox(height: 10),
        NextRankBar(score: ranks.score),
        const SizedBox(height: 5),
        Text(rank.next == null ? t.top : t.missing(pointsText(rank.next!.from - ranks.score), rank.next!), style: TextStyle(fontSize: 13, color: c.muted)),
      ] else ...[
        const SizedBox(height: 6),
        Text(t.noRanksText, style: TextStyle(fontSize: 14, height: 1.4, color: c.muted)),
      ],
    ]);
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (largeText(context)) ...[Center(child: medal), const SizedBox(height: 12), text] else Row(children: [medal, const SizedBox(width: 16), Expanded(child: text)]),
        if (started) ...[const SizedBox(height: 12), Text(t.generalHint, style: TextStyle(fontSize: 12.5, color: c.muted))],
      ]),
    );
  }
}

/// Las siete partes con su medalla; al tocar una se ve qué la sube (R20.4).
class _PartsCard extends StatelessWidget {
  const _PartsCard({required this.ranks});

  final Ranks ranks;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.awards;
    return CardList(header: CardHeader(t.byPart), children: [
      for (final g in muscleGroups)
        () {
          final p = ranks.part(g.id);
          final next = p.rank.next;
          return InkWell(
            onTap: () => context.push('/progreso/logros/rango/${g.id}'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
              child: Row(children: [
                MedalView(pose: poseOfPart(g.id), rank: p.rank, size: 54, locked: p.rank == Rank.none),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Wrap(alignment: WrapAlignment.spaceBetween, spacing: 10, children: [
                      Text(g.label, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
                      Text('${p.rank.label} · ${pointsText(p.score)}', style: TextStyle(fontSize: 14, color: c.fg, fontFeatures: tabular)),
                    ]),
                    const SizedBox(height: 6),
                    NextRankBar(score: p.score, height: 6),
                    const SizedBox(height: 4),
                    Text(next == null ? t.top : t.missing(pointsText(p.missing!), next), style: TextStyle(fontSize: 12.5, color: c.muted)),
                  ]),
                ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right, size: 20, color: c.faint),
              ]),
            ),
          );
        }(),
    ]);
  }
}

/// Desafío del mes (R21.4): propuesto, en curso o cumplido.
class MonthlyChallengeCard extends ConsumerStatefulWidget {
  const MonthlyChallengeCard({super.key});

  @override
  ConsumerState<MonthlyChallengeCard> createState() => _MonthlyChallengeCardState();
}

class _MonthlyChallengeCardState extends ConsumerState<MonthlyChallengeCard> {
  /// Cuál de las propuestas se está mirando.
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.awards;
    final challenge = ref.watch(monthlyChallengeProvider);
    if (challenge == null) return const SizedBox.shrink();
    final goals = ref.watch(monthlyGoalsProvider);
    final goal = challenge.accepted ? challenge.goal : goals[_index % goals.length];
    Future<void> answer(MonthlyGoal? g, {String? message}) async {
      HapticFeedback.selectionClick();
      await runGuarded(context, () => ref.read(awardsActionsProvider).answerChallenge(g), success: message);
    }

    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.flag_outlined, size: 18, color: c.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(t.challenge, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong))),
          if (challenge.accepted && !challenge.done) IconButton(tooltip: t.leaveChallenge, onPressed: () => answer(null, message: t.challengeDeclined), icon: Icon(Icons.close, size: 20, color: c.muted)),
        ]),
        const SizedBox(height: 6),
        Text(goal.title, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
        const SizedBox(height: 2),
        Text(t.challengeText(goal.kind), style: TextStyle(fontSize: 14, height: 1.35, color: c.fg)),
        const SizedBox(height: 12),
        if (challenge.accepted) ...[
          PointsBar(label: challenge.done ? t.challengeDone : t.daysLeft(challenge.daysLeft), value: challenge.value.clamp(0, challenge.goal.target.toDouble()).toDouble(), max: goal.target.toDouble()),
        ] else ...[
          Text(t.challengeWhy, style: TextStyle(fontSize: 13, color: c.muted)),
          const SizedBox(height: 10),
          FilledButton(onPressed: () => answer(goal), child: Text(t.accept)),
          const SizedBox(height: 8),
          ButtonRow(children: [
            OutlinedButton(onPressed: () => setState(() => _index++), child: Text(t.another)),
            OutlinedButton(onPressed: () => answer(null, message: t.challengeDeclined), child: Text(t.notThisMonth, textAlign: TextAlign.center)),
          ]),
        ],
      ]),
    );
  }
}

/// Ocultar rangos, medallas o racha, y pausar la baja (R20.9, R20.10).
Future<void> showAwardOptions(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(l10n.awards.options, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: sheet.colors.fgStrong)),
            ),
            const SizedBox(height: 6),
            const AwardOptionTiles(),
          ]),
        ),
      ),
    );

/// Los interruptores, también usados en Ajustes.
class AwardOptionTiles extends ConsumerWidget {
  const AwardOptionTiles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = l10n.awards;
    final options = ref.watch(awardOptionsProvider).value ?? const AwardOptions();
    final actions = ref.read(awardsActionsProvider);
    final pause = options.openPause;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SwitchListTile.adaptive(
        title: Text(t.showRanks),
        subtitle: Text(t.showRanksHint),
        value: options.showRanks,
        onChanged: (on) => runGuarded(context, () => actions.setShowRanks(on)),
      ),
      if (options.showRanks)
        SwitchListTile.adaptive(
          title: Text(t.pause),
          subtitle: Text(pause == null ? t.pauseHint : t.pausedSince(fullDate(pause.from))),
          value: pause != null,
          onChanged: (on) => runGuarded(context, () => actions.setPaused(on)),
        ),
      SwitchListTile.adaptive(
        title: Text(t.showStreak),
        value: options.showStreak,
        onChanged: (on) => runGuarded(context, () => actions.setShowStreak(on)),
      ),
    ]);
  }
}

/// Rango de una parte del cuerpo, explicado (R20.4): qué lo sube, cuánto falta y qué
/// sesiones lo sostienen.
class PartRankPage extends ConsumerWidget {
  const PartRankPage({super.key, required this.part});

  final String part;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.awards;
    final group = muscleGroups.where((g) => g.id == part).firstOrNull ?? muscleGroups.first;
    final data = ref.watch(strengthDataProvider);
    final ranks = ref.watch(ranksProvider);
    final hasWeight = ref.watch(weightsProvider).value?.isNotEmpty ?? false;
    final sex = ref.watch(comparedSexProvider);
    final unit = ref.watch(weightUnitProvider);
    void back() => context.canPop() ? context.pop() : context.go('/progreso/logros');

    return AsyncView(combineAsync([data, ranks], () => (data.requireValue, ranks.requireValue)), builder: (value) {
      final (data, ranks) = value;
      final p = ranks.part(group.id);
      final next = p.rank.next;
      final reference = referenceFor(group.id);
      final small = TextStyle(fontSize: 13.5, height: 1.4, color: c.muted);
      final weeks = p.weeksToNext;
      return PageBody(children: [
        PageHeader(title: group.label, onBack: back),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: MedalView(pose: poseOfPart(group.id), rank: p.rank, size: 150, locked: p.rank == Rank.none)),
            const SizedBox(height: 10),
            Text(p.rank.label, textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: c.fgStrong)),
            Text(t.points(pointsText(p.score)), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: c.fg, fontFeatures: tabular)),
            const SizedBox(height: 12),
            NextRankBar(score: p.score),
            const SizedBox(height: 5),
            Text(next == null ? t.top : t.missing(pointsText(p.missing!), next), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.fg)),
            if (next != null) ...[
              const SizedBox(height: 4),
              Text(weeks == null ? t.needsStrength(next) : t.weeksToNext(weeks, next), textAlign: TextAlign.center, style: small),
            ],
          ]),
        ),
        if (p.drop > 0 || p.idleWeeks > restWeeks)
          AppCard(
            padding: const EdgeInsets.all(14),
            child: Text(p.idleWeeks > restWeeks ? t.idle(p.idleWeeks) : t.recovering(t.points(pointsText(p.drop))), style: TextStyle(fontSize: 14, height: 1.4, color: c.fg)),
          ),
        AppCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.howItRises, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
            const SizedBox(height: 12),
            PointsBar(label: t.constancy, value: p.constancy, max: p.constancyCap),
            const SizedBox(height: 6),
            Text('${reference == null ? t.constancyRuleCore : t.constancyRule} ${t.weekSoFar(l10n.muscles.sets(pointsText(p.weekSets)))}', style: small),
            if (reference != null) ...[
              const SizedBox(height: 16),
              PointsBar(label: t.strength, value: p.strength, max: halfPoints),
              const SizedBox(height: 6),
              Text(t.strengthRule(data.nameOf(reference.exerciseIds.first).toLowerCase()), style: small),
              const SizedBox(height: 6),
              if (p.lift case final lift?)
                InkWell(
                  onTap: () => context.push('/fuerza/historial/${lift.workoutId}'),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Row(children: [
                      Icon(Icons.emoji_events_outlined, size: 18, color: c.warning),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${t.liftLine(formatWeight(lift.kg, unit), plainNumber(lift.reps), formatNumber(lift.ratio, maxFractionDigits: 2))} · ${relativeDay(lift.date)}',
                          style: TextStyle(fontSize: 14, height: 1.35, color: c.fg),
                        ),
                      ),
                      Icon(Icons.chevron_right, size: 20, color: c.faint),
                    ]),
                  ),
                )
              else
                Text(hasWeight ? t.noLift : t.noBodyWeight, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.fg)),
              const SizedBox(height: 6),
              Text('${t.ceiling(formatNumber(reference.ceiling(sex), maxFractionDigits: 2))} ${reference.published ? t.ceilingSource : t.ceilingEstimated}${sex == null ? ' ${t.sexHint}' : ''}', style: small),
            ],
          ]),
        ),
        if (p.sessions.isNotEmpty)
          CardList(header: CardHeader(t.sustainedBy), children: [
            for (final s in p.sessions)
              ListTile(
                title: ShortText(s.name),
                subtitle: Text(t.sessionLine(capitalize(relativeDay(s.date)), l10n.muscles.sets(pointsText(s.sets)))),
                trailing: Icon(Icons.chevron_right, color: c.faint),
                onTap: () => context.push('/fuerza/historial/${s.workoutId}'),
              ),
          ]),
        CardList(header: CardHeader(t.allRanks), children: [
          for (final r in Rank.earned)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
              child: Row(children: [
                MedalView(pose: poseOfPart(group.id), rank: r, size: 46, locked: !p.reached.containsKey(r)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(r.label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
                    Text(p.reached[r] == null ? t.fromPoints(r.from.round()) : t.reachedOn(fullDate(p.reached[r]!.date)), style: TextStyle(fontSize: 13, color: c.muted)),
                  ]),
                ),
                if (r == p.rank) Icon(Icons.check_circle, size: 20, color: c.primary),
              ]),
            ),
        ]),
      ]);
    });
  }
}

/// Vitrina (R20.6): obtenidas, en curso y por descubrir, con filtro por tipo.
class ShowcasePage extends ConsumerStatefulWidget {
  const ShowcasePage({super.key});

  @override
  ConsumerState<ShowcasePage> createState() => _ShowcasePageState();
}

class _ShowcasePageState extends ConsumerState<ShowcasePage> {
  MedalGroup? _group;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.awards;
    return AsyncView(ref.watch(medalsProvider), builder: (all) {
      final list = [for (final m in all) if (_group == null || m.kind.group == _group) m];
      final s = Showcase.of(list);
      return PageBody(children: [
        PageHeader(title: t.showcase, subtitle: t.earnedOf(all.where((m) => m.earned).length, all.length), onBack: () => context.canPop() ? context.pop() : context.go('/progreso/logros')),
        ChoicePills<MedalGroup?>(scrollable: true, options: const [null, ...MedalGroup.values], selected: _group, onSelected: (g) => setState(() => _group = g), label: (g) => g == null ? t.allGroups : t.group(g)),
        for (final (title, medals, progress) in [(t.earned, s.earned, false), (t.inProgress, s.inProgress, true), (t.toDiscover, s.toDiscover, false)])
          if (medals.isNotEmpty || title == t.earned)
            AppCard(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                CardHeader('$title (${medals.length})'),
                if (medals.isEmpty)
                  Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 12), child: Text(t.noMedals, style: TextStyle(fontSize: 14, color: c.muted)))
                else
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: MedalGrid(medals: medals, showProgress: progress)),
              ]),
            ),
      ]);
    });
  }
}
