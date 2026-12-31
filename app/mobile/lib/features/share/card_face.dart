/// Las tarjetas de los resúmenes y de lo que se comparte (R27.3, R27.4, R28.1). El contenido es
/// uno solo: en la app se lee a pantalla completa y con la letra del teléfono; en la imagen, con
/// un tamaño fijo. Los colores salen del tema que la envuelve.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/cardio_providers.dart';
import '../../app/plan_providers.dart';
import '../../app/privacy.dart';
import '../../app/progress_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../app/today_providers.dart';
import '../../core/activity/calendar.dart' show addMonths, monthWeeks;
import '../../core/awards/medals.dart';
import '../../core/cardio/activity.dart';
import '../../core/cardio/geo.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../core/progress/period.dart';
import '../../core/progress/summary.dart';
import '../../core/strength/calendar.dart' show weekStart;
import '../../core/strength/catalog.dart';
import '../../core/strength/models.dart';
import '../../core/strength/muscles.dart';
import '../../core/strength/stats.dart';
import '../../l10n/l10n.dart';
import '../../ui/body_map.dart';
import '../../ui/format.dart';
import '../../ui/otter.dart';
import '../../ui/spark.dart';
import '../../ui/week_bars.dart';
import '../../ui/widgets.dart';
import '../awards/award_widgets.dart';
import '../cardio/cardio_widgets.dart';
import '../progress/record_text.dart';

/// Datos que se pueden mostrar u ocultar al compartir (R28.2).
enum ShareField {
  date,
  duration,
  volume,
  muscles,
  exercises,
  before,
  route,

  /// Parten ocultos.
  kcal,
  weight,
  ends;

  bool get private => this == kcal || this == weight || this == ends;

  String get label => switch (this) {
        date => l10n.progress.optionDate,
        duration => l10n.progress.optionDuration,
        volume => l10n.progress.optionVolume,
        muscles => l10n.progress.optionMuscles,
        exercises => l10n.progress.optionExercises,
        before => l10n.progress.optionBefore,
        route => l10n.progress.optionRoute,
        kcal => l10n.progress.optionKcal,
        weight => l10n.progress.optionWeight,
        ends => l10n.progress.optionEnds,
      };
}

final Set<ShareField> defaultFields = {for (final f in ShareField.values) if (!f.private) f};

/// Color con que se distingue una tarjeta de otra.
enum FaceTone {
  green,
  blue,
  orange,
  pink,
  yellow;

  Color of(AppColors c) => switch (this) { green => c.primary, blue => c.primary2, orange => c.kcal, pink => c.protein, yellow => c.warning };
}

class CardFace {
  const CardFace({required this.eyebrow, required this.title, required this.body, this.tone = FaceTone.green, this.fields = const {}});

  /// De qué período o día es.
  final String eyebrow;
  final String title;
  final Widget body;
  final FaceTone tone;

  /// Datos que esta tarjeta deja elegir.
  final Set<ShareField> fields;
}

String _n(num v, [int digits = 0]) => formatNumber(v, maxFractionDigits: digits);

String _volume(double kg) => kg >= 10000 ? '${_n(kg / 1000, 1)} t' : '${_n(kg)} kg';

// ---------------------------------------------------------------------------
// Resúmenes de un período
// ---------------------------------------------------------------------------

enum RecapCard { cover, training, muscles, records, cardio, food, body, medals, constancy, versus, next }

/// Las tarjetas que tienen algo que decir. `shown` decide si se ven las calorías y el peso.
List<RecapCard> recapCards(Period p, ProgressData data, {required bool weightVisible}) {
  final s = PeriodStats.of(p, data);
  if (s.empty) return const [];
  return [
    RecapCard.cover,
    if (s.trained) RecapCard.training,
    if (s.workouts > 0 && !data.muscles(p).isEmpty) RecapCard.muscles,
    if (periodRecords(p, data).isNotEmpty) RecapCard.records,
    if (s.outings > 0) RecapCard.cardio,
    if (s.loggedDays > 0) RecapCard.food,
    if (weightVisible && s.weightChange != null) RecapCard.body,
    if (data.medalsIn(p).isNotEmpty) RecapCard.medals,
    if (p.kind != PeriodKind.week && s.trained) RecapCard.constancy,
    if (s.trained || s.loggedDays > 0) RecapCard.versus,
    if (s.trained) RecapCard.next,
  ];
}

