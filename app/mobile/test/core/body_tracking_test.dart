import 'package:asistente_deportivo/app/body_providers.dart';
import 'package:asistente_deportivo/core/activity/calendar.dart';
import 'package:asistente_deportivo/core/body/energy.dart';
import 'package:asistente_deportivo/core/body/measurements.dart';
import 'package:asistente_deportivo/core/body/photos.dart';
import 'package:asistente_deportivo/core/body/progress.dart';
import 'package:asistente_deportivo/core/body/trend.dart';
import 'package:asistente_deportivo/core/body/weekly_review.dart';
import 'package:asistente_deportivo/core/common/date.dart';
import 'package:asistente_deportivo/core/nutrition/goals.dart';
import 'package:asistente_deportivo/core/nutrition/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lunes; la semana que se revisa va del 2026-06-01 al 2026-06-07.
const _today = '2026-06-08';

/// Registros de las últimas cuatro semanas: `kcal` cada día y el peso cambiando `perDay`.
({List<LoggedDay> days, List<WeightEntry> weights}) _month({double kcal = 2200, double start = 80, double perDay = 0, int every = 2}) => (
      days: [for (var i = 1; i <= 28; i++) LoggedDay(date: addDays(_today, -i), entries: 4, kcal: kcal, onTime: true)],
      weights: [for (var i = 28; i >= 0; i -= every) WeightEntry(date: addDays(_today, -i), kg: start + perDay * (28 - i))],
    );

Goals _goals(double min, double max) => Goals(
      ranges: {for (final k in MacroKey.values) k: k == MacroKey.kcal ? Range(min, max) : defaultGoals.range(k)},
      weights: defaultGoals.weights,
    );

