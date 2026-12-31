/// Metas del día según el entrenamiento (R29.4, CU-18) y nota en una comida (CU-20).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/day_goal_providers.dart';
import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/macros.dart';
import '../../core/nutrition/models.dart';
import '../../core/nutrition/training_goals.dart';
import '../../core/strength/calendar.dart';
import '../../core/suggestions/reason.dart';
import '../../core/suggestions/weekly_plan.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/macros.dart';
import '../../ui/sim_widgets.dart';
import '../../ui/week_bars.dart';
import '../../ui/widgets.dart';
import '../plan/reason_tile.dart';
import 'weight_sheet.dart';

String _n(num v) => formatNumber(v, maxFractionDigits: 0);

String _span(Range r) => '${_n(r.min)}–${_n(r.max)}';

/// La meta de cada día de la semana, de dónde sale y qué comer alrededor del entrenamiento.
/// Sin activarla se ve cómo quedaría.
class DayTargetsPage extends ConsumerStatefulWidget {
  const DayTargetsPage({super.key, this.rest = false});

  /// Abre en un día de descanso de la semana.
  final bool rest;

  @override
  ConsumerState<DayTargetsPage> createState() => _DayTargetsPageState();
}

class _DayTargetsPageState extends ConsumerState<DayTargetsPage> {
  String? _chosen;

  @override
  Widget build(BuildContext context) {
    final t = l10n.nutrition;
    final c = context.colors;
    final today = ref.watch(todayProvider);
    final week = [for (var i = 0; i < 7; i++) addDays(weekStart(today), i)];
    final targets = [for (final d in week) ref.watch(dayTargetProvider(d))];
    if (targets.any((x) => x == null)) {
      final waiting = !ref.watch(weightsProvider).hasValue || !ref.watch(goalsProvider).hasValue;
      return Scaffold(
        appBar: AppBar(title: BarTitle(t.dayTargets)),
        body: waiting
            ? const LoadingView()
            : PageBody(children: [
                AppCard(child: EmptyState(icon: Icons.monitor_weight_outlined, title: t.noWeight, message: t.noWeightHint)),
                FilledButton(onPressed: () => showWeightSheet(context, ref), child: Text(l10n.today.logWeight)),
              ]),
      );
    }
    final rest = widget.rest ? week.where((d) => targets[week.indexOf(d)]!.sessions.isEmpty).firstOrNull : null;
    final date = _chosen ?? rest ?? today;
    final target = targets[week.indexOf(date)]!;
    final on = ref.watch(trainingGoalsProvider) != null;
    final kg = ref.watch(weightsProvider).value!.last.kg;
    final macro = shown.kcal ? MacroKey.kcal : MacroKey.carbs;
    final goal = target.goals.range(macro);
    final names = l10n.format.weekdayInitials;
    return Scaffold(
      appBar: AppBar(title: BarTitle(t.dayTargets)),
      body: PageBody(children: [
        AppCard(
          padding: EdgeInsets.zero,
          child: SwitchListTile.adaptive(
            value: on,
            onChanged: ref.read(trainingGoalsProvider.notifier).set,
            contentPadding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
            title: Text(t.followTraining, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
            subtitle: Text(t.followTrainingHint, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
          ),
        ),
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SideBySide(
              Text(date == today ? l10n.nav.today : capitalize(longDate(date)), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
              on ? null : Text(t.targetPreview, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.muted)),
            ),
            const SizedBox(height: 2),
            Text('${_span(goal)} ${macro == MacroKey.kcal ? 'kcal' : t.carbsUnit}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: c.fgStrong, fontFeatures: tabular)),
            const SizedBox(height: 14),
            WeekBars(
              values: [for (final x in targets) (x!.goals.range(macro).min + x.goals.range(macro).max) / 2],
              names: names,
              height: 72,
              selected: week.indexOf(date),
              onSelect: (i) => setState(() => _chosen = week[i]),
              label: t.weekTargetsLabel([for (final (i, x) in targets.indexed) '${l10n.format.weekdays[i]} ${_span(x!.goals.range(macro))}'].join(', ')),
            ),
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 10),
            _Part(t.yourUsualTarget, _span(target.base.range(macro))),
            if (target.balance != 0) _Part(t.weekBalance, _signed(macro == MacroKey.kcal ? target.balance : target.balance / 4)),
            if (target.outing > 0) _Part(target.sessions.any((s) => s.kind == SessionKind.cardio && !s.done) ? t.outingPlanned : t.outingDone, _signed(macro == MacroKey.kcal ? target.outing : target.outing * 0.7 / 4)),
            const SizedBox(height: 6),
            Text(
              [if (macro == MacroKey.kcal) '${MacroKey.carbs.label}: ${_span(target.goals.range(MacroKey.carbs))} g.', t.othersSame].join(' '),
              style: TextStyle(fontSize: 13, height: 1.35, color: c.muted),
            ),
          ]),
        ),
        if (target.sessions.isEmpty)
          InfoNote(icon: Icons.bedtime_outlined, title: t.noTraining, text: t.noTrainingHint)
        else
          for (final s in target.sessions) _Fueling(session: s, kg: kg),
        CardList(children: [
          ReasonTile(_carbGuide(carbNeed(target.sessions).perKg, kg)),
          ReasonTile(Reason(ref.watch(routeBonusEnabledProvider) ? t.trainingEnergy : t.trainingEnergyAll, source: Sources.design)),
        ]),
        Text(t.suggestionsNotDiet, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.muted)),
      ]),
    );
  }

  Reason _carbGuide(Range perKg, double kg) {
    double grams(double v) => (v * kg / 10).round() * 10;
    return Reason('${l10n.nutrition.carbGuide}. ${l10n.nutrition.carbGuideHint(perKg.min.round(), perKg.max.round(), _span(Range(grams(perKg.min), grams(perKg.max))))}', source: Sources.nutrition);
  }

  String _signed(num v) => v > 0 ? '+${_n(v)}' : '−${_n(v.abs())}';
}

