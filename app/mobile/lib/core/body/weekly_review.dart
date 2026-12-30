/// Revisión de la semana (R25.2, R25.3): qué pasó con el peso y la comida, cuánto se gasta de
/// verdad y si conviene ajustar las metas. Lo que falta para saberlo se dice, no se inventa.
///
/// El ajuste solo se propone con el gasto medido en los registros propios (ver
/// `observedEnergy`): cambiar la meta con una fórmula general no aportaría nada nuevo.
library;

import 'dart:math' as math;

import '../activity/calendar.dart';
import '../common/date.dart';
import '../common/numbers.dart';
import '../nutrition/models.dart';
import '../strength/calendar.dart' show weekStart;
import 'energy.dart';
import 'progress.dart';
import 'trend.dart';

/// Lo más que cambian las calorías en una revisión: ajustes chicos y seguidos, no saltos.
const maxWeeklyStepKcal = 150;

/// Con una diferencia menor que esta, la meta actual sirve igual.
const minWeeklyStepKcal = 50;

/// Bajar más rápido que esto (parte del peso por semana) cuesta músculo.
const fastLossPerWeek = 0.01;

enum ReviewAdvice {
  /// Las metas siguen bien.
  keep,
  raise,
  lower,

  /// Aún no hay registros suficientes para ajustar.
  unknown,
}

class WeeklyReview {
  const WeeklyReview({
    required this.from,
    required this.to,
    required this.logged,
    required this.avgKcal,
    required this.weighIns,
    required this.trendBefore,
    required this.trendAfter,
    required this.observed,
    required this.progress,
    required this.advice,
    this.proposed,
    this.limited = false,
    this.floored = false,
    this.tooFast = false,
  });

  /// Lunes y domingo de la semana revisada.
  final String from;
  final String to;

  /// Días de la semana con comida anotada, de lunes a domingo.
  final List<bool> logged;

  /// Promedio de los días anotados.
  final int? avgKcal;
  final int weighIns;

  /// Tendencia del peso al empezar y al terminar la semana.
  final double? trendBefore;
  final double? trendAfter;

  /// Gasto medido con los registros de las últimas cuatro semanas; null si aún no alcanza.
  final ObservedEnergy? observed;

  /// Lo que se lleva para poder medirlo.
  final ObservedProgress progress;
  final ReviewAdvice advice;

  /// Metas nuevas; null si no hay nada que cambiar.
  final Goals? proposed;

  /// El cambio que correspondía era mayor y se hace de a poco.
  final bool limited;

  /// No se propone comer menos que el gasto en reposo.
  final bool floored;

  /// Se está bajando más rápido de lo que conviene.
  final bool tooFast;

  int get loggedDays => logged.where((d) => d).length;

  double? get change => trendBefore == null || trendAfter == null ? null : trendAfter! - trendBefore!;

  bool get empty => loggedDays == 0 && weighIns == 0;
}

double _mid(Range r) => (r.min + r.max) / 2;

/// La semana completa anterior a `today`. `restingKcal`: gasto en reposo, si se conoce.
WeeklyReview weeklyReview({
  required String today,
  required Iterable<LoggedDay> days,
  required List<WeightEntry> weights,
  required Goals goals,
  required GoalType goal,
  int? restingKcal,
  double routeKcal = 0,
}) {
  final from = addDays(weekStart(today), -7);
  final to = addDays(from, 6);
  bool inWeek(String d) => d.compareTo(from) >= 0 && d.compareTo(to) <= 0;
  final week = {for (final d in days) if (inWeek(d.date) && d.entries > 0) d.date: d};
  final kcal = [for (final d in week.values) if (d.kcal > 0) d.kcal];
  final smooth = smoothWeights(weights);
  final before = trendOn(smooth, addDays(from, -1)) ?? smooth.where((p) => inWeek(p.date)).firstOrNull?.trend;
  final after = trendOn(smooth, to);
  final observed = observedEnergy(days, weights, today, routeKcal: routeKcal, restingKcal: restingKcal);
  final kg = smooth.lastOrNull?.trend;

  var advice = ReviewAdvice.unknown;
  Goals? proposed;
  var limited = false, floored = false;
  if (observed != null && kg != null) {
    final factor = goalFactor[goal]!;
    final now = _mid(goals.range(MacroKey.kcal));
    var target = observed.tdee * factor;
    if (restingKcal != null && target < restingKcal) {
      target = restingKcal.toDouble();
      floored = true;
    }
    if ((target - now).abs() < minWeeklyStepKcal) {
      advice = ReviewAdvice.keep;
    } else {
      advice = target > now ? ReviewAdvice.raise : ReviewAdvice.lower;
      if ((target - now).abs() > maxWeeklyStepKcal) {
        limited = true;
        target = now + (target > now ? maxWeeklyStepKcal : -maxWeeklyStepKcal);
      }
      proposed = suggestGoals(tdee: jsRound(target / factor), kg: kg, goal: goal, current: goals, restingKcal: restingKcal);
    }
  }

  final rate = observed?.ratePerWeek;
  return WeeklyReview(
    from: from,
    to: to,
    logged: [for (var i = 0; i < 7; i++) week.containsKey(addDays(from, i))],
    avgKcal: kcal.isEmpty ? null : jsRound(kcal.reduce((a, b) => a + b) / kcal.length),
    weighIns: weights.where((w) => inWeek(w.date)).length,
    trendBefore: before,
    trendAfter: after == null || before == null ? null : after,
    observed: observed,
    progress: observedProgress(days, weights, today),
    advice: advice,
    proposed: proposed,
    limited: limited,
    floored: floored,
    tooFast: rate != null && kg != null && rate < -math.max(0.1, kg * fastLossPerWeek),
  );
}

/// Qué se respondió a la última revisión.
class ReviewAnswer {
  const ReviewAnswer({this.week, this.changed = false});

  factory ReviewAnswer.fromMap(Map<String, dynamic> m) => ReviewAnswer(week: m['week'] as String?, changed: m['changed'] == true);

  /// Lunes de la semana revisada.
  final String? week;

  /// Aceptó las metas nuevas.
  final bool changed;

  bool answers(WeeklyReview r) => week == r.from;

  Map<String, dynamic> toMap() => {'week': week, 'changed': changed};
}