void main() {
  group('tendencia del peso', () {
    test('un salto de un día casi no la mueve', () {
      final entries = [for (var i = 0; i < 20; i++) WeightEntry(date: addDays('2026-01-01', i), kg: i == 15 ? 82 : 80)];
      final points = smoothWeights(entries);
      expect(points[14].trend, closeTo(80, 0.001));
      expect(points[15].kg, 82);
      expect(points[15].trend, closeTo(80.2, 0.001));
      expect(points.last.trend, lessThan(80.2));
    });

    test('después de días sin pesarse, el registro nuevo pesa más', () {
      List<WeightEntry> after(int days) => [
            for (var i = 0; i < 10; i++) WeightEntry(date: addDays('2026-01-01', i), kg: 80),
            WeightEntry(date: addDays('2026-01-10', days), kg: 78),
          ];
      expect(smoothWeights(after(1)).last.trend, closeTo(79.8, 0.001));
      expect(smoothWeights(after(14)).last.trend, lessThan(78.6));
    });

    test('sigue un cambio sostenido y ordena los registros', () {
      final entries = [for (var i = 59; i >= 0; i--) WeightEntry(date: addDays('2026-01-01', i), kg: 80 - i * 0.05)];
      final points = smoothWeights(entries);
      expect([points.first.date, points.last.date], ['2026-01-01', addDays('2026-01-01', 59)]);
      // Va detrás del peso, a menos de medio kilo.
      expect(points.last.trend - points.last.kg, inInclusiveRange(0.1, 0.5));
      expect(trendOn(points, '2025-12-31'), isNull);
      expect(trendOn(points, '2027-01-01'), points.last.trend);
    });

    test('sin registros no hay tendencia', () => expect(smoothWeights(const []), isEmpty));
  });

  group('revisión de la semana', () {
    test('revisa la última semana completa, de lunes a domingo', () {
      final m = _month();
      for (final today in [_today, '2026-06-10', '2026-06-14']) {
        final r = weeklyReview(today: today, days: m.days, weights: m.weights, goals: _goals(2100, 2300), goal: GoalType.maintain);
        expect([r.from, r.to], ['2026-06-01', '2026-06-07']);
        expect(r.loggedDays, 7);
        expect(r.avgKcal, 2200);
      }
    });

    test('con el gasto igual a la meta no propone nada', () {
      final m = _month(kcal: 2200);
      final r = weeklyReview(today: _today, days: m.days, weights: m.weights, goals: _goals(2090, 2310), goal: GoalType.maintain);
      expect(r.advice, ReviewAdvice.keep);
      expect(r.proposed, isNull);
      expect(r.change, closeTo(0, 0.01));
    });

    test('un cambio grande se hace de a poco, hacia los dos lados', () {
      final m = _month(kcal: 2200);
      final up = weeklyReview(today: _today, days: m.days, weights: m.weights, goals: _goals(1600, 1800), goal: GoalType.maintain);
      expect(up.advice, ReviewAdvice.raise);
      expect(up.limited, isTrue);
      final range = up.proposed!.range(MacroKey.kcal);
      expect((range.min + range.max) / 2, closeTo(1700 + maxWeeklyStepKcal, 10));

      final down = weeklyReview(today: _today, days: m.days, weights: m.weights, goals: _goals(2600, 2800), goal: GoalType.maintain);
      expect(down.advice, ReviewAdvice.lower);
      final lower = down.proposed!.range(MacroKey.kcal);
      expect((lower.min + lower.max) / 2, closeTo(2700 - maxWeeklyStepKcal, 10));
    });

    test('nunca propone comer menos que el gasto en reposo', () {
      final m = _month(kcal: 1700);
      final r = weeklyReview(today: _today, days: m.days, weights: m.weights, goals: _goals(1550, 1650), goal: GoalType.lose, restingKcal: 1600);
      expect(r.floored, isTrue);
      expect(r.advice, ReviewAdvice.keep);
      expect(r.proposed, isNull);
    });

    test('sin registros suficientes no ajusta, y dice cuánto lleva', () {
      final m = _month();
      final r = weeklyReview(today: _today, days: m.days.take(5), weights: m.weights.reversed.take(2).toList(), goals: _goals(1600, 1800), goal: GoalType.maintain);
      expect(r.advice, ReviewAdvice.unknown);
      expect(r.proposed, isNull);
      expect(r.progress.loggedDays, 5);
      expect(r.progress.weighIns, 2);
      expect(r.loggedDays, 5);
    });

    test('avisa cuando se baja más de 1 % por semana, y no cuando es más lento', () {
      final fast = _month(kcal: 1500, perDay: -0.18);
      expect(weeklyReview(today: _today, days: fast.days, weights: fast.weights, goals: _goals(1500, 1700), goal: GoalType.lose).tooFast, isTrue);
      final slow = _month(kcal: 1800, perDay: -0.06);
      expect(weeklyReview(today: _today, days: slow.days, weights: slow.weights, goals: _goals(1700, 1900), goal: GoalType.lose).tooFast, isFalse);
    });

    test('una semana sin nada anotado queda vacía', () {
      final r = weeklyReview(today: _today, days: const [], weights: const [], goals: defaultGoals, goal: GoalType.maintain);
      expect(r.empty, isTrue);
      expect(r.change, isNull);
      expect(r.avgKcal, isNull);
    });

    test('la respuesta vale solo para su semana', () {
      final m = _month();
      WeeklyReview on(String today) => weeklyReview(today: today, days: m.days, weights: m.weights, goals: defaultGoals, goal: GoalType.maintain);
      final answer = ReviewAnswer.fromMap(ReviewAnswer(week: on(_today).from, changed: true).toMap());
      expect(answer.changed, isTrue);
      expect(answer.answers(on('2026-06-12')), isTrue);
      expect(answer.answers(on('2026-06-15')), isFalse);
      expect(const ReviewAnswer().answers(on(_today)), isFalse);
    });

    test('en «Hoy» se ofrece de lunes a miércoles', () {
      expect([for (var i = 0; i < 7; i++) reviewWeekday(addDays(_today, i))], [true, true, true, false, false, false, false]);
    });
  });

  group('metas seguras', () {
    test('con comidas a medias no se usa un gasto menor que el de reposo', () {
      final half = _month(kcal: 1300);
      expect(observedEnergy(half.days, half.weights, _today)!.tdee, 1300);
      expect(observedEnergy(half.days, half.weights, _today, restingKcal: 1650), isNull);
      final r = weeklyReview(today: _today, days: half.days, weights: half.weights, goals: _goals(1900, 2100), goal: GoalType.lose, restingKcal: 1650);
      expect(r.advice, ReviewAdvice.unknown);
      expect(r.proposed, isNull);
    });

    test('ninguna meta sugerida queda bajo el reposo ni sin carbohidratos', () {
      for (final kg in [50.0, 70.0, 95.0]) {
        for (final tdee in [1250, 1500, 2000]) {
          final g = suggestGoals(tdee: tdee, kg: kg, goal: GoalType.lose, current: defaultGoals, restingKcal: 1500);
          final kcal = g.range(MacroKey.kcal);
          expect((kcal.min + kcal.max) / 2, greaterThanOrEqualTo(1490), reason: '$kg kg, $tdee kcal');
          expect(g.range(MacroKey.carbs).max, greaterThan(0), reason: '$kg kg, $tdee kcal');
        }
      }
      final unknown = suggestGoals(tdee: 1250, kg: 60, goal: GoalType.lose, current: defaultGoals).range(MacroKey.kcal);
      expect((unknown.min + unknown.max) / 2, closeTo(minDailyKcal, 10));
    });
  });

  group('medidas', () {
    test('brazo, muslo y pantorrilla guardan cada lado y su promedio', () {
      final e = MeasurementEntry.of('2026-03-01', {BodyMeasure.waist: 80}, {
        BodyMeasure.arm: {Side.left: 34, Side.right: 35},
        BodyMeasure.calf: {Side.right: 38},
      });
      expect(e.value(BodyMeasure.waist), 80);
      expect(e.value(BodyMeasure.arm), 34.5);
      expect(e.value(BodyMeasure.arm, Side.left), 34);
      expect(e.value(BodyMeasure.calf), 38);
      expect(e.value(BodyMeasure.calf, Side.left), isNull);
      final again = MeasurementEntry.fromMap('2026-03-01', e.toMap());
      expect(again.value(BodyMeasure.arm, Side.right), 35);
      expect(again.value(BodyMeasure.arm), 34.5);
    });

    test('las medidas antiguas, sin lado, siguen en el historial', () {
      final entries = [
        MeasurementEntry.fromMap('2026-01-01', {'arm': 33, 'waist': 84}),
        MeasurementEntry.of('2026-02-01', const {}, {BodyMeasure.arm: {Side.left: 34, Side.right: 36}}),
      ];
      expect(measureHistory(entries, BodyMeasure.arm), [('2026-01-01', 33.0), ('2026-02-01', 35.0)]);
      expect(measureHistory(entries, BodyMeasure.arm, Side.left), [('2026-02-01', 34.0)]);
      expect(measureSummary(entries, BodyMeasure.arm)!.change, 2);
      expect(lastSides(entries, BodyMeasure.arm), (date: '2026-02-01', left: 34.0, right: 36.0));
      expect(lastSides(entries, BodyMeasure.waist), isNull);
    });
  });

  group('fotos', () {
    test('se compara la misma pose, y sin ella la primera con la última', () {
      const f = PhotoPose.front, s = PhotoPose.side, b = PhotoPose.back;
      expect(defaultPair(const [f]), isNull);
      expect(defaultPair(const [null, null, null]), (before: 0, after: 2));
      expect(defaultPair(const [f, s, b, s]), (before: 1, after: 3));
      expect(defaultPair(const [s, f, s, f, b]), (before: 1, after: 3));
      expect(defaultPair(const [f, s]), (before: 0, after: 1));
      expect([PhotoPose.tryParse('side'), PhotoPose.tryParse('x'), PhotoPose.tryParse(null)], [s, null, null]);
    });
  });
}
