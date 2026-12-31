/// La carrera que se prepara (R34): cuánto falta, qué toca esta semana y por qué, las semanas del
/// plan y el tiempo de llegada. Después de correrla, cómo le fue.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation.dart';
import '../../app/plan_providers.dart';
import '../../app/providers.dart';
import '../../app/race_providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/suggestions/race.dart';
import '../../core/suggestions/race_day.dart';
import '../../core/suggestions/reason.dart';
import '../../core/suggestions/week_plan.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/otter.dart';
import '../../ui/sim_widgets.dart';
import '../../ui/widgets.dart';
import '../cardio/cardio_widgets.dart';
import '../plan/reason_tile.dart';
import '../plan/session_sheet.dart';
import 'race_widgets.dart';

class RacePage extends ConsumerWidget {
  const RacePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = l10n.race;
    final goal = ref.watch(raceGoalProvider);
    final plan = ref.watch(racePlanProvider);
    final today = ref.watch(todayProvider);
    final past = ref.watch(pastRacesProvider);
    if (goal == null) {
      return Scaffold(
        appBar: AppBar(title: BarTitle(t.title)),
        body: PageBody(children: [const _Invite(), if (past.isNotEmpty) _Past(past)]),
      );
    }
    final over = goal.date.compareTo(today) < 0 || ref.watch(raceResultProvider) != null;
    return Scaffold(
      appBar: AppBar(title: BarTitle(t.title), actions: [if (!over) _Menu(goal)]),
      body: plan == null
          ? const LoadingView()
          : PageBody(children: [
              if (over) _Over(goal) else ..._active(context, ref, goal, plan, today),
              if (past.isNotEmpty) _Past(past),
            ]),
    );
  }

  List<Widget> _active(BuildContext context, WidgetRef ref, RaceGoal goal, RacePlan plan, String today) => [
        _Countdown(goal: goal, plan: plan, today: today),
        if (goal.pausedAt case final paused?)
          _Paused(paused)
        else ...[
          if (ref.watch(raceStalledProvider))
            const _Stalled()
          else if (!plan.outlook.enough)
            RaceShort(plan: plan, onDate: (_) => context.push('/carrera/meta'), onDistance: (_) => context.push('/carrera/meta')),
          _ThisWeek(plan: plan, today: today),
          RaceWeeks(plan: plan, today: today),
        ],
        _Finish(goal.distance, prepared: plan.outlook.enough),
        EntryCard(icon: Icons.restaurant, title: l10n.race.dayTitle, subtitle: l10n.race.dayHint, onTap: () => context.push('/carrera/dia')),
      ];
}

/// Sin carrera: qué hace el plan, y a elegirla.
class _Invite extends StatelessWidget {
  const _Invite();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.race;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Center(child: Otter(OtterPose.run, size: 150)),
        Text(t.prepare, textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: c.fgStrong)),
        const SizedBox(height: 6),
        Text(t.intro, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.4, color: c.fg)),
        const SizedBox(height: 16),
        for (final (icon, text) in [(Icons.trending_up, t.point1), (Icons.fitness_center, t.point2), (Icons.event_repeat, t.point3)])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 20, color: c.primary),
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: TextStyle(fontSize: 14.5, height: 1.35, color: c.fg))),
            ]),
          ),
        const SizedBox(height: 8),
        FilledButton(onPressed: () => context.push('/carrera/meta'), child: Text(t.choose)),
      ]),
    );
  }
}

class _Menu extends ConsumerWidget {
  const _Menu(this.goal);

  final RaceGoal goal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = l10n.race;
    return PopupMenuButton<String>(
      tooltip: t.options,
      icon: const Icon(Icons.more_horiz),
      onSelected: (v) async {
        switch (v) {
          case 'edit':
            context.push('/carrera/meta');
          case 'how':
            showSheet<void>(context, title: t.how, builder: (_) => const _Rules());
          case 'pause':
            await _pause(context, ref);
          case 'leave':
            await _leave(context, ref);
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: 'edit', child: Text(goal.pausedAt == null ? t.edit : t.resume)),
        PopupMenuItem(value: 'how', child: Text(t.how)),
        if (goal.pausedAt == null) PopupMenuItem(value: 'pause', child: Text(t.pause)),
        PopupMenuItem(value: 'leave', child: Text(t.leave)),
      ],
    );
  }
}

Future<void> _pause(BuildContext context, WidgetRef ref) async {
  final t = l10n.race;
  if (!await confirm(context, t.pauseConfirm, accept: t.pause) || !context.mounted) return;
  await runGuarded(context, ref.read(raceActionsProvider).pause, success: t.pausedDone);
}

/// Deja la carrera, con la opción de deshacerlo.
Future<void> _leave(BuildContext context, WidgetRef ref) async {
  final t = l10n.race;
  if (!await confirm(context, t.leaveConfirm, accept: t.leave, destructive: true) || !context.mounted) return;
  await _undoable(context, ref, t.leaveDone, (a) => a.leave());
}

