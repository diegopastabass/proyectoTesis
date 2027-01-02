/// Progreso › Resumen (R27.1, R27.6): el cuerpo, la fuerza, el cardio, la comida y la carga en
/// una pantalla, los resúmenes por período y cómo se mueve todo junto.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/plan_providers.dart';
import '../../app/privacy.dart';
import '../../app/progress_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../core/progress/period.dart';
import '../../core/progress/relations.dart';
import '../../core/progress/summary.dart';
import '../../core/training/load.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/sim_widgets.dart' show EntryCard, InfoNote;
import '../../ui/spark.dart';
import '../../ui/week_bars.dart';
import '../../ui/widgets.dart';

String _n(num v, [int digits = 0]) => formatNumber(v, maxFractionDigits: digits);

class SummaryPage extends ConsumerWidget {
  const SummaryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(progressDataProvider);
    if (data == null) return const LoadingView();
    final t = l10n.progress;
    if (data.first == null) return PageBody(children: [AppCard(child: EmptyState(icon: Icons.insights, title: t.emptyTitle, message: t.emptyHint))]);
    final c = context.colors;
    return PageBody(children: [
      const _Recaps(),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionTitle(t.last4),
        Padding(padding: const EdgeInsets.only(left: 2), child: Text(t.vsPrevious4, style: TextStyle(fontSize: 13, color: c.muted))),
      ]),
      const _Areas(),
      const _Relations(),
      EntryCard(icon: Icons.compare_arrows, title: t.compare, subtitle: t.compareHint, onTap: () => context.push('/progreso/comparar')),
    ]);
  }
}

/// La última semana, el último mes y el año, a un toque.
class _Recaps extends ConsumerWidget {
  const _Recaps();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.progress;
    final today = ref.watch(todayProvider);
    final fresh = ref.watch(recapReadyProvider);
    // La semana y el mes que ya cerraron; el año, desde que empieza a terminar.
    final year = Period.of(PeriodKind.year, today);
    final month = Period.of(PeriodKind.month, today).previous;
    final periods = [
      Period.of(PeriodKind.week, today).previous,
      month,
      if (_month(today) >= 11) year else year.previous,
      for (final p in [month.previous, month.previous.previous])
        if (ref.watch(periodStatsProvider(p))?.empty == false) p,
    ];
    return AppCard(
      padding: const EdgeInsets.fromLTRB(0, 10, 0, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: SideBySide(
            Text(t.recaps, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
            TextButton(onPressed: () => context.push('/progreso/resumenes'), child: Text(t.allRecaps)),
          ),
        ),
        // La tercera queda a medias: así se nota que hay más hacia el lado.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, p) in periods.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                SizedBox(width: MediaQuery.textScalerOf(context).scale(124), child: _RecapTile(period: p, fresh: p == fresh)),
              ],
            ]),
          ),
        ),
      ]),
    );
  }
}

int _month(String date) => int.parse(date.substring(5, 7));

class _RecapTile extends StatelessWidget {
  const _RecapTile({required this.period, required this.fresh});

