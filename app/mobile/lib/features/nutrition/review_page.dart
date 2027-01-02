/// Revisión de la semana (R25.2, R25.3): peso, días anotados, gasto medido y, si
/// corresponde, metas nuevas que solo cambian si se aceptan.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/body_providers.dart';
import '../../app/navigation.dart';
import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/body/energy.dart';
import '../../core/body/progress.dart';
import '../../core/body/weekly_review.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/models.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/sim_widgets.dart' show BottomActions;
import '../../ui/widgets.dart';

String _kcal(num n) => formatNumber(jsRound(n / 10) * 10, maxFractionDigits: 0);

String _kg(num n) => formatNumber(n, maxFractionDigits: 1);

String reviewWeek(WeeklyReview r) => l10n.tracking.reviewReady(shortDate(r.from), shortDate(r.to));

/// Invitación a revisar la semana, o lo que se decidió. Va en Progreso y en «Hoy».
class ReviewCard extends ConsumerWidget {
  const ReviewCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final review = ref.watch(weeklyReviewProvider);
    if (review == null) return const SizedBox.shrink();
    final c = context.colors;
    final t = l10n.tracking;
    final pending = ref.watch(reviewPendingProvider);
    final answer = ref.watch(reviewAnswerProvider);
    return AppCard(
      onTap: () => context.push('/progreso/revision'),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(children: [
        GradientIcon(pending ? Icons.fact_check_outlined : Icons.task_alt, size: 42),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t.review, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
            Text(
              pending || answer == null || !answer.answers(review) ? reviewWeek(review) : t.reviewed(answer.changed),
              style: TextStyle(fontSize: 13, height: 1.3, color: c.muted),
            ),
          ]),
        ),
        Icon(Icons.chevron_right, color: c.faint),
      ]),
    );
  }
}

class WeeklyReviewPage extends ConsumerStatefulWidget {
  const WeeklyReviewPage({super.key});

  @override
  ConsumerState<WeeklyReviewPage> createState() => _WeeklyReviewPageState();
}

class _WeeklyReviewPageState extends ConsumerState<WeeklyReviewPage> {
  bool _saving = false;

  Future<void> _answer(WeeklyReview review, {required bool change}) async {
    final t = l10n.tracking;
    setState(() => _saving = true);
    HapticFeedback.lightImpact();
    final previous = ref.read(goalsProvider).value;
    final actions = ref.read(reviewActionsProvider);
    final nutrition = ref.read(nutritionActionsProvider);
    final ok = await runGuarded(context, () => actions.answer(review, change: change));
    if (!mounted) return;
    setState(() => _saving = false);
    if (!ok) return;
    final messenger = ScaffoldMessenger.of(context);
    final colors = context.colors;
    context.backOr('/progreso/cuerpo');
    if (change && previous != null) {
      showUndoOn(messenger, colors, t.goalsChanged, () {
        nutrition.saveGoals(previous).ignore();
        actions.answer(review, change: false).ignore();
      }, icon: Icons.track_changes);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n.tracking;
    final review = ref.watch(weeklyReviewProvider);
    final goals = ref.watch(goalsProvider).value;
    if (review == null || goals == null) return Scaffold(appBar: AppBar(title: BarTitle(t.review)), body: const LoadingView());
    final proposed = review.proposed;
    final done = !ref.watch(reviewPendingProvider);
    return Scaffold(
      appBar: AppBar(title: BarTitle(t.review)),
      bottomNavigationBar: done && proposed == null
          ? null
          : BottomActions(children: [
              if (proposed != null) ...[
                FilledButton(onPressed: _saving ? null : () => _answer(review, change: true), child: Text(t.useNew)),
                OutlinedButton(onPressed: _saving ? null : () => _answer(review, change: false), child: Text(t.keepMine)),
              ] else
                FilledButton(onPressed: _saving ? null : () => _answer(review, change: false), child: Text(t.understood)),
            ]),
      body: PageBody(gap: 12, children: [
        Text(reviewWeek(review), style: TextStyle(fontSize: 14, color: context.colors.muted)),
        _GoalsCard(review: review, goals: goals, goal: ref.watch(bodyGoalProvider).value?.type ?? GoalType.maintain),
        _FoodCard(review),
        if (shown.weight) _WeightCard(review),
        _ExpenditureCard(review),
      ]),
    );
  }
}

/// Un dato de la revisión: ícono, título, lo que pasó y de dónde sale.
class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.title, required this.value, this.detail, this.child});

  final IconData icon;
  final String title;
  final String value;
  final String? detail;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(icon, size: 18, color: c.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted))),
        ]),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.3, height: 1.25, color: c.fgStrong)),
        if (detail != null) ...[const SizedBox(height: 3), Text(detail!, style: TextStyle(fontSize: 13, height: 1.4, color: c.fg))],
        if (child != null) ...[const SizedBox(height: 10), child!],
      ]),
    );
  }
}

