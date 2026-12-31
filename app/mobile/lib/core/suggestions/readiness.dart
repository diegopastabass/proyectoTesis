/// Preparación del día (R35): baja, media o alta, con tres datos: cómo se siente la persona, su
/// carga reciente y cómo durmió.
///
/// Lo que ella dice es lo que más pesa: las respuestas propias siguen mejor la carga que las
/// medidas objetivas (Saw et al., 2016). El sueño corto baja el rendimiento del día siguiente
/// alrededor de 7 % en promedio, con mucha diferencia entre personas (Craven et al., 2022).
/// Cada dato suma puntos:
///
/// | Dato | Puntos |
/// |---|---|
/// | Me siento mal / regular / bien / muy bien | −3 / −1 / 0 / +1 |
/// | Carga reciente 1,3 a 1,5 veces la habitual / más | −1 / −2 |
/// | Dormir menos de 6 h, o 1,5 h menos que lo usual / menos de 5 h | −1 / −2 |
///
/// Con 0 o más la preparación es alta; con −1 o −2, media; desde −3, baja. Es una regla propia,
/// para orientar: no es un diagnóstico, y la persona elige qué hacer.
library;

import '../../l10n/l10n.dart';
import '../common/numbers.dart';
import '../training/load.dart';

/// Cómo amaneció, en un toque (R29.5).
enum Feel {
  bad(-3),
  fair(-1),
  good(0),
  great(1);

  const Feel(this.points);

  final int points;

  static Feel? from(Object? name) => values.where((f) => f.name == name).firstOrNull;
}

/// Lo que decidió hacer hoy (R35.3).
enum DayChoice {
  same,
  easier,
  rest;

  static DayChoice? from(Object? name) => values.where((c) => c.name == name).firstOrNull;
}

/// La respuesta de un día.
class Checkin {
  const Checkin({this.feel, this.choice});

  static Checkin fromMap(Object? data) => data is Map ? Checkin(feel: Feel.from(data['feel']), choice: DayChoice.from(data['choice'])) : const Checkin();

  final Feel? feel;
  final DayChoice? choice;

  bool get isEmpty => feel == null && choice == null;

  Map<String, dynamic> toMap() => {'feel': ?feel?.name, 'choice': ?choice?.name};
}

/// Días de respuestas que se conservan.
const keptCheckins = 180;

/// Las respuestas por fecha, con una cambiada y sin las más viejas.
Map<String, dynamic> saveCheckin(Map<String, dynamic> saved, String date, Checkin checkin) {
  final next = {
    for (final e in saved.entries)
      if (e.key != date) e.key: e.value,
    if (!checkin.isEmpty) date: checkin.toMap(),
  };
  final dates = next.keys.toList()..sort();
  return {for (final d in dates.skip(dates.length > keptCheckins ? dates.length - keptCheckins : 0)) d: next[d]};
}

enum ReadinessLevel { low, medium, high }

enum ReadinessFactor { feel, load, sleep }

/// Cuánto pesó un dato, y en qué se ve.
class ReadinessNote {
  const ReadinessNote(this.factor, this.points, this.text);

  final ReadinessFactor factor;
  final int points;
  final String text;
}

class Readiness {
  const Readiness({required this.level, required this.points, required this.notes, required this.missing});

  final ReadinessLevel level;
  final int points;

  /// Los datos que se usaron, primero el que más pesó.
  final List<ReadinessNote> notes;

  /// Los que faltan.
  final Set<ReadinessFactor> missing;

  /// La persona no ha dicho cómo se siente: se estima con lo demás.
  bool get estimated => missing.contains(ReadinessFactor.feel);
}

/// Horas dormidas y las de una noche normal suya (null hasta tener varias).
class SleepSummary {
  const SleepSummary({required this.hours, this.usual});

  final double hours;
  final double? usual;
}

