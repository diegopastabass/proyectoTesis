/// Ruta coloreada por ritmo o por altura (R26.10).
library;

import 'dart:math' as math;

import 'activity.dart';
import 'geo.dart';
import 'track.dart';

enum RouteMetric { plain, pace, altitude }

/// Niveles de color.
const colorLevels = 5;

/// Un tramo de la ruta con el mismo color.
class ColorRun {
  const ColorRun(this.level, this.points);

  /// 0 (más lento o más bajo) a [colorLevels] − 1.
  final int level;
  final List<LatLng> points;
}

class ColoredRoute {
  const ColoredRoute({required this.runs, required this.low, required this.high});

  final List<ColorRun> runs;

  /// Extremos de la escala: m/s o metros de altura.
  final double low;
  final double high;
}

/// Metros a cada lado con que se suaviza la velocidad: punto a punto, el GPS salta demasiado.
const _halfWindowM = 60.0;

List<double?> _speeds(List<TrackPoint> seg) {
  final dist = <double>[0];
  for (var i = 1; i < seg.length; i++) {
    dist.add(dist.last + haversine(seg[i - 1].lat, seg[i - 1].lng, seg[i].lat, seg[i].lng));
  }
  final out = <double?>[];
  var from = 0, to = 0;
  for (var i = 0; i < seg.length; i++) {
    while (dist[i] - dist[from] > _halfWindowM) {
      from++;
    }
    while (to < seg.length - 1 && dist[to] - dist[i] < _halfWindowM) {
      to++;
    }
    final seconds = (seg[to].t - seg[from].t) / 1000;
    out.add(seconds <= 0 ? null : (dist[to] - dist[from]) / seconds);
  }
  return out;
}

List<double?> _altitudes(List<TrackPoint> seg) => [
      for (var i = 0; i < seg.length; i++)
        () {
          final near = [for (final p in seg.sublist(math.max(0, i - 2), math.min(seg.length, i + 3))) ?p.alt];
          return near.isEmpty ? null : near.reduce((a, b) => a + b) / near.length;
        }(),
    ];

/// Tramos de color; null si no hay datos o la ruta es pareja y no hay nada que mostrar.
ColoredRoute? colorRoute(CardioTrack track, RouteMetric metric) {
  if (metric == RouteMetric.plain) return null;
  final values = [for (final seg in track.segments) metric == RouteMetric.pace ? _speeds(seg) : _altitudes(seg)];
  final sorted = [for (final v in values) for (final x in v) ?x]..sort();
  if (sorted.length < 10) return null;
  // Entre el 5 % y el 95 %: un punto malo no se lleva toda la escala.
  final low = sorted[(sorted.length * 0.05).floor()], high = sorted[(sorted.length * 0.95).ceil() - 1];
  if (high - low < (metric == RouteMetric.pace ? 0.15 : 5)) return null;

  int level(double? v) => v == null ? 0 : (((v - low) / (high - low)) * colorLevels).floor().clamp(0, colorLevels - 1);

  final runs = <ColorRun>[];
  for (final (s, seg) in track.segments.indexed) {
    if (seg.length < 2) continue;
    var start = 0;
    var current = level(values[s].first);
    for (var i = 1; i < seg.length; i++) {
      final l = level(values[s][i]);
      if (l == current && i < seg.length - 1) continue;
      // Cada tramo termina donde empieza el siguiente: sin huecos en la línea.
      runs.add(ColorRun(current, [for (final p in seg.sublist(start, i + 1)) p.latLng]));
      start = i;
      current = l;
    }
  }
  return ColoredRoute(runs: runs, low: low, high: high);
}

/// Punto de la ruta en un momento dado (para ubicar una foto). null sin ruta.
LatLng? positionAt(CardioTrack track, int t) {
  TrackPoint? before;
  for (final p in track.points) {
    if (p.t >= t) {
      if (before == null || p.t == before.t) return p.latLng;
      final f = (t - before.t) / (p.t - before.t);
      return LatLng(before.lat + (p.lat - before.lat) * f, before.lng + (p.lng - before.lng) * f);
    }
    before = p;
  }
  return before?.latLng;
}

/// Momento (ms) en que se llevaba una parte de la distancia (0 a 1): el control que ubica una foto.
int timeAtShare(CardioTrack track, double share) {
  final points = track.points.toList();
  if (points.isEmpty) return 0;
  final dist = <double>[0];
  for (final seg in track.segments.where((s) => s.isNotEmpty)) {
    for (var i = 1; i < seg.length; i++) {
      dist.add(dist.last + haversine(seg[i - 1].lat, seg[i - 1].lng, seg[i].lat, seg[i].lng));
    }
    if (dist.length < points.length) dist.add(dist.last);
  }
  final goal = dist.last * share.clamp(0.0, 1.0);
  for (var i = 0; i < points.length; i++) {
    if (dist[i] >= goal) return points[i].t;
  }
  return points.last.t;
}
