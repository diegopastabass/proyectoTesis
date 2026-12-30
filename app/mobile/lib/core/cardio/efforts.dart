/// Mejores tiempos en distancias conocidas (R26.8): el kilómetro, los 5 o los 10 más rápidos
/// dentro de cualquier ruta, aunque la ruta sea más larga.
///
/// El tiempo es el del reloj entre los dos puntos, con pausas incluidas: detener la grabación
/// no mejora una marca.
library;

import 'dart:math' as math;

import 'activity.dart';
import 'geo.dart';

/// Distancias (m) que se buscan en cada disciplina. En trekking el tiempo dice poco: depende
/// del cerro.
const effortDistances = {
  Discipline.running: [1000, 5000, 10000, 21097, 42195],
  Discipline.cycling: [10000, 20000, 40000, 100000],
};

/// Más rápido que esto (m/s, promedio) es un error del GPS: en carrera, el récord mundial de
/// 1 km va a 7,6.
const _maxAverage = {Discipline.running: 7.6, Discipline.cycling: 18.0};

/// Segundos del tramo más rápido de `meters` metros; null si la ruta es más corta.
int? bestEffort(CardioTrack track, int meters, {double maxSpeedMs = double.infinity}) {
  final dist = <double>[];
  final time = <int>[];
  var total = 0.0;
  for (final seg in track.segments) {
    for (var i = 0; i < seg.length; i++) {
      // Entre un tramo y otro (una pausa) corre el tiempo, pero no la distancia.
      if (i > 0) total += haversine(seg[i - 1].lat, seg[i - 1].lng, seg[i].lat, seg[i].lng);
      dist.add(total);
      time.add(seg[i].t);
    }
  }
  if (total < meters) return null;
  double? best;
  var from = 0;
  for (var to = 1; to < dist.length; to++) {
    if (dist[to] - dist[from] < meters) continue;
    // Se avanza hasta el último punto que todavía deja la distancia completa.
    while (from + 1 < to && dist[to] - dist[from + 1] >= meters) {
      from++;
    }
    // El inicio exacto cae entre dos puntos.
    final gap = dist[from + 1] - dist[from];
    final over = dist[to] - dist[from] - meters;
    final start = time[from] + (gap <= 0 ? 0 : (time[from + 1] - time[from]) * math.min(1, over / gap));
    final seconds = (time[to] - start) / 1000;
    if (seconds <= 0 || meters / seconds > maxSpeedMs) continue;
    if (best == null || seconds < best) best = seconds;
  }
  return best?.round();
}

/// Mejores tiempos de una ruta, por distancia en metros.
Map<int, int> bestEfforts(Discipline d, CardioTrack track) => {
      for (final m in effortDistances[d] ?? const <int>[]) m: ?bestEffort(track, m, maxSpeedMs: _maxAverage[d]!),
    };

/// La mejor marca en una distancia y la actividad en que se hizo.
class EffortMark {
  const EffortMark({required this.meters, required this.seconds, required this.date, required this.activityId});

  final int meters;
  final int seconds;
  final String date;
  final String activityId;
}

/// Mejores marcas de una disciplina, de la distancia más corta a la más larga.
List<EffortMark> effortRecords(Discipline d, Iterable<CardioActivity> activities) => [
      for (final m in effortDistances[d] ?? const <int>[])
        if ([for (final a in activities) if (a.discipline == d && a.efforts?[m] != null) a] case final list when list.isNotEmpty)
          () {
            final a = list.reduce((x, y) => y.efforts![m]! < x.efforts![m]! ? y : x);
            return EffortMark(meters: m, seconds: a.efforts![m]!, date: a.date, activityId: a.id);
          }(),
    ];

/// Marcas que `a` mejoró al guardarse, con lo que había antes.
List<({int meters, int seconds, int? before})> brokenEfforts(CardioActivity a, Iterable<CardioActivity> others) {
  final before = {for (final m in effortRecords(a.discipline, others.where((o) => o.id != a.id && o.startedAt < a.startedAt))) m.meters: m.seconds};
  return [
    for (final MapEntry(key: m, value: s) in (a.efforts ?? const <int, int>{}).entries)
      if (before[m] == null || s < before[m]!) (meters: m, seconds: s, before: before[m]),
  ];
}
