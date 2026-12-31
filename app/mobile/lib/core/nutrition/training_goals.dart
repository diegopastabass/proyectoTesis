/// Metas del día según el entrenamiento (R29.4, CU-18).
///
/// La meta que fijó la persona es el promedio de la semana, y eso no cambia. Lo que cambia es el
/// reparto: los días en que entrena suben las calorías y los carbohidratos, que son el
/// combustible, y los de descanso bajan lo mismo en total. Proteína, grasa y fibra quedan igual.
///
/// - **Fuerza**: su gasto ya está dentro de la meta, así que solo se reparte.
/// - **Cardio**: por defecto se suma aparte cuando se registra (`addRouteBonus`). Lo planificado
///   para hoy se suma desde la mañana, para llegar con energía, y al registrarlo lo reemplaza el
///   gasto real. Si la persona apagó esa suma, el cardio se reparte igual que la fuerza.
///
/// El gasto de cada sesión es sobre el reposo: (MET − 1) × kg × horas.
library;

import 'dart:math' as math;

import '../common/numbers.dart';
import '../suggestions/weekly_plan.dart';
import 'models.dart';

/// MET de una sesión de fuerza: 3,5 con varios ejercicios de 8 a 15 repeticiones y 5 con mucho
/// esfuerzo (Compendium of Physical Activities 2024, códigos 02054 y 02052).
double strengthMet(int? rpe) => 3.5 + 1.5 * (((rpe ?? 7) - 6) / 2).clamp(0.0, 1.0);

int netKcal(double met, double kg, num minutes) => math.max(0, jsRound((met - 1) * kg * minutes / 60));

/// Un entrenamiento de un día, hecho o por hacer.
class DaySession {
  const DaySession({required this.kind, required this.name, required this.minutes, required this.kcal, required this.done, this.easy = false, this.at});

  final SessionKind kind;
  final String name;
  final int minutes;

  /// Gasto sobre el reposo.
  final int kcal;
  final bool done;

  /// De intensidad baja: pide menos carbohidratos por minuto.
  final bool easy;

  /// Minutos desde medianoche en que terminó, si ya se hizo.
  final int? at;
}

int _round10(num v) => jsRound(v / 10) * 10;

double _round5(num v) => (jsRound(v / 5) * 5).toDouble();

/// Cuánto sube o baja cada día para que la semana sume lo mismo. `energy`: el gasto de sus
/// entrenamientos, de lunes a domingo.
List<int> weekBalance(List<int> energy) {
  final mean = energy.fold(0, (a, b) => a + b) / energy.length;
  return [for (final e in energy) _round10(e - mean)];
}

/// Parte de los carbohidratos de la meta que se conserva siempre, aunque el día sea de descanso.
const _minCarbShare = 0.6;

/// La meta con `kcal` más o menos, todo en carbohidratos. No baja de `floor` calorías (el gasto
/// en reposo).
Goals shiftGoals(Goals base, int kcal, {num floor = 0}) {
  final carbs = base.range(MacroKey.carbs), energy = base.range(MacroKey.kcal);
  // Lo que se puede bajar sin pasar de ninguno de los dos límites.
  final room = math.max(0.0, math.min(energy.min - floor, carbs.min * (1 - _minCarbShare) * 4));
  final shift = math.max(kcal.toDouble(), -room);
  if (shift.abs() < 10) return base;
  Range plus(Range r, num v) => Range(r.min + v, r.max + v);
  return Goals(
    ranges: {
      for (final k in MacroKey.values)
        k: switch (k) {
          MacroKey.kcal => plus(energy, _round10(shift)),
          MacroKey.carbs => plus(carbs, _round5(shift / 4)),
          _ => base.range(k),
        },
    },
    weights: base.weights,
  );
}

/// Cuántos carbohidratos conviene comer según lo que se entrena en el día, en gramos por kilo
/// (Thomas, Erdman y Burke, 2016). Es una guía general, no la meta.
enum CarbNeed {
  /// Descanso, o poca intensidad.
  light(Range(3, 5)),

  /// Cerca de una hora al día.
  moderate(Range(5, 7)),

  /// De una a tres horas, de moderado a intenso.
  high(Range(6, 10)),

  /// Más de cuatro horas.
  veryHigh(Range(8, 12));

  const CarbNeed(this.perKg);

  final Range perKg;
}

CarbNeed carbNeed(Iterable<DaySession> sessions) {
  // Un minuto suave gasta cerca de la mitad del glucógeno que uno intenso.
  final minutes = sessions.fold(0.0, (a, s) => a + (s.easy ? s.minutes / 2 : s.minutes));
  if (minutes < 45) return CarbNeed.light;
  if (minutes < 90) return CarbNeed.moderate;
  return minutes < 240 ? CarbNeed.high : CarbNeed.veryHigh;
}

/// Qué comer antes, durante y después de una sesión (misma fuente). Los gramos son para el peso
/// de la persona.
class FuelTiming {
  const FuelTiming({this.beforeCarbs, this.duringPerHour, required this.afterProtein});

  /// Carbohidratos entre 1 y 4 horas antes; null si basta con comer normal (una hora o menos).
  final Range? beforeCarbs;

  /// Carbohidratos por hora durante la sesión; null si no hacen falta.
  final Range? duringPerHour;

  /// Proteína en las dos horas siguientes.
  final Range afterProtein;
}

FuelTiming fuelTiming(DaySession s, double kg) => FuelTiming(
      beforeCarbs: s.minutes > 60 ? Range(_round5(kg), _round5(kg * 4)) : null,
      duringPerHour: s.kind == SessionKind.strength || s.minutes < 60
          ? null
          : s.minutes > 150
              ? const Range(60, 90)
              : const Range(30, 60),
      afterProtein: Range(_round5(kg * 0.25), _round5(kg * 0.3 + 2.5)),
    );
