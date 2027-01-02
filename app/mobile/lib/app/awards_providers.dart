/// Mapa corporal, recuperación, rangos, medallas y desafío del mes. Todo sale del
/// historial; aquí solo se junta y se recuerda lo que la persona eligió.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/awards/medals.dart';
import '../core/awards/monthly.dart';
import '../core/awards/options.dart';
import '../core/awards/ranks.dart';
import '../core/body/energy.dart';
import '../core/strength/balance.dart';
import '../core/strength/models.dart';
import '../core/strength/muscles.dart';
import '../core/training/recovery.dart';
import '../data/repositories.dart';
import 'cardio_providers.dart';
import 'language.dart';
import 'providers.dart';

// ---------------------------------------------------------------------------
// Músculos
// ---------------------------------------------------------------------------

/// Series por músculo de un período (null mientras cargan).
final periodMusclesProvider = Provider.family<MuscleSets?, MusclePeriod>((ref, period) {
  final data = ref.watch(strengthDataProvider).value;
  return data == null ? null : periodMuscleSets(data.workouts, data.exercise, period, ref.watch(todayProvider));
});

/// Lo que la persona dijo de sus músculos.
final muscleFeelsProvider = Provider<Map<String, MuscleFeel>>((ref) => feelsFromMap(ref.watch(settingsDocProvider(SettingsDoc.recovery)).value ?? const {}));

/// Recuperación estimada de cada músculo ahora. Los que no aparecen están descansados.
final recoveryProvider = Provider<Map<String, MuscleRecovery>>((ref) {
  // Cambia con las horas: se recalcula al volver a la app.
  ref.watch(reminderClockProvider);
  final data = ref.watch(strengthDataProvider).value;
  if (data == null) return const {};
  return muscleRecovery(
    workouts: data.workouts,
    activities: ref.watch(cardioActivitiesProvider).value ?? const [],
    exercise: data.exercise,
    now: ref.watch(clockProvider)(),
    feels: ref.watch(muscleFeelsProvider),
  );
});

/// La parte del cuerpo que quedó atrás; null si no hay o si ya se cerró el aviso esta semana.
final partGapProvider = Provider<PartGap?>((ref) {
  final data = ref.watch(strengthDataProvider).value;
  if (data == null) return null;
  final gap = untrainedPart(data.workouts, data.exercise, ref.watch(todayProvider));
  return gap == null || ref.watch(gapDismissedProvider) == gap.week ? null : gap;
});

/// Semana (su lunes) en que se cerró el aviso de la parte sin entrenar.
class GapDismissed extends Notifier<String?> {
  @override
  String? build() => ref.read(localStoreProvider).gapDismissedWeek;

  void dismiss(String week) {
    state = week;
    ref.read(localStoreProvider).setGapDismissedWeek(week);
  }
}

final gapDismissedProvider = NotifierProvider<GapDismissed, String?>(GapDismissed.new);

// ---------------------------------------------------------------------------
// Rangos y medallas
// ---------------------------------------------------------------------------

/// Rangos con las sesiones que se le pasen: para comparar el antes y el después.
Ranks ranksWith(Ref ref, StrengthData data, Iterable<Workout> workouts) => computeRanks(
      workouts: workouts,
      exercise: data.exercise,
      today: ref.watch(todayProvider),
      weights: ref.watch(weightsProvider).value ?? const [],
      sex: ref.watch(bodyProfileProvider).value?.sex,
      pauses: ref.watch(awardOptionsProvider).value?.pauses ?? const [],
    );

final ranksProvider = Provider<AsyncValue<Ranks>>((ref) {
  final data = ref.watch(strengthDataProvider);
  final weights = ref.watch(weightsProvider);
  final body = ref.watch(bodyProfileProvider);
  final options = ref.watch(awardOptionsProvider);
  return combineAsync([data, weights, body, options], () => ranksWith(ref, data.requireValue, data.requireValue.workouts));
});

/// Lo que cambió una sesión: los puntos que sumó cada parte y los rangos nuevos por celebrar.
class SessionAwards {
  const SessionAwards({required this.points, required this.fresh, required this.ranks});

  final Map<String, double> points;
  final List<NewRank> fresh;
  final Ranks ranks;
}

final sessionAwardsProvider = Provider.autoDispose.family<SessionAwards?, String>((ref, workoutId) {
  final data = ref.watch(strengthDataProvider).value;
  final ranks = ref.watch(ranksProvider).value;
  final options = ref.watch(awardOptionsProvider).value;
  if (data == null || ranks == null || options == null) return null;
  final before = ranksWith(ref, data, data.workouts.where((w) => w.id != workoutId));
  return SessionAwards(
    points: pointsEarned(ranks, before),
    // Sin nada visto aún, lo que ya tenía antes de esta sesión no es nuevo (R20.8).
    fresh: newRanks(ranks.snapshot, options.seen ?? before.snapshot),
    ranks: ranks,
  );
});

