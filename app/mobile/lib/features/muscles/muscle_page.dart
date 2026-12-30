/// Un músculo a fondo (R18.5): cómo está, cuánto se trabaja, su mejor marca, lo último que
/// se hizo y qué se le puede agregar.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/awards_providers.dart';
import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/strength_providers.dart';
import '../../app/theme.dart';
import '../../app/today_providers.dart';
import '../../core/common/numbers.dart';
import '../../core/strength/catalog.dart';
import '../../core/strength/muscle_detail.dart';
import '../../core/strength/models.dart';
import '../../core/strength/muscles.dart';
import '../../core/training/recovery.dart';
import '../../l10n/l10n.dart';
import '../../ui/body_map.dart';
import '../../ui/format.dart';
import '../../ui/week_bars.dart';
import '../../ui/widgets.dart';
import '../strength/add_to_routine.dart';
import '../strength/exercise_widgets.dart';

String _n(double v) => formatNumber(v, maxFractionDigits: 1);

class MusclePage extends ConsumerWidget {
  const MusclePage({super.key, required this.muscle});

  final String muscle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.muscles;
    final today = ref.watch(todayProvider);
    final part = partOfMuscle(muscle);
    void back() => context.canPop() ? context.pop() : context.go('/progreso/musculos');

    return AsyncView(ref.watch(strengthDataProvider), builder: (data) {
      final d = muscleDetail(muscle, data.workouts, data.exercise, today);
      final month = periodMuscleSets(data.workouts, data.exercise, MusclePeriod.month, today);
      final recovery = ref.watch(recoveryProvider)[muscle] ?? MuscleRecovery(muscle: muscle);
      final add = exercisesToAdd(muscle, data.catalog.exercises, data.workouts, today: today);
      final days = d.daysSince(today);
      final figure = ref.watch(bodyFigureProvider);
      final name = muscleLabel(muscle);

      return PageBody(children: [
        PageHeader(title: name, subtitle: part == null || part.label == name ? null : part.label, onBack: back),
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            BodyMapPair(figure: figure, colors: singleMuscleColors(muscle, recoveryColor(c, recovery.state)), height: 170, selected: muscle),
            const SizedBox(height: 12),
            _Recovery(state: recovery),
          ]),
        ),
        TileGrid(columns: 3, children: [
          StatTile(icon: Icons.calendar_today, label: t.thisWeek, value: _n(d.thisWeek), caption: l10n.common.sets.toLowerCase()),
          StatTile(icon: Icons.show_chart, label: t.average, value: _n(month.weekly(muscle)), caption: t.perWeek),
          StatTile(icon: Icons.history, label: t.lastTime, value: days == null ? '–' : (days == 0 ? capitalize(l10n.format.today) : l10n.today.days(days)), caption: d.lastDate == null ? t.never : shortDate(d.lastDate!)),
        ]),
        if (d.lastDate == null)
          AppCard(padding: const EdgeInsets.all(16), child: Text(t.noHistory, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.muted)))
        else ...[
          AppCard(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(t.lastWeeks, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
              const SizedBox(height: 14),
              WeekBars(
                values: [for (final w in d.weeks) w.$2],
                references: const [5, 10],
                names: [for (final (i, w) in d.weeks.indexed) i % 4 == 0 || i == d.weeks.length - 1 ? shortDate(w.$1) : ''],
                label: t.weeksChart(name.toLowerCase(), [for (final w in d.weeks) _n(w.$2)].join(', ')),
              ),
              const SizedBox(height: 6),
              Text(t.reference, style: TextStyle(fontSize: 12, color: c.muted)),
            ]),
          ),
          if (d.best case final best?)
            CardList(header: CardHeader(t.bestMark, icon: Icons.emoji_events_outlined), children: [
              ListTile(
                title: ShortText(data.nameOf(best.exerciseId, best.name)),
                subtitle: Text('${t.e1rm(formatWeight(round1(best.e1rm), best.unit))} · ${relativeDay(best.date)}'),
                trailing: largeText(context) ? null : Text(formatStrengthSet(StrengthSet(kg: best.kg, reps: best.reps), unit: best.unit, factor: ref.watch(loadFactorProvider(best.exerciseId))), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.fgStrong)),
                onTap: () => context.openDetail('/fuerza/historial/${best.workoutId}'),
              ),
            ]),
          CardList(header: CardHeader(t.recentExercises), children: [
            for (final e in d.recent.take(6))
              ListTile(
                leading: ExerciseThumb(data.exercise(e.exerciseId), size: 36),
                title: ShortText(data.nameOf(e.exerciseId, e.name)),
                subtitle: Text([capitalize(relativeDay(e.date)), t.sets('${e.sets}'), if (!e.main) t.helper].join(' · ')),
                trailing: Icon(Icons.chevron_right, color: c.faint),
                onTap: () => context.openDetail('/fuerza/ejercicios/${Uri.encodeComponent(e.exerciseId)}'),
              ),
          ]),
        ],
        if (add.isNotEmpty) ...[
          CardList(header: CardHeader(t.toAdd), children: [
            for (final e in add)
              ListTile(
                leading: ExerciseThumb(e, size: 36),
                title: ShortText(e.name),
                subtitle: Text(equipmentLabel(e.equipment)),
                trailing: IconButton(tooltip: '${t.addToRoutine}: ${e.name}', onPressed: () => addToRoutine(context, ref, e), icon: Icon(Icons.playlist_add, color: c.primary)),
                onTap: () => context.openDetail('/fuerza/ejercicios/${Uri.encodeComponent(e.id)}'),
              ),
          ]),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text(t.toAddHint, style: TextStyle(fontSize: 12.5, height: 1.4, color: c.muted))),
        ],
      ]);
    });
  }
}

/// El estado del músculo, de dónde sale, y los botones para corregirlo (R19.4).
class _Recovery extends ConsumerWidget {
  const _Recovery({required this.state});

  final MuscleRecovery state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.muscles;
    final today = ref.watch(todayProvider);
    final percent = state.percent.round();
    final feel = state.feel;
    final detail = feel != null ? t.youSaid : [if (state.cause case final cause?) t.because(cause.describe(today)), if (state.hoursLeft > 0) t.readyIn(state.hoursLeft)].join(' · ');
    Future<void> say(bool loaded) async {
      HapticFeedback.selectionClick();
      await runGuarded(context, () => ref.read(awardsActionsProvider).setFeel(state.muscle, loaded: loaded), success: t.feltSaved);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
        Text(t.recovery(state.state), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: -0.3, color: c.fgStrong)),
        Text(t.percent(percent), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.fgStrong, fontFeatures: tabular)),
      ]),
      const SizedBox(height: 6),
      ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: state.percent / 100, minHeight: 8, backgroundColor: c.bgHard, color: recoveryColor(c, state.state)),
        ),
      ),
      if (detail.isNotEmpty) ...[const SizedBox(height: 6), Text(detail, style: TextStyle(fontSize: 13, color: c.muted))],
      const SizedBox(height: 10),
      if (feel != null)
        OutlinedButton(onPressed: () => runGuarded(context, () => ref.read(awardsActionsProvider).clearFeel(state.muscle)), child: Text(t.undoFeel, textAlign: TextAlign.center))
      else
        ButtonRow(children: [
          OutlinedButton(onPressed: () => say(true), child: Text(t.feelLoaded, textAlign: TextAlign.center)),
          if (state.state != RecoveryState.ready) OutlinedButton(onPressed: () => say(false), child: Text(t.feelFine, textAlign: TextAlign.center)),
        ]),
    ]);
  }
}
