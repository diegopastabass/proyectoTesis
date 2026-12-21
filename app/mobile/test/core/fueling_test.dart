import 'package:asistente_deportivo/core/body/energy.dart';
import 'package:asistente_deportivo/core/body/progress.dart';
import 'package:asistente_deportivo/core/cardio/activity.dart';
import 'package:asistente_deportivo/core/cardio/fueling.dart';
import 'package:asistente_deportivo/core/nutrition/models.dart';
import 'package:flutter_test/flutter_test.dart';

FuelHistory past(int carbs, FuelFeeling? feeling, {List<FuelEvent> events = const []}) => FuelHistory(
      record: FuelRecord(plan: FuelPlan(carbsPerHour: carbs, intervalMin: 20, firstAtMin: 30), events: events, feeling: feeling),
      durationS: 7200,
    );

void main() {
  group('sugerencia', () {
    test('sin historial sigue la tabla por disciplina y duración', () {
      expect(suggestFuelPlan(Discipline.cycling, PlannedDuration.h2to3).plan.carbsPerHour, 60);
      expect(suggestFuelPlan(Discipline.running, PlannedDuration.h2to3).plan.carbsPerHour, 45);
      expect(suggestFuelPlan(Discipline.trekking, PlannedDuration.over3h).plan.intervalMin, 45);
    });

    test('menos de una hora: avisa que no hace falta', () {
      final s = suggestFuelPlan(Discipline.running, PlannedDuration.under1h);
      expect(s.reasons.first, contains('no hace falta'));
    });

    test('si cayó pesado baja 10 g/h', () {
      final s = suggestFuelPlan(Discipline.cycling, PlannedDuration.h2to3, history: [past(60, FuelFeeling.heavy)]);
      expect(s.plan.carbsPerHour, 50);
      expect(s.reasons.last, contains('pesado'));
    });

    test('si faltó energía sube 10 g/h, con tope', () {
      expect(suggestFuelPlan(Discipline.cycling, PlannedDuration.h2to3, history: [past(60, FuelFeeling.lowEnergy)]).plan.carbsPerHour, 70);
      expect(suggestFuelPlan(Discipline.cycling, PlannedDuration.over3h, history: [past(90, FuelFeeling.lowEnergy)]).plan.carbsPerHour, 90);
    });

    test('tres veces bien: mantiene y propone subir, sin subir solo', () {
      final s = suggestFuelPlan(Discipline.cycling, PlannedDuration.h1to2,
          history: [past(50, FuelFeeling.good), past(50, FuelFeeling.good), past(50, FuelFeeling.good)]);
      expect(s.plan.carbsPerHour, 50);
      expect(s.reasons.last, contains('60 g/h'));
    });

    test('lo que ya le funciona se respeta aunque supere la tabla', () {
      expect(suggestFuelPlan(Discipline.running, PlannedDuration.h1to2, history: [past(60, FuelFeeling.good)]).plan.carbsPerHour, 60);
    });

    test('muchos avisos omitidos: los espacia', () {
      const skip = FuelEvent(atS: 0, status: FuelEventStatus.skipped);
      final h = past(60, null, events: [skip, skip, const FuelEvent(atS: 0, status: FuelEventStatus.eaten, units: 20)]);
      expect(suggestFuelPlan(Discipline.cycling, PlannedDuration.h2to3, history: [h, h]).plan.intervalMin, 30);
    });
  });

  group('sesión', () {
    test('comer antes corre los avisos siguientes', () {
      final s = FuelSession(plan: const FuelPlan(carbsPerHour: 60, intervalMin: 20, firstAtMin: 30));
      expect(s.nextDueS, 1800);
      s.eat(1500);
      expect(s.nextDueS, 1500 + 1200);
      expect(s.events.single.units, 20);
      s.snooze(2700);
      expect(s.nextDueS, 3000);
      expect(s.upcoming(count: 3), [3000, 4200, 5400]);
    });

    test('se guarda y se recupera', () {
      final s = FuelSession(plan: const FuelPlan(carbsPerHour: 45, intervalMin: 30, firstAtMin: 40))..skip(2400);
      final back = FuelSession.fromJson(s.toJson());
      expect(back.plan, s.plan);
      expect(back.nextDueS, s.nextDueS);
      expect(back.events.single.status, FuelEventStatus.skipped);
    });

    test('dosis en unidades de un alimento', () {
      const gel = FuelItem(refId: 'gel', name: 'Gel', unitGrams: 32, unitMacros: Macros(kcal: 88, carbs: 22));
      const plan = FuelPlan(carbsPerHour: 45, intervalMin: 30, firstAtMin: 40, item: gel);
      expect(plan.unitsPerDose, 1);
      expect(plan.doseText, contains('~22 g'));
    });
  });

  test('entrada del diario con lo comido', () {
    const r = FuelRecord(
      plan: FuelPlan(carbsPerHour: 60, intervalMin: 20, firstAtMin: 30),
      events: [FuelEvent(atS: 1800, status: FuelEventStatus.eaten, units: 20), FuelEvent(atS: 3000, status: FuelEventStatus.skipped)],
    );
    final e = fuelDiaryEntry(r, activityId: 'a1', title: 'Ruta')!;
    expect(e.macros.carbs, 20);
    expect(e.macros.kcal, 80);
    expect(e.meal, MealSlot.snack);
    expect(e.fromRoute, isTrue);
    expect(e.toMap()['source'], 'route');
  });

  test('bono de la ruta: kcal y carbohidratos suben, proteína no', () {
    const base = Goals(ranges: {
      MacroKey.kcal: Range(2000, 2200),
      MacroKey.protein: Range(120, 150),
      MacroKey.carbs: Range(200, 260),
      MacroKey.fat: Range(50, 70),
      MacroKey.fiber: Range(25, 40),
    }, weights: {});
    final g = addRouteBonus(base, 500);
    expect(g.range(MacroKey.kcal), const Range(2500, 2700));
    expect(g.range(MacroKey.carbs).min, 290);
    expect(g.range(MacroKey.protein), base.range(MacroKey.protein));
  });

  test('gasto neto menor que el bruto', () {
    const s = CardioStats(distanceM: 50000, durationS: 7200, movingS: 7200);
    expect(estimateNetKcal(Discipline.cycling, s, 70)! < estimateKcal(Discipline.cycling, s, 70)!, isTrue);
  });

  group('meta de peso', () {
    test('bajar: lograda al quedar en o bajo la meta', () {
      const goal = BodyGoal(type: GoalType.lose, targetKg: 75, startDate: '2026-01-01');
      expect(goalReached(goal, 75.5), isFalse);
      expect(goalReached(goal, 74.2), isTrue);
      final stats = progressStats(const [WeightEntry(date: '2026-01-01', kg: 82), WeightEntry(date: '2026-11-20', kg: 74.2)], goal);
      expect(stats.reached, isTrue);
      expect(stats.percent, 100);
      expect(stats.eta, isNull);
    });

    test('mantener nunca se da por lograda', () {
      expect(goalReached(const BodyGoal(type: GoalType.maintain, targetKg: 75, startDate: '2026-01-01'), 75), isFalse);
    });
  });
}
