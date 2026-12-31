/// «Tu semana» (R29.1, R29.2, R29.3, CU-42): lo planificado, lo cumplido y lo que se puede
/// mover, cambiar o saltar. Nada de lo que falta se cuenta como un fracaso.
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
import '../../core/common/normalize.dart';
import '../../core/common/numbers.dart';
import '../../core/suggestions/race.dart';
import '../../core/suggestions/volume.dart';
import '../../core/suggestions/week_plan.dart';
import '../../core/suggestions/weekly_plan.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';
import '../cardio/cardio_widgets.dart';
import '../race/race_widgets.dart' show RaceEntry;
import '../strength/strength_home_page.dart' show confirmDeclineWeeklyPlan;
import 'reason_tile.dart';
import 'session_sheet.dart';

class WeekPage extends ConsumerStatefulWidget {
  const WeekPage({super.key, this.next = false});

  /// Parte mostrando la próxima semana.
  final bool next;

  @override
  ConsumerState<WeekPage> createState() => _WeekPageState();
}

class _WeekPageState extends ConsumerState<WeekPage> {
  late bool _next = widget.next;

  @override
  Widget build(BuildContext context) {
    final t = l10n.adapt;
    final plan = ref.watch(weeklyPlanProvider);
    final weekly = plan.value;
    if (weekly == null) {
      return Scaffold(
        appBar: AppBar(title: BarTitle(t.week)),
        body: !plan.hasValue
            ? const LoadingView()
            : PageBody(children: [
                AppCard(child: EmptyState(icon: Icons.insights, title: t.noPlan, message: t.noPlanHint)),
                FilledButton(onPressed: () => context.push(ref.read(athleteProfileProvider).value == null ? '/bienvenida/cuestionario' : '/bienvenida/plan'), child: Text(t.buildPlan)),
              ]),
      );
    }
    final current = ref.watch(thisMondayProvider);
    final monday = _next ? addDays(current, 7) : current;
    final progress = ref.watch(weekProgressProvider(monday));
    return Scaffold(
      appBar: AppBar(title: BarTitle(t.week), actions: [
        PopupMenuButton<String>(
          tooltip: l10n.strength.planOptions,
          icon: const Icon(Icons.more_horiz),
          onSelected: (v) async {
            switch (v) {
              case 'why':
                showSheet<void>(context, title: t.whyThisPlan, builder: (_) => _WhyPlan(weekly));
              case 'answers':
                context.push('/bienvenida/cuestionario');
              case 'leave':
                if (await confirmDeclineWeeklyPlan(context, ref, weekly) && context.mounted) context.canPop() ? context.pop() : context.go('/');
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'why', child: Text(t.whyThisPlan)),
            PopupMenuItem(value: 'answers', child: Text(weekly.forRace ? t.buildPlan : t.changeAnswers)),
            // El que creó una carrera se deja desde ella.
            if (!weekly.forRace) PopupMenuItem(value: 'leave', child: Text(t.leavePlan)),
          ],
        ),
      ]),
      body: PageBody(children: [
        AppSegmented<bool>(value: _next, segments: {false: Text(t.thisWeek), true: Text(t.nextWeek)}, onChanged: (v) => setState(() => _next = v)),
        if (progress == null)
          const LoadingView()
        else ...[
          _Summary(progress: progress, next: _next),
          if (!_next) const VolumeCard(),
          _Days(progress: progress, next: _next),
          if (progress.extra.isNotEmpty) _Extra(progress.extra),
          OutlinedButton.icon(onPressed: () => showAddSession(context, monday: monday), icon: const Icon(Icons.add, size: 20), label: Text(t.addSession)),
          const RaceEntry(),
        ],
      ]),
    );
  }
}

/// Las reglas con que se armó el plan (RNF-14).
class _WhyPlan extends StatelessWidget {
  const _WhyPlan(this.plan);

  final WeeklyPlan plan;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(6, 0, 6, 28), children: [
        for (final r in plan.why) ReasonTile(r),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
          child: Text(l10n.welcome.planNotice, style: TextStyle(fontSize: 13, height: 1.4, color: context.colors.muted)),
        ),
      ]);
}

/// Cuánto va de la semana, con sus siete días a la vista.
class _Summary extends ConsumerWidget {
  const _Summary({required this.progress, required this.next});

