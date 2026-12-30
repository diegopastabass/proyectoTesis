/// Tendencia del peso (R25.1). El peso de un día sube y baja por agua, sal o comida: la
/// tendencia es un promedio que da más valor a lo reciente y muestra hacia dónde va de verdad.
///
/// Es un promedio móvil exponencial con 10 % de peso por día. Si pasan varios días entre
/// registros, el nuevo cuenta más, como si se hubiera repetido cada uno de esos días.
library;

import 'dart:math' as math;

import '../common/date.dart';
import 'progress.dart';

/// Cuánto cuenta el peso de un día en la tendencia.
const weightSmoothing = 0.1;

/// Los registros de estos primeros días se promedian para partir: un primer peso raro no
/// debe torcer la línea durante semanas.
const _startDays = 7;

class WeightTrendPoint {
  const WeightTrendPoint({required this.date, required this.kg, required this.trend});

  final String date;

  /// Lo que marcó la balanza.
  final double kg;

  /// Lo que se pesa de verdad, sin el sube y baja de cada día.
  final double trend;
}

/// La tendencia en cada registro, del más antiguo al más reciente.
List<WeightTrendPoint> smoothWeights(Iterable<WeightEntry> entries) {
  final sorted = sortByDate(entries);
  if (sorted.isEmpty) return const [];
  final first = [for (final e in sorted) if (daysBetween(sorted.first.date, e.date) < _startDays) e.kg];
  var trend = first.reduce((a, b) => a + b) / first.length;
  final out = <WeightTrendPoint>[];
  for (final (i, e) in sorted.indexed) {
    final gap = i == 0 ? 1 : math.max(1, daysBetween(sorted[i - 1].date, e.date));
    trend += (1 - math.pow(1 - weightSmoothing, gap)) * (e.kg - trend);
    out.add(WeightTrendPoint(date: e.date, kg: e.kg, trend: trend));
  }
  return out;
}

/// La tendencia que había en `date`: la del último registro hasta ese día. null si no había.
double? trendOn(List<WeightTrendPoint> points, String date) => points.where((p) => p.date.compareTo(date) <= 0).lastOrNull?.trend;