/// Una tarjeta del resumen. En la app se ve todo; al compartir, lo que diga `fields`.
CardFace recapFace(RecapCard card, Period p, {Set<ShareField>? fields}) {
  final t = l10n.progress;
  final show = fields ?? ShareField.values.toSet();
  // Solo la semana necesita sus fechas: "Tu noviembre" ya dice cuál es.
  final eyebrow = card == RecapCard.cover ? capitalize(t.periodName(p)) : (p.kind == PeriodKind.week ? '${t.yours(p)} · ${t.periodName(p)}' : t.yours(p));
  CardFace face(String title, Widget body, FaceTone tone, [Set<ShareField> options = const {}]) => CardFace(eyebrow: eyebrow, title: title, body: body, tone: tone, fields: options);
  return switch (card) {
    RecapCard.cover => face(t.yours(p), _Cover(p), FaceTone.green),
    RecapCard.training => face(t.trained, _Training(p), FaceTone.blue),
    RecapCard.muscles => face(t.muscles, _Muscles(p), FaceTone.green),
    RecapCard.records => face(t.records, _Records(p, before: show.contains(ShareField.before)), FaceTone.yellow, const {ShareField.before}),
    RecapCard.cardio => face(t.cardioTitle, _Cardio(p, routes: show.contains(ShareField.route), ends: show.contains(ShareField.ends)), FaceTone.blue, const {ShareField.route, ShareField.ends}),
    RecapCard.food => face(t.foodTitle, _Food(p, kcal: show.contains(ShareField.kcal)), FaceTone.orange, const {ShareField.kcal}),
    RecapCard.body => face(t.bodyTitle, _Body(p, numbers: show.contains(ShareField.weight)), FaceTone.pink, const {ShareField.weight}),
    RecapCard.medals => face(t.medals, _Medals(p), FaceTone.yellow),
    RecapCard.constancy => face(t.constancy, _Constancy(p), FaceTone.green),
    RecapCard.versus => face(t.versus, _Versus(p), FaceTone.pink),
    RecapCard.next => face(t.nextTitle, _Next(p), FaceTone.green),
  };
}

/// Número grande con su unidad debajo.
class _Big extends StatelessWidget {
  const _Big(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(value, textAlign: TextAlign.center, style: TextStyle(fontSize: 46, height: 1.05, fontWeight: FontWeight.w800, letterSpacing: -1.5, color: c.fgStrong, fontFeatures: tabular)),
      Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.35, color: c.fg)),
    ]);
  }
}

/// Datos cortos lado a lado.
class _Facts extends StatelessWidget {
  const _Facts(this.facts);

  final List<(String, String)> facts;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(alignment: WrapAlignment.center, spacing: 26, runSpacing: 12, children: [
      for (final (value, label) in facts)
        Column(mainAxisSize: MainAxisSize.min, children: [
          Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong, fontFeatures: tabular)),
          Text(label, style: TextStyle(fontSize: 13, color: c.muted)),
        ]),
    ]);
  }
}

class _Cover extends ConsumerWidget {
  const _Cover(this.period);

  final Period period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(periodStatsProvider(period));
    if (s == null) return const SizedBox.shrink();
    final t = l10n.progress;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Otter(s.trained ? OtterPose.cheer : OtterPose.eat, size: 170),
      const SizedBox(height: 18),
      if (s.trained)
        _Big('${s.sessions}', '${t.sessions(s.sessions).replaceFirst('${s.sessions} ', '')} ${t.trainedDays(s.trainedDays)}')
      else
        _Big('${s.loggedDays}', t.daysLogged(s.loggedDays).replaceFirst('${s.loggedDays} ', '')),
    ]);
  }
}

class _Training extends ConsumerWidget {
  const _Training(this.period);

