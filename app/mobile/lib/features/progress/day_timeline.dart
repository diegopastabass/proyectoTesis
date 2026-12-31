/// Línea de tiempo del día y del mes (R27.2): los tres módulos, el cuerpo y los logros en orden.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/awards_providers.dart';
import '../../app/cardio_providers.dart';
import '../../app/navigation.dart';
import '../../app/plan_providers.dart';
import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/activity/calendar.dart';
import '../../core/awards/medals.dart';
import '../../core/cardio/activity.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/macros.dart';
import '../../core/progress/timeline.dart';
import '../../core/strength/models.dart';
import '../../core/strength/stats.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import '../awards/award_widgets.dart';
import '../cardio/cardio_widgets.dart';

String _outing(CardioActivity a) => a.title.isEmpty ? a.sportLabel : a.title;

/// Las medallas que se muestran: con los rangos ocultos, ninguna.
final _visibleMedalsProvider = Provider<List<Medal>>((ref) => ref.watch(ranksVisibleProvider) ? [for (final m in ref.watch(medalsProvider).value ?? const <Medal>[]) if (m.earned) m] : const []);

final dayTimelineProvider = Provider.autoDispose.family<List<TimelineItem>?, String>((ref, date) {
  final entries = ref.watch(dayEntriesProvider(date)).value;
  if (entries == null) return null;
  return dayTimeline(
    date,
    entries: entries,
    workouts: ref.watch(workoutsProvider).value ?? const [],
    cardio: ref.watch(cardioActivitiesProvider).value ?? const [],
    weights: shown.weight ? ref.watch(weightsProvider).value ?? const [] : const [],
    medals: ref.watch(_visibleMedalsProvider),
    feel: ref.watch(checkinsProvider)[date]?.feel,
  );
});

/// Lo que pasó un día, de la mañana a la noche.
void showDayTimeline(BuildContext context, String date) => showSheet<void>(context, title: capitalize(longDate(date)), builder: (_) => _DaySheet(date));

class _DaySheet extends ConsumerWidget {
  const _DaySheet(this.date);

  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.progress;
    final items = ref.watch(dayTimelineProvider(date));
    if (items == null) return const LoadingView();
    final late = ref.watch(activityProvider).value?[date]?.late ?? false;
    void open(VoidCallback then) {
      Navigator.pop(context);
      then();
    }

    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 28), children: [
      if (late) Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 10), child: Text(l10n.activity.loggedLate, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted))),
      if (items.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 26), child: Text(t.emptyDay, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.muted))),
      for (final (i, item) in items.indexed)
        _Step(
          first: i == 0,
          last: i == items.length - 1,
          time: item.exact ? l10n.format.clock(item.at) : '',
          content: switch (item) {
            FeelItem(:final feel) => (icon: Icons.self_improvement, color: c.primary, title: t.wokeUp, detail: l10n.adapt.feel(feel), onTap: null),
            WeightItem(:final entry) => (icon: Icons.monitor_weight_outlined, color: c.primary2, title: t.weighed, detail: '${formatKgValue(entry.kg)} kg', onTap: () => open(() => context.go('/progreso/cuerpo'))),
            MealItem(:final meal, :final entries) => (
                icon: meal.icon,
                color: c.kcal,
                title: meal.label,
                detail: [l10n.format.list([for (final e in entries.take(3)) e.name, if (entries.length > 3) t.more(entries.length - 3)]), if (shown.kcal) '${_n(sumMacros(entries.map((e) => e.macros)).kcal)} kcal'].join(' · '),
                onTap: () => open(() => context.openDiary(date)),
              ),
            WorkoutItem(:final workout) => (icon: Icons.fitness_center, color: c.protein, title: workout.name, detail: _workoutLine(workout), onTap: () => open(() => context.go('/fuerza/historial/${workout.id}'))),
            OutingItem(:final activity) => (
                icon: disciplineIcon(activity.discipline),
                color: c.fiber,
                title: _outing(activity),
                detail: headlineMetrics(activity.discipline, activity.stats).map((m) => m.value).join(' · '),
                onTap: () => open(() => context.go('/cardio/historial/${activity.id}')),
              ),
            MedalItem(:final medal) => (icon: Icons.emoji_events, color: c.warning, title: medal.title, detail: l10n.awards.medals, onTap: () => open(() => showMedal(context, medal))),
          },
        ),
      const SizedBox(height: 8),
      OutlinedButton.icon(onPressed: () => open(() => context.openDiary(date)), icon: const Icon(Icons.menu_book_outlined, size: 19), label: Text(t.seeDiary)),
    ]);
  }

  static String _n(num v) => formatNumber(v, maxFractionDigits: 0);

  static String _workoutLine(Workout w) {
    final totals = workoutTotals(w);
    return [formatDuration(totals.durationMin), l10n.progress.sets(totals.sets)].join(' · ');
  }
}

typedef _Content = ({IconData icon, Color color, String title, String detail, VoidCallback? onTap});

/// Un momento del día, unido al siguiente por una línea.
class _Step extends StatelessWidget {
  const _Step({required this.first, required this.last, required this.time, required this.content});