Future<void> _undoable(BuildContext context, WidgetRef ref, String message, Future<void> Function(RaceActions a) change) async {
  final actions = ref.read(raceActionsProvider);
  final messenger = ScaffoldMessenger.of(context);
  final colors = context.colors;
  late final Future<void> Function() undo;
  final ok = await runGuarded(context, () async {
    undo = await actions.snapshot();
    await change(actions);
  });
  if (ok) showUndoOn(messenger, colors, message, () => undo().ignore(), icon: Icons.flag_outlined);
}

/// Las reglas del plan, con sus fuentes (RNF-22).
class _Rules extends StatelessWidget {
  const _Rules();

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(6, 0, 6, 28), children: [
        for (final r in l10n.race.rules) ReasonTile(r),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
          child: Text(l10n.race.rulesNotice, style: TextStyle(fontSize: 13, height: 1.4, color: context.colors.muted)),
        ),
      ]);
}

/// Los días que faltan y por dónde va el plan.
class _Countdown extends StatelessWidget {
  const _Countdown({required this.goal, required this.plan, required this.today});

  final RaceGoal goal;
  final RacePlan plan;
  final String today;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.race;
    final left = daysBetween(today, goal.date);
    final week = plan.weeks.lastWhere((w) => w.monday.compareTo(today) <= 0, orElse: () => plan.weeks.first);
    final started = plan.goal.start.compareTo(today) <= 0;
    final total = plan.weeks.length;
    final where = started ? '${t.weekOf(week.number, total)} · ${t.phase(week.phase)}' : t.startsOn(longDate(goal.start));
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(goal.name.isEmpty ? t.distanceName(goal.distance) : goal.name, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
        const SizedBox(height: 2),
        Text(
          [if (goal.name.isNotEmpty) t.distance(goal.distance), longDate(goal.date), if (goal.timeMin case final m?) l10n.format.clock(m)].join(' · '),
          style: TextStyle(fontSize: 14, height: 1.35, color: c.muted),
        ),
        const SizedBox(height: 12),
        if (left <= 1)
          Text(t.left(left), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.6, color: c.primary))
        else
          Semantics(
            label: t.left(left),
            excludeSemantics: true,
            child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Flexible(child: FitText('$left', style: TextStyle(fontSize: 46, height: 1, fontWeight: FontWeight.w800, letterSpacing: -1.5, color: c.primary, fontFeatures: tabular))),
              const SizedBox(width: 8),
              Text(t.daysLeft(left), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: c.fg)),
            ]),
          ),
        // Detenido, no va por ninguna semana.
        if (goal.pausedAt == null) ...[
          const SizedBox(height: 12),
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: started ? week.number / total : 0, minHeight: 8, backgroundColor: c.bgHard, color: c.primary),
            ),
          ),
          const SizedBox(height: 8),
          Text(where, style: TextStyle(fontSize: 13.5, color: c.muted)),
        ],
      ]),
    );
  }
}

class _Paused extends StatelessWidget {
  const _Paused(this.since);

  final String since;

  @override
  Widget build(BuildContext context) {
    final t = l10n.race;
    return _Notice(
      icon: Icons.pause_circle_outline,
      title: t.paused(longDate(since)),
      text: t.pausedText,
      action: FilledButton(onPressed: () => context.push('/carrera/meta'), child: Text(t.resume)),
    );
  }
}

/// Dos semanas sin correr: rehacer el plan desde hoy o detenerlo.
class _Stalled extends ConsumerWidget {
  const _Stalled();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = l10n.race;
    return _Notice(
      icon: Icons.pause_circle_outline,
      title: t.stalledTitle,
      text: t.stalledText,
      action: ButtonRow(children: [
        OutlinedButton(onPressed: () => _pause(context, ref), child: Text(t.pause)),
        FilledButton(onPressed: () => context.push('/carrera/meta'), child: Text(t.rebuild)),
      ]),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.title, required this.text, required this.action});

  final IconData icon;
  final String title;
  final String text;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      borderColor: c.primary.withValues(alpha: 0.5),
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 20, color: c.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong))),
        ]),
        const SizedBox(height: 4),
        Text(text, style: TextStyle(fontSize: 14, height: 1.35, color: c.fg)),
        const SizedBox(height: 12),
        action,
      ]),
    );
  }
}

/// Las salidas de esta semana, lo corrido y por qué pide esto. Antes de empezar, las de la primera.
class _ThisWeek extends ConsumerWidget {
  const _ThisWeek({required this.plan, required this.today});

