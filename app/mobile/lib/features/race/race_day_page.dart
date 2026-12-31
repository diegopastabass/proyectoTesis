/// Comida y agua para el día de la carrera (R34.6): los días previos, el desayuno, durante y
/// después. Con la hora de salida, dice a qué hora va cada cosa.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/cardio_providers.dart';
import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/race_providers.dart';
import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../core/cardio/fueling.dart';
import '../../core/common/date.dart';
import '../../core/suggestions/race.dart';
import '../../core/suggestions/race_day.dart';
import '../../core/suggestions/reason.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/sim_widgets.dart';
import '../../ui/widgets.dart';
import '../nutrition/weight_sheet.dart';

/// Minutos desde los que una salida larga sirve para probar la comida.
const _tryFrom = 75;

class RaceDayPage extends ConsumerWidget {
  const RaceDayPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.race;
    final goal = ref.watch(raceGoalProvider);
    final food = ref.watch(raceFoodProvider);
    if (goal == null || food == null) {
      return Scaffold(
        appBar: AppBar(title: BarTitle(t.dayTitle)),
        body: PageBody(children: [
          AppCard(child: EmptyState(icon: Icons.flag_outlined, title: t.prepare, message: t.intro)),
          FilledButton(onPressed: () => context.push('/carrera'), child: Text(t.choose)),
        ]),
      );
    }
    final start = goal.timeMin;
    String at(int before) => start == null || start < before ? t.hoursBefore(before) : l10n.format.clock(start - before);
    final long = _nextLong(ref);
    final prefs = ref.watch(fuelPrefsProvider(Discipline.running));
    return Scaffold(
      appBar: AppBar(title: BarTitle(t.dayTitle)),
      body: PageBody(children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(goal.name.isEmpty ? t.distanceName(goal.distance) : goal.name, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
          Text(
            [longDate(goal.date), if (start != null) l10n.format.clock(start)].join(' · '),
            style: TextStyle(fontSize: 14, height: 1.4, color: c.muted),
          ),
          const SizedBox(height: 4),
          Text(t.forMinutes(formatDuration(food.minutes)), style: TextStyle(fontSize: 14, height: 1.4, color: c.fg)),
        ]),
        // Con el peso se dicen los gramos y no cuánto es por kilo: bastaría con dividir para saberlo.
        // A quien lo oculta no se le pide.
        if (food.breakfastG == null && shown.weight)
          InfoNote(
            icon: Icons.monitor_weight_outlined,
            text: t.noWeight,
            trailing: TextButton(onPressed: () => showWeightSheet(context, ref), child: Text(t.addWeight)),
          ),
        CardList(children: [
          food.load ? _Step(Icons.ramen_dining_outlined, t.twoDays, t.loadText(food.loadG)) : _Step(Icons.dinner_dining_outlined, t.dayBefore, t.noLoadText),
          _Step(Icons.breakfast_dining_outlined, t.breakfast, t.breakfastText(food.breakfastG, food.breakfastGperKg), when: at(food.breakfastBefore)),
          _Step(Icons.water_drop_outlined, t.waterBefore, t.waterText(food.waterMl)),
          _Step(
            Icons.directions_run,
            t.during,
            [
              switch (food.fuel) {
                RaceFuel.nothing => t.nothingText,
                RaceFuel.sips => t.sipsText,
                RaceFuel.plan => t.fuelText(food.plan!.doseText, food.plan!.intervalMin),
              },
              t.drinkText,
            ].join(' '),
            when: start == null ? null : l10n.format.clock(start),
            child: food.doses.isEmpty ? null : _Doses(food.doses),
          ),
          _Step(Icons.sports_score, t.after, t.afterText(food.proteinG)),
        ]),
        if (food.plan case final plan?)
          OutlinedButton.icon(
            onPressed: prefs.enabled && prefs.duration == PlannedDuration.forMinutes(food.minutes.toDouble())
                ? null
                : () {
                    ref.read(fuelPrefsProvider(Discipline.running).notifier).set(prefs.copyWith(enabled: true, duration: PlannedDuration.forMinutes(food.minutes.toDouble()), item: plan.item));
                    showToast(context, t.usedWhenRecording);
                  },
            icon: const Icon(Icons.notifications_active_outlined, size: 20),
            label: Text(t.useWhenRecording),
          ),
        InfoNote(icon: Icons.science_outlined, title: t.nothingNew, text: long == null ? t.tryText : t.tryOn(longDate(long))),
        Text(
          Sources.label(Sources.nutrition),
          style: TextStyle(fontSize: 12.5, height: 1.4, color: c.muted),
        ),
      ]),
    );
  }

  /// La próxima salida larga en que alcanza a probarlo.
  String? _nextLong(WidgetRef ref) {
    final plan = ref.watch(racePlanProvider);
    final today = ref.watch(todayProvider);
    if (plan == null || plan.goal.pausedAt != null) return null;
    for (final RaceWeek w in plan.weeks) {
      for (final s in w.runs) {
        final date = addDays(w.monday, s.weekday - 1);
        if (s.id == RaceRun.long && s.minutes >= _tryFrom && date.compareTo(today) >= 0) return date;
      }
    }
    return null;
  }
}

class _Step extends StatelessWidget {
  const _Step(this.icon, this.title, this.text, {this.when, this.child});

  final IconData icon;
  final String title;
  final String text;
  final String? when;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 22, color: c.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SideBySide(
              Text(title, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: c.fgStrong)),
              when == null ? const SizedBox.shrink() : Text(when!, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.primary, fontFeatures: tabular)),
            ),
            const SizedBox(height: 3),
            Text(text, style: TextStyle(fontSize: 14, height: 1.4, color: c.fg)),
            ?child,
          ]),
        ),
      ]),
    );
  }
}

/// Los minutos de carrera en que toca comer.
class _Doses extends StatelessWidget {
  const _Doses(this.minutes);

  final List<int> minutes;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Semantics(
        label: '${l10n.race.fuelAt}: ${minutes.join(', ')}',
        excludeSemantics: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l10n.race.fuelAt, style: TextStyle(fontSize: 12.5, color: c.muted)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final m in minutes)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: ShapeDecoration(color: c.primarySoft, shape: const StadiumBorder()),
                child: Text('$m', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: c.primary, fontFeatures: tabular)),
              ),
          ]),
        ]),
      ),
    );
  }
}
