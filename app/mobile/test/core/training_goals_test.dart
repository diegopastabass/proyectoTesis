// Metas del día según el entrenamiento (R29.4).

import 'package:asistente_deportivo/core/nutrition/goals.dart';
import 'package:asistente_deportivo/core/nutrition/models.dart';
import 'package:asistente_deportivo/core/nutrition/training_goals.dart';
import 'package:asistente_deportivo/core/suggestions/weekly_plan.dart';
import 'package:flutter_test/flutter_test.dart';

DaySession session(int minutes, {SessionKind kind = SessionKind.cardio, bool easy = false}) => DaySession(kind: kind, name: 'x', minutes: minutes, kcal: 0, done: false, easy: easy);

void main() {
  test('el gasto es sobre el reposo y crece con el esfuerzo', () {
    expect(strengthMet(5), 3.5);
    expect(strengthMet(7), 4.25);
    expect(strengthMet(9), 5);
    expect(netKcal(3.5, 80, 60), 200);
    expect(netKcal(0.5, 80, 60), 0);
  });

  test('la semana suma lo mismo: lo que sube un día lo bajan los demás', () {
    // Tres días de fuerza.
    final b = weekBalance([240, 0, 240, 0, 240, 0, 0]);
    expect(b, [140, -100, 140, -100, 140, -100, -100]);
    expect(b.fold(0, (a, x) => a + x).abs(), lessThanOrEqualTo(35), reason: 'solo queda el redondeo');
    expect(weekBalance([0, 0, 0, 0, 0, 0, 0]), everyElement(0));
  });

  test('solo cambian las calorías y los carbohidratos', () {
    final up = shiftGoals(defaultGoals, 200);
    expect((up.range(MacroKey.kcal).min, up.range(MacroKey.kcal).max), (2400, 2800));
    expect((up.range(MacroKey.carbs).min, up.range(MacroKey.carbs).max), (270, 370));
    for (final k in [MacroKey.protein, MacroKey.fat, MacroKey.fiber]) {
      expect(up.range(k), defaultGoals.range(k));
    }
    expect(shiftGoals(defaultGoals, 5), same(defaultGoals), reason: 'un cambio mínimo no se nota');
  });

  test('un día de descanso no baja del gasto en reposo ni deja sin carbohidratos', () {
    expect(shiftGoals(defaultGoals, -600, floor: 2100).range(MacroKey.kcal).min, 2100);
    // 220 g de carbohidratos: como mucho bajan un 40 %.
    expect(shiftGoals(defaultGoals, -600).range(MacroKey.carbs).min, 130);
    expect(shiftGoals(defaultGoals, -600, floor: 2300), same(defaultGoals), reason: 'ya está bajo el piso: no se toca');
  });

  test('la guía de carbohidratos sube con los minutos del día', () {
    expect(carbNeed(const []), CarbNeed.light);
    expect(carbNeed([session(60, easy: true)]), CarbNeed.light);
    expect(carbNeed([session(60, kind: SessionKind.strength)]), CarbNeed.moderate);
    expect(carbNeed([session(60, kind: SessionKind.strength), session(40)]), CarbNeed.high);
    expect(carbNeed([session(300)]), CarbNeed.veryHigh);
  });

  test('qué comer antes, durante y después', () {
    final short = fuelTiming(session(45), 80);
    expect((short.beforeCarbs, short.duringPerHour), (null, null));
    expect((short.afterProtein.min, short.afterProtein.max), (20, 25));
    final long = fuelTiming(session(120), 80);
    expect((long.beforeCarbs!.min, long.beforeCarbs!.max, long.duringPerHour!.max), (80, 320, 60));
    expect(fuelTiming(session(200), 80).duringPerHour!.max, 90);
    expect(fuelTiming(session(90, kind: SessionKind.strength), 80).duringPerHour, isNull);
  });
}