  final Period period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(progressDataProvider), s = ref.watch(periodStatsProvider(period));
    if (data == null || s == null) return const SizedBox.shrink();
    final t = l10n.progress;
    final (parts, names) = periodParts(period);
    final minutes = [for (final p in parts) PeriodStats.of(p, data).minutes.toDouble()];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _Big(formatDuration(s.minutes), t.trainedDays(s.trainedDays)),
      const SizedBox(height: 22),
      WeekBars(values: minutes, names: names, height: 110, highlightLast: false, label: [for (final (i, m) in minutes.indexed) '${names[i]} ${formatDuration(m.round())}'].join(', ')),
      const SizedBox(height: 20),
      _Facts([
        if (s.workouts > 0) ('${s.workouts}', l10n.nav.strength.toLowerCase()),
        if (s.outings > 0) ('${s.outings}', l10n.nav.cardio.toLowerCase()),
        if (s.sets > 0) ('${s.sets}', t.metric(ProgressMetric.sets).toLowerCase()),
        if (s.volumeKg > 0) (_volume(s.volumeKg), t.metric(ProgressMetric.volume).toLowerCase()),
      ]),
    ]);
  }
}

/// Un período en partes: días de la semana, semanas del mes o meses del año.
(List<Period>, List<String>) periodParts(Period p) {
  switch (p.kind) {
    case PeriodKind.week:
      return ([for (var i = 0; i < 7; i++) Period(p.kind, addDays(p.from, i), addDays(p.from, i))], l10n.format.weekdayInitials);
    case PeriodKind.month:
      final weeks = [for (final w in monthWeeks(p.from)) (w.nonNulls.first, w.nonNulls.last)];
      return ([for (final (a, b) in weeks) Period(p.kind, a, b)], [for (final (a, _) in weeks) '${fromDateKey(a).day}']);
    case PeriodKind.year:
      final months = [for (var i = 0; i < 12; i++) Period.of(PeriodKind.month, addMonths(p.from, i))];
      return (months, [for (final m in l10n.format.monthsShort) m.substring(0, 1).toUpperCase()]);
  }
}

/// El mapa del cuerpo y las partes con más series.
class MuscleFigure extends ConsumerWidget {
  const MuscleFigure({super.key, required this.sets, this.height = 200, this.top = 3, this.perWeek = false});

  final MuscleSets sets;
  final double height;
  final int top;
  final bool perWeek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final parts = [for (final g in muscleGroups) if (sets.part(g.id) > 0) g]..sort((a, b) => sets.part(b.id).compareTo(sets.part(a.id)));
    return Column(mainAxisSize: MainAxisSize.min, children: [
      BodyMapPair(figure: ref.watch(bodyFigureProvider), colors: shareColors(c, sets), height: height),
      const SizedBox(height: 16),
      for (final g in parts.take(top))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Expanded(child: Text(g.label, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.fgStrong))),
            Text(l10n.muscles.sets(_n(sets.part(g.id), 1)), style: TextStyle(fontSize: 15, color: c.fg, fontFeatures: tabular)),
          ]),
        ),
    ]);
  }
}

class _Muscles extends ConsumerWidget {
  const _Muscles(this.period);

  final Period period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(progressDataProvider);
    return data == null ? const SizedBox.shrink() : MuscleFigure(sets: data.muscles(period));
  }
}

class _Records extends ConsumerWidget {
  const _Records(this.period, {required this.before});

  final Period period;
  final bool before;

  static const _max = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final records = ref.watch(periodRecordsProvider(period));
    final nameOf = ref.watch(strengthDataProvider).value?.nameOf;
    String name(String id, String saved) => nameOf?.call(id, saved) ?? saved;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final r in records.take(_max))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.emoji_events, size: 20, color: c.warning),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(recordName(r, name), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, height: 1.25, color: c.fg)),
                Text(markText(r, r.mark), style: TextStyle(fontSize: 21, height: 1.25, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong, fontFeatures: tabular)),
                if (before) Text(l10n.progress.before(markText(r, r.before)), style: TextStyle(fontSize: 13, color: c.muted, fontFeatures: tabular)),
              ]),
            ),
          ]),
        ),
      if (records.length > _max) Text(l10n.progress.more(records.length - _max), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.muted)),
    ]);
  }
}

/// Las formas de las últimas rutas, sin mapa ni lugar.
class _Cardio extends ConsumerWidget {
  const _Cardio(this.period, {required this.routes, required this.ends});

