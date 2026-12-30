/// Análisis de una ruta guardada: el mapa en color y los parciales (R26.10), las vueltas (R26.2)
/// y los mejores tiempos (R26.8).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/cardio_providers.dart';
import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../core/cardio/efforts.dart';
import '../../core/cardio/route_color.dart';
import '../../core/cardio/track.dart' as tr show Split;
import '../../core/common/numbers.dart';
import '../../data/local/route_photos.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';
import 'cardio_widgets.dart';
import 'route_photos.dart';

/// "5:12 /km" o "24,3 km/h".
String _rate(Discipline d, double meters, num seconds) =>
    d == Discipline.cycling ? formatSpeed(seconds > 0 ? meters / seconds : 0) : formatPace(meters > 0 ? seconds / meters * 1000 : 0);

/// Mapa de la ruta con su color a elección y las fotos en su lugar.
class RouteMapCard extends ConsumerStatefulWidget {
  const RouteMapCard({super.key, required this.activity, required this.track});

  final CardioActivity activity;
  final CardioTrack track;

  @override
  ConsumerState<RouteMapCard> createState() => _RouteMapCardState();
}

class _RouteMapCardState extends ConsumerState<RouteMapCard> {
  RouteMetric _metric = RouteMetric.plain;

  // Se calcula una vez por medida: recorre la ruta completa.
  final _routes = <RouteMetric, ColoredRoute?>{};

  @override
  void didUpdateWidget(RouteMapCard old) {
    super.didUpdateWidget(old);
    if (old.track != widget.track) _routes.clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.route;
    final a = widget.activity;
    final track = widget.track;
    final bike = a.discipline == Discipline.cycling;
    final colored = _routes.putIfAbsent(_metric, () => colorRoute(track, _metric));
    final photos = ref.watch(routePhotosProvider(a.id)).value ?? const <RoutePhoto>[];
    final altitude = _metric == RouteMetric.altitude;
    String end(double v) => altitude ? formatMeters(v) : (bike ? formatSpeed(v) : formatPace(1000 / v));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RouteMap(
        segments: [for (final s in track.segments) [for (final p in s) p.latLng]],
        colored: colored,
        photos: [
          for (final (i, p) in photos.indexed)
            if (positionAt(track, a.startedAt + p.atS * 1000) case final at?)
              (at: at, image: p.image, label: t.photoAt(formatKm(kmAt(track, a.startedAt + p.atS * 1000) * 1000)), onTap: () => openRoutePhoto(context, a, track, photos, i)),
        ],
      ),
      const SizedBox(height: 10),
      Semantics(
        container: true,
        label: t.colorBy,
        child: AppSegmented<RouteMetric>(
          value: _metric,
          segments: {RouteMetric.plain: Text(t.plain), RouteMetric.pace: Text(bike ? t.bySpeed : t.byPace), RouteMetric.altitude: Text(t.byAltitude)},
          onChanged: (m) => setState(() => _metric = m),
        ),
      ),
      if (_metric != RouteMetric.plain) ...[
        const SizedBox(height: 10),
        if (colored == null)
          Text(t.evenRoute, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: c.muted))
        else
          Semantics(
            label: '${end(colored.low)} – ${end(colored.high)}',
            excludeSemantics: true,
            child: Row(children: [
              Text(end(colored.low), style: TextStyle(fontSize: 12.5, color: c.muted, fontFeatures: tabular)),
              const SizedBox(width: 8),
              Expanded(
                child: Row(children: [
                  for (final (i, color) in routeRamp.indexed)
                    Expanded(
                      child: Container(
                        height: 8,
                        margin: EdgeInsets.only(left: i == 0 ? 0 : 2),
                        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.horizontal(left: Radius.circular(i == 0 ? 4 : 0), right: Radius.circular(i == routeRamp.length - 1 ? 4 : 0))),
                      ),
                    ),
                ]),
              ),
              const SizedBox(width: 8),
              Text(end(colored.high), style: TextStyle(fontSize: 12.5, color: c.muted, fontFeatures: tabular)),
            ]),
          ),
      ],
    ]);
  }
}

/// Parciales como barras: más larga es más rápida. Se elige cada cuánto cortar.
class SplitsCard extends StatefulWidget {
  const SplitsCard({super.key, required this.discipline, required this.track, required this.distanceM});

  final Discipline discipline;
  final CardioTrack track;
  final double distanceM;

  @override
  State<SplitsCard> createState() => _SplitsCardState();
}

