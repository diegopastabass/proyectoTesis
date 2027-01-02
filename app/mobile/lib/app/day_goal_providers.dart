/// Metas de comida que siguen al entrenamiento (R29.4). Se activan aparte: sin eso, las metas
/// son las que fijó la persona más el gasto de sus rutas.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/body/energy.dart';
import '../core/cardio/activity.dart';
import '../core/common/date.dart';
import '../core/nutrition/models.dart';
import '../core/nutrition/training_goals.dart';
import '../core/strength/calendar.dart';
import '../core/strength/models.dart' show Workout;
import '../core/strength/stats.dart';
import '../core/suggestions/week_plan.dart';
import '../core/suggestions/weekly_plan.dart';
import 'cardio_providers.dart';
import 'plan_providers.dart';
import 'providers.dart';

/// Día desde el que las metas siguen al entrenamiento; null si no lo siguen. Los días
/// anteriores conservan la meta que tenían. Vive en el teléfono.
class TrainingGoalsController extends Notifier<String?> {
  @override
  String? build() => ref.read(localStoreProvider).trainingGoalsSince;

  void set(bool on) {
    state = on ? ref.read(todayProvider) : null;
    ref.read(localStoreProvider).setTrainingGoalsSince(state);
  }
}

final trainingGoalsProvider = NotifierProvider<TrainingGoalsController, String?>(TrainingGoalsController.new);

/// Una sesión de fuerza olvidada abierta no dice cuánto se entrenó.
const _maxStrengthMinutes = 150;

/// Entrenamientos de un día: los hechos y, de hoy en adelante, los que pide el plan. null sin
/// el peso, que hace falta para saber el gasto.
final dayTrainingProvider = Provider.family<List<DaySession>?, String>((ref, date) {
  final kg = ref.watch(weightsProvider).value?.lastOrNull?.kg;
  if (kg == null || kg <= 0) return null;
  int clock(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return d.hour * 60 + d.minute;
  }

  final out = <DaySession>[
    for (final w in ref.watch(workoutsProvider).value ?? const <Workout>[])
      if (w.date == date)
        () {
          final minutes = workoutTotals(w).durationMin.clamp(10, _maxStrengthMinutes);
          return DaySession(kind: SessionKind.strength, name: w.name, minutes: minutes, kcal: netKcal(strengthMet(w.rpe), kg, minutes), done: true, at: clock(w.finishedAt));
        }(),
    for (final a in ref.watch(cardioActivitiesProvider).value ?? const <CardioActivity>[])
      if (a.date == date)
        DaySession(
          kind: SessionKind.cardio,
          name: a.title.isEmpty ? a.sportLabel : a.title,
          minutes: (a.stats.movingS / 60).round(),
          kcal: activityNetKcal(a, kg) ?? 0,
          done: true,
          easy: (a.rpe ?? 5) <= 4,
          at: clock(a.finishedAt),
        ),
  ];
  if (date.compareTo(ref.watch(todayProvider)) < 0) return out;
  final monday = weekStart(date);
  final progress = ref.watch(weekProgressProvider(monday));
  if (progress == null) return out;
  final names = ref.watch(weekNamesProvider(monday));
  for (final s in progress.week.sessions) {
    if (progress.week.dateOf(s) != date || progress.statusOf(s) != SessionStatus.pending) continue;
    final p = progress.week.tuned(s);
    final met = p.kind == SessionKind.strength ? strengthMet(p.rpe) : metByEffort(p.discipline ?? Discipline.running, null, p.rpe);
    out.add(DaySession(kind: p.kind, name: names[s.id] ?? p.title, minutes: p.minutes, kcal: netKcal(met, kg, p.minutes), done: false, easy: p.kind == SessionKind.cardio && !p.demanding));
  }
  return out;
});

/// La meta de un día y de dónde sale.
class DayTarget {
  const DayTarget({required this.base, required this.goals, required this.sessions, required this.balance, required this.outing});

  /// La que fijó la persona.
  final Goals base;
  final Goals goals;
  final List<DaySession> sessions;

  /// Lo que sube o baja por el reparto de la semana.
  final int balance;

  /// Lo que se suma por el cardio de hoy, hecho o por hacer.
  final int outing;
}

/// Cómo queda la meta de un día si sigue al entrenamiento (esté activado o no); null sin el
/// peso o sin metas.
final dayTargetProvider = Provider.family<DayTarget?, String>((ref, date) {
  final base = ref.watch(goalsProvider).value;
  final sessions = ref.watch(dayTrainingProvider(date));
  if (base == null || sessions == null) return null;
  final monday = weekStart(date);
  final addsRoutes = ref.watch(routeBonusEnabledProvider);
  final energy = [
    for (var i = 0; i < 7; i++)
      (ref.watch(dayTrainingProvider(addDays(monday, i))) ?? const <DaySession>[]).fold(0, (a, s) => a + (s.kind == SessionKind.strength || !addsRoutes ? s.kcal : 0)),
  ];
  final planned = !addsRoutes ? 0 : sessions.fold(0, (a, s) => a + (s.kind == SessionKind.cardio && !s.done ? s.kcal : 0));
  final outing = ref.watch(routeBonusKcalProvider(date)) + planned;
  final floor = ref.watch(formulaEnergyProvider)?.bmr ?? minDailyKcal;
  final shifted = shiftGoals(base, weekBalance(energy)[fromDateKey(date).weekday - 1], floor: floor);
  return DayTarget(
    base: base,
    goals: addRouteBonus(shifted, outing),
    sessions: sessions,
    balance: (shifted.range(MacroKey.kcal).min - base.range(MacroKey.kcal).min).round(),
    outing: outing,
  );
});