  final Period period;
  final bool routes;
  final bool ends;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.progress;
    final s = ref.watch(periodStatsProvider(period));
    if (s == null) return const SizedBox.shrink();
    final shapes = [
      if (routes)
        for (final a in ref.watch(cardioActivitiesProvider).value ?? const <CardioActivity>[])
          if (period.contains(a.date) && a.preview.isNotEmpty) routeShape([decodePolyline(a.preview)], ends: ends),
    ].where((r) => r.isNotEmpty).toList();
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _Big(s.km > 0 ? '${_n(s.km, 1)} km' : formatDuration(s.cardioMinutes), t.outings(s.outings)),
      const SizedBox(height: 14),
      _Facts([
        if (s.km > 0) (formatDuration(s.cardioMinutes), t.metric(ProgressMetric.minutes).toLowerCase()),
        if (s.climbM >= 50) ('${_n(s.climbM)} m', t.climb),
      ]),
      if (shapes.isNotEmpty) ...[
        const SizedBox(height: 18),
        Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 12, children: [
          for (final r in shapes.take(6)) SizedBox(width: 84, height: 84, child: ExcludeSemantics(child: CustomPaint(painter: RoutePainter(r, color: c.primary, strokeWidth: 2.6, ends: ends)))),
        ]),
      ],
    ]);
  }
}

/// El dibujo de una ruta; sin los extremos salvo que se pidan.
List<List<LatLng>> routeShape(List<List<LatLng>> segments, {required bool ends}) => ends ? segments : trimEnds(segments);

class _Food extends ConsumerWidget {
  const _Food(this.period, {required this.kcal});

  final Period period;
  final bool kcal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.progress;
    final s = ref.watch(periodStatsProvider(period)), data = ref.watch(progressDataProvider);
    if (s == null || data == null) return const SizedBox.shrink();
    final total = math.min(period.days, daysBetween(period.from, ref.watch(todayProvider)) + 1);
    final (parts, names) = periodParts(period);
    final days = {for (final d in data.days) if (d.entries > 0) d.date};
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _Big('${s.loggedDays}', t.loggedOf(total)),
      const SizedBox(height: 20),
      if (period.kind == PeriodKind.year)
        WeekBars(values: [for (final p in parts) days.where(p.contains).length.toDouble()], names: names, height: 96, highlightLast: false, color: c.kcal, label: '${s.loggedDays} ${t.loggedOf(total)}')
      else
        DayGrid(weeks: period.kind == PeriodKind.week ? [[for (var i = 0; i < 7; i++) addDays(period.from, i)]] : monthWeeks(period.from), marked: days, color: c.kcal, cell: 30),
      if (kcal && shown.kcal && s.avgKcal != null) ...[
        const SizedBox(height: 20),
        _Facts([('${_n(jsRound(s.avgKcal! / 10) * 10)} kcal', t.averageKcal.toLowerCase())]),
      ],
    ]);
  }
}

class _Body extends ConsumerWidget {
  const _Body(this.period, {required this.numbers});

  final Period period;
  final bool numbers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.progress;
    final s = ref.watch(periodStatsProvider(period)), data = ref.watch(progressDataProvider);
    final change = s?.weightChange;
    if (s == null || data == null || change == null) return const SizedBox.shrink();
    final same = change.abs() < 0.1;
    final words = same ? t.bodySame : (change > 0 ? t.bodyUp : t.bodyDown);
    final points = [for (final w in data.weights) if (w.date.compareTo(addDays(period.from, -7)) >= 0 && w.date.compareTo(period.to) <= 0) w.trend];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (numbers && shown.weight)
        _Big('${change > 0 ? '+' : (same ? '' : '−')}${_n(change.abs(), 1)} kg', words)
      else
        Text(words, textAlign: TextAlign.center, style: TextStyle(fontSize: 24, height: 1.25, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: c.fgStrong)),
      const SizedBox(height: 26),
      if (points.length > 1) SparkLine(points, height: 120, color: c.protein),
    ]);
  }
}

class _Medals extends ConsumerWidget {
  const _Medals(this.period);

  final Period period;

  static const _max = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final all = ref.watch(progressDataProvider)?.medalsIn(period) ?? const <Medal>[];
    // De cada familia, la más alta que se ganó.
    final medals = {for (final m in all) m.family: m}.values.toList().reversed.toList();
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 16, children: [
        for (final m in medals.take(_max))
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(94),
            child: Column(children: [
              MedalIcon(m, size: 82),
              const SizedBox(height: 6),
              Text(m.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, height: 1.2, fontWeight: FontWeight.w500, color: c.fgStrong)),
            ]),
          ),
      ]),
      if (medals.length > _max) ...[const SizedBox(height: 12), Text(l10n.progress.more(medals.length - _max), style: TextStyle(fontSize: 14, color: c.muted))],
    ]);
  }
}

