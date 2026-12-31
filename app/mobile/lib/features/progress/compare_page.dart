/// Comparar dos períodos o dos sesiones (R27.5). Muestra los dos valores y el cambio, sin
/// decir cuál es mejor: menos volumen puede ser justo lo que tocaba.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/privacy.dart';
import '../../app/progress_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../core/common/numbers.dart';
import '../../core/progress/compare.dart';
import '../../core/progress/period.dart';
import '../../core/progress/summary.dart';
import '../../core/strength/models.dart';
import '../../core/strength/stats.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import '../cardio/cardio_widgets.dart';
import '../share/card_face.dart' show metricValue;

enum _Mode { periods, strength, cardio }

class ComparePage extends ConsumerStatefulWidget {
  const ComparePage({super.key, this.workoutId, this.activityId});

  /// Parte comparando esta sesión con la anterior parecida.
  final String? workoutId;
  final String? activityId;

  @override
  ConsumerState<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends ConsumerState<ComparePage> {
  late var _mode = widget.activityId != null ? _Mode.cardio : (widget.workoutId != null ? _Mode.strength : _Mode.periods);
  var _kind = PeriodKind.week;
  Period? _first, _second;
  late String? _workoutB = widget.workoutId, _activityB = widget.activityId;
  String? _workoutA, _activityA;

  @override
  Widget build(BuildContext context) {
    final t = l10n.progress;
    final data = ref.watch(progressDataProvider);
    return Scaffold(
      appBar: AppBar(title: BarTitle(t.compare)),
      body: data == null
          ? const LoadingView()
          : PageBody(children: [
              AppSegmented<_Mode>(
                value: _mode,
                segments: {_Mode.periods: Text(t.periods), _Mode.strength: Text(l10n.nav.strength), _Mode.cardio: Text(l10n.nav.cardio)},
                onChanged: (m) => setState(() => _mode = m),
              ),
              ...switch (_mode) { _Mode.periods => _periods(data), _Mode.strength => _strength(data), _Mode.cardio => _cardio(data) },
            ]),
    );
  }

  List<Widget> _periods(ProgressData data) {
    final t = l10n.progress;
    final today = ref.watch(todayProvider);
    // Parte con los dos últimos completos: uno a medias siempre parecería poco.
    final b = _second ?? Period.of(_kind, today).previous, a = _first ?? b.previous;
    final sa = PeriodStats.of(a, data), sb = PeriodStats.of(b, data);
    final rows = [
      for (final m in ProgressMetric.values)
        if ((m != ProgressMetric.kcal || shown.kcal) && (m != ProgressMetric.weight || shown.weight))
          if ((m.of(sa) ?? 0) > 0 || (m.of(sb) ?? 0) > 0) _Pair(t.metric(m), m.of(sa), m.of(sb), (v) => metricValue(m, v), unit: m == ProgressMetric.weight ? ' kg' : null),
    ];
    return [
      ChoicePills<PeriodKind>(
        options: PeriodKind.values,
        selected: _kind,
        label: (k) => t.kind(k),
        onSelected: (k) => setState(() {
          _kind = k;
          _first = _second = null;
        }),
      ),
      AppCard(
        padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
        child: Column(children: [
          _PeriodPicker(first: true, period: a, today: today, onChanged: (p) => setState(() => _first = p)),
          _PeriodPicker(first: false, period: b, today: today, onChanged: (p) => setState(() => _second = p)),
        ]),
      ),
      _Table(rows: rows),
    ];
  }

  List<Widget> _strength(ProgressData data) {
    final t = l10n.progress;
    final all = sortWorkouts(data.workouts).reversed.toList();
    final b = all.where((w) => w.id == _workoutB).firstOrNull ?? all.firstOrNull;
    final a = all.where((w) => w.id == _workoutA).firstOrNull ?? (b == null ? null : comparableWorkout(b, data.workouts) ?? all.where((w) => w.startedAt < b.startedAt).firstOrNull);
    if (a == null || b == null) return [_needTwo()];
    final ta = workoutTotals(a), tb = workoutTotals(b);
    final nameOf = ref.watch(strengthDataProvider).value?.nameOf;
    String best(ExerciseSession? s) => s == null ? '–' : formatStrengthSet(s.best, mode: s.mode);
    return [
      _SessionPicker<Workout>(
        all: all,
        a: a,
        b: b,
        title: (w) => w.name,
        subtitle: (w) => weekdayDateYear(w.date),
        onA: (w) => setState(() => _workoutA = w.id),
        onB: (w) => setState(() {
          _workoutB = w.id;
          _workoutA = null;
        }),
      ),
      _Table(rows: [
        _Pair(t.metric(ProgressMetric.minutes), ta.durationMin.toDouble(), tb.durationMin.toDouble(), (v) => formatDuration(v.round())),
        _Pair(t.metric(ProgressMetric.sets), ta.sets.toDouble(), tb.sets.toDouble(), _n),
        _Pair(t.reps, ta.reps.toDouble(), tb.reps.toDouble(), _n),
        if (ta.volume > 0 || tb.volume > 0) _Pair(t.metric(ProgressMetric.volume), ta.volume.toDouble(), tb.volume.toDouble(), (v) => formatVolume(v)),
        if (a.rpe != null && b.rpe != null) _Pair(t.effort, a.rpe!.toDouble(), b.rpe!.toDouble(), _n, unit: ''),
      ]),
      CardList(header: CardHeader(t.exercisesTitle), children: [
        for (final p in exercisePairs(a, b)) _ExerciseLine(name: nameOf?.call(p.id, p.name) ?? p.name, a: best(p.a), b: best(p.b)),
      ]),
    ];
  }

  List<Widget> _cardio(ProgressData data) {
    final t = l10n.progress;
    final all = [...data.cardio]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    final b = all.where((x) => x.id == _activityB).firstOrNull ?? all.firstOrNull;
    final a = all.where((x) => x.id == _activityA).firstOrNull ?? (b == null ? null : all.where((x) => x.startedAt < b.startedAt && x.discipline == b.discipline).firstOrNull ?? all.where((x) => x.startedAt < b.startedAt).firstOrNull);
    if (a == null || b == null) return [_needTwo()];
    final sa = a.stats, sb = b.stats;
    final running = a.discipline == Discipline.running && b.discipline == Discipline.running;
    return [
      _SessionPicker<CardioActivity>(
        all: all,
        a: a,
        b: b,
        title: (x) => x.title.isEmpty ? x.sportLabel : x.title,
        subtitle: (x) => '${x.sportLabel} · ${weekdayDateYear(x.date)}',
        onA: (x) => setState(() => _activityA = x.id),
        onB: (x) => setState(() {
          _activityB = x.id;
          _activityA = null;
        }),
      ),
      _Table(rows: [
        if (sa.distanceM > 0 || sb.distanceM > 0) _Pair(l10n.common.distance, sa.distanceM, sb.distanceM, formatKm),
        _Pair(t.metric(ProgressMetric.minutes), sa.durationS.toDouble(), sb.durationS.toDouble(), (v) => formatClockDuration(v)),
        if (running && sa.distanceM > 0 && sb.distanceM > 0)
          _Pair(t.pace, sa.paceSPerKm, sb.paceSPerKm, formatPace)
        else if (sa.distanceM > 0 && sb.distanceM > 0)
          _Pair(t.speed, sa.avgSpeedMs, sb.avgSpeedMs, formatSpeed),
        if (sa.gainM > 0 || sb.gainM > 0) _Pair(l10n.common.elevation, sa.gainM, sb.gainM, formatMeters),
        if (a.rpe != null && b.rpe != null) _Pair(t.effort, a.rpe!.toDouble(), b.rpe!.toDouble(), _n, unit: ''),
      ]),
    ];
  }

  Widget _needTwo() => AppCard(child: EmptyState(icon: Icons.compare_arrows, title: l10n.progress.needTwo));
}

String _n(num v) => formatNumber(v, maxFractionDigits: 1);

/// Una medida en los dos lados.
class _Pair {
  const _Pair(this.label, this.a, this.b, this.format, {this.unit});

