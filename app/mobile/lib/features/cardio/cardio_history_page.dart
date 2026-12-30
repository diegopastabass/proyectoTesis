import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/cardio_providers.dart';
import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../core/cardio/trends.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/week_bars.dart';
import '../../ui/widgets.dart';
import 'cardio_home_page.dart';
import 'cardio_widgets.dart';

/// Actividades guardadas, con su tendencia por semana o por mes (R26.9). El filtro por
/// disciplina vale para el gráfico y para la lista.
class CardioHistoryPage extends ConsumerStatefulWidget {
  const CardioHistoryPage({super.key});

  @override
  ConsumerState<CardioHistoryPage> createState() => _CardioHistoryPageState();
}

class _CardioHistoryPageState extends ConsumerState<CardioHistoryPage> {
  Discipline? _filter;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AsyncView(
      ref.watch(cardioActivitiesProvider),
      builder: (all) {
        final present = [for (final d in Discipline.values) if (all.any((a) => a.discipline == d)) d];
        final filter = present.contains(_filter) ? _filter : null;
        final list = filter == null ? all : [for (final a in all) if (a.discipline == filter) a];
        final pending = all.where((a) => a.syncState == SyncState.pending).length;
        return RefreshIndicator.adaptive(
          onRefresh: () => ref.read(cardioActivitiesProvider.notifier).sync(),
          child: PageBody(
            rowCount: list.length,
            rowBuilder: (_, i) => Padding(padding: const EdgeInsets.only(top: 12), child: ActivityTile(activity: list[i])),
            children: [
              if (present.length > 1)
                ChoicePills<Discipline?>(
                  scrollable: true,
                  options: [null, ...present],
                  selected: filter,
                  label: (d) => d == null ? l10n.route.allSports : (d == Discipline.other ? l10n.route.others : d.label),
                  onSelected: (d) => setState(() => _filter = d),
                ),
              if (all.isNotEmpty) ...[
                CardioTrendCard(key: ValueKey(filter), activities: list, discipline: filter),
                Center(
                  child: TextButton.icon(onPressed: () => context.openDetail('/progreso/logros/marcas'), icon: const Icon(Icons.emoji_events_outlined, size: 18), label: Text(l10n.route.bestMarks)),
                ),
              ],
              if (pending > 0)
                Row(
                  children: [
                    Icon(Icons.cloud_upload_outlined, size: 16, color: c.warning),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.cardio.pendingBackup(pending),
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                    ),
                  ],
                ),
              if (all.isEmpty)
                AppCard(
                  child: EmptyState(
                    icon: Icons.route,
                    title: l10n.cardio.noRoutesYet,
                    message: l10n.cardio.noRoutesHint,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Doce semanas o doce meses. Tocar una barra muestra sus números.
class CardioTrendCard extends ConsumerStatefulWidget {
  const CardioTrendCard({super.key, required this.activities, this.discipline});

  final List<CardioActivity> activities;
  final Discipline? discipline;

  @override
  ConsumerState<CardioTrendCard> createState() => _CardioTrendCardState();
}

class _CardioTrendCardState extends ConsumerState<CardioTrendCard> {
  bool _monthly = false;
  int? _selected;

  // Un partido o una clase no tienen distancia: ahí lo que se compara es el tiempo.
  late TrendMetric _metric = widget.activities.any((a) => a.stats.distanceM > 0) ? TrendMetric.distance : TrendMetric.time;

  static String _value(TrendMetric m, CardioPeriod p) => switch (m) {
        TrendMetric.distance => '${formatNumber(p.meters / 1000, maxFractionDigits: 1)} km',
        TrendMetric.time => formatDuration((p.seconds / 60).round()),
        TrendMetric.climb => formatMeters(p.gainM),
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.route;
    final today = ref.watch(todayProvider);
    final periods = cardioTrend(widget.activities, today: today, monthly: _monthly);
    final at = _selected ?? periods.length - 1;
    final p = periods[at];
    String name(CardioPeriod p, {bool long = true}) {
      final d = fromDateKey(p.start);
      if (_monthly) return long ? capitalize(monthYear(p.start)) : l10n.format.monthsShort[d.month - 1];
      if (!long) return shortDate(p.start);
      return p == periods.last ? t.thisWeek : t.weekOf(shortDate(p.start));
    }

    final change = _monthly ? null : trendChange(periods, _metric);
    final every = largeText(context) ? 6 : (_monthly ? 2 : 4);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppSegmented<bool>(
          value: _monthly,
          segments: {false: Text(t.weeks), true: Text(t.months)},
          onChanged: (v) => setState(() {
            _monthly = v;
            _selected = null;
          }),
        ),
        const SizedBox(height: 14),
        Text(name(p), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
        Text(_value(_metric, p), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: c.fgStrong, fontFeatures: tabular)),
        Text(
          [
            t.sessions(p.count),
            for (final m in TrendMetric.values)
              if (m != _metric && m.of(p) > 0) (m == TrendMetric.climb ? '+' : '') + _value(m, p),
          ].join(' · '),
          style: TextStyle(fontSize: 13, color: c.muted, fontFeatures: tabular),
        ),
        const SizedBox(height: 14),
        WeekBars(
          values: [for (final x in periods) _metric.of(x)],
          label: [for (final x in periods) if (_metric.of(x) > 0) '${name(x)}: ${_value(_metric, x)}'].join('. '),
          // Rótulos salteados, contando desde la actual: con todos no se leería ninguno.
          names: [for (final (i, x) in periods.indexed) (periods.length - 1 - i) % every == 0 ? name(x, long: false) : ''],
          height: 110,
          selected: at,
          onSelect: (i) => setState(() => _selected = i),
        ),
        const SizedBox(height: 12),
        ChoicePills<TrendMetric>(options: TrendMetric.values, selected: _metric, label: t.trendMetric, onSelected: (m) => setState(() => _metric = m)),
        if (change != null) ...[
          const SizedBox(height: 10),
          Text(t.trendChange(change), style: TextStyle(fontSize: 13, height: 1.4, color: c.fg)),
        ],
      ]),
    );
  }
}