  final Period period;
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.progress;
    final (color, icon) = switch (period.kind) {
      PeriodKind.week => (c.primary, Icons.view_week_outlined),
      PeriodKind.month => (c.primary2, Icons.calendar_month_outlined),
      PeriodKind.year => (c.warning, Icons.auto_awesome),
    };
    return Semantics(
      container: true,
      button: true,
      label: [t.yours(period), t.periodName(period), if (fresh) t.fresh].join(', '),
      excludeSemantics: true,
      child: Pressable(
        child: Material(
          color: color.withValues(alpha: 0.14),
          shape: smoothShape(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.push(recapPath(period)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(icon, size: 22, color: color),
                  const Spacer(),
                  if (fresh)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
                      child: Text(t.fresh, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.onPrimary)),
                    ),
                ]),
                const SizedBox(height: 10),
                Text(t.yours(period), style: TextStyle(fontSize: 14.5, height: 1.2, fontWeight: FontWeight.w600, color: c.fgStrong)),
                Text(period.kind == PeriodKind.week ? t.periodName(period) : t.kindOne(period.kind), style: TextStyle(fontSize: 12.5, height: 1.3, color: c.muted)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Una tarjeta por área, con su cambio y las últimas ocho semanas.
class _Areas extends ConsumerWidget {
  const _Areas();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = l10n.progress;
    final (recent, before) = ref.watch(recentPeriodsProvider);
    final now = ref.watch(periodStatsProvider(recent));
    final old = ref.watch(periodStatsProvider(before));
    final weeks = ref.watch(weekStatsProvider);
    if (now == null || old == null || weeks.isEmpty) return const SizedBox.shrink();
    final points = ref.watch(progressDataProvider)!.weights;
    List<double> series(double Function(PeriodStats s) of) => [for (final (_, s) in weeks) of(s)];
    String? change(double a, double b) => a <= 0 && b <= 0
        ? null
        : switch (percentChange(a, b)) { null => t.noBefore, 0 => t.noChange, final p => t.change(p) };
    final byKm = now.km > 0;
    final ratio = ref.watch(loadRatioProvider(ref.watch(todayProvider)));
    return Column(children: [
      _Area(
        icon: Icons.monitor_weight_outlined,
        title: l10n.nav.body,
        path: '/progreso/cuerpo',
        value: points.isEmpty ? t.noData : (shown.weight ? '${_n(points.last.trend, 1)} kg' : t.hiddenWeight),
        detail: points.isEmpty ? null : t.weightTrend,
        change: !shown.weight || now.weightChange == null ? null : (now.weightChange!.abs() < 0.05 ? t.noChange : '${now.weightChange! > 0 ? '+' : '−'}${_n(now.weightChange!.abs(), 1)} kg'),
        chart: !shown.weight || points.length < 2 ? null : SparkLine([for (final (p, _) in weeks) points.where((w) => w.date.compareTo(p.to) <= 0).lastOrNull?.trend], height: 44),
      ),
      const SizedBox(height: 10),
      _Area(
        icon: Icons.fitness_center,
        title: l10n.nav.strength,
        path: '/progreso/fuerza',
        value: now.workouts == 0 ? t.noData : t.sessions(now.workouts),
        detail: now.workouts == 0 ? null : t.sets(now.sets),
        change: change(now.workouts.toDouble(), old.workouts.toDouble()),
        chart: _bars(t.metric(ProgressMetric.sets), series((s) => s.sets.toDouble())),
      ),
      const SizedBox(height: 10),
      _Area(
        icon: Icons.monitor_heart_outlined,
        title: l10n.nav.cardio,
        path: '/cardio/historial',
        value: now.outings == 0 ? t.noData : (byKm ? '${_n(now.km, 1)} km' : formatDuration(now.cardioMinutes)),
        detail: now.outings == 0 ? null : [t.outings(now.outings), if (byKm) formatDuration(now.cardioMinutes)].join(' · '),
        change: byKm ? change(now.km, old.km) : change(now.cardioMinutes.toDouble(), old.cardioMinutes.toDouble()),
        chart: _bars(t.metric(byKm ? ProgressMetric.km : ProgressMetric.minutes), series((s) => byKm ? s.km : s.cardioMinutes.toDouble())),
      ),
      const SizedBox(height: 10),
      _Area(
        icon: Icons.restaurant,
        title: t.food,
        path: '/progreso/calendario',
        value: now.loggedDays == 0 ? t.noData : t.daysLogged(now.loggedDays),
        detail: now.avgKcal == null || !shown.kcal ? null : t.perDay(_n(jsRound(now.avgKcal! / 10) * 10)),
        change: change(now.loggedDays.toDouble(), old.loggedDays.toDouble()),
        chart: _bars(t.metric(ProgressMetric.loggedDays), series((s) => s.loggedDays.toDouble())),
      ),
      const SizedBox(height: 10),
      _Area(
        icon: Icons.speed,
        title: l10n.nav.load,
        path: '/progreso/carga',
        value: now.load == 0 ? t.noData : (ratio == null ? _n(now.load / 4) : switch (ratioZone(ratio)) { RatioZone.low => l10n.load.zoneLow, RatioZone.normal => l10n.load.zoneNormal, RatioZone.high => l10n.load.zoneHigh, RatioZone.veryHigh => l10n.load.zoneVeryHigh }),
        detail: now.load == 0 ? null : [t.weeklyLoad, ?change(now.load, old.load)].join(': '),
        chart: _bars(l10n.nav.load, series((s) => s.load)),
      ),
    ]);
  }

  Widget? _bars(String what, List<double> values) => values.every((v) => v <= 0)
      ? null
      : WeekBars(values: values, height: 44, label: l10n.progress.weekBars(what, [for (final v in values) _n(v, 1)].join(', ')));
}

class _Area extends StatelessWidget {
  const _Area({required this.icon, required this.title, required this.path, required this.value, this.detail, this.change, this.chart});

  final IconData icon;
  final String title;
  final String path;
  final String value;
  final String? detail;
  final String? change;
  final Widget? chart;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Icon(icon, size: 17, color: c.primary),
        const SizedBox(width: 7),
        Expanded(child: Text(title, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: c.muted))),
      ]),
      const SizedBox(height: 4),
      Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 8, children: [
        Text(value, style: TextStyle(fontSize: 20, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong, fontFeatures: tabular)),
        if (change != null) Text(change!, style: TextStyle(fontSize: 13.5, height: 1.5, fontWeight: FontWeight.w600, color: c.muted, fontFeatures: tabular)),
      ]),
      if (detail != null) Text(detail!, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted, fontFeatures: tabular)),
    ]);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      onTap: () => context.go(path),
      child: Row(children: [
        Expanded(flex: 3, child: text),
        if (chart != null && !largeText(context)) ...[const SizedBox(width: 12), Expanded(flex: 2, child: chart!)],
        const SizedBox(width: 4),
        Icon(Icons.chevron_right, size: 20, color: c.faint),
      ]),
    );
  }
}

