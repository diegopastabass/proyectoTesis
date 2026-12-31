/// Semanas, meses y años para resumir y comparar (R27).
library;

import '../activity/calendar.dart' show addMonths, monthStart;
import '../common/date.dart';
import '../strength/calendar.dart' show weekStart;

enum PeriodKind {
  week,
  month,
  year;

  static PeriodKind? from(Object? name) => values.where((k) => k.name == name).firstOrNull;
}

class Period {
  const Period(this.kind, this.from, this.to);

  /// La semana, el mes o el año de `date`.
  factory Period.of(PeriodKind kind, String date) => switch (kind) {
        PeriodKind.week => Period(kind, weekStart(date), addDays(weekStart(date), 6)),
        PeriodKind.month => Period(kind, monthStart(date), addDays(addMonths(date, 1), -1)),
        PeriodKind.year => Period(kind, '${date.substring(0, 4)}-01-01', '${date.substring(0, 4)}-12-31'),
      };

  final PeriodKind kind;

  /// Primer y último día, incluidos.
  final String from;
  final String to;

  bool contains(String date) => date.compareTo(from) >= 0 && date.compareTo(to) <= 0;

  int get days => daysBetween(from, to) + 1;

  double get weeks => days / 7;

  Period get previous => Period.of(kind, addDays(from, -1));

  Period get next => Period.of(kind, addDays(to, 1));

  bool closed(String today) => to.compareTo(today) < 0;

  /// Hasta `date`, si termina antes.
  Period until(String date) => date.compareTo(to) >= 0 ? this : Period(kind, from, date);

  /// Con qué se compara: el anterior completo o, si este va a medias, la misma cantidad de
  /// días. Tres días contra una semana entera siempre parecerían poco.
  Period comparable(String today) => closed(today) ? previous : previous.until(addDays(previous.from, daysBetween(from, today)));

  @override
  bool operator ==(Object other) => other is Period && other.kind == kind && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(kind, from, to);

  @override
  String toString() => '${kind.name} $from–$to';
}