  final String label;
  final double? a;
  final double? b;
  final String Function(double v) format;

  /// El cambio se dice en esta unidad: un porcentaje del peso o del esfuerzo no dice nada.
  final String? unit;

  String get change {
    if (unit != null && a != null && b != null) {
      final d = round1(b! - a!);
      return d == 0 ? l10n.progress.noChange : '${d > 0 ? '+' : '−'}${_n(d.abs())}$unit';
    }
    return switch (percentChange(b, a)) { null => '', 0 => l10n.progress.noChange, final p => l10n.progress.change(p) };
  }
}

/// Color de cada lado: el primero apagado, el segundo destacado.
Color _sideColor(AppColors c, {required bool first}) => first ? c.faint : c.primary;

class _Table extends StatelessWidget {
  const _Table({required this.rows});

  final List<_Pair> rows;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.progress;
    if (rows.isEmpty) return AppCard(child: EmptyState(icon: Icons.compare_arrows, title: t.noData));
    return CardList(children: [
      for (final r in rows)
        Semantics(
          label: t.pair(r.label, r.a == null ? '–' : r.format(r.a!), r.b == null ? '–' : r.format(r.b!)),
          excludeSemantics: true,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SideBySide(
                Text(r.label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
                Text(r.change, style: TextStyle(fontSize: 13.5, color: c.muted, fontFeatures: tabular)),
              ),
              const SizedBox(height: 6),
              for (final (first, v) in [(true, r.a), (false, r.b)])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: ((v ?? 0) / math.max(1e-9, math.max(r.a ?? 0, r.b ?? 0))).clamp(0.0, 1.0),
                          child: Container(height: 8, constraints: const BoxConstraints(minWidth: 2), decoration: BoxDecoration(color: _sideColor(c, first: first), borderRadius: BorderRadius.circular(4))),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: MediaQuery.textScalerOf(context).scale(92),
                      child: Text(v == null ? '–' : r.format(v), textAlign: TextAlign.right, style: TextStyle(fontSize: 14, fontWeight: first ? FontWeight.w500 : FontWeight.w700, color: c.fgStrong, fontFeatures: tabular)),
                    ),
                  ]),
                ),
            ]),
          ),
        ),
    ]);
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.first});

  final bool first;

  @override
  Widget build(BuildContext context) => Container(width: 11, height: 11, decoration: BoxDecoration(color: _sideColor(context.colors, first: first), shape: BoxShape.circle));
}