/// Entrenamiento, comida y peso de las mismas semanas, una bajo la otra (R27.6).
class _Relations extends ConsumerWidget {
  const _Relations();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.progress;
    final weeks = ref.watch(weekPointsProvider);
    final food = shown.kcal && weeks.where((w) => w.kcal != null).length >= minRelationWeeks;
    final weight = shown.weight && weeks.where((w) => w.weight != null).length >= minRelationWeeks;
    final enough = weeks.where((w) => w.load > 0).length >= minRelationWeeks && (food || weight);
    if (!enough) {
      return InfoNote(icon: Icons.stacked_line_chart, title: t.relations, text: t.relationsLater(minRelationWeeks));
    }
    final clear = [for (final r in relations(weeks)) if (r.clear && (r.kind == RelationKind.loadFood ? food : food && weight)) r];
    Widget row(String label, Widget chart) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.fg)),
            const SizedBox(height: 4),
            chart,
          ]),
        );
    String values(double? Function(WeekPoint w) of, [int digits = 0]) => [for (final w in weeks) of(w) == null ? '–' : _n(of(w)!, digits)].join(', ');
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t.relations, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
        Text(t.relationsHint, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
        row(l10n.nav.load, WeekBars(values: [for (final w in weeks) w.load], height: 44, highlightLast: false, label: t.weekBars(l10n.nav.load, values((w) => w.load)))),
        if (food) row(t.kcalPerDay, WeekBars(values: [for (final w in weeks) w.kcal ?? 0], height: 44, highlightLast: false, color: c.kcal, label: t.weekBars(t.kcalPerDay, values((w) => w.kcal)))),
        if (weight) row(t.weightTrend, Semantics(label: t.weekBars(t.weightTrend, values((w) => w.weight, 1)), child: SparkLine([for (final w in weeks) w.weight], height: 44, color: c.primary2, underBars: true))),
        const SizedBox(height: 4),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (final w in [weeks.first, weeks.last]) Text(shortDate(w.monday), style: TextStyle(fontSize: 11.5, color: c.muted)),
        ]),
        const SizedBox(height: 10),
        for (final r in clear)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.lightbulb_outline, size: 18, color: c.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(t.relation(r), style: TextStyle(fontSize: 14, height: 1.35, fontWeight: FontWeight.w500, color: c.fgStrong))),
            ]),
          ),
        Text(clear.isEmpty ? t.noRelation : t.relationNote, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
      ]),
    );
  }
}