final medalsProvider = Provider<AsyncValue<List<Medal>>>((ref) {
  ref.watch(languageProvider);
  final data = ref.watch(strengthDataProvider);
  final ranks = ref.watch(ranksProvider);
  final cardio = ref.watch(cardioActivitiesProvider);
  final days = ref.watch(loggedDaysProvider);
  return combineAsync([data, ranks, cardio, days], () => buildMedals(
        ranks: ranks.requireValue,
        workouts: data.requireValue.workouts,
        cardio: cardio.requireValue,
        days: days.requireValue,
        exercise: data.requireValue.exercise,
        today: ref.watch(todayProvider),
        weights: ref.watch(weightsProvider).value ?? const [],
        sex: ref.watch(bodyProfileProvider).value?.sex,
      ));
});

/// Las medallas que se ganaron con una sesión o una ruta, por su id. Los rangos van aparte, con los
/// puntos de la sesión.
final wonMedalsProvider = Provider.autoDispose.family<List<Medal>, String>((ref, sourceId) => [
      if (ref.watch(ranksVisibleProvider))
        for (final m in ref.watch(medalsProvider).value ?? const <Medal>[])
          if (m.earned && m.kind != MedalKind.rank && (m.workoutId == sourceId || m.activityId == sourceId)) m,
    ]);

// ---------------------------------------------------------------------------
// Desafío del mes
// ---------------------------------------------------------------------------

final monthlyAnswerProvider = Provider<MonthlyAnswer?>((ref) => MonthlyAnswer.fromMap(ref.watch(settingsDocProvider(SettingsDoc.challenge)).value ?? const {}));

/// Lo que se puede proponer este mes, en su orden.
final monthlyGoalsProvider = Provider<List<MonthlyGoal>>((ref) => monthlyGoals(
      ref.watch(todayProvider),
      workouts: ref.watch(workoutsProvider).value ?? const [],
      cardio: ref.watch(cardioActivitiesProvider).value ?? const [],
      days: ref.watch(loggedDaysProvider).value ?? const [],
    ));

/// El desafío del mes, propuesto o aceptado; null si la persona no quiso o aún carga.
final monthlyChallengeProvider = Provider<MonthlyChallenge?>((ref) {
  final workouts = ref.watch(workoutsProvider).value;
  final cardio = ref.watch(cardioActivitiesProvider).value;
  final days = ref.watch(loggedDaysProvider).value;
  if (workouts == null || cardio == null || days == null || !ref.watch(settingsDocProvider(SettingsDoc.challenge)).hasValue) return null;
  return monthlyChallenge(ref.watch(todayProvider), answer: ref.watch(monthlyAnswerProvider), workouts: workouts, cardio: cardio, days: days);
});

// ---------------------------------------------------------------------------
// Acciones
// ---------------------------------------------------------------------------

class AwardsActions {
  AwardsActions(this._ref);

  final Ref _ref;

  String get _today => _ref.read(todayProvider);

  Future<void> _options(AwardOptions Function(AwardOptions o) change) async {
    final current = await readSettingsDoc(_ref, SettingsDoc.awards);
    await saveSettingsDoc(_ref, SettingsDoc.awards, change(AwardOptions.fromMap(current)).toMap());
  }

  Future<void> setShowRanks(bool on) => _options((o) => o.copyWith(showRanks: on));

  Future<void> setShowStreak(bool on) => _options((o) => o.copyWith(showStreak: on));

  Future<void> setPaused(bool on) => _options((o) => on ? o.paused(_today) : o.resumed(_today));

  /// Los rangos de ahora quedan vistos: no se vuelven a celebrar.
  Future<void> markSeen(Ranks ranks) => _options((o) => o.withSeen(ranks.snapshot));

  Future<void> _feels(void Function(Map<String, dynamic> m) change) async {
    final m = {...await readSettingsDoc(_ref, SettingsDoc.recovery)};
    change(m);
    await saveSettingsDoc(_ref, SettingsDoc.recovery, m);
  }

  /// "Lo siento cargado" o "lo siento bien" (R19.4).
  Future<void> setFeel(String muscle, {required bool loaded}) =>
      _feels((m) => m[muscle] = MuscleFeel(loaded: loaded, at: DateTime.now().millisecondsSinceEpoch).toMap());

  Future<void> clearFeel(String muscle) => _feels((m) => m.remove(muscle));

  Future<void> answerChallenge(MonthlyGoal? goal) =>
      saveSettingsDoc(_ref, SettingsDoc.challenge, MonthlyAnswer(month: _today.substring(0, 7), goal: goal).toMap());
}

final awardsActionsProvider = Provider<AwardsActions>(AwardsActions.new);

/// Sexo con que se comparan las marcas; null si no está en el perfil.
final comparedSexProvider = Provider<Sex?>((ref) => ref.watch(bodyProfileProvider).value?.sex);
