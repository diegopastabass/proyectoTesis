/// El día de la carrera: en cuánto tiempo se podría llegar (R34.5) y qué comer y beber (R34.6).
/// Las reglas y sus fuentes están en `docs/plan-de-carrera.md`.
library;

import 'dart:math' as math;

import '../cardio/efforts.dart';
import '../cardio/fueling.dart';
import 'race.dart';

// ---------------------------------------------------------------------------
// Tiempo de llegada
// ---------------------------------------------------------------------------

/// Días hacia atrás en que una marca todavía dice algo.
const raceMarkDays = 120;

/// La marca más corta que sirve para estimar.
const _leastMark = 5000;

/// Cuánto se pierde de ritmo al alargar la distancia (la `k` de Riegel): lo menos y lo más.
const _bestK = 1.05;
const _worstK = 1.08;

/// En el maratón la fórmula se queda corta: la mitad de las personas llegó entre 3 y 20 minutos
/// después de lo calculado (Vickers y Vertosick, 2016).
const _marathonK = 1.07;
const _marathonLate = (3 * 60, 20 * 60);

/// Un rango más angosto prometería de más.
const _leastSpread = 1.03;

/// Entre cuánto y cuánto se podría tardar. Es una referencia, no una promesa.
class FinishRange {
  const FinishRange({required this.lowS, required this.highS, required this.marks});

  final int lowS;
  final int highS;

  /// Las marcas de donde sale, de la más corta a la más larga.
  final List<EffortMark> marks;

  int get middleS => (lowS + highS) ~/ 2;
}

/// null sin una marca reciente de 5 km o más.
FinishRange? finishRange(RaceDistance d, Iterable<EffortMark> marks) {
  final own = [for (final m in marks) if (m.meters >= _leastMark && m.meters <= d.meters) m]..sort((a, b) => a.meters.compareTo(b.meters));
  if (own.isEmpty) return null;
  double at(EffortMark m, double k) => m.seconds * math.pow(d.meters / m.meters, k).toDouble();
  final marathon = d == RaceDistance.marathon;
  final low = [
    for (final m in own) m.meters == d.meters || !marathon ? at(m, _bestK) : at(m, _marathonK) + _marathonLate.$1,
  ].reduce(math.min);
  final high = [
    for (final m in own) m.meters == d.meters || !marathon ? at(m, _worstK) : at(m, _marathonK) + _marathonLate.$2,
  ].reduce(math.max);
  return FinishRange(lowS: low.round(), highS: math.max(high, low * _leastSpread).round(), marks: own);
}

// ---------------------------------------------------------------------------
// Comida y agua
// ---------------------------------------------------------------------------

/// Desde estos minutos conviene llegar con las reservas llenas.
const _loadFrom = 90;

/// Hasta aquí no hace falta comer; hasta el segundo, basta con sorbos de bebida.
const _nothingUntil = 45;
const _sipsUntil = 75;

enum RaceFuel { nothing, sips, plan }

/// Cantidades para ese día. Los gramos y mililitros son null si no se conoce el peso.
class RaceFood {
  const RaceFood({
    required this.minutes,
    required this.load,
    required this.breakfastGperKg,
    required this.breakfastBefore,
    required this.fuel,
    required this.doses,
    this.plan,
    this.loadG,
    this.breakfastG,
    this.waterMl,
    this.proteinG,
  });

  /// Duración con que se calculó: la más larga del rango.
  final int minutes;

  /// Conviene cargar carbohidratos los dos días antes.
  final bool load;
  final (int, int)? loadG;

  final int breakfastGperKg;
  final int? breakfastG;

  /// Minutos antes de la salida.
  final int breakfastBefore;

  /// Agua en las horas previas.
  final (int, int)? waterMl;

  final RaceFuel fuel;

  /// Cuánto comer en carrera, a partir de lo que ya le ha caído bien.
  final FuelPlan? plan;

  /// Minutos de carrera en que toca comer.
  final List<int> doses;

  /// Proteína al llegar.
  final (int, int)? proteinG;

  /// Agua durante la carrera, según la sed (ml por hora).
  static const drinkMl = (400, 800);
  static const loadGperKg = (10, 12);
  static const waterMlPerKg = (5, 10);
}

int _to5(double g) => (g / 5).round() * 5;

int _to50(double ml) => (ml / 50).round() * 50;

/// `minutes`: lo que se espera que dure. `plan`: la alimentación que la app sugiere para una
/// salida así de larga (ver `suggestFuelPlan`).
RaceFood raceFood(RaceDistance d, {required int minutes, required FuelPlan plan, double? weightKg}) {
  final w = weightKg != null && weightKg > 0 ? weightKg : null;
  final fuel = minutes < _nothingUntil ? RaceFuel.nothing : (minutes <= _sipsUntil ? RaceFuel.sips : RaceFuel.plan);
  final load = minutes > _loadFrom;
  final perKg = d == RaceDistance.k5 ? 1 : 2;
  return RaceFood(
    minutes: minutes,
    load: load,
    loadG: w == null || !load ? null : (_to5(RaceFood.loadGperKg.$1 * w), _to5(RaceFood.loadGperKg.$2 * w)),
    breakfastGperKg: perKg,
    breakfastG: w == null ? null : _to5(perKg * w),
    breakfastBefore: d == RaceDistance.k5 ? 120 : 180,
    waterMl: w == null ? null : (_to50(RaceFood.waterMlPerKg.$1 * w), _to50(RaceFood.waterMlPerKg.$2 * w)),
    fuel: fuel,
    plan: fuel == RaceFuel.plan ? plan : null,
    // Lo que se come en los últimos minutos ya no alcanza a servir.
    doses: fuel != RaceFuel.plan ? const [] : [for (var m = plan.firstAtMin; m <= minutes - 15; m += plan.intervalMin) m],
    proteinG: w == null ? null : ((0.25 * w).round(), (0.3 * w).round()),
  );
}