class _Constancy extends ConsumerWidget {
  const _Constancy(this.period);

  final Period period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.progress;
    final data = ref.watch(progressDataProvider), s = ref.watch(periodStatsProvider(period));
    if (data == null || s == null) return const SizedBox.shrink();
    final trained = {for (final w in data.workouts) w.date, for (final a in data.cardio) a.date};
    final year = period.kind == PeriodKind.year;
    // El año va en dos mitades: de corrido, cada día sería un punto ilegible.
    final weeks = year
        ? [for (var d = weekStart(period.from); d.compareTo(period.to) <= 0; d = addDays(d, 7)) [for (var i = 0; i < 7; i++) if (addDays(d, i) case final x) period.contains(x) ? x : null]]
        : monthWeeks(period.from);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _Big('${s.trainedDays}', t.metric(ProgressMetric.trainedDays).toLowerCase()),
      const SizedBox(height: 20),
      if (year)
        for (final (i, half) in [weeks.sublist(0, weeks.length ~/ 2), weeks.sublist(weeks.length ~/ 2)].indexed) ...[
          if (i > 0) const SizedBox(height: 10),
          DayGrid(weeks: half, marked: trained, color: c.primary, cell: 10, gap: 1.6, columns: true),
        ]
      else
        DayGrid(weeks: weeks, marked: trained, color: c.primary, cell: 30),
      const SizedBox(height: 18),
      Text(t.activeWeeks(s.activeWeeks), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.35, color: c.fg)),
    ]);
  }
}

/// Un cuadro por día; lleno si está en `marked`. Con `columns`, cada semana es una columna.
class DayGrid extends StatelessWidget {
  const DayGrid({super.key, required this.weeks, required this.marked, required this.color, required this.cell, this.gap = 5, this.columns = false});

  final List<List<String?>> weeks;
  final Set<String> marked;
  final Color color;
  final double cell;
  final double gap;
  final bool columns;

  @override
  Widget build(BuildContext context) {
    final step = cell + gap;
    final size = columns ? Size(step * weeks.length - gap, step * 7 - gap) : Size(step * 7 - gap, step * weeks.length - gap);
    return ExcludeSemantics(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: CustomPaint(size: size, painter: _DayGridPainter(weeks, marked, color, context.colors.fg.withValues(alpha: 0.16), cell, gap, columns)),
      ),
    );
  }
}

class _DayGridPainter extends CustomPainter {
  _DayGridPainter(this.weeks, this.marked, this.color, this.empty, this.cell, this.gap, this.columns);

  final List<List<String?>> weeks;
  final Set<String> marked;
  final Color color;
  final Color empty;
  final double cell;
  final double gap;
  final bool columns;

  @override
  void paint(Canvas canvas, Size size) {
    final on = Paint()..color = color, off = Paint()..color = empty;
    final radius = Radius.circular(cell * 0.28);
    for (final (w, week) in weeks.indexed) {
      for (final (d, date) in week.indexed) {
        if (date == null) continue;
        final at = Offset((columns ? w : d) * (cell + gap), (columns ? d : w) * (cell + gap));
        canvas.drawRRect(RRect.fromRectAndRadius(at & Size.square(cell), radius), marked.contains(date) ? on : off);
      }
    }
  }

  @override
  bool shouldRepaint(_DayGridPainter old) => old.weeks != weeks || old.marked != marked || old.color != color || old.empty != empty;
}

class _Versus extends ConsumerWidget {
  const _Versus(this.period);

  final Period period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.progress;
    final today = ref.watch(todayProvider);
    final other = period.comparable(today);
    final now = ref.watch(periodStatsProvider(period)), before = ref.watch(periodStatsProvider(other));
    if (now == null || before == null) return const SizedBox.shrink();
    final rows = [
      for (final m in const [ProgressMetric.sessions, ProgressMetric.minutes, ProgressMetric.sets, ProgressMetric.km, ProgressMetric.loggedDays])
        if ((m.of(now) ?? 0) > 0 || (m.of(before) ?? 0) > 0) m,
    ];
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(period.closed(today) ? t.versusWith(t.periodName(other)) : t.versusPartial, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.35, color: c.muted)),
      const SizedBox(height: 16),
      for (final m in rows)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.metric(m), style: TextStyle(fontSize: 13.5, color: c.fg)),
                Text(metricValue(m, m.of(now)), style: TextStyle(fontSize: 21, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong, fontFeatures: tabular)),
              ]),
            ),
            Text(
              switch (percentChange(m.of(now), m.of(before))) { null => t.noBefore, 0 => t.noChange, final p => t.change(p) },
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fg, fontFeatures: tabular),
            ),
          ]),
        ),
    ]);
  }
}