class _GoalsCard extends StatelessWidget {
  const _GoalsCard({required this.review, required this.goals, required this.goal});

  final WeeklyReview review;
  final Goals goals;
  final GoalType goal;

  @override
  Widget build(BuildContext context) {
    final t = l10n.tracking;
    final proposed = review.proposed;
    double mid(Goals g) => (g.range(MacroKey.kcal).min + g.range(MacroKey.kcal).max) / 2;
    final notes = [
      if (proposed != null) ...[
        if (shown.kcal) '${t.proposal(_kcal(mid(goals)), _kcal(mid(proposed)))}.',
        t.proposalWhy(l10n.body.goalVerb(goal)),
        if (review.limited && shown.kcal) t.limited(maxWeeklyStepKcal),
      ],
      if (review.floored) t.floored,
      if (review.tooFast) t.tooFast,
      if (review.advice == ReviewAdvice.unknown) t.missingWhy,
    ];
    return _Fact(
      icon: Icons.track_changes,
      title: t.goals,
      value: switch (review.advice) {
        ReviewAdvice.keep => t.goalsFine,
        ReviewAdvice.raise => t.goalsRaise,
        ReviewAdvice.lower => t.goalsLower,
        ReviewAdvice.unknown => t.missing,
      },
      detail: notes.isEmpty ? null : notes.join(' '),
      child: review.advice == ReviewAdvice.unknown ? _Missing(review.progress) : null,
    );
  }
}

/// Qué falta para medir el gasto, con números.
class _Missing extends StatelessWidget {
  const _Missing(this.progress);

  final ObservedProgress progress;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.tracking;
    final weights = 3 - progress.weighIns;
    final lines = [
      if (progress.loggedDays < minObservedDays) t.missingFood(progress.loggedDays, minObservedDays),
      if (weights > 0) t.missingWeights(weights) else if (progress.weightSpanDays < minWeightSpanDays) t.missingSpan(progress.weightSpanDays),
    ];
    // Hay registros, pero dan un gasto imposible: seguramente son días a medias.
    if (lines.isEmpty) lines.add(t.missingWhole);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final line in lines)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.radio_button_unchecked, size: 16, color: c.muted),
            const SizedBox(width: 8),
            Expanded(child: Text(line, style: TextStyle(fontSize: 14, color: c.fgStrong))),
          ]),
        ),
    ]);
  }
}

class _FoodCard extends StatelessWidget {
  const _FoodCard(this.review);

  final WeeklyReview review;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.tracking;
    return _Fact(
      icon: Icons.restaurant,
      title: t.food,
      value: t.loggedDays(review.loggedDays),
      detail: review.avgKcal == null || !shown.kcal ? null : t.average(_kcal(review.avgKcal!)),
      child: ExcludeSemantics(
        child: Row(children: [
          for (final (i, on) in review.logged.indexed)
            Expanded(
              child: Column(children: [
                Text(l10n.format.weekdayInitials[i], style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.muted)),
                const SizedBox(height: 4),
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: on ? c.primary : null, border: on ? null : Border.all(color: c.border, width: 1.5)),
                  child: on ? Icon(Icons.check, size: 16, color: c.onPrimary) : null,
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _WeightCard extends StatelessWidget {
  const _WeightCard(this.review);

  final WeeklyReview review;

  @override
  Widget build(BuildContext context) {
    final t = l10n.tracking;
    final change = review.change;
    final kg = review.trendAfter;
    return _Fact(
      icon: Icons.monitor_weight_outlined,
      title: t.weight,
      value: change == null || kg == null
          ? t.noWeight
          : change.abs() < 0.05
              ? t.weightSteady(_kg(kg))
              : t.weightChange('${change > 0 ? '+' : '−'}${_kg(change.abs())}', _kg(kg)),
    );
  }
}

class _ExpenditureCard extends StatelessWidget {
  const _ExpenditureCard(this.review);

  final WeeklyReview review;

  @override
  Widget build(BuildContext context) {
    final t = l10n.tracking;
    final o = review.observed;
    if (o == null || !shown.kcal) return const SizedBox.shrink();
    return _Fact(icon: Icons.local_fire_department_outlined, title: t.expenditure, value: t.expenditureOf(_kcal(o.tdee)), detail: t.expenditureWhy(o.days));
  }
}