/// Una parte de la meta: de dónde sale y cuánto.
class _Part extends StatelessWidget {
  const _Part(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: SideBySide(
        Text(label, style: TextStyle(fontSize: 14, color: c.fg)),
        Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong, fontFeatures: tabular)),
        gap: 8,
      ),
    );
  }
}

/// Qué comer antes, durante y después de una sesión.
class _Fueling extends StatelessWidget {
  const _Fueling({required this.session, required this.kg});

  final DaySession session;
  final double kg;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.nutrition;
    final timing = fuelTiming(session, kg);
    final before = timing.beforeCarbs, during = timing.duringPerHour, after = timing.afterProtein;
    return CardList(
      header: CardHeader(session.name, icon: session.kind == SessionKind.strength ? Icons.fitness_center : Icons.monitor_heart_outlined, trailing: Text(formatDuration(session.minutes), style: TextStyle(fontSize: 13, color: c.muted))),
      children: [
        for (final (icon, title, text) in [
          if (!session.done) (Icons.restaurant, t.beforeTraining, before == null ? t.beforeNormal : t.beforeLong(_n(before.min), _n(before.max))),
          if (!session.done && during != null) (Icons.bolt, t.duringTraining, t.duringLong(_n(during.min), _n(during.max))),
          (Icons.egg_alt_outlined, t.afterTraining, t.afterProtein(_n(after.min), _n(after.max))),
        ])
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 18, color: c.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
                  Text(text, style: TextStyle(fontSize: 13.5, height: 1.35, color: c.fg)),
                ]),
              ),
            ]),
          ),
      ],
    );
  }
}

/// En el diario de hoy: cuánto cambia la meta y por qué. Sin activarlo, ofrece hacerlo a quien
/// sigue un plan.
class DayTargetNote extends ConsumerWidget {
  const DayTargetNote({super.key});

  /// Si hay algo que decir hoy.
  static bool visible(WidgetRef ref) => ref.watch(trainingGoalsProvider) != null ? ref.watch(dayTargetProvider(ref.watch(todayProvider))) != null : ref.watch(weeklyPlanProvider).value != null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.nutrition;
    final target = ref.watch(trainingGoalsProvider) == null ? null : ref.watch(dayTargetProvider(ref.watch(todayProvider)));
    final String text;
    if (target == null) {
      text = t.offerFollow;
    } else {
      final change = target.goals.range(MacroKey.kcal).min - target.base.range(MacroKey.kcal).min;
      final carbs = target.goals.range(MacroKey.carbs).min - target.base.range(MacroKey.carbs).min;
      final why = l10n.format.list([for (final s in target.sessions) s.name]);
      text = change.abs() < 10
          ? t.targetSame
          : change > 0
              ? (shown.kcal ? t.targetUp(_n(change), why) : t.targetUpCarbs(_n(carbs), why))
              : (shown.kcal ? t.targetDown(_n(-change)) : t.targetDownCarbs(_n(-carbs)));
    }
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      onTap: () => context.push('/metas'),
      child: Row(children: [
        Icon(target == null ? Icons.track_changes : Icons.bolt, size: 18, color: c.primary),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: TextStyle(fontSize: 14, height: 1.3, color: c.fgStrong))),
        Icon(Icons.chevron_right, size: 20, color: c.faint),
      ]),
    );
  }
}

/// Detalle de una comida del diario, con su nota de "cómo me sentí" (CU-20).
class MealDetailPage extends ConsumerWidget {
  const MealDetailPage({super.key, required this.slot, this.date, this.example = false});

  final MealSlot slot;
  final String? date;

  /// Deja un borrador de ejemplo en la nota (lo usa el modo de capturas).
  final bool example;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final day = isDateKey(date) ? date! : todayKey();
    final items = (ref.watch(dayEntriesProvider(day)).value ?? const <DiaryEntry>[]).where((e) => e.meal == slot).toList();
    final totals = sumMacros(items.map((e) => e.macros));
    return Scaffold(
      appBar: AppBar(title: BarTitle(slot.label)),
      body: PageBody(children: [
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              GradientIcon(slot.icon, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(capitalize(longDate(day)), style: TextStyle(fontSize: 13, color: c.muted)),
                  Text(mealFigure(totals), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong, fontFeatures: tabular)),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            MacroInline(totals),
          ]),
        ),
        CardList(children: [
          for (final e in items)
            ListTile(
              dense: true,
              title: Text(e.name, style: TextStyle(fontSize: 14, color: c.fgStrong)),
              trailing: Text('${e.grams.round()} g', style: TextStyle(fontSize: 13, color: c.muted, fontFeatures: tabular)),
            ),
        ]),
        FeelingNoteCard(
          noteKey: 'comida-$day-${slot.name}',
          hint: l10n.nutrition.mealNoteExample,
          initial: example ? l10n.nutrition.mealNoteSample : null,
        ),
      ]),
    );
  }
}
