/// Objetivos diarios: los de partida y los guardados.
library;

import 'models.dart';

const defaultGoals = Goals(
  ranges: {
    MacroKey.kcal: Range(2200, 2600),
    MacroKey.protein: Range(120, 160),
    MacroKey.carbs: Range(220, 320),
    MacroKey.fat: Range(60, 90),
    MacroKey.fiber: Range(25, 40),
  },
  weights: {MacroKey.kcal: 40, MacroKey.protein: 25, MacroKey.carbs: 20, MacroKey.fat: 15, MacroKey.fiber: 10},
);

/// Objetivos guardados, completados con los valores por defecto.
Goals goalsFromMap(Object? data) {
  if (data is! Map) return defaultGoals;
  final ranges = data['ranges'] is Map ? data['ranges'] as Map : const {};
  final weights = data['weights'] is Map ? data['weights'] as Map : const {};
  return Goals(
    ranges: {for (final k in MacroKey.values) k: Range.fromMap(ranges[k.name], defaultGoals.range(k))},
    weights: {for (final k in MacroKey.values) k: (weights[k.name] as num?)?.toDouble() ?? defaultGoals.weights[k]!},
  );
}