/// El valor de una medida con su unidad.
String metricValue(ProgressMetric m, double? v) => v == null
    ? '–'
    : switch (m) {
        ProgressMetric.minutes => formatDuration(v.round()),
        ProgressMetric.volume => _volume(v),
        ProgressMetric.km => '${_n(v, 1)} km',
        ProgressMetric.climb => '${_n(v)} m',
        ProgressMetric.kcal => '${_n(jsRound(v / 10) * 10)} kcal',
        ProgressMetric.weight => '${_n(v, 1)} kg',
        _ => _n(v),
      };

class _Next extends ConsumerWidget {
  const _Next(this.period);

  final Period period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.progress;
    final goal = ref.watch(recapGoalProvider(period));
    if (goal == null) return const SizedBox.shrink();
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Otter(switch (goal.kind) { NextGoalKind.part => poseOfPart(goal.part!.id), NextGoalKind.loggedDays => OtterPose.eat, _ => OtterPose.run }, size: 170),
      const SizedBox(height: 20),
      Text(t.goal(goal, goal.part?.label.toLowerCase() ?? ''), textAlign: TextAlign.center, style: TextStyle(fontSize: 25, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: c.fgStrong)),
      const SizedBox(height: 8),
      Text(t.goalWhy(goal), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.4, color: c.fg)),
    ]);
  }
}

/// Una meta posible desde lo que se hizo en el período.
final recapGoalProvider = Provider.autoDispose.family<NextGoal?, Period>((ref, period) {
  final data = ref.watch(progressDataProvider), s = ref.watch(periodStatsProvider(period));
  if (data == null || s == null) return null;
  final today = ref.watch(todayProvider);
  final weeks = period.until(today).days / 7;
  final planned = ref.watch(planWeekProvider(ref.watch(thisMondayProvider)))?.planned.length;
  return nextGoal(s, data.muscles(period), weeks: weeks, planned: planned);
});

// ---------------------------------------------------------------------------
// Una sesión, una marca, una medalla o el mapa
// ---------------------------------------------------------------------------

/// Una sesión de fuerza.
CardFace workoutFace(Workout w, Set<ShareField> show) => CardFace(
      eyebrow: show.contains(ShareField.date) ? capitalize(longDate(w.date)) : l10n.nav.strength,
      title: w.name,
      tone: FaceTone.pink,
      fields: const {ShareField.date, ShareField.duration, ShareField.volume, ShareField.muscles, ShareField.exercises},
      body: _WorkoutBody(w, show),
    );

class _WorkoutBody extends ConsumerWidget {
  const _WorkoutBody(this.workout, this.show);

  final Workout workout;
  final Set<ShareField> show;

  static const _max = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.progress;
    final w = workout;
    final data = ref.watch(strengthDataProvider).value;
    if (data == null) return const SizedBox.shrink();
    final totals = workoutTotals(w);
    final sets = muscleSets([w], data.exercise);
    final day = Period(PeriodKind.week, w.date, w.date);
    final beaten = {for (final r in ref.watch(periodRecordsProvider(day))) r.exerciseId};
    final exercises = [for (final e in w.exercises) if (e.sets.isNotEmpty) (e, summarizeExercise(w, e))];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _Facts([
        if (show.contains(ShareField.duration)) (formatDuration(totals.durationMin), t.optionDuration.toLowerCase()),
        if (show.contains(ShareField.volume) && totals.volume > 0) (_volume(totals.volume.toDouble()), t.optionVolume.toLowerCase()),
        ('${totals.sets}', t.metric(ProgressMetric.sets).toLowerCase()),
      ]),
      if (show.contains(ShareField.muscles) && !sets.isEmpty) ...[
        const SizedBox(height: 20),
        BodyMapPair(figure: ref.watch(bodyFigureProvider), colors: shareColors(c, sets), height: show.contains(ShareField.exercises) ? 170 : 230),
      ],
      if (show.contains(ShareField.exercises)) ...[
        const SizedBox(height: 18),
        for (final (e, s) in exercises.take(_max))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              if (beaten.contains(e.exerciseId)) ...[Icon(Icons.emoji_events, size: 15, color: c.warning), const SizedBox(width: 6)],
              Expanded(child: Text(data.nameOf(e.exerciseId, e.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: c.fg))),
              const SizedBox(width: 10),
              Text(formatStrengthSet(s.best, unit: e.unit, mode: e.mode), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong, fontFeatures: tabular)),
            ]),
          ),
        if (exercises.length > _max) Padding(padding: const EdgeInsets.only(top: 4), child: Text(t.more(exercises.length - _max), style: TextStyle(fontSize: 13, color: c.muted))),
      ],
    ]);
  }
}

