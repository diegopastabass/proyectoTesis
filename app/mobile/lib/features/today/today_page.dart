/// «Hoy» (R17.1): el día en una pantalla. Cada tarjeta responde una pregunta (qué falta
/// comer, qué entrenar, qué músculos van quedando atrás) y lleva a su sección.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/awards_providers.dart';
import '../../app/body_providers.dart';
import '../../app/group_providers.dart';
import '../../app/navigation.dart';
import '../../app/plan_providers.dart';
import '../../app/privacy.dart';
import '../../app/progress_providers.dart';
import '../../app/providers.dart';
import '../../app/race_providers.dart';
import '../../app/theme.dart';
import '../../app/today_providers.dart';
import '../../core/awards/ranks.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/macros.dart';
import '../../core/strength/catalog.dart';
import '../../core/strength/muscles.dart';
import '../../l10n/l10n.dart';
import '../../platform/capability.dart';
import '../../platform/platform_providers.dart';
import '../../ui/body_map.dart';
import '../../ui/format.dart';
import '../../ui/otter.dart';
import '../../ui/widgets.dart';
import '../awards/award_widgets.dart';
import '../groups/group_widgets.dart';
import '../muscles/muscles_page.dart';
import '../nutrition/pace_card.dart';
import '../nutrition/review_page.dart';
import '../progress/recap_page.dart' show RecapCardInvite;
import '../race/race_widgets.dart' show RaceCard;
import '../nutrition/weight_sheet.dart';
import 'customize_sheet.dart';
import 'readiness_card.dart';
import 'reminders_card.dart';
import 'training_card.dart';

class TodayPage extends ConsumerWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final today = ref.watch(todayProvider);
    final cards = ref.watch(todayLayoutProvider).visible;
    final setup = ref.watch(setupPendingProvider);

    // Las tarjetas chicas seguidas van de a dos por fila.
    final blocks = <Widget>[];
    var small = <Widget>[];
    void flush() {
      if (small.isEmpty) return;
      blocks.add(small.length == 1 ? small.first : TileGrid(columns: largeText(context) ? 1 : 2, children: small));
      small = [];
    }

    final gap = ref.watch(partGapProvider);
    final streak = ref.watch(streakVisibleProvider);
    for (final card in cards) {
      if (card == TodayCard.streak && !streak) continue;
      if (card == TodayCard.readiness && !ref.watch(readinessVisibleProvider)) continue;
      if (card == TodayCard.groups && ref.watch(todayGroupsProvider).isEmpty) continue;
      final Widget child = switch (card) {
        TodayCard.food => _FoodCard(date: today),
        TodayCard.readiness => const ReadinessCard(),
        TodayCard.training => const TrainingCard(),
        TodayCard.muscles => const _MusclesCard(),
        TodayCard.groups => const GroupsTodayCard(),
        TodayCard.steps => _StepsTile(date: today),
        TodayCard.water => _WaterTile(date: today),
        TodayCard.streak => const _StreakTile(),
        TodayCard.weight => const _WeightTile(),
      };
      if (card.small) {
        small.add(child);
      } else {
        flush();
        blocks.add(child);
        // La parte que quedó atrás, junto al mapa que la muestra (R19.6).
        if (card == TodayCard.muscles && gap != null) blocks.add(GapNotice(gap: gap));
      }
    }
    flush();

    return PageBody(children: [
      Row(children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Text(capitalize(longDate(today)), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: c.muted)),
          ),
        ),
        IconButton(
          tooltip: l10n.today.customize,
          onPressed: () => showCustomizeToday(context),
          icon: Icon(Icons.tune_rounded, size: 22, color: c.muted),
        ),
      ]),
      if (setup) const _SetupCard() else if (ref.watch(remindersOfferProvider)) const RemindersCard(),
      // De a uno: el resumen lleva a revisar las metas de comida.
      if (ref.watch(recapReadyProvider) case final period?)
        RecapCardInvite(period)
      else if (reviewWeekday(today) && ref.watch(reviewPendingProvider))
        const ReviewCard(),
      if (ref.watch(raceNoticeProvider) case final notice?) RaceCard(notice),
      if (ref.watch(groupDoneProvider) case final done?) GroupDoneCard(done, onTap: () => context.push('/retos/${done.challenge.code}')),
      ...blocks,
      if (blocks.isEmpty)
        AppCard(
          onTap: () => showCustomizeToday(context),
          child: EmptyState(icon: Icons.dashboard_customize_outlined, title: l10n.today.emptyTitle, message: l10n.today.emptyText),
        ),
    ]);
  }
}

