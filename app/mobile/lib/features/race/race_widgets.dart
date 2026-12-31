/// Piezas de la carrera que se prepara (R34): sus semanas, el aviso de «Hoy» y la entrada desde
/// Cardio y «Tu semana».
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/plan_providers.dart';
import '../../app/providers.dart';
import '../../app/race_providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/suggestions/race.dart';
import '../../core/suggestions/race_day.dart';
import '../../core/suggestions/week_plan.dart';
import '../../core/suggestions/weekly_plan.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/sim_widgets.dart';
import '../../ui/week_bars.dart';
import '../../ui/widgets.dart';
import '../cardio/cardio_widgets.dart';

/// "52:10 a 56:40"; en carreras largas, sin los segundos: "3:55 a 4:20 h".
String formatFinish(FinishRange r) {
  // Sin partir un tiempo en dos líneas.
  String time(int s) => (r.lowS < 5400 ? formatClockDuration(s.toDouble()) : formatDuration((s / 60).round())).replaceAll(' ', '\u00A0');
  return l10n.race.range(time(r.lowS), time(r.highS));
}

/// Los kilómetros de cada semana, con lo corrido encima de lo planificado. Al tocar una se ve qué
/// trae.
class RaceWeeks extends StatefulWidget {
  const RaceWeeks({super.key, required this.plan, required this.today});

  final RacePlan plan;
  final String today;

  @override
  State<RaceWeeks> createState() => _RaceWeeksState();
}

class _RaceWeeksState extends State<RaceWeeks> {
  int? _chosen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.race;
    final plan = widget.plan;
    final weeks = plan.weeks;
    final now = weeks.lastIndexWhere((w) => w.monday.compareTo(widget.today) <= 0);
    final at = (_chosen ?? (now < 0 ? 0 : now)).clamp(0, weeks.length - 1);
    final w = weeks[at];
    final asked = [for (final w in weeks) plan.kmOf(w)];
    final done = [for (final w in weeks) w.done ?? 0.0];
    final ran = weeks.any((w) => w.done != null);
    final peak = asked.reduce((a, b) => a > b ? a : b);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t.chart, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
        if (ran) ...[
          const SizedBox(height: 6),
          Wrap(spacing: 14, runSpacing: 4, children: [_Legend(color: c.primary, text: t.ran), _Legend(color: c.primary, text: t.planned, light: true)]),
        ],
        const SizedBox(height: 12),
        WeekBars(
          values: done,
          tracks: asked,
          flag: weeks.length - 1,
          references: [peak.roundToDouble()],
          names: [
            for (final (i, w) in weeks.indexed) i == 0 || monthShort(w.monday) != monthShort(weeks[i - 1].monday) ? monthShort(w.monday) : '',
          ],
          selected: at,
          onSelect: (i) => setState(() => _chosen = i),
          label: '${t.chartLabel(weeks.length, peak)} ${_title(w)}: ${_sum(plan, w)}',
          height: 116,
        ),
        const SizedBox(height: 12),
        const Divider(),
        const SizedBox(height: 10),
        Text(_title(w), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
        Text(_sum(plan, w), style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
        const SizedBox(height: 6),
        for (final s in w.sessions)
          if (s.race) RunRow(day: l10n.format.weekdaysShort[s.weekday - 1], session: s),
      ]),
    );
  }

  String _title(RaceWeek w) => '${l10n.race.week(shortDate(w.monday))} · ${l10n.race.phase(w.phase)}';

  String _sum(RacePlan plan, RaceWeek w) {
    final t = l10n.race;
    final asked = plan.kmOf(w);
    return [
      w.done == null ? t.km(asked.roundToDouble()) : t.done(w.done!, asked.roundToDouble()),
      if (w.longKm > 0) t.longRun(w.longKm),
    ].join(' · ');
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.text, this.light = false});

  final Color color;
  final String text;
  final bool light;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: light ? color.withValues(alpha: 0.2) : color,
            border: light ? Border.all(color: color.withValues(alpha: 0.55)) : null,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(child: Text(text, style: TextStyle(fontSize: 12.5, color: context.colors.muted))),
      ]);
}

/// Una salida de la semana: su día, qué es y, si se sabe, cómo quedó.
class RunRow extends StatelessWidget {
  const RunRow({super.key, required this.day, required this.session, this.status, this.onTap});