  final WeekProgress progress;
  final bool next;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.adapt;
    final week = progress.week;
    final race = ref.watch(racePlanProvider)?.weekOf(week.monday);
    final planned = week.planned;
    final minutes = planned.fold(0, (a, s) => a + s.minutes);
    final complete = !next && progress.expected > 0 && progress.doneCount >= progress.expected;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SideBySide(
          Text(
            next ? t.sessionsOf(planned.length) : (complete ? t.weekDone : t.progress(progress.doneCount, progress.expected)),
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong),
          ),
          Text(formatDuration(minutes), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.muted)),
        ),
        if (!next && progress.expected > 0) ...[
          const SizedBox(height: 10),
          Semantics(
            label: t.progress(progress.doneCount, progress.expected),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: (progress.adherence ?? 0).clamp(0, 1), minHeight: 8, backgroundColor: c.bgHard, color: complete ? c.success : c.primary),
            ),
          ),
        ],
        if (week.light) ...[
          const SizedBox(height: 12),
          _Tag(
            Icons.flag_outlined,
            switch (race?.phase) { RacePhase.taper => l10n.race.taperWeek, RacePhase.race => l10n.race.raceWeek, _ => l10n.race.breatherWeek },
            l10n.race.lightHint,
          ),
        ] else if (week.deload) ...[
          const SizedBox(height: 12),
          _Tag(Icons.spa_outlined, t.deloadWeek, t.deloadWeekHint),
        ] else if (week.volume != 0) ...[
          const SizedBox(height: 12),
          _Tag(week.volume > 0 ? Icons.trending_up : Icons.trending_down, t.volumeTag(week.volume), null),
        ],
      ]),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.icon, this.title, this.text);

  final IconData icon;
  final String title;
  final String? text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 18, color: c.primary),
      const SizedBox(width: 8),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
          if (text != null) Text(text!, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
        ]),
      ),
    ]);
  }
}

IconData sessionIcon(PlannedSession s) => s.kind == SessionKind.strength ? Icons.fitness_center : disciplineIcon(s.discipline!);

/// "jue 31": el día de una fecha, corto.
String _dayLabel(String date) => capitalize(l10n.format.weekdaysShort[fromDateKey(date).weekday - 1]);

class _Days extends ConsumerWidget {
  const _Days({required this.progress, required this.next});

  final WeekProgress progress;
  final bool next;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.adapt;
    final week = progress.week;
    final names = ref.watch(weekNamesProvider(week.monday));
    final width = MediaQuery.textScalerOf(context).scale(38);
    return CardList(children: [
      for (var day = 1; day <= 7; day++)
        ...() {
          final date = addDays(week.monday, day - 1);
          final isToday = date == progress.today;
          final sessions = [for (final s in week.sessions) if (s.weekday == day) s];
          Widget label(bool shown) => SizedBox(
                width: width,
                child: !shown
                    ? null
                    : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(_dayLabel(date), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: isToday ? c.primary : c.fg)),
                        Text('${fromDateKey(date).day}', style: TextStyle(fontSize: 12, color: isToday ? c.primary : c.muted)),
                      ]),
              );
          if (sessions.isEmpty) {
            return [
              _DayRow(label: label(true), trailing: Icon(Icons.bedtime_outlined, size: 20, color: c.faint), child: Text(t.rest, style: TextStyle(fontSize: 14, color: c.muted))),
            ];
          }
          return [
            for (final (i, s) in sessions.indexed)
              _SessionRow(
                label: label(i == 0),
                name: names[s.id] ?? s.session.title,
                session: s,
                tuned: week.tuned(s),
                status: progress.statusOf(s),
                done: progress.done[s.id],
                date: date,
                onTap: () => showPlanSession(context, ref, monday: week.monday, id: s.id),
              ),
          ];
        }(),
    ]);
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.label, required this.name, required this.session, required this.tuned, required this.status, required this.done, required this.date, required this.onTap});

  final Widget label;
  final String name;
  final WeekSession session;
  final PlannedSession tuned;
  final SessionStatus status;
  final DoneBy? done;
  final String date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.adapt;
    final off = status == SessionStatus.skipped || status == SessionStatus.before;
    final by = done;
    final line = [
      switch (status) {
        SessionStatus.done => by == null || by.date == date ? t.done : t.doneOn(fromDateKey(by.date).weekday),
        SessionStatus.late => '${t.late} · ${sessionDetail(tuned)}',
        SessionStatus.skipped => t.skipped,
        SessionStatus.pending || SessionStatus.before => sessionDetail(tuned),
      },
      if (session.from case final from? when from != session.weekday && status != SessionStatus.done) t.movedFrom(from),
      if (session.added && status == SessionStatus.pending) t.added,
    ].join(' · ');
    return _DayRow(
      onTap: status == SessionStatus.before ? null : onTap,
      label: label,
      trailing: Icon(
        switch (status) {
          SessionStatus.done => Icons.check_circle,
          SessionStatus.late => Icons.schedule,
          SessionStatus.skipped => Icons.remove_circle_outline,
          _ => sessionIcon(tuned),
        },
        size: 22,
        color: switch (status) { SessionStatus.done => c.success, SessionStatus.pending => c.primary, _ => c.muted },
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          name,
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: off ? c.muted : c.fgStrong, decoration: status == SessionStatus.skipped ? TextDecoration.lineThrough : null),
        ),
        Text(line, style: TextStyle(fontSize: 13, height: 1.3, color: c.muted)),
      ]),
    );
  }
}