/// Encabezado de una tarjeta: ícono, nombre y, si lleva a otra pantalla, la flecha.
class TodayHeader extends StatelessWidget {
  const TodayHeader(this.icon, this.title, {super.key, this.note, this.link = true});

  final IconData icon;
  final String title;
  final String? note;
  final bool link;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong));
    return Row(children: [
      Icon(icon, size: 18, color: c.primary),
      const SizedBox(width: 8),
      if (note == null)
        Expanded(child: name)
      else ...[
        name,
        const SizedBox(width: 8),
        Expanded(child: ShortText(note!, lines: 1, textAlign: TextAlign.right, style: TextStyle(fontSize: 12, color: c.muted))),
      ],
      if (link) Icon(Icons.chevron_right, size: 20, color: c.faint),
    ]);
  }
}

/// Recuerda el cuestionario a quien lo saltó. Se cierra y no vuelve.
class _SetupCard extends ConsumerWidget {
  const _SetupCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.today;
    return AppCard(
      borderColor: c.primary.withValues(alpha: 0.5),
      padding: const EdgeInsets.fromLTRB(14, 8, 4, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(t.setupTitle, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong))),
          IconButton(
            tooltip: t.dismiss,
            onPressed: () => ref.read(localFlagProvider(UiFlag.setupCardDismissed).notifier).set(true),
            icon: Icon(Icons.close, size: 20, color: c.muted),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.setupText, style: TextStyle(fontSize: 14, height: 1.35, color: c.fg)),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => context.push('/bienvenida/cuestionario'), child: Text(t.answer)),
          ]),
        ),
      ]),
    );
  }
}

class _FoodCard extends ConsumerWidget {
  const _FoodCard({required this.date});

  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pace = ref.watch(dayPaceProvider(date));
    final goals = ref.watch(dayGoalsProvider(date));
    final entries = ref.watch(dayEntriesProvider(date));
    final meal = mealForNow();
    final body = switch (entries) {
      AsyncError(:final error) => ErrorView(error),
      _ when pace == null || goals == null => const LoadingView(),
      _ => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PaceSummary(date: date, pace: pace, child: MacroMinis(totals: sumMacros((entries.value ?? const []).map((e) => e.macros)), goals: goals)),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => context.openLog(date: date, meal: meal, returnTo: '/'),
            icon: Icon(meal.icon, size: 18),
            label: Text(l10n.pace.logMeal(meal.label)),
          ),
        ]),
    };
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      onTap: () => context.openDiary(date),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TodayHeader(Icons.restaurant, l10n.today.food),
        const SizedBox(height: 10),
        body,
      ]),
    );
  }
}

/// Mapa corporal pequeño: qué partes se trabajaron en los últimos 7 días y cuáles no.
class _MusclesCard extends ConsumerWidget {
  const _MusclesCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.today;
    final sets = ref.watch(weekMusclesProvider);
    final figure = ref.watch(bodyFigureProvider);
    String n(double v) => formatNumber(v, maxFractionDigits: 1);

