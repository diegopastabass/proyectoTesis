/// Ritmo del día (R24.7): si lo comido va acorde a lo que se busca, qué falta y con qué
/// alimento habitual completarlo. Reemplaza al puntaje de 0 a 100: orienta la próxima
/// comida en vez de poner una nota.
///
/// Lo comido se compara con lo que la persona suele llevar a esa hora, y no con la meta
/// completa: a las 11 de la mañana nadie lleva el día entero. Se sabe por el reparto de
/// sus comidas en los días anteriores; sin historial se parte de un reparto común.
library;

import 'dart:math' as math;

import 'macros.dart';
import 'models.dart';

enum PaceStatus {
  /// Sin registros.
  empty,

  /// Lleva menos que lo habitual a esta hora.
  behind,

  /// Dentro de lo habitual.
  onPace,

  /// Lleva más que lo habitual a esta hora, sin pasarse del rango del día.
  ahead,

  /// Las calorías del día están en su rango.
  inRange,

  /// Pasó el rango.
  over,

  /// Día anterior que quedó corto.
  under,

  /// Día anterior con muy poco anotado: no se evalúa.
  incomplete,
}

/// Desde cuándo y hasta cuándo se suele hacer cada comida (minutos del día). Dentro de
/// esa ventana da lo mismo haber comido o no: las dos cosas son ir al ritmo.
const _windows = <MealSlot, (int, int)>{
  MealSlot.desayuno: (6 * 60, 11 * 60),
  MealSlot.almuerzo: (12 * 60, 15 * 60 + 30),
  MealSlot.once: (16 * 60 + 30, 19 * 60 + 30),
  MealSlot.cena: (19 * 60 + 30, 22 * 60 + 30),
  MealSlot.snack: (9 * 60, 22 * 60 + 30),
};

/// Qué parte de las calorías del día va en cada comida.
class UsualSplit {
  const UsualSplit(this.share, {this.days = 0});

  factory UsualSplit.fromJson(Map<String, dynamic> j) => UsualSplit(
        {for (final m in MealSlot.values) m: ((j['share'] as Map?)?[m.name] as num?)?.toDouble() ?? 0},
        days: (j['days'] as num?)?.toInt() ?? 0,
      );

  /// Reparto de partida, mientras no hay historial.
  static const common = UsualSplit({MealSlot.desayuno: 0.22, MealSlot.almuerzo: 0.35, MealSlot.once: 0.15, MealSlot.cena: 0.23, MealSlot.snack: 0.05});

  /// Suma 1.
  final Map<MealSlot, double> share;

  /// Días propios con que se calculó (0 = reparto de partida).
  final int days;

  bool get personal => days > 0;

  /// Parte del día que se lleva a esa hora: entre lo que ya debería estar comido (`low`)
  /// y lo que podría estarlo (`high`).
  ({double low, double high}) at(int minuteOfDay) {
    var low = 0.0;
    var high = 0.0;
    for (final MapEntry(key: slot, value: part) in share.entries) {
      final (start, end) = _windows[slot]!;
      if (minuteOfDay >= end) low += part;
      if (minuteOfDay >= start) high += part;
    }
    return (low: low, high: high);
  }

  Map<String, dynamic> toJson() => {'share': {for (final e in share.entries) e.key.name: e.value}, 'days': days};
}

/// Con menos días que estos, el reparto propio todavía no dice nada.
const minUsualDays = 4;

/// Reparto propio, con los días anteriores que quedaron bien anotados: tres comidas
/// distintas o más. null si aún no alcanzan.
UsualSplit? usualSplit(Iterable<List<DiaryEntry>> days) {
  final sum = {for (final m in MealSlot.values) m: 0.0};
  var n = 0;
  for (final entries in days) {
    // Lo comido en una ruta no es parte del reparto de un día común.
    final own = [for (final e in entries) if (!e.fromRoute) e];
    final total = sumMacros(own.map((e) => e.macros)).kcal;
    if (total <= 0 || own.map((e) => e.meal).toSet().length < 3) continue;
    for (final e in own) {
      sum[e.meal] = sum[e.meal]! + e.macros.kcal / total;
    }
    n++;
  }
  return n < minUsualDays ? null : UsualSplit({for (final m in MealSlot.values) m: sum[m]! / n}, days: n);
}

/// Alimento que la persona usa, con su cantidad de siempre.
class UsualFood {
  const UsualFood({required this.kind, required this.refId, required this.name, required this.grams, required this.macros});

  final EntryKind kind;
  final String refId;
  final String name;
  final double grams;

  /// Lo que aporta esa cantidad.
  final Macros macros;
}

/// El nutriente que más atrás va y, si se encuentra, un alimento habitual que ayuda.
class NutrientGap {
  const NutrientGap({required this.key, required this.missing, this.food});