/// Fila de un día: crece con su contenido (la de una lista corta la fecha con letra grande).
class _DayRow extends StatelessWidget {
  const _DayRow({required this.label, required this.child, required this.trailing, this.onTap});

  final Widget label;
  final Widget child;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(children: [label, const SizedBox(width: 10), Expanded(child: child), const SizedBox(width: 10), trailing]),
          ),
        ),
      );
}

/// Lo que se hizo en la semana y no estaba en el plan.
class _Extra extends StatelessWidget {
  const _Extra(this.extra);

  final List<DoneBy> extra;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return CardList(header: CardHeader(l10n.adapt.alsoDone), children: [
      for (final d in extra)
        ListTile(
          onTap: () => openRecord(context, d),
          leading: Icon(d.kind == SessionKind.strength ? Icons.fitness_center : Icons.monitor_heart_outlined, size: 20, color: c.success),
          title: ShortText(d.name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: c.fgStrong)),
          subtitle: Text(capitalize(l10n.format.weekdays[fromDateKey(d.date).weekday - 1]), style: TextStyle(fontSize: 13, color: c.muted)),
          trailing: Icon(Icons.chevron_right, color: c.faint),
        ),
    ]);
  }
}

/// Abre lo que se registró.
void openRecord(BuildContext context, DoneBy d) => context.openDetail(d.kind == SessionKind.strength ? '/fuerza/historial/${d.id}' : '/cardio/historial/${d.id}');

// ---------------------------------------------------------------------------
// Ajuste semanal
// ---------------------------------------------------------------------------

/// La propuesta de la semana y el dato que la explica, o lo que se decidió, que se puede
/// deshacer. Las demás razones van plegadas.
class VolumeCard extends ConsumerStatefulWidget {
  const VolumeCard({super.key});

  @override
  ConsumerState<VolumeCard> createState() => _VolumeCardState();
}

class _VolumeCardState extends ConsumerState<VolumeCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final proposal = ref.watch(volumeProposalProvider);
    final answer = ref.watch(volumeAnswerProvider);
    final c = context.colors;
    final t = l10n.adapt;
    final actions = ref.read(planActionsProvider);
    if (answer != null) {
      return AppCard(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Row(children: [
          Icon(Icons.task_alt, size: 20, color: c.success),
          const SizedBox(width: 10),
          Expanded(child: Text(t.answered(answer.advice), style: TextStyle(fontSize: 14, height: 1.35, color: c.fg))),
          if (answer.advice != VolumeAdvice.keep || (proposal?.changes ?? false))
            TextButton(onPressed: () => runGuarded(context, actions.undoVolume), child: Text(l10n.common.undo)),
        ]),
      );
    }
    if (proposal == null) return const SizedBox.shrink();
    return AppCard(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 12),
      borderColor: proposal.changes ? c.primary.withValues(alpha: 0.5) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t.weeklyAdjust, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
            const SizedBox(height: 2),
            Text(t.advice(proposal.advice), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: -0.3, color: c.fgStrong)),
            const SizedBox(height: 3),
            Text([proposal.why.first.text, if (proposal.changes) t.adviceDetail(proposal.advice)].join(' '), style: TextStyle(fontSize: 14, height: 1.35, color: c.fg)),
          ]),
        ),
        AnimatedSize(
          duration: Motion.reduced(context) ? Duration.zero : Motion.medium,
          curve: Motion.standard,
          alignment: Alignment.topCenter,
          child: !_open ? const SizedBox(width: double.infinity) : Padding(padding: const EdgeInsets.only(top: 6), child: Column(children: [for (final r in proposal.why) ReasonTile(r)])),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _open = !_open),
              icon: Icon(_open ? Icons.expand_less : Icons.expand_more, size: 20),
              label: Text(_open ? t.hideWhy : t.seeWhy),
            ),
          ),
        ),
        if (proposal.changes)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 2),
            child: ButtonRow(children: [
              OutlinedButton(onPressed: () => runGuarded(context, () => actions.answerVolume(proposal, accept: false), success: t.keptAsIs), child: Text(t.keepAsIs)),
              FilledButton(onPressed: () => runGuarded(context, () => actions.answerVolume(proposal, accept: true), success: t.adjusted), child: Text(t.accept)),
            ]),
          ),
      ]),
    );
  }
}
