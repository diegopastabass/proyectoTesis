/// Medidas corporales (lógica pura): perímetros en cm por fecha. Complementan el
/// peso: al ganar músculo y perder grasa el peso puede no moverse y la cintura sí.
library;

enum BodyMeasure {
  waist('Cintura', 'A la altura del ombligo, sin apretar'),
  hip('Cadera', 'En la parte más ancha de los glúteos'),
  chest('Pecho', 'A la altura de los pezones, tras exhalar'),
  arm('Brazo', 'En la parte más ancha, relajado'),
  thigh('Muslo', 'En la parte más ancha, de pie'),
  neck('Cuello', 'Bajo la nuez');

  const BodyMeasure(this.label, this.hint);

  final String label;

  /// Cómo medir (para que las medidas sean comparables entre sí).
  final String hint;

  static BodyMeasure? tryParse(Object? v) => BodyMeasure.values.where((m) => m.name == v).firstOrNull;
}

/// Medidas de un día (cm). Puede tener solo algunas.
class MeasurementEntry {
  const MeasurementEntry({required this.date, required this.cm});

  factory MeasurementEntry.fromMap(String date, Map<String, dynamic> m) => MeasurementEntry(
        date: date,
        cm: {
          for (final e in m.entries)
            if (BodyMeasure.tryParse(e.key) case final k? when e.value is num && (e.value as num) > 0) k: (e.value as num).toDouble(),
        },
      );

  final String date;
  final Map<BodyMeasure, double> cm;

  Map<String, dynamic> toMap() => {for (final e in cm.entries) e.key.name: e.value};
}

/// Rango válido de un perímetro en cm.
const minMeasureCm = 10.0;
const maxMeasureCm = 250.0;

/// Valores de una medida en el tiempo (de la más antigua a la más reciente).
List<(String, double)> measureHistory(List<MeasurementEntry> entries, BodyMeasure m) => [
      for (final e in [...entries]..sort((a, b) => a.date.compareTo(b.date)))
        if (e.cm[m] case final v?) (e.date, v),
    ];

/// Última medida y cambio desde la primera (null si no hay registros de esa medida).
({double latest, double change, String date})? measureSummary(List<MeasurementEntry> entries, BodyMeasure m) {
  final h = measureHistory(entries, m);
  if (h.isEmpty) return null;
  return (latest: h.last.$2, change: h.last.$2 - h.first.$2, date: h.last.$1);
}