  final bool first;
  final bool last;
  final String time;
  final _Content content;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TapArea(
      borderRadius: BorderRadius.circular(14),
      onTap: content.onTap,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(44),
            child: Padding(padding: const EdgeInsets.only(top: 13), child: Text(time, textAlign: TextAlign.right, style: TextStyle(fontSize: 13, color: c.muted, fontFeatures: tabular))),
          ),
          const SizedBox(width: 10),
          Column(children: [
            Container(width: 2, height: 8, color: first ? Colors.transparent : c.border),
            Container(width: 32, height: 32, decoration: BoxDecoration(color: content.color.withValues(alpha: 0.16), shape: BoxShape.circle), child: Icon(content.icon, size: 18, color: content.color)),
            Expanded(child: Container(width: 2, color: last ? Colors.transparent : c.border)),
          ]),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 12, 4, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(content.title, style: TextStyle(fontSize: 15, height: 1.25, fontWeight: FontWeight.w600, color: c.fgStrong)),
                if (content.detail.isNotEmpty) Text(content.detail, style: TextStyle(fontSize: 13.5, height: 1.35, color: c.muted, fontFeatures: tabular)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// El mes, día por día, del más reciente al más antiguo.
class MonthTimeline extends ConsumerStatefulWidget {
  const MonthTimeline({super.key, required this.month, required this.days, this.filter});

  final String month;
  final Map<String, DayActivity> days;
  final ActivityKind? filter;

  @override
  ConsumerState<MonthTimeline> createState() => _MonthTimelineState();
}

class _MonthTimelineState extends ConsumerState<MonthTimeline> {
  bool _all = false;

  static const _few = 7;

  @override
  void didUpdateWidget(MonthTimeline old) {
    super.didUpdateWidget(old);
    if (old.month != widget.month) _all = false;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.progress;
    final f = widget.filter;
    final dates = [
      for (final d in widget.days.values)
        if (d.date.startsWith(widget.month.substring(0, 7)) && (f == null ? d.kinds.isNotEmpty : d.has(f))) d,
    ]..sort((a, b) => b.date.compareTo(a.date));
    if (dates.isEmpty) return const SizedBox.shrink();
    final workouts = <String, List<Workout>>{}, outings = <String, List<CardioActivity>>{}, medals = <String, int>{};
    for (final w in ref.watch(workoutsProvider).value ?? const <Workout>[]) {
      workouts.putIfAbsent(w.date, () => []).add(w);
    }
    for (final a in ref.watch(cardioActivitiesProvider).value ?? const <CardioActivity>[]) {
      outings.putIfAbsent(a.date, () => []).add(a);
    }
    for (final m in ref.watch(_visibleMedalsProvider)) {
      medals[m.date!] = (medals[m.date!] ?? 0) + 1;
    }
    return CardList(header: CardHeader(t.monthTimeline), children: [
      for (final d in _all ? dates : dates.take(_few))
        _MonthRow(
          day: d,
          sessions: [if (f == null || f == ActivityKind.strength) for (final w in workouts[d.date] ?? const <Workout>[]) w.name, if (f == null || f == ActivityKind.cardio) for (final a in outings[d.date] ?? const <CardioActivity>[]) _outing(a)],
          food: (f == null || f == ActivityKind.nutrition) && d.entries > 0,
          medals: f == null ? medals[d.date] ?? 0 : 0,
        ),
      if (!_all && dates.length > _few)
        TextButton(onPressed: () => setState(() => _all = true), child: Text(t.showMore, style: TextStyle(color: c.primary))),
    ]);
  }
}

class _MonthRow extends StatelessWidget {
  const _MonthRow({required this.day, required this.sessions, required this.food, required this.medals});

  final DayActivity day;
  final List<String> sessions;
  final bool food;
  final int medals;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final date = fromDateKey(day.date);
    final meal = [l10n.activity.entries(day.entries, day.entries), if (shown.kcal) '${formatNumber(day.kcal, maxFractionDigits: 0)} kcal'].join(' · ');
    return TapArea(
      onTap: () => showDayTimeline(context, day.date),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        child: Row(children: [
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(34),
            child: Column(children: [
              Text(capitalize(l10n.format.weekdaysShort[date.weekday - 1]), style: TextStyle(fontSize: 12, color: c.muted)),
              Text('${date.day}', style: TextStyle(fontSize: 17, height: 1.15, fontWeight: FontWeight.w700, color: c.fgStrong, fontFeatures: tabular)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (sessions.isNotEmpty) Text(sessions.join(' · '), style: TextStyle(fontSize: 14.5, height: 1.3, fontWeight: FontWeight.w600, color: c.fgStrong)),
              if (food) Text(meal, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted, fontFeatures: tabular)),
            ]),
          ),
          if (medals > 0) ...[Icon(Icons.emoji_events, size: 18, color: c.warning), if (medals > 1) Text(' $medals', style: TextStyle(fontSize: 13, color: c.muted))],
          Icon(Icons.chevron_right, size: 20, color: c.faint),
        ]),
      ),
    );
  }
}
