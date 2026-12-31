/// Cómo se mueven juntos el entrenamiento, la comida y el peso, semana a semana (R27.6).
///
/// Solo se dice algo cuando hay semanas suficientes y la coincidencia es difícil de explicar por
/// azar. Aun así es una coincidencia en los datos de una persona, no una causa.
library;

import 'dart:math' as math;

import '../body/trend.dart';
import '../common/date.dart';
import '../strength/calendar.dart' show weekStart;
import 'period.dart';
import 'summary.dart';

class WeekPoint {
  const WeekPoint({required this.monday, required this.load, this.kcal, this.weightChange, this.weight});

  final String monday;
  final double load;

  /// Promedio de los días anotados; null si son pocos.
  final double? kcal;

  /// Tendencia del peso al terminar la semana y cuánto cambió en ella.
  final double? weight;
  final double? weightChange;
}

/// Las últimas semanas completas, de la más antigua a la más reciente, desde que hay datos.
List<WeekPoint> weekPoints(ProgressData data, String today, {int weeks = 12}) {
  final first = data.first;
  if (first == null) return const [];
  final monday = weekStart(today);
  final out = <WeekPoint>[];
  for (var i = weeks; i >= 1; i--) {
    final start = addDays(monday, -7 * i);
    if (start.compareTo(weekStart(first)) < 0) continue;
    final s = PeriodStats.of(Period.of(PeriodKind.week, start), data);
    out.add(WeekPoint(
      monday: start,
      load: s.load,
      kcal: s.loggedDays < 4 ? null : s.avgKcal,
      weight: trendOn(data.weights, addDays(start, 6)),
      weightChange: s.weight == null ? null : s.weightChange,
    ));
  }
  return out;
}

enum RelationKind { loadFood, foodWeight }

class Relation {
  const Relation({required this.kind, required this.weeks, required this.r});

  final RelationKind kind;

  /// Semanas con los dos datos.
  final int weeks;

  /// Correlación de Spearman (−1 a 1); null con menos de seis semanas.
  final double? r;

  /// Se mueven juntas más de lo que se esperaría por azar (p < 0,05, dos colas).
  bool get clear => r != null && r!.abs() >= (_critical[weeks] ?? 0.587);

  bool get positive => (r ?? 0) > 0;
}

/// Semanas desde las que se mira una relación.
const minRelationWeeks = 6;

/// Valores críticos de Spearman para p < 0,05 (dos colas) según las semanas.
const _critical = {6: 0.886, 7: 0.786, 8: 0.738, 9: 0.700, 10: 0.648, 11: 0.618, 12: 0.587};

List<Relation> relations(List<WeekPoint> weeks) {
  Relation of(RelationKind kind, double? Function(WeekPoint w) x, double? Function(WeekPoint w) y) {
    final pairs = [
      for (final w in weeks)
        if ((x(w), y(w)) case (final a?, final b?)) (a, b),
    ];
    return Relation(kind: kind, weeks: pairs.length, r: pairs.length < minRelationWeeks ? null : spearman([for (final p in pairs) p.$1], [for (final p in pairs) p.$2]));
  }

  return [
    of(RelationKind.loadFood, (w) => w.load, (w) => w.kcal),
    of(RelationKind.foodWeight, (w) => w.kcal, (w) => w.weightChange),
  ];
}

/// Correlación entre los puestos de dos listas; null si alguna no varía.
double? spearman(List<double> a, List<double> b) {
  final x = _ranks(a), y = _ranks(b);
  final n = x.length;
  if (n < 2) return null;
  final mean = (n + 1) / 2;
  var xy = 0.0, xx = 0.0, yy = 0.0;
  for (var i = 0; i < n; i++) {
    xy += (x[i] - mean) * (y[i] - mean);
    xx += (x[i] - mean) * (x[i] - mean);
    yy += (y[i] - mean) * (y[i] - mean);
  }
  return xx == 0 || yy == 0 ? null : xy / math.sqrt(xx * yy);
}

/// Puesto de cada valor; los empates comparten el promedio.
List<double> _ranks(List<double> values) {
  final order = [for (var i = 0; i < values.length; i++) i]..sort((a, b) => values[a].compareTo(values[b]));
  final out = List.filled(values.length, 0.0);
  for (var i = 0; i < order.length;) {
    var j = i;
    while (j + 1 < order.length && values[order[j + 1]] == values[order[i]]) {
      j++;
    }
    for (var k = i; k <= j; k++) {
      out[order[k]] = (i + j) / 2 + 1;
    }
    i = j + 1;
  }
  return out;
}