/// Una ruta: su dibujo sin mapa y sus datos.
CardFace routeFace(CardioActivity a, List<List<LatLng>> segments, Set<ShareField> show) => CardFace(
      eyebrow: show.contains(ShareField.date) ? '${a.sportLabel} · ${capitalize(longDate(a.date))}' : a.sportLabel,
      title: a.title,
      tone: FaceTone.blue,
      fields: {ShareField.date, if (segments.isNotEmpty) ...{ShareField.route, ShareField.ends}},
      body: _RouteBody(a, show.contains(ShareField.route) ? routeShape(segments, ends: show.contains(ShareField.ends)) : const [], ends: show.contains(ShareField.ends)),
    );

class _RouteBody extends StatelessWidget {
  const _RouteBody(this.activity, this.segments, {required this.ends});

  final CardioActivity activity;
  final List<List<LatLng>> segments;
  final bool ends;

  @override
  Widget build(BuildContext context) {
    final metrics = headlineMetrics(activity.discipline, activity.stats);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (segments.isNotEmpty) ...[
        SizedBox(width: 280, height: 250, child: ExcludeSemantics(child: CustomPaint(painter: RoutePainter(segments, color: context.colors.primary, strokeWidth: 5, ends: ends)))),
        const SizedBox(height: 20),
      ],
      _Facts([for (final m in metrics) (m.value, m.label.toLowerCase())]),
    ]);
  }
}

/// Una marca de un ejercicio o de una distancia.
CardFace recordFace(PeriodRecord r, String name, Set<ShareField> show) => CardFace(
      eyebrow: show.contains(ShareField.date) ? capitalize(longDate(r.mark.date)) : l10n.progress.record,
      title: l10n.progress.record,
      tone: FaceTone.yellow,
      fields: {ShareField.date, if (r.before.value > 0 || r.before.kg > 0) ShareField.before},
      body: _RecordBody(r, name, before: show.contains(ShareField.before) && (r.before.value > 0 || r.before.kg > 0)),
    );

class _RecordBody extends StatelessWidget {
  const _RecordBody(this.record, this.name, {required this.before});

  final PeriodRecord record;
  final String name;
  final bool before;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Otter(record.discipline == null ? OtterPose.deadlift : OtterPose.run, size: 170),
      const SizedBox(height: 18),
      Text(name, textAlign: TextAlign.center, style: TextStyle(fontSize: 18, height: 1.25, fontWeight: FontWeight.w600, color: c.fg)),
      const SizedBox(height: 4),
      _Big(markText(record, record.mark), before ? l10n.progress.before(markText(record, record.before)) : ''),
    ]);
  }
}

CardFace medalFace(Medal m, Set<ShareField> show) => CardFace(
      eyebrow: show.contains(ShareField.date) && m.date != null ? capitalize(longDate(m.date!)) : l10n.awards.group(m.kind.group),
      title: m.title,
      tone: FaceTone.yellow,
      fields: const {ShareField.date},
      body: Builder(
        builder: (context) => Column(mainAxisSize: MainAxisSize.min, children: [
          MedalIcon(m, size: 230),
          const SizedBox(height: 20),
          Text(m.description, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, height: 1.4, color: context.colors.fg)),
        ]),
      ),
    );

/// El mapa del cuerpo de los últimos días.
CardFace musclesFace(MuscleSets sets, MusclePeriod period) => CardFace(
      eyebrow: l10n.muscles.period(period),
      title: l10n.progress.muscles,
      tone: FaceTone.green,
      body: MuscleFigure(sets: sets, height: 260, top: 4),
    );