  final MacroKey key;

  /// Cuánto falta para el mínimo del día.
  final double missing;
  final UsualFood? food;
}

class DayPace {
  const DayPace({required this.status, required this.eaten, required this.range, this.usual, this.gap});

  final PaceStatus status;

  /// Calorías del día y su rango.
  final double eaten;
  final Range range;

  /// Calorías que se suelen llevar a esta hora (solo hoy).
  final ({double low, double high})? usual;
  final NutrientGap? gap;

  /// Lo que queda para entrar en el rango y para llegar a su límite.
  double get leftMin => math.max(0, range.min - eaten);
  double get leftMax => math.max(0, range.max - eaten);

  double get excess => math.max(0, eaten - range.max);
}

/// Margen antes de decir que se va adelantado o atrasado.
const _slack = 0.08;

/// Una comida suelta en todo el día, o menos de la mitad de lo mínimo: quedó a medio anotar.
const _incompleteBelow = 0.5;

/// El nutriente se menciona si va atrasado al menos en esta parte de su mínimo.
const _gapFrom = 0.12;

/// Cómo quedó un día que ya terminó, solo con sus calorías.
PaceStatus closedDayStatus(double kcal, Range range, {required int entries}) => entries == 0
    ? PaceStatus.empty
    : kcal < range.min * _incompleteBelow
        ? PaceStatus.incomplete
        : kcal > range.max
            ? PaceStatus.over
            : kcal < range.min
                ? PaceStatus.under
                : PaceStatus.inRange;

/// Ritmo de un día. `minuteOfDay` es la hora actual, o null si el día ya terminó.
DayPace dayPace({
  required Macros totals,
  required Goals goals,
  required int entries,
  required int? minuteOfDay,
  UsualSplit split = UsualSplit.common,
  Iterable<UsualFood> foods = const [],
}) {
  final range = goals.range(MacroKey.kcal);
  final eaten = totals.kcal;
  if (minuteOfDay == null) {
    final status = closedDayStatus(eaten, range, entries: entries);
    final judged = status == PaceStatus.inRange || status == PaceStatus.under;
    return DayPace(status: status, eaten: eaten, range: range, gap: judged ? _gap(totals, goals, 1) : null);
  }

  final part = split.at(minuteOfDay);
  final usual = (low: part.low * range.min, high: part.high * range.max);
  final status = entries == 0
      ? PaceStatus.empty
      : eaten > range.max
          ? PaceStatus.over
          : eaten >= range.min
              ? PaceStatus.inRange
              : eaten < usual.low - _slack * range.min
                  ? PaceStatus.behind
                  : eaten > usual.high + _slack * range.max
                      ? PaceStatus.ahead
                      : PaceStatus.onPace;
  // Con el rango cumplido o pasado no se sugiere comer más.
  final open = status == PaceStatus.behind || status == PaceStatus.onPace || status == PaceStatus.ahead;
  final gap = open ? _gap(totals, goals, math.max(part.low, eaten / math.max(1, range.min))) : null;
  return DayPace(
    status: status,
    eaten: eaten,
    range: range,
    usual: usual,
    gap: gap == null ? null : NutrientGap(key: gap.key, missing: gap.missing, food: _foodFor(gap, foods, math.max(0, range.max - eaten))),
  );
}

/// El nutriente más atrasado respecto de la parte del día ya comida.
NutrientGap? _gap(Macros totals, Goals goals, double expected) {
  NutrientGap? worst;
  var worstLag = _gapFrom;
  for (final k in MacroKey.values) {
    if (k == MacroKey.kcal) continue;
    final min = goals.range(k).min;
    if (min <= 0) continue;
    final lag = math.min(1, expected) - totals[k] / min;
    if (lag > worstLag) {
      worstLag = lag;
      worst = NutrientGap(key: k, missing: min - totals[k]);
    }
  }
  return worst;
}

/// Lo mínimo que debe aportar un alimento para nombrarlo (gramos).
const _worthwhile = {MacroKey.protein: 8.0, MacroKey.carbs: 15.0, MacroKey.fat: 6.0, MacroKey.fiber: 3.0};

/// El alimento habitual que más cubre lo que falta sin gastar de más en calorías.
UsualFood? _foodFor(NutrientGap gap, Iterable<UsualFood> foods, double kcalLeft) {
  UsualFood? best;
  var bestScore = 0.0;
  for (final f in foods) {
    final adds = f.macros[gap.key];
    final kcal = f.macros.kcal;
    if (adds < _worthwhile[gap.key]! || kcal > kcalLeft) continue;
    final covers = math.min(1.0, adds / gap.missing);
    final score = covers - 0.6 * (kcal / math.max(1, kcalLeft));
    if (best == null || score > bestScore) {
      best = f;
      bestScore = score;
    }
  }
  return best;
}
