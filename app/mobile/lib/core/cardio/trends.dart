/// Tendencias del cardio por semana y por mes (R26.9).
library;

import '../common/date.dart';
import '../strength/calendar.dart' show weekStart;
import 'activity.dart';

/// Lo hecho en una semana o en un mes.
class CardioPeriod {
  const CardioPeriod({required this.start, this.count = 0, this.meters = 0, this.seconds = 0, this.gainM = 0});

  /// Lunes de la semana o primer día del mes (YYYY-MM-DD).
  final String start;
  final int count;
  final double meters;
  final double seconds;
  final double gainM;

  CardioPeriod plus(CardioActivity a) => CardioPeriod(
        start: start,
        count: count + 1,
        meters: meters + a.stats.distanceM,
        seconds: seconds + a.stats.durationS,
        gainM: gainM + a.stats.gainM,
      );
}

/// Qué se mira en el gráfico.
enum TrendMetric {
  distance,
  time,
  climb;

  double of(CardioPeriod p) => switch (this) {
        distance => p.meters / 1000,
        time => p.seconds / 3600,
        climb => p.gainM,
      };
}

String _monthStart(String date) => '${date.substring(0, 7)}-01';

/// Las últimas `count` semanas o meses, de la más antigua a la actual, con sus vacíos.
List<CardioPeriod> cardioTrend(Iterable<CardioActivity> activities, {required String today, bool monthly = false, int count = 12, Discipline? discipline}) {
  final starts = <String>[];
  if (monthly) {
    final d = fromDateKey(today);
    for (var i = count - 1; i >= 0; i--) {
      starts.add(toDateKey(DateTime(d.year, d.month - i)));
    }
  } else {
    final monday = weekStart(today);
    for (var i = count - 1; i >= 0; i--) {
      starts.add(addDays(monday, -7 * i));
    }
  }
  final out = {for (final s in starts) s: CardioPeriod(start: s)};
  for (final a in activities) {
    if (discipline != null && a.discipline != discipline) continue;
    final key = monthly ? _monthStart(a.date) : weekStart(a.date);
    if (out[key] case final p?) out[key] = p.plus(a);
  }
  return out.values.toList();
}

/// Cambio (en %) de las últimas cuatro semanas completas contra las cuatro anteriores. null si
/// antes no había nada con qué comparar.
int? trendChange(List<CardioPeriod> weeks, TrendMetric metric) {
  if (weeks.length < 9) return null;
  // La semana en curso va a medias: no entra en la comparación.
  final done = weeks.sublist(0, weeks.length - 1);
  double sum(Iterable<CardioPeriod> list) => list.fold(0, (s, p) => s + metric.of(p));
  final now = sum(done.skip(done.length - 4));
  final before = sum(done.skip(done.length - 8).take(4));
  return before <= 0 ? null : ((now - before) / before * 100).round();
}
