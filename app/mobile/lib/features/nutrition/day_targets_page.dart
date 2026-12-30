/// CU-18 (metas del día según el entrenamiento) y CU-20 (nota en una comida).
/// El avance del día es real; el ajuste de las metas es una regla de ejemplo, porque
/// el cálculo definitivo aún no está implementado.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/nutrition/macros.dart';
import '../../core/nutrition/models.dart';
import '../../core/nutrition/goals.dart';
import '../../core/nutrition/pace.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/macros.dart';
import '../../ui/sim_widgets.dart';
import '../../ui/widgets.dart';
import 'pace_card.dart';

/// Ajuste de ejemplo: más calorías y carbohidratos cuando se entrena.
Goals _adjusted(Goals g, bool training) {
  final kcal = training ? 1.08 : 0.95;
  final carbs = training ? 1.15 : 0.85;
  Range scale(Range r, double f) => Range((r.min * f / 5).round() * 5.0, (r.max * f / 5).round() * 5.0);
  return Goals(
    ranges: {
      for (final k in MacroKey.values)
        k: switch (k) {
          MacroKey.kcal => scale(g.range(k), kcal),
          MacroKey.carbs => scale(g.range(k), carbs),
          _ => g.range(k),
        },
    },
    weights: g.weights,
  );
}

class DayTargetsPage extends ConsumerStatefulWidget {
  const DayTargetsPage({super.key, this.rest = false});

  /// Abre con la vista de un día de descanso.
  final bool rest;

  @override
  ConsumerState<DayTargetsPage> createState() => _DayTargetsPageState();
}

class _DayTargetsPageState extends ConsumerState<DayTargetsPage> {
  late bool _training = !widget.rest;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final base = ref.watch(dayGoalsProvider(todayKey())) ?? defaultGoals;
    final goals = _adjusted(base, _training);
    final entries = ref.watch(dayEntriesProvider(todayKey())).value ?? const <DiaryEntry>[];
    final totals = sumMacros(entries.map((e) => e.macros));
    final now = DateTime.now();
    final pace = dayPace(totals: totals, goals: goals, entries: entries.length, minuteOfDay: now.hour * 60 + now.minute);
    final kcalLeft = ((goals.range(MacroKey.kcal).min + goals.range(MacroKey.kcal).max) / 2 - totals.kcal).clamp(0, double.infinity).round();
    final proteinLeft = ((goals.range(MacroKey.protein).min + goals.range(MacroKey.protein).max) / 2 - totals.protein).clamp(0, double.infinity).round();

    return Scaffold(
      appBar: AppBar(title: BarTitle(l10n.nutrition.todaysTargets)),
      body: PageBody(children: [
        AppSegmented<bool>(
          value: _training,
          segments: {
            true: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.fitness_center), const SizedBox(width: 6), Text(l10n.nutrition.withTraining)]),
            false: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.bedtime_outlined), const SizedBox(width: 6), Text(l10n.nutrition.restDay)]),
          },
          onChanged: (v) => setState(() => _training = v),
        ),
        InfoNote(
          icon: _training ? Icons.event_available : Icons.bedtime_outlined,
          title: _training ? l10n.nutrition.trainingDayTitle : l10n.nutrition.restDayTitle,
          text: _training ? l10n.nutrition.trainingDayHint : l10n.nutrition.restDayHint,
        ),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: PaceSummary(date: todayKey(), pace: pace, child: MacroMinis(totals: totals, goals: goals)),
        ),
        TileGrid(children: [
          if (shown.kcal) StatTile(icon: Icons.local_fire_department_outlined, label: l10n.nutrition.youNeed, value: '$kcalLeft kcal'),
          StatTile(icon: Icons.egg_alt_outlined, label: l10n.nutrition.proteinLeft, value: '$proteinLeft g'),
        ]),
        if (_training)
          CardList(header: CardHeader(l10n.nutrition.whenToEat, icon: Icons.schedule), children: [
            for (final (time, title, text) in [
              ('17:30', l10n.nutrition.beforeTraining, l10n.nutrition.beforeTrainingHint),
              ('20:30', l10n.nutrition.afterTraining, l10n.nutrition.afterTrainingHint),
            ])
              ListTile(
                dense: true,
                leading: Text(time, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.primary, fontFeatures: tabular)),
                title: Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
                subtitle: Text(text, style: TextStyle(fontSize: 12, color: c.muted)),
              ),
          ]),
        Text(l10n.nutrition.suggestionsNotDiet, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: c.faint)),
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
