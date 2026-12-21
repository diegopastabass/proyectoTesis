/// Línea de tendencia de una serie en el tiempo (lógica pura, sin Flutter).
///
/// Recta de mínimos cuadrados sobre (día, valor): resume hacia dónde va la serie
/// sin que un registro aislado (un mal día, una descarga) cambie la lectura, que
/// es lo que pasa al mirar solo el primero y el último.
library;

class LinearTrend {
  const LinearTrend({required this.slope, required this.intercept, required this.fromDay, required this.toDay});

  /// Cambio por día.
  final double slope;
  final double intercept;

  /// Primer y último día de la serie (índices de día).
  final double fromDay;
  final double toDay;

  double at(double day) => intercept + slope * day;

  /// Días que cubre la serie.
  double get spanDays => toDay - fromDay;
}

/// Tendencia de los puntos (día, valor). null si hay menos de `minPoints` o
/// todos caen el mismo día (no hay recta que trazar).
LinearTrend? linearTrend(List<(double, double)> points, {int minPoints = 3}) {
  if (points.length < minPoints) return null;
  final n = points.length;
  final mx = points.fold<double>(0, (s, p) => s + p.$1) / n;
  final my = points.fold<double>(0, (s, p) => s + p.$2) / n;
  var sxy = 0.0;
  var sxx = 0.0;
  for (final (x, y) in points) {
    sxy += (x - mx) * (y - my);
    sxx += (x - mx) * (x - mx);
  }
  if (sxx == 0) return null;
  final slope = sxy / sxx;
  final xs = points.map((p) => p.$1);
  return LinearTrend(
    slope: slope,
    intercept: my - slope * mx,
    fromDay: xs.reduce((a, b) => a < b ? a : b),
    toDay: xs.reduce((a, b) => a > b ? a : b),
  );
}