  final RacePlan plan;
  final String today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.race;
    final monday = ref.watch(thisMondayProvider);
    final week = plan.weekOf(monday);
    final progress = ref.watch(weekProgressProvider(monday));
    if (week == null || progress == null) return const SizedBox.shrink();
    final sunday = addDays(monday, 6);
    final ran = ref.watch(raceKmProvider(monday));
    final asked = plan.kmOf(week).roundToDouble();
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SideBySide(
          Text(t.thisWeek, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
          // En la semana de la carrera lo que falta es correrla.
          Text(week.phase == RacePhase.race ? '' : t.done(ran, asked), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.muted, fontFeatures: tabular)),
        ),
        if (week.change case final change?) ...[
          const SizedBox(height: 4),
          Text(t.change(change, week.phase), style: TextStyle(fontSize: 13.5, height: 1.35, color: c.fg)),
        ],
        const SizedBox(height: 4),
        for (final s in progress.week.sessions)
          if (s.session.race)
            RunRow(
              day: l10n.format.weekdaysShort[s.weekday - 1],
              session: progress.week.tuned(s),
              status: progress.statusOf(s),
              onTap: progress.statusOf(s) == SessionStatus.before || sunday.compareTo(today) < 0 ? null : () => showPlanSession(context, ref, monday: monday, id: s.id),
            ),
        if (week.phase == RacePhase.start) TextButton(onPressed: () => context.push('/carrera/meta?corro=1'), child: Text(t.runMore)),
      ]),
    );
  }
}

/// Entre cuánto y cuánto se podría tardar (R34.5).
class _Finish extends ConsumerWidget {
  const _Finish(this.distance, {required this.prepared});

  final RaceDistance distance;

  /// Alcanza el tiempo para llegar preparado.
  final bool prepared;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.race;
    final range = ref.watch(finishRangeProvider(distance));
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t.finish, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
        const SizedBox(height: 6),
        if (range == null)
          Text(t.finishMissing, style: TextStyle(fontSize: 14, height: 1.35, color: c.muted))
        else ...[
          Text(formatFinish(range), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: c.fgStrong, fontFeatures: tabular)),
          const SizedBox(height: 2),
          Text(_pace(range), style: TextStyle(fontSize: 14, color: c.fg, fontFeatures: tabular)),
          const SizedBox(height: 8),
          Text(
            [
              t.marks([for (final m in range.marks) t.mark(l10n.route.meters(m.meters), formatClockDuration(m.seconds.toDouble()))]),
              if (!prepared) t.finishAssumes,
              t.finishNote,
              Sources.label(Sources.racePrediction),
            ].join(' '),
            style: TextStyle(fontSize: 13, height: 1.4, color: c.muted),
          ),
        ],
      ]),
    );
  }

  String _pace(FinishRange r) {
    String clock(int s) => formatPace(s / distance.km).replaceAll(' /km', '');
    return l10n.race.pace(clock(r.lowS), clock(r.highS));
  }
}

/// Ya pasó el día: cómo le fue y cerrarla.
class _Over extends ConsumerWidget {
  const _Over(this.goal);

  final RaceGoal goal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.race;
    final result = ref.watch(raceResultProvider);
    final range = ref.watch(finishRangeProvider(goal.distance));
    final name = goal.name.isEmpty ? t.distanceName(goal.distance) : goal.name;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: Otter(result == null ? OtterPose.run : OtterPose.cheer, size: 150)),
        Text(result == null ? t.overTitle : t.finished, textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.6, color: c.fgStrong)),
        const SizedBox(height: 4),
        Text('$name · ${longDate(goal.date)}', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.35, color: c.fg)),
        const SizedBox(height: 10),
        if (result?.seconds case final s?) ...[
          Text(formatClockDuration(s.toDouble()), textAlign: TextAlign.center, style: TextStyle(fontSize: 40, height: 1.1, fontWeight: FontWeight.w800, letterSpacing: -1.2, color: c.primary, fontFeatures: tabular)),
          if (range != null)
            Text(t.rangeWas(formatFinish(range)), textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, height: 1.35, color: c.muted)),
        ] else
          Text(t.overText(goal.distance), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.4, color: c.fg)),
        const SizedBox(height: 16),
        if (result?.activityId case final id?)
          OutlinedButton(onPressed: () => context.openDetail('/cardio/historial/$id'), child: Text(t.seeRun))
        else
          OutlinedButton(onPressed: () => context.push('/cardio/manual'), child: Text(t.addByHand)),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () => _undoable(context, ref, t.closed, (a) => a.leave(result: result ?? RaceResult(distance: goal.distance, date: goal.date, name: goal.name))),
          child: Text(t.close),
        ),
        const SizedBox(height: 8),
        Text(t.closeHint, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
      ]),
    );
  }
}

/// Las carreras ya corridas, con su tiempo.
class _Past extends ConsumerWidget {
  const _Past(this.races);

  final List<RaceResult> races;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.race;
    return CardList(header: CardHeader(t.past), children: [
      for (final r in races)
        ListTile(
          onTap: r.activityId == null ? null : () => context.openDetail('/cardio/historial/${r.activityId}'),
          title: ShortText(r.name.isEmpty ? t.distanceName(r.distance) : r.name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
          subtitle: Text(
            [if (r.name.isNotEmpty) t.distance(r.distance), weekdayDateYear(r.date), if (r.seconds case final s?) formatClockDuration(s.toDouble())].join(' · '),
            style: TextStyle(fontSize: 13, color: c.muted, fontFeatures: tabular),
          ),
          trailing: IconButton(
            tooltip: t.forget,
            onPressed: () => _undoable(context, ref, t.forgotten, (a) => a.forget(r)),
            icon: Icon(Icons.close, size: 20, color: c.faint),
          ),
        ),
    ]);
  }
}