/// Un período con flechas para moverlo; es también la leyenda de la tabla.
class _PeriodPicker extends StatelessWidget {
  const _PeriodPicker({required this.first, required this.period, required this.today, required this.onChanged});

  final bool first;
  final Period period;
  final String today;
  final ValueChanged<Period> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.progress;
    return Row(children: [
      _Dot(first: first),
      const SizedBox(width: 10),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(first ? t.first : t.second, style: TextStyle(fontSize: 12, color: c.muted)),
          Text([capitalize(t.periodName(period)), if (!period.closed(today)) t.soFar].join(', '), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
        ]),
      ),
      IconButton(tooltip: t.earlier, onPressed: () => onChanged(period.previous), icon: const Icon(Icons.chevron_left)),
      IconButton(tooltip: t.later, onPressed: period.closed(today) ? () => onChanged(period.next) : null, icon: const Icon(Icons.chevron_right)),
    ]);
  }
}

/// Las dos sesiones; al tocar una se elige otra.
class _SessionPicker<T> extends StatelessWidget {
  const _SessionPicker({required this.all, required this.a, required this.b, required this.title, required this.subtitle, required this.onA, required this.onB});

  /// De la más reciente a la más antigua.
  final List<T> all;
  final T a;
  final T b;
  final String Function(T x) title;
  final String Function(T x) subtitle;
  final ValueChanged<T> onA;
  final ValueChanged<T> onB;

  void _choose(BuildContext context, {required bool first}) => showSheet<void>(
        context,
        title: l10n.progress.choose,
        builder: (sheet) => ListView.builder(
          padding: const EdgeInsets.only(bottom: 24),
          itemCount: all.length,
          itemBuilder: (_, i) {
            final x = all[i];
            final current = x == (first ? a : b);
            return ListTile(
              // La misma sesión en los dos lados no compara nada.
              enabled: x != (first ? b : a),
              title: Text(title(x), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: sheet.colors.fgStrong)),
              subtitle: Text(subtitle(x), style: TextStyle(fontSize: 13, color: sheet.colors.muted)),
              trailing: current ? Icon(Icons.check, color: sheet.colors.primary) : null,
              onTap: () {
                Navigator.pop(sheet);
                first ? onA(x) : onB(x);
              },
            );
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return CardList(children: [
      for (final (first, x) in [(true, a), (false, b)])
        ListTile(
          onTap: () => _choose(context, first: first),
          leading: _Dot(first: first),
          minLeadingWidth: 11,
          title: Text(title(x), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
          subtitle: Text(subtitle(x), style: TextStyle(fontSize: 13, color: c.muted)),
          trailing: Icon(Icons.unfold_more, size: 20, color: c.faint),
        ),
    ]);
  }
}

class _ExerciseLine extends StatelessWidget {
  const _ExerciseLine({required this.name, required this.a, required this.b});

  final String name;
  final String a;
  final String b;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget side(String text, {required bool first}) => Row(mainAxisSize: MainAxisSize.min, children: [
          _Dot(first: first),
          const SizedBox(width: 6),
          Flexible(child: Text(text, style: TextStyle(fontSize: 14, fontWeight: first ? FontWeight.w500 : FontWeight.w700, color: c.fgStrong, fontFeatures: tabular))),
        ]);
    return Semantics(
      label: l10n.progress.pair(name, a, b),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: TextStyle(fontSize: 14, height: 1.25, color: c.fg)),
          const SizedBox(height: 3),
          Wrap(spacing: 22, runSpacing: 4, children: [side(a, first: true), side(b, first: false)]),
        ]),
      ),
    );
  }
}