/// null si no hay ningún dato con que decir algo. `ratio`: carga reciente sobre la habitual,
/// solo si ya es confiable.
Readiness? readiness({Feel? feel, double? ratio, SleepSummary? sleep}) {
  final t = l10n.adapt;
  final notes = <ReadinessNote>[
    if (feel != null) ReadinessNote(ReadinessFactor.feel, feel.points, t.feelNote(feel)),
    if (ratio != null)
      switch (ratioZone(ratio)) {
        RatioZone.veryHigh => ReadinessNote(ReadinessFactor.load, -2, t.loadNoteVeryHigh(formatFixed(ratio, 2))),
        RatioZone.high => ReadinessNote(ReadinessFactor.load, -1, t.loadNoteHigh(formatFixed(ratio, 2))),
        RatioZone.normal => ReadinessNote(ReadinessFactor.load, 0, t.loadNoteNormal),
        RatioZone.low => ReadinessNote(ReadinessFactor.load, 0, t.loadNoteLow),
      },
    if (sleep != null)
      () {
        final less = (sleep.usual ?? 0) - sleep.hours;
        final slept = formatDuration((sleep.hours * 60).round());
        if (sleep.hours < 5) return ReadinessNote(ReadinessFactor.sleep, -2, t.sleepNoteVeryShort(slept));
        if (sleep.hours < 6) return ReadinessNote(ReadinessFactor.sleep, -1, t.sleepNoteShort(slept));
        if (less >= 1.5) return ReadinessNote(ReadinessFactor.sleep, -1, t.sleepNoteLess(slept, formatDuration((less * 60).round())));
        return ReadinessNote(ReadinessFactor.sleep, 0, t.sleepNoteFine(slept));
      }(),
  ];
  if (notes.isEmpty) return null;
  final points = notes.fold(0, (a, n) => a + n.points);
  notes.sort((a, b) => b.points.abs().compareTo(a.points.abs()));
  return Readiness(
    level: points >= 0 ? ReadinessLevel.high : (points >= -2 ? ReadinessLevel.medium : ReadinessLevel.low),
    points: points,
    notes: notes,
    missing: {
      if (feel == null) ReadinessFactor.feel,
      if (ratio == null) ReadinessFactor.load,
      if (sleep == null) ReadinessFactor.sleep,
    },
  );
}

/// Qué se propone (R35.3). Con preparación media, bajar la exigencia solo si lo de hoy es
/// exigente; una sesión suave se puede hacer igual.
DayChoice advisedChoice(ReadinessLevel level, {required bool demanding}) => switch (level) {
      ReadinessLevel.high => DayChoice.same,
      ReadinessLevel.medium => demanding ? DayChoice.easier : DayChoice.same,
      ReadinessLevel.low => demanding ? DayChoice.rest : DayChoice.easier,
    };

// ---------------------------------------------------------------------------
// Sueño
// ---------------------------------------------------------------------------

/// Un tramo de sueño como lo entrega Apple Salud. `inBed`: solo se sabe que estaba en la cama
/// (lo que registra un iPhone sin reloj).
class SleepSpan {
  const SleepSpan({required this.start, required this.end, this.inBed = false});

  final DateTime start;
  final DateTime end;
  final bool inBed;
}

/// Hora desde la que empieza a contar la noche de un día, el día anterior, y hasta la que dura.
const _nightFrom = 18, _nightTo = 14;

/// Horas dormidas en la noche que termina en `date`. Los tramos que se tapan (del reloj y del
/// teléfono, por ejemplo) se cuentan una vez. Si nada dice que durmió, vale el tiempo en la
/// cama. null sin datos.
double? nightHours(Iterable<SleepSpan> spans, DateTime date) {
  final from = DateTime(date.year, date.month, date.day - 1, _nightFrom), to = DateTime(date.year, date.month, date.day, _nightTo);
  double total(bool inBed) {
    final list = [
      for (final s in spans)
        if (s.inBed == inBed && s.end.isAfter(from) && s.start.isBefore(to)) (s.start.isBefore(from) ? from : s.start, s.end.isAfter(to) ? to : s.end),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    var minutes = 0;
    DateTime? until;
    for (final (start, end) in list) {
      final begin = until != null && until.isAfter(start) ? until : start;
      if (end.isAfter(begin)) {
        minutes += end.difference(begin).inMinutes;
        until = end;
      }
    }
    return minutes / 60;
  }

  final asleep = total(false);
  final hours = asleep > 0 ? asleep : total(true);
  // Menos de una hora es un dato suelto, no una noche.
  return hours < 1 ? null : hours;
}

/// Noches que hacen falta para saber cuánto duerme normalmente.
const _usualNights = 5;

/// La última noche frente a lo habitual (la mediana de las anteriores). `nights`: de la más
/// reciente (la de hoy) a la más antigua. null si hoy no hay registro.
SleepSummary? sleepSummary(List<double?> nights) {
  final last = nights.firstOrNull;
  if (last == null) return null;
  final before = [for (final n in nights.skip(1)) ?n]..sort();
  return SleepSummary(hours: last, usual: before.length < _usualNights ? null : before[before.length ~/ 2]);
}
