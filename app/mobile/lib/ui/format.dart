/// Textos de fechas y cantidades en el idioma de la app (ver `l10n/format.dart`).
library;

import 'package:flutter/material.dart';

import '../core/common/date.dart';
import '../core/common/numbers.dart';
import '../core/common/units.dart';
import '../core/nutrition/models.dart';
import '../core/strength/insights.dart';
import '../core/strength/log_mode.dart';
import '../core/strength/models.dart';
import '../l10n/l10n.dart';

export '../core/common/normalize.dart' show capitalize;
export '../core/common/numbers.dart' show formatDuration;

/// La misma frase, sin que un número quede en una línea y su unidad en la siguiente («12 / km»).
String keepUnits(String text) => text.replaceAllMapped(RegExp(r'(\d) (?=(?:km|kg|g|min|h|m|lb|kcal)\b)'), (m) => '${m[1]}\u00A0');

/// "27 oct"
String shortDate(String key) => l10n.format.shortDate(fromDateKey(key));

/// "lun, 27 oct"
String weekdayDate(String key) => l10n.format.weekdayDate(fromDateKey(key));

/// "lun, 27 oct 2026"
String weekdayDateYear(String key) => l10n.format.weekdayDateYear(fromDateKey(key));

/// "lunes, 27 de octubre"
String longDate(String key) => l10n.format.longDate(fromDateKey(key));

/// "27 de octubre de 2026".
String fullDate(String date) => l10n.format.fullDate(fromDateKey(date));

/// "octubre de 2026"
String monthYear(String key) => l10n.format.monthYear(fromDateKey(key));

String monthShort(String key) => l10n.format.monthsShort[fromDateKey(key).month - 1];

/// "lun 27"
String weekdayDay(String key) => l10n.format.weekdayDay(fromDateKey(key));

/// Fecha del selector de días: "Hoy · lun, 27 oct".
String dateLabel(String key, String today) => key == today ? l10n.format.todayDate(fromDateKey(key)) : weekdayDate(key);

/// "hoy", "ayer", "hace 3 días"… Pasado un mes y medio, la fecha: "el 5 de junio".
String relativeDay(String date) {
  final today = todayKey();
  if (date == today) return l10n.format.today;
  return daysBetween(date, today) > 45 ? l10n.format.onDate(fromDateKey(date), withYear: date.substring(0, 4) != today.substring(0, 4)) : sinceText(date, today);
}

String formatKgValue(num n) => formatNumber(n, maxFractionDigits: 1);

/// Número de un peso guardado en kg, mostrado en `unit`: "61,25" en kg (discos de
/// 1,25) o "45" en lb (con un decimal, que basta para las libras).
String formatWeightValue(num kg, [WeightUnit unit = WeightUnit.kg]) =>
    unit == WeightUnit.kg ? formatKg(kg) : formatNumber(fromKg(kg.toDouble(), unit), maxFractionDigits: 1);

/// "45 lb", "20 kg".
String formatWeight(num kg, [WeightUnit unit = WeightUnit.kg]) => '${formatWeightValue(kg, unit)} ${unit.symbol}';

/// Volumen (guardado en kg) en la unidad pedida: "12.500 kg".
String formatVolume(num kg, [WeightUnit unit = WeightUnit.kg]) =>
    '${formatNumber(jsRound(fromKg(kg.toDouble(), unit)), maxFractionDigits: 0)} ${unit.symbol}';

/// "55 kg × 5", "45 lb × 10" o "12 reps".
String formatSet({double? kg, double? reps, WeightUnit unit = WeightUnit.kg}) {
  if (reps == null) return '—';
  return kg != null && kg > 0 ? '${formatWeight(kg, unit)} × ${plainNumber(reps)}' : l10n.common.reps(plainNumber(reps));
}

/// Cualquier serie, según cómo se anotó: "60 kg × 8", "+10 kg × 8", "−20 kg × 8", "0:45",
/// "40 m", "Placa 8 × 10". `factor` es 2 si las mancuernas se muestran sumadas.
String formatStrengthSet(StrengthSet s, {WeightUnit unit = WeightUnit.kg, LogMode mode = LogMode.weight, double factor = 1}) {
  final load = (s.kg ?? 0) > 0 ? formatWeight(s.kg! * factor, unit) : null;
  String times(String what) => s.reps == null ? what : '$what × ${plainNumber(s.reps)}';
  if (s.plates != null) return times(l10n.gym.plateN(plainNumber(s.plates)));
  if (s.assistKg != null) return times('−${formatWeight(s.assistKg!, unit)}');
  if (s.seconds != null) return [?load, secondsText(s.seconds!)].join(' · ');
  if (s.meters != null) return [?load, '${plainNumber(s.meters)} m'].join(' · ');
  if (s.reps == null) return '—';
  if (load == null) return l10n.common.reps(plainNumber(s.reps));
  return times(mode == LogMode.bodyweight ? '+$load' : load);
}

/// Descanso: "1:30", "45 s" o "Sin descanso".
String formatRest(int seconds) {
  if (seconds <= 0) return l10n.common.noRest;
  if (seconds < 60) return '$seconds s';
  return formatElapsed(Duration(seconds: seconds));
}

/// Hora del día de un momento en ms: "19:42".
String clockAt(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

/// Cronómetro mm:ss (o h:mm:ss).
String formatElapsed(Duration d) {
  final total = d.inSeconds < 0 ? 0 : d.inSeconds;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  final mm = h > 0 ? m.toString().padLeft(2, '0') : '$m';
  return '${h > 0 ? '$h:' : ''}$mm:${s.toString().padLeft(2, '0')}';
}

/// Letra de una serie que no es normal: "C" calentamiento ("W" en inglés), "F" al fallo y "D" drop.
String setTypeLetter(SetType t) => switch (t) {
      SetType.warmup => l10n.strength.warmupLetter,
      SetType.failure => 'F',
      SetType.drop => 'D',
      SetType.normal => '',
    };

/// Etiqueta de cada serie: su letra, o el número de serie efectiva.
List<String> setLabels(List<SetType> types) {
  var n = 0;
  final out = <String>[];
  for (final t in types) {
    if (t == SetType.warmup || t == SetType.drop) {
      out.add(setTypeLetter(t));
      continue;
    }
    n++;
    out.add(t == SetType.failure ? setTypeLetter(t) : '$n');
  }
  return out;
}

extension MacroLabels on MacroKey {
  String get label => l10n.terms.macro(this);

  /// "P", "C"… para las filas con todos los nutrientes.
  String get short => l10n.terms.macroShort(this);

  String get unit => this == MacroKey.kcal ? 'kcal' : 'g';
}

String formatMacro(MacroKey k, double v) => k == MacroKey.kcal ? '${jsRound(v)}' : formatNumber(v, maxFractionDigits: 1);

extension MealLabels on MealSlot {
  String get label => l10n.terms.meal(this);

  IconData get icon => switch (this) {
        MealSlot.desayuno => Icons.coffee_outlined,
        MealSlot.almuerzo => Icons.soup_kitchen_outlined,
        MealSlot.once => Icons.bakery_dining_outlined,
        MealSlot.cena => Icons.nightlight_outlined,
        MealSlot.snack => Icons.apple,
      };
}

/// Comida sugerida según la hora local.
MealSlot mealForNow([DateTime? now]) {
  final h = (now ?? DateTime.now()).hour;
  if (h < 11) return MealSlot.desayuno;
  if (h < 16) return MealSlot.almuerzo;
  if (h < 20) return MealSlot.once;
  return MealSlot.cena;
}
