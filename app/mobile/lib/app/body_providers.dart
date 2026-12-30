/// Seguimiento corporal: tendencia del peso y revisión de la semana (R25).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/body/progress.dart';
import '../core/body/trend.dart';
import '../core/body/weekly_review.dart';
import '../core/common/date.dart';
import '../data/repositories.dart';
import 'providers.dart';

/// Peso y tendencia en cada registro, del más antiguo al más reciente.
final weightTrendProvider = Provider<List<WeightTrendPoint>>((ref) => smoothWeights(ref.watch(weightsProvider).value ?? const []));

/// La semana pasada, lista para revisar; null mientras cargan los datos.
final weeklyReviewProvider = Provider<WeeklyReview?>((ref) {
  final days = ref.watch(loggedDaysProvider).value;
  final weights = ref.watch(weightsProvider).value;
  final goals = ref.watch(goalsProvider).value;
  if (days == null || weights == null || goals == null) return null;
  final today = ref.watch(todayProvider);
  return weeklyReview(
    today: today,
    days: days,
    weights: weights,
    goals: goals,
    goal: ref.watch(bodyGoalProvider).value?.type ?? GoalType.maintain,
    restingKcal: ref.watch(formulaEnergyProvider)?.bmr,
    routeKcal: ref.watch(routeWindowKcalProvider),
  );
});

/// Lo que se respondió a la última revisión; null mientras no se sabe.
final reviewAnswerProvider = Provider<ReviewAnswer?>((ref) => switch (ref.watch(settingsDocProvider(SettingsDoc.review)).value) {
      final m? => ReviewAnswer.fromMap(m),
      null => null,
    });

/// Hay una semana por revisar: con registros y sin responder.
final reviewPendingProvider = Provider<bool>((ref) {
  final review = ref.watch(weeklyReviewProvider);
  final answer = ref.watch(reviewAnswerProvider);
  return review != null && answer != null && !review.empty && !answer.answers(review);
});

/// En «Hoy» se invita los primeros días de la semana; después queda solo en Progreso, para
/// no insistir a quien no la quiere hacer.
bool reviewWeekday(String today) => fromDateKey(today).weekday <= DateTime.wednesday;

class ReviewActions {
  ReviewActions(this._ref);

  final Ref _ref;

  /// Cambia las metas solo si la persona lo acepta (R25.3) y deja la semana revisada.
  Future<void> answer(WeeklyReview review, {required bool change}) async {
    if (change && review.proposed != null) await _ref.read(nutritionActionsProvider).saveGoals(review.proposed!);
    await saveSettingsDoc(_ref, SettingsDoc.review, ReviewAnswer(week: review.from, changed: change).toMap());
  }
}

final reviewActionsProvider = Provider<ReviewActions>(ReviewActions.new);
