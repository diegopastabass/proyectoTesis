/// Medidas corporales (lógica pura): perímetros en cm por fecha. Complementan el
/// peso: al ganar músculo y perder grasa el peso puede no moverse y la cintura sí.
library;

import '../../l10n/l10n.dart';

enum Side { left, right }

enum BodyMeasure {
  waist,
  hip,
  chest,
  neck,
  arm,
  thigh,
  calf;

  String get label => l10n.terms.measure(this);

  /// Cómo medir (para que las medidas sean comparables entre sí).
  String get hint => l10n.terms.measureHint(this);

  /// Tiene izquierda y derecha (R25.4).
  bool get sided => this == arm || this == thigh || this == calf;

  static BodyMeasure? tryParse(Object? v) => BodyMeasure.values.where((m) => m.name == v).firstOrNull;
}

const _suffix = {Side.left: 'Left', Side.right: 'Right'};

/// Medidas de un día (cm). Puede tener solo algunas.
class MeasurementEntry {
  const MeasurementEntry({required this.date, required this.cm, this.sides = const {}});

  factory MeasurementEntry.fromMap(String date, Map<String, dynamic> m) {
    double? read(String key) => switch (m[key]) { final num v when v > 0 => v.toDouble(), _ => null };
    final sides = {
      for (final k in BodyMeasure.values)
        if (k.sided)
          k: {for (final s in Side.values) s: ?read('${k.name}${_suffix[s]}')},
    }..removeWhere((_, v) => v.isEmpty);
    return MeasurementEntry(date: date, cm: {for (final k in BodyMeasure.values) k: ?read(k.name)}, sides: sides);
  }

  /// Con el promedio de los dos lados en `cm`: así una medida con lados se sigue comparando
  /// con las que se anotaron sin ellos.
  factory MeasurementEntry.of(String date, Map<BodyMeasure, double> single, Map<BodyMeasure, Map<Side, double>> sides) => MeasurementEntry(
        date: date,
        cm: {
          ...single,
          for (final MapEntry(key: m, value: v) in sides.entries)
            if (v.isNotEmpty) m: v.values.reduce((a, b) => a + b) / v.length,
        },
        sides: {for (final MapEntry(key: m, value: v) in sides.entries) if (v.isNotEmpty) m: v},
      );

  final String date;

  /// Cada medida; las que tienen dos lados, con su promedio.
  final Map<BodyMeasure, double> cm;
  final Map<BodyMeasure, Map<Side, double>> sides;

  double? value(BodyMeasure m, [Side? side]) => side == null ? cm[m] : sides[m]?[side];

  Map<String, dynamic> toMap() => {
        for (final e in cm.entries) e.key.name: e.value,
        for (final MapEntry(key: m, value: v) in sides.entries)
          for (final s in v.entries) '${m.name}${_suffix[s.key]}': s.value,
      };
}

/// Rango válido de un perímetro en cm.
const minMeasureCm = 10.0;
const maxMeasureCm = 250.0;

/// Valores de una medida en el tiempo (de la más antigua a la más reciente).
List<(String, double)> measureHistory(List<MeasurementEntry> entries, BodyMeasure m, [Side? side]) => [
      for (final e in [...entries]..sort((a, b) => a.date.compareTo(b.date)))
        if (e.value(m, side) case final v?) (e.date, v),
    ];

/// Última medida y cambio desde la primera (null si no hay registros de esa medida).
({double latest, double change, String date})? measureSummary(List<MeasurementEntry> entries, BodyMeasure m, [Side? side]) {
  final h = measureHistory(entries, m, side);
  if (h.isEmpty) return null;
  return (latest: h.last.$2, change: h.last.$2 - h.first.$2, date: h.last.$1);
}

/// Los dos lados de la última vez que se midieron juntos.
({double left, double right, String date})? lastSides(List<MeasurementEntry> entries, BodyMeasure m) {
  for (final e in [...entries]..sort((a, b) => b.date.compareTo(a.date))) {
    if (e.sides[m] case {Side.left: final left, Side.right: final right}) return (left: left, right: right, date: e.date);
  }
  return null;
}