    final Widget body;
    if (sets == null) {
      body = const LoadingView();
    } else {
      final worked = [for (final g in muscleGroups) if (sets.part(g.id) > 0) g]..sort((a, b) => sets.part(b.id).compareTo(sets.part(a.id)));
      final idle = [for (final g in muscleGroups) if (sets.part(g.id) <= 0) g.label.toLowerCase()];
      final missing = worked.isEmpty
          ? t.noSets
          : idle.isEmpty
              ? t.allParts
              : t.without(l10n.format.list(idle));
      final summary = '${worked.map((g) => t.partSets(g.label, n(sets.part(g.id)))).join(', ')}${worked.isEmpty ? '' : '. '}$missing';
      final list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisAlignment: MainAxisAlignment.center, children: [
        for (final g in worked.take(5))
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Row(children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: bandColor(c, SetBand.of(sets.part(g.id))), borderRadius: BorderRadius.circular(3))),
              const SizedBox(width: 8),
              Expanded(child: ShortText(g.label, style: TextStyle(fontSize: 14, color: c.fg))),
              Text(n(sets.part(g.id)), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.fgStrong, fontFeatures: tabular)),
            ]),
          ),
        Text(missing, style: TextStyle(fontSize: 13, height: 1.3, color: c.muted)),
      ]);
      final map = Row(mainAxisSize: MainAxisSize.min, children: [
        BodyMap(figure: figure, side: BodySide.front, sets: sets),
        const SizedBox(width: 6),
        BodyMap(figure: figure, side: BodySide.back, sets: sets),
      ]);
      body = Semantics(
        label: t.mapLabel(summary),
        excludeSemantics: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (largeText(context)) ...[
            Center(child: map),
            const SizedBox(height: 12),
            list,
          ] else
            Row(children: [map, const SizedBox(width: 16), Expanded(child: list)]),
          const SizedBox(height: 12),
          Wrap(spacing: 14, runSpacing: 4, children: [
            for (final (band, text) in [(SetBand.low, t.bandLow), (SetBand.medium, t.bandMedium), (SetBand.high, t.bandHigh)])
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: bandColor(c, band), borderRadius: BorderRadius.circular(3))),
                const SizedBox(width: 5),
                Text(text, style: TextStyle(fontSize: 12, color: c.muted)),
              ]),
          ]),
        ]),
      );
    }
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      onTap: () => context.go('/progreso/musculos'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TodayHeader(Icons.accessibility_new, t.muscles, note: t.last7Days),
        const SizedBox(height: 12),
        body,
        const _RankRow(),
      ]),
    );
  }
}

/// El rango general al pie del mapa: su nutria, el nombre y cuánto falta.
class _RankRow extends ConsumerWidget {
  const _RankRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ranks = ref.watch(ranksVisibleProvider) ? ref.watch(ranksProvider).value : null;
    if (ranks == null || ranks.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    final t = l10n.awards;
    final rank = ranks.general;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 10),
      const Divider(height: 1),
      InkWell(
        onTap: () => context.go('/progreso/logros'),
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(children: [
            MedalView(pose: OtterPose.cheer, rank: rank, size: 46, locked: rank == Rank.none),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${t.otter(rank)} · ${rank.label}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
                Text(rank.next == null ? t.top : t.missing(pointsText(rank.next!.from - ranks.score), rank.next!), style: TextStyle(fontSize: 13, color: c.muted)),
              ]),
            ),
            Icon(Icons.chevron_right, size: 20, color: c.faint),
          ]),
        ),
      ),
    ]);
  }
}

/// Tarjeta chica: un dato del día, su avance y, si se puede, un botón para sumar.
class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.label, required this.value, required this.caption, this.progress, this.onTap, this.action, this.color});

  final IconData icon;
  final String label;
  final String value;
  final String caption;
  final double? progress;
  final VoidCallback? onTap;

  /// Botón a la derecha del valor.
  final Widget? action;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 14),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(icon, size: 18, color: color ?? c.primary),
          const SizedBox(width: 7),
          Expanded(child: ShortText(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong))),
        ]),
        const SizedBox(height: 4),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value, maxLines: 1, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: c.fgStrong, fontFeatures: tabular)),
              ),
              Text(caption, maxLines: 2, style: TextStyle(fontSize: 12.5, height: 1.25, color: c.muted)),
            ]),
          ),
          ?action,
        ]),
        if (progress != null) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(value: progress!.clamp(0.0, 1.0), minHeight: 6, backgroundColor: c.bgHard, color: c.primary),
            ),
          ),
        ],
      ]),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.label, required this.onPressed});

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
        tooltip: label,
        style: IconButton.styleFrom(minimumSize: const Size(44, 44), backgroundColor: context.colors.primarySoft, foregroundColor: context.colors.primary),
        onPressed: onPressed,
        icon: Icon(icon, size: 22),
      );
}