  final String day;
  final PlannedSession session;
  final SessionStatus? status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = session;
    final off = status == SessionStatus.skipped || status == SessionStatus.before;
    final icon = switch (status) {
      SessionStatus.done => (Icons.check_circle, c.success),
      SessionStatus.late => (Icons.schedule, c.muted),
      SessionStatus.skipped => (Icons.remove_circle_outline, c.muted),
      SessionStatus.pending => (Icons.chevron_right, c.faint),
      _ => null,
    };
    return TapArea(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: onTap == null ? 0 : 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(crossAxisAlignment: onTap == null ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
            SizedBox(width: MediaQuery.textScalerOf(context).scale(36), child: Text(day, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.fg))),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.title, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: off ? c.muted : c.fgStrong)),
                Text([?sessionSize(s), formatDuration(s.minutes)].join(' · '), style: TextStyle(fontSize: 13, color: c.muted)),
              ]),
            ),
            if (icon case final i?) Icon(i.$1, size: 21, color: i.$2),
          ]),
        ),
      ),
    );
  }
}

/// La entrada a la carrera: cuánto falta o, sin una, la invitación a prepararla.
class RaceEntry extends ConsumerWidget {
  const RaceEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = l10n.race;
    final goal = ref.watch(raceGoalProvider);
    if (goal == null) return EntryCard(icon: Icons.flag_outlined, title: t.prepare, subtitle: t.prepareHint, onTap: () => context.push('/carrera'));
    final week = ref.watch(racePlanProvider)?.weekOf(ref.watch(thisMondayProvider));
    final left = daysBetween(ref.watch(todayProvider), goal.date);
    return EntryCard(
      icon: Icons.flag_outlined,
      title: goal.name.isEmpty ? '${t.title}: ${t.distanceName(goal.distance)}' : goal.name,
      subtitle: goal.pausedAt != null
          ? t.paused(shortDate(goal.pausedAt!))
          : left < 0
              ? t.overTitle
              : [t.left(left), if (week != null) t.phase(week.phase)].join(' · '),
      onTap: () => context.push('/carrera'),
    );
  }
}

/// En «Hoy»: la carrera que se acerca, la que ya pasó o dos semanas sin correr.
class RaceCard extends ConsumerWidget {
  const RaceCard(this.notice, {super.key});

  final RaceNotice notice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = l10n.race;
    final c = context.colors;
    final goal = ref.watch(raceGoalProvider);
    if (goal == null) return const SizedBox.shrink();
    final left = daysBetween(ref.watch(todayProvider), goal.date);
    final done = ref.watch(raceResultProvider);
    final name = goal.name.isEmpty ? t.distanceName(goal.distance) : goal.name;
    final (title, text, route) = switch (notice) {
      RaceNotice.soon || RaceNotice.today => (t.left(left), '$name. ${t.dayHint}.', '/carrera/dia'),
      RaceNotice.over => (done == null ? t.overTitle : t.finished, name, '/carrera'),
      RaceNotice.stalled => (t.stalledTitle, t.stalledText, '/carrera'),
    };
    return AppCard(
      borderColor: c.primary.withValues(alpha: 0.5),
      padding: const EdgeInsets.all(14),
      onTap: () => context.push(route),
      child: Row(children: [
        GradientIcon(notice == RaceNotice.stalled ? Icons.pause_rounded : Icons.flag_rounded),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: c.fgStrong)),
            const SizedBox(height: 2),
            Text(text, style: TextStyle(fontSize: 13.5, height: 1.35, color: c.fg)),
          ]),
        ),
        Icon(Icons.chevron_right, color: c.faint),
      ]),
    );
  }
}

/// No alcanza el tiempo: qué fecha o qué distancia sí. Se puede seguir igual.
class RaceShort extends StatelessWidget {
  const RaceShort({super.key, required this.plan, required this.onDate, required this.onDistance});

  final RacePlan plan;
  final ValueChanged<String> onDate;
  final ValueChanged<RaceDistance> onDistance;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.race;
    final d = plan.goal.distance;
    final o = plan.outlook;
    return AppCard(
      borderColor: c.warning.withValues(alpha: 0.6),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.schedule, size: 20, color: c.warning),
          const SizedBox(width: 8),
          Expanded(child: Text(t.shortTitle(d), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: c.fgStrong))),
        ]),
        const SizedBox(height: 4),
        Text(
          t.shortText(walking: plan.base.step != null && o.peakLong == 0, long: o.peakLong, leastLong: d.minLong, week: o.peakKm, leastWeek: d.minWeek),
          style: TextStyle(fontSize: 14, height: 1.35, color: c.fg),
        ),
        const SizedBox(height: 10),
        ButtonRow(children: [
          if (o.shorter case final s?) OutlinedButton(onPressed: () => onDistance(s), child: Text(t.prepareInstead(s))),
          if (o.laterDate case final date?) OutlinedButton(onPressed: () => onDate(date), child: Text(t.moveTo(shortDate(date)))),
        ]),
        const SizedBox(height: 8),
        Text(t.anyway, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
      ]),
    );
  }
}