class _SplitsCardState extends State<SplitsCard> {
  double _every = 1000;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.route;
    // Solo los cortes que dan al menos un parcial completo.
    final options = [for (final m in const [500.0, 1000.0, 5000.0]) if (m <= widget.distanceM || m == 1000) m];
    final splits = splitsOf(widget.track, every: _every);
    if (splits.isEmpty) return const SizedBox.shrink();
    double speed(tr.Split s) => s.movingS > 0 ? s.distanceM / s.movingS : 0;
    final whole = [for (final s in splits) if (s.distanceM >= _every - 0.5) s];
    final top = splits.map(speed).reduce(math.max);
    final fastest = whole.length < 2 ? null : whole.reduce((a, b) => speed(b) > speed(a) ? b : a);
    final slowest = whole.length < 2 ? null : whole.reduce((a, b) => speed(b) < speed(a) ? b : a);
    final scale = MediaQuery.textScalerOf(context);
    Widget rate(tr.Split s, bool best) => _Rate(_rate(widget.discipline, s.distanceM, s.movingS), best: best);
    Widget climb(tr.Split s) => Text(
          '${s.gainM >= 0.5 ? '+' : ''}${formatNumber(jsRound(s.gainM))} m',
          textAlign: TextAlign.end,
          style: TextStyle(fontSize: 12.5, color: c.muted, fontFeatures: tabular),
        );
    return CardList(
      header: CardHeader(t.splitsEvery(t.meters(_every)), icon: Icons.bar_chart),
      children: [
        if (options.length > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: ChoicePills<double>(options: options, selected: _every, label: (m) => t.meters(m), onSelected: (m) => setState(() => _every = m)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
          child: Column(children: [
            for (final s in splits)
              Semantics(
                container: true,
                label: [
                  s.distanceM < _every - 0.5 ? t.meters(s.distanceM) : t.meters(_every * s.index),
                  _rate(widget.discipline, s.distanceM, s.movingS),
                  if (s == fastest) t.fastest else if (s == slowest) t.slowest,
                  '${s.gainM >= 0.5 ? '+' : ''}${formatMeters(s.gainM)}',
                ].join(', '),
                excludeSemantics: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    SizedBox(
                      width: scale.scale(38),
                      child: Text(
                        s.distanceM < _every - 0.5 ? formatNumber(s.distanceM / 1000, maxFractionDigits: 2) : formatNumber(_every * s.index / 1000, maxFractionDigits: 1),
                        style: TextStyle(fontSize: 13, color: c.muted, fontFeatures: tabular),
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) => Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            width: box.maxWidth * (top <= 0 ? 0 : speed(s) / top),
                            height: 14,
                            decoration: BoxDecoration(
                              color: s == fastest ? c.primary : c.primary.withValues(alpha: 0.45),
                              borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Con letra grande el desnivel va bajo el ritmo: al lado no cabe.
                    for (final cells in largeText(context) ? [[rate(s, s == fastest), climb(s)]] : [[rate(s, s == fastest)], [climb(s)]])
                      SizedBox(width: scale.scale(cells.length == 1 && cells.first is! _Rate ? 52 : 74), child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: cells)),
                  ]),
                ),
              ),
          ]),
        ),
      ],
    );
  }
}

class _Rate extends StatelessWidget {
  const _Rate(this.text, {required this.best});

  final String text;
  final bool best;

  @override
  Widget build(BuildContext context) => Text(
        text,
        textAlign: TextAlign.end,
        style: TextStyle(fontSize: 13, fontWeight: best ? FontWeight.w800 : FontWeight.w600, color: context.colors.fgStrong, fontFeatures: tabular),
      );
}

/// Vueltas marcadas o pasos de los intervalos.
class LapsCard extends StatelessWidget {
  const LapsCard({super.key, required this.activity});

  final CardioActivity activity;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.route;
    final laps = activity.laps;
    final counts = <LapKind, int>{};
    return CardList(
      header: CardHeader(t.laps, icon: Icons.outlined_flag),
      children: [
        for (final lap in laps)
          () {
            final n = counts[lap.kind] = (counts[lap.kind] ?? 0) + 1;
            final numbered = lap.kind == LapKind.manual || lap.kind == LapKind.work || lap.kind == LapKind.rest;
            final work = lap.kind == LapKind.work;
            return Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              child: SideBySide(
                Text(numbered ? '${t.lapName(lap.kind)} $n' : t.lapName(lap.kind), style: TextStyle(fontSize: 14, fontWeight: work ? FontWeight.w700 : FontWeight.w500, color: lap.kind == LapKind.rest ? c.muted : c.fgStrong)),
                Text(
                  [
                    formatClockDuration(lap.seconds.toDouble()),
                    if (lap.distanceM >= 20) lap.distanceM < 1000 ? formatMeters(lap.distanceM) : formatKm(lap.distanceM),
                    if (lap.distanceM >= 50) _rate(activity.discipline, lap.distanceM, lap.seconds),
                  ].join('  ·  '),
                  style: TextStyle(fontSize: 13.5, color: lap.kind == LapKind.rest ? c.muted : c.fg, fontFeatures: tabular),
                ),
                gap: 8,
              ),
            );
          }(),
      ],
    );
  }
}

/// Mejores tiempos dentro de la salida; los que hoy siguen siendo la mejor marca se destacan.
class EffortsCard extends ConsumerWidget {
  const EffortsCard({super.key, required this.activity});

  final CardioActivity activity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.route;
    final efforts = activity.efforts ?? const <int, int>{};
    final all = ref.watch(cardioActivitiesProvider).value ?? const <CardioActivity>[];
    final best = {for (final m in effortRecords(activity.discipline, all)) m.meters: m.activityId};
    final before = {for (final b in brokenEfforts(activity, all)) b.meters: b.before};
    return CardList(
      header: CardHeader(t.bestTimes, icon: Icons.emoji_events_outlined),
      children: [
        for (final MapEntry(key: meters, value: seconds) in efforts.entries)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
            child: SideBySide(
              Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(t.effort(meters), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: c.fgStrong)),
                if (best[meters] == activity.id)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.star, size: 15, color: c.primary),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        [t.newBest, if (before[meters] case final b?) t.before(formatClockDuration(b.toDouble()))].join(' · '),
                        style: TextStyle(fontSize: 12.5, color: c.muted),
                      ),
                    ),
                  ]),
              ]),
              Text(
                '${formatClockDuration(seconds.toDouble())}  ·  ${_rate(activity.discipline, meters.toDouble(), seconds)}',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong, fontFeatures: tabular),
              ),
              gap: 8,
            ),
          ),
      ],
    );
  }
}