class _StepsTile extends ConsumerWidget {
  const _StepsTile({required this.date});

  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = l10n.today;
    final status = ref.watch(healthStatusProvider).value;
    final goal = ref.watch(stepsGoalProvider);
    final steps = ref.watch(weekStepsProvider(date)).value?.where((d) => d.date == date).firstOrNull?.steps;
    String n(int v) => formatNumber(v, maxFractionDigits: 0);
    if (status != null && !status.usable) {
      final available = status != CapabilityStatus.unsupported && status != CapabilityStatus.notImplemented;
      return _Tile(
        icon: Icons.directions_walk,
        label: t.steps,
        value: available ? t.connect : '–',
        caption: t.connectHint,
        onTap: available ? () => runGuarded(context, () async => connectHealth(ref)) : null,
      );
    }
    return _Tile(
      icon: Icons.directions_walk,
      label: t.steps,
      value: steps == null ? '–' : n(steps),
      caption: t.goalOf(n(goal)),
      progress: (steps ?? 0) / goal,
      onTap: () => context.push('/pasos?d=$date'),
    );
  }
}

class _WaterTile extends ConsumerWidget {
  const _WaterTile({required this.date});

  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = l10n.today;
    final ml = ref.watch(waterProvider(date)).value ?? 0;
    final goal = ref.watch(waterGoalProvider);
    String liters(num v) => '${formatNumber(v / 1000, maxFractionDigits: 2)} L';
    return _Tile(
      icon: Icons.water_drop_outlined,
      label: t.water,
      value: liters(ml),
      caption: t.goalOf(liters(goal)),
      progress: goal <= 0 ? 0 : ml / goal,
      onTap: () => context.openDiary(date),
      action: _RoundButton(
        icon: Icons.add,
        label: t.addGlass,
        onPressed: () {
          HapticFeedback.selectionClick();
          runGuarded(context, () => ref.read(nutritionActionsProvider).addWater(date, 250));
        },
      ),
    );
  }
}

class _StreakTile extends ConsumerWidget {
  const _StreakTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.today;
    final streak = ref.watch(streakProvider).value;
    final days = streak?.current ?? 0;
    return _Tile(
      icon: Icons.local_fire_department,
      color: days > 0 ? c.warning : c.muted,
      label: t.streak,
      value: streak == null ? '–' : t.days(days),
      caption: switch (streak) {
        null => '',
        _ when streak.activeToday => t.streakDone,
        _ when streak.restToday => t.streakRest,
        _ when days > 0 => t.streakPending,
        _ => t.streakStart,
      },
      onTap: () => context.go('/progreso/calendario'),
    );
  }
}

class _WeightTile extends ConsumerWidget {
  const _WeightTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = l10n.today;
    final last = ref.watch(weightsProvider).value?.lastOrNull;
    return _Tile(
      icon: Icons.monitor_weight_outlined,
      label: t.weight,
      value: switch (last) {
        null => '–',
        // Sin el número queda cuándo fue.
        _ when !shown.weight => capitalize(_when(last.date, ref.watch(todayProvider))),
        _ => '${formatKgValue(last.kg)} kg',
      },
      caption: last == null ? t.noWeight : (shown.weight ? capitalize(_when(last.date, ref.watch(todayProvider))) : l10n.tracking.lastEntry),
      onTap: () => context.go('/progreso/cuerpo'),
      action: _RoundButton(icon: Icons.add, label: t.logWeight, onPressed: () => showWeightSheet(context, ref)),
    );
  }

  String _when(String date, String today) => date == today ? l10n.format.today : relativeDay(date);
}
