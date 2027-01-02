/// La semana en curso con lo que la persona cambió y lo que cumplió, el ajuste semanal del
/// volumen y la preparación del día (R29, R35).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/common/date.dart';
import '../core/strength/calendar.dart';
import '../core/strength/models.dart';
import '../core/strength/plan.dart';
import '../core/strength/preview.dart';
import '../core/suggestions/race.dart';
import '../core/suggestions/readiness.dart';
import '../core/suggestions/volume.dart';
import '../core/suggestions/week_plan.dart';
import '../core/suggestions/weekly_plan.dart';
import '../core/training/load.dart';
import '../data/repositories.dart';
import '../l10n/l10n.dart';
import '../platform/capability.dart';
import '../platform/health/health_service.dart';
import '../platform/platform_providers.dart';
import 'cardio_providers.dart';
import 'language.dart';
import 'providers.dart';
import 'race_providers.dart';

// ---------------------------------------------------------------------------
// La semana
// ---------------------------------------------------------------------------

/// Semanas con cambios propios (su lunes → lo guardado).
final savedWeeksProvider = Provider<Map<String, dynamic>>((ref) => ref.watch(settingsDocProvider(SettingsDoc.weeks)).value ?? const {});

/// Lunes de la semana en curso.
final thisMondayProvider = Provider<String>((ref) => weekStart(ref.watch(todayProvider)));

/// La semana que parte en ese lunes; null sin plan.
final planWeekProvider = Provider.family<PlanWeek?, String>((ref, monday) {
  final plan = ref.watch(weeklyPlanProvider).value;
  return plan == null ? null : PlanWeek.of(plan, monday, ref.watch(savedWeeksProvider), template: ref.watch(raceTemplateProvider(monday)));
});

/// Lo cumplido de esa semana; null sin plan o mientras cargan los registros.
final weekProgressProvider = Provider.family<WeekProgress?, String>((ref, monday) {
  final plan = ref.watch(weeklyPlanProvider).value;
  final week = ref.watch(planWeekProvider(monday));
  final workouts = ref.watch(workoutsProvider).value;
  final cardio = ref.watch(cardioActivitiesProvider).value;
  if (plan == null || week == null || workouts == null || cardio == null) return null;
  final training = ref.watch(trainingPlanProvider).value ?? const TrainingPlan();
  return weekProgress(
    week,
    workouts: workouts,
    cardio: cardio,
    today: ref.watch(todayProvider),
    routines: sessionRoutines([for (final s in week.sessions) s.session], plan: plan, training: training, rotate: false),
  );
});

/// Lo que viene en los próximos siete días, sin lo cumplido ni lo saltado.
final upcomingPlanProvider = Provider<WeeklyPlan?>((ref) {
  final plan = ref.watch(weeklyPlanProvider).value;
  final monday = ref.watch(thisMondayProvider);
  final next = ref.watch(planWeekProvider(addDays(monday, 7)));
  if (plan == null || next == null) return null;
  final current = ref.watch(weekProgressProvider(monday));
  // Mientras cargan los registros vale el plan tal cual.
  return current == null ? plan : upcomingPlan(plan, current: current, next: next);
});

/// Rutina de cada sesión de fuerza de [upcomingPlanProvider].
final upcomingRoutinesProvider = Provider<Map<String, String>>((ref) {
  final plan = ref.watch(weeklyPlanProvider).value;
  final upcoming = ref.watch(upcomingPlanProvider);
  if (plan == null || upcoming == null) return const {};
  return sessionRoutines(
    inOrderFrom(upcoming.sessions, fromDateKey(ref.watch(todayProvider)).weekday),
    plan: plan,
    training: ref.watch(trainingPlanProvider).value ?? const TrainingPlan(),
    workouts: ref.watch(workoutsProvider).value ?? const [],
  );
});

/// Nombre de cada sesión de [upcomingPlanProvider].
final upcomingNamesProvider = Provider<Map<String, String>>((ref) {
  ref.watch(languageProvider);
  return _names(ref.watch(upcomingPlanProvider)?.sessions ?? const [], ref.watch(upcomingRoutinesProvider), ref.watch(routinesProvider).value);
});

/// Nombre de cada sesión de una semana: el de su rutina o, si ya se hizo, el de lo que se hizo.
final weekNamesProvider = Provider.family<Map<String, String>, String>((ref, monday) {
  ref.watch(languageProvider);
  final sessions = [for (final s in ref.watch(planWeekProvider(monday))?.sessions ?? const <WeekSession>[]) s.session];
  final done = ref.watch(weekProgressProvider(monday))?.done ?? const {};
  return {
    ..._names(sessions, ref.watch(weekRoutinesProvider(monday)), ref.watch(routinesProvider).value),
    for (final e in done.entries)
      if (e.value.kind == SessionKind.strength) e.key: e.value.name,
  };
});

Map<String, String> _names(Iterable<PlannedSession> sessions, Map<String, String> routines, List<Routine>? all) {
  final byId = {for (final r in all ?? const <Routine>[]) r.id: r.name};
  return {
    for (final s in sessions)
      s.id: s.kind == SessionKind.cardio
          ? s.title
          // En una rotación, la rutina de una que no se sabe cuándo se hará no está decidida.
          : byId[routines[s.id]] ?? (routines.containsKey(s.id) || s.title.isEmpty ? l10n.nav.strength : s.title),
  };
}

/// Rutina de cada sesión por hacer de una semana (la actual o la próxima).
final weekRoutinesProvider = Provider.family<Map<String, String>, String>((ref, monday) {
  final plan = ref.watch(weeklyPlanProvider).value;
  final week = ref.watch(planWeekProvider(monday));
  if (plan == null || week == null) return const {};
  final training = ref.watch(trainingPlanProvider).value ?? const TrainingPlan();
  final workouts = ref.watch(workoutsProvider).value ?? const <Workout>[];
  Map<String, String> of(Iterable<WeekSession> sessions, {int turns = 0}) =>
      sessionRoutines([for (final s in sessions) s.session], plan: plan, training: training, workouts: workouts, turns: turns);

  final current = ref.watch(thisMondayProvider);
  final progress = ref.watch(weekProgressProvider(current));
  bool pending(WeekSession s) => progress == null || progress.statusOf(s) == SessionStatus.pending;
  if (monday != current) {
    final before = ref.watch(planWeekProvider(current))?.sessions.where((s) => s.session.kind == SessionKind.strength && pending(s)).length ?? 0;
    return of(week.sessions.where((s) => !s.skipped), turns: before);
  }
  return {
    // Las que quedaron pendientes solo tienen rutina si es fija: en una rotación, la que toca
    // es la de la próxima que se haga.
    for (final s in week.sessions)
      if (!pending(s)) s.id: '',
    ...sessionRoutines([for (final s in week.sessions) s.session], plan: plan, training: training, rotate: false),
    ...of(week.sessions.where(pending)),
  };
});

// ---------------------------------------------------------------------------
// Ajuste semanal
// ---------------------------------------------------------------------------

/// Carga reciente sobre la habitual al terminar un día; null con menos de 28 días de historial.
final loadRatioProvider = Provider.family<double?, String>((ref, date) {
  final workouts = ref.watch(workoutsProvider).value;
  final cardio = ref.watch(cardioActivitiesProvider).value;
  if (workouts == null || cardio == null) return null;
  final series = trainingLoad(workouts: workouts, activities: cardio, to: date);
  return series.reliable ? series.last?.total.ratio : null;
});

/// Lo que se respondió al ajuste de esta semana; null si falta responder.
final volumeAnswerProvider = Provider<VolumeAnswer?>((ref) => VolumeAnswer.fromMap(ref.watch(savedWeeksProvider)[ref.watch(thisMondayProvider)]));

/// Propuesta de la semana con las semanas completas que llevan este plan; null si aún no hay
/// ninguna.
final volumeProposalProvider = Provider<VolumeProposal?>((ref) {
  ref.watch(languageProvider);
  final plan = ref.watch(weeklyPlanProvider).value;
  final workouts = ref.watch(workoutsProvider).value;
  final cardio = ref.watch(cardioActivitiesProvider).value;
  if (plan == null || workouts == null || cardio == null) return null;
  final monday = ref.watch(thisMondayProvider);
  // La carrera ya hace más suave esta semana.
  if (ref.watch(raceTemplateProvider(monday))?.light ?? false) return null;
  final checkins = ref.watch(checkinsProvider);
  final weeks = <WeekSummary>[];
  for (var i = 1; i <= weeksBeforeDeload; i++) {
    final from = addDays(monday, -7 * i), to = addDays(from, 6);
    // La semana en que se aceptó el plan no está completa.
    if (plan.createdAt == null || from.compareTo(plan.createdAt!) < 0) break;
    final p = ref.watch(weekProgressProvider(from));
    if (p == null) break;
    bool inWeek(String d) => d.compareTo(from) >= 0 && d.compareTo(to) <= 0;
    final rpe = [
      for (final w in workouts) if (inWeek(w.date)) ?w.rpe,
      for (final a in cardio) if (inWeek(a.date)) ?a.rpe,
    ];
    weeks.add(WeekSummary(
      done: p.doneCount,
      expected: p.expected,
      averageRpe: rpe.isEmpty ? null : rpe.reduce((a, b) => a + b) / rpe.length,
      badDays: [for (final e in checkins.entries) if (inWeek(e.key) && e.value.feel == Feel.bad) e].length,
      deload: p.week.deload || p.week.light,
    ));
  }
  return volumeProposal(weeks, racing: ref.watch(raceTemplateProvider(monday)) != null, ratio: ref.watch(loadRatioProvider(addDays(monday, -1))), ratioLimit: ref.watch(fatigueThresholdProvider), volume: plan.volume);
});

// ---------------------------------------------------------------------------
// Preparación del día
// ---------------------------------------------------------------------------

/// Cómo amaneció cada día (fecha → respuesta).
final checkinsProvider = Provider<Map<String, Checkin>>(
    (ref) => {for (final e in (ref.watch(settingsDocProvider(SettingsDoc.checkins)).value ?? const {}).entries) e.key: Checkin.fromMap(e.value)});

final todayCheckinProvider = Provider<Checkin>((ref) => ref.watch(checkinsProvider)[ref.watch(todayProvider)] ?? const Checkin());

/// Noches que se leen: la última y las que dicen cuánto duerme normalmente.
const _sleepNights = 15;

/// La última noche según Apple Salud; null si no se conectó o no hay registro. Se lee cada vez:
/// no se guarda.
final sleepProvider = FutureProvider<SleepSummary?>((ref) async {
  if (!ref.watch(localFlagProvider(UiFlag.sleepConnected))) return null;
  // El reloj del sueño se sincroniza más tarde: se vuelve a leer al volver a la app.
  ref.watch(reminderClockProvider);
  final day = fromDateKey(ref.watch(todayProvider));
  DateTime back(int days, [int hour = 0]) => DateTime(day.year, day.month, day.day - days, hour);
  final spans = await ref.watch(healthServiceProvider).sleep(from: back(_sleepNights, 12), to: DateTime.now());
  return sleepSummary([for (var i = 0; i < _sleepNights; i++) nightHours(spans, back(i))]);
});

/// Pide leer el sueño (la hoja de iOS aparece una sola vez).
Future<CapabilityStatus> connectSleep(WidgetRef ref) async {
  final status = await ref.read(healthServiceProvider).requestAccess(const {HealthMetric.sleep});
  if (status.usable) ref.read(localFlagProvider(UiFlag.sleepConnected).notifier).set(true);
  return status;
}

/// Preparación de hoy; null sin ningún dato.
final readinessProvider = Provider<Readiness?>((ref) {
  ref.watch(languageProvider);
  return readiness(
    feel: ref.watch(todayCheckinProvider).feel,
    // Lo que se entrena hoy no dice cómo se amaneció.
    ratio: ref.watch(loadRatioProvider(addDays(ref.watch(todayProvider), -1))),
    sleep: ref.watch(sleepProvider).value,
  );
});

/// Lo que cambia hoy en las rutinas: el volumen del plan (solo las de su programa) y si van más
/// suaves, porque la persona lo eligió o es una semana de descarga.
final tuningProvider = Provider<({int volume, bool deload, bool easier})>((ref) => (
      volume: ref.watch(weeklyPlanProvider).value?.volume ?? 0,
      deload: switch (ref.watch(planWeekProvider(ref.watch(thisMondayProvider)))) { final week? => week.deload || week.light, _ => false },
      easier: ref.watch(todayCheckinProvider).choice == DayChoice.easier,
    ));

/// La rutina como se haría hoy.
final tunedRoutineProvider = Provider.family<Routine?, String>((ref, id) {
  final routine = ref.watch(routinesProvider).value?.where((r) => r.id == id).firstOrNull;
  if (routine == null) return null;
  final t = ref.watch(tuningProvider);
  final inProgram = ref.watch(trainingPlanProvider).value?.routineIds.contains(id) ?? false;
  return tunedRoutine(routine, volume: inProgram ? t.volume : 0, light: t.deload || t.easier);
});

/// Lo que el plan pide hoy y falta por hacer.
final dueTodayProvider = Provider<List<PlannedSession>>((ref) => ref.watch(upcomingPlanProvider)?.on(fromDateKey(ref.watch(todayProvider)).weekday) ?? const []);

/// Ya entrenó hoy.
final trainedTodayProvider = Provider<bool>((ref) {
  final today = ref.watch(todayProvider);
  return (ref.watch(workoutsProvider).value?.any((w) => w.date == today) ?? false) || (ref.watch(cardioActivitiesProvider).value?.any((a) => a.date == today) ?? false);
});

/// Hoy hay algo que hacer, y si es exigente. Sin plan semanal cuentan los días del programa.
final todayDemandProvider = Provider<({bool due, bool demanding})>((ref) {
  if (ref.watch(weeklyPlanProvider).value != null) {
    final due = ref.watch(dueTodayProvider);
    return (due: due.isNotEmpty, demanding: due.any((s) => s.kind == SessionKind.strength || s.demanding));
  }
  final training = ref.watch(trainingPlanProvider).value ?? const TrainingPlan();
  final due = training.hasProgram && !ref.watch(trainedTodayProvider) && (training.weekdays.isEmpty || training.weekdays.contains(fromDateKey(ref.watch(todayProvider)).weekday));
  return (due: due, demanding: due);
});

/// Preguntar cómo amaneció solo le sirve a quien entrena: tiene un plan o registros recientes.
final readinessVisibleProvider = Provider<bool>((ref) {
  if (ref.watch(trainedTodayProvider)) return !ref.watch(todayCheckinProvider).isEmpty;
  if (ref.watch(weeklyPlanProvider).value != null || (ref.watch(trainingPlanProvider).value?.hasProgram ?? false)) return true;
  final from = addDays(ref.watch(todayProvider), -28);
  return (ref.watch(workoutsProvider).value?.any((w) => w.date.compareTo(from) >= 0) ?? false) || (ref.watch(cardioActivitiesProvider).value?.any((a) => a.date.compareTo(from) >= 0) ?? false);
});

/// Sesiones de esta semana cuyo día ya pasó, la más reciente primero.
final lateSessionsProvider = Provider<List<WeekSession>>((ref) => [...?ref.watch(weekProgressProvider(ref.watch(thisMondayProvider)))?.late.reversed]);

// ---------------------------------------------------------------------------
// Acciones
// ---------------------------------------------------------------------------

class PlanActions {
  PlanActions(this._ref);

  final Ref _ref;

  String get _today => _ref.read(todayProvider);

  String get _uid => _ref.read(sessionUserProvider)!.uid;

  Future<WeeklyPlan> _plan() async => (await _ref.read(backendProvider).profile.watchWeeklyPlan(_uid).first)!;

  Future<Map<String, dynamic>> _weeks() => readSettingsDoc(_ref, SettingsDoc.weeks);

  Future<void> _saveWeeks(Map<String, dynamic> weeks) => saveSettingsDoc(_ref, SettingsDoc.weeks, weeks);

  /// Para deshacer: vuelve a dejar el plan, sus semanas y la carrera como están ahora.
  Future<Future<void> Function()> snapshot() async {
    final plan = await _plan();
    final race = await _ref.read(raceActionsProvider).snapshot();
    return () async {
      await race();
      await _savePlan(plan);
    };
  }

  Future<WeekTemplates> _templates(WeeklyPlan plan, Map<String, dynamic> weeks) => _ref.read(raceActionsProvider).templates(plan, weeks);

  /// Cambia una semana; con `everyWeek`, también el plan que se repite (o lo que diga `every`).
  Future<void> _change(String monday, PlanWeek Function(PlanWeek w) week, {List<PlannedSession> Function(List<PlannedSession> all)? everyWeek, Future<void> Function()? every}) async {
    final plan = await _plan();
    var saved = await _weeks();
    final templates = await _templates(plan, saved);
    if (everyWeek == null && every == null) return _saveWeeks(saveWeek(saved, week(PlanWeek.of(plan, monday, saved, template: templates(monday)))));
    saved = freezeWeeks(saved, plan, _today, templates: templates);
    // Las semanas con cambios propios, de esta en adelante, reciben también este.
    for (final m in saved.keys.toList()) {
      final own = PlanWeek.of(plan, m, saved, template: templates(m));
      if (own.edited && m.compareTo(monday) >= 0) saved = saveWeek(saved, week(own));
    }
    await _saveWeeks(saved);
    if (every != null) return every();
    await _savePlan(plan.withSessions(everyWeek!(plan.sessions)));
  }

  /// Guarda el plan que se repite. Los días de fuerza del programa lo siguen: de ahí salen los
  /// recordatorios.
  Future<void> _savePlan(WeeklyPlan plan) async {
    final profile = _ref.read(backendProvider).profile;
    await profile.saveWeeklyPlan(_uid, plan);
    final training = await profile.watchTrainingPlan(_uid).first;
    if (training.hasProgram && training.programId == plan.programId) await profile.saveTrainingPlan(_uid, training.copyWith(weekdays: plan.strengthWeekdays));
  }

  Future<void> move(String monday, String id, int weekday, {bool everyWeek = false}) {
    final run = RaceRun.owns(id);
    return _change(
      monday,
      (w) => w.byId(id) == null ? w : w.move(id, weekday),
      everyWeek: !everyWeek || run ? null : (all) => [for (final s in all) s.id == id ? s.copyWith(weekday: weekday) : s],
      // El día de una salida de la carrera lo guarda su plan.
      every: everyWeek && run ? () => _ref.read(raceActionsProvider).fixDay(id, weekday) : null,
    );
  }

  Future<void> skip(String monday, String id, {bool skipped = true}) => _change(monday, (w) => w.skip(id, skipped: skipped));

  Future<void> replace(String monday, String id, PlannedSession other, {bool everyWeek = false}) => _change(
        monday,
        (w) => w.replace(id, other),
        everyWeek: !everyWeek ? null : (all) => [for (final s in all) s.id == id ? other.copyWith(id: id, weekday: s.weekday) : s],
      );

  Future<void> add(String monday, PlannedSession session, {bool everyWeek = false}) {
    final own = session.copyWith(id: 'x${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}');
    return _change(monday, (w) => w.byId(own.id) == null ? w.add(own) : w, everyWeek: !everyWeek ? null : (all) => [...all, own]);
  }

  /// Quita una sesión que la persona agregó o, con `everyWeek`, cualquiera del plan.
  Future<void> remove(String monday, String id, {bool everyWeek = false}) =>
      _change(monday, (w) => w.remove(id), everyWeek: !everyWeek ? null : (all) => [for (final s in all) if (s.id != id) s]);

  /// Aplica la propuesta de la semana o la deja pasar; en los dos casos queda registrada con
  /// su motivo.
  Future<void> answerVolume(VolumeProposal proposal, {required bool accept}) async {
    final plan = await _plan();
    final monday = weekStart(_today);
    final advice = accept ? proposal.advice : VolumeAdvice.keep;
    final step = switch (advice) { VolumeAdvice.raise => 1, VolumeAdvice.lower => -1, _ => 0 };
    var saved = await _weeks();
    final templates = await _templates(plan, saved);
    if (step != 0) saved = freezeWeeks(saved, plan, _today, templates: templates);
    final week = PlanWeek.of(plan, monday, saved, template: templates(monday));
    await _saveWeeks(saveWeek(saved, advice == VolumeAdvice.deload ? week.withDeload(true) : week, notes: VolumeAnswer(advice, [for (final r in proposal.why) r.text]).toMap()));
    if (step != 0) await _savePlan(plan.withVolume(plan.volume + step));
  }

  /// Deshace lo respondido esta semana: la propuesta vuelve a aparecer.
  Future<void> undoVolume() async {
    final plan = await _plan();
    final monday = weekStart(_today);
    final saved = await _weeks();
    final answer = VolumeAnswer.fromMap(saved[monday]);
    if (answer == null) return;
    final templates = await _templates(plan, saved);
    await _saveWeeks(saveWeek(saved, PlanWeek.of(plan, monday, saved, template: templates(monday)).withDeload(false), notes: VolumeAnswer.none));
    final step = switch (answer.advice) { VolumeAdvice.raise => -1, VolumeAdvice.lower => 1, _ => 0 };
    if (step != 0) await _savePlan(plan.withVolume(plan.volume + step));
  }

  Future<void> _checkin(Checkin Function(Checkin c) change) async {
    final saved = await readSettingsDoc(_ref, SettingsDoc.checkins);
    await saveSettingsDoc(_ref, SettingsDoc.checkins, saveCheckin(saved, _today, change(Checkin.fromMap(saved[_today]))));
  }

  /// Cómo amaneció. Al cambiarlo se vuelve a proponer qué hacer.
  Future<void> feel(Feel feel) => _checkin((_) => Checkin(feel: feel));

  /// Qué hará hoy; null para volver a elegir.
  Future<void> choose(DayChoice? choice) => _checkin((c) => Checkin(feel: c.feel, choice: choice));
}

final planActionsProvider = Provider<PlanActions>(PlanActions.new);

// ---------------------------------------------------------------------------
// Sesiones que arma la persona
// ---------------------------------------------------------------------------

/// Parte de las series de una rutina que trabajan la pierna, desde la que cuenta como pesada
/// (la misma regla que `isLegHeavy`).
const _legShare = 0.3;

const _legMuscles = {'quadriceps', 'hamstrings', 'glutes', 'calves', 'adductors', 'abductors'};

/// Una sesión del plan hecha con una rutina de la persona.
PlannedSession sessionFromRoutine(Routine r, StrengthData data, {int weekday = 1}) {
  var legs = 0, all = 0;
  for (final e in r.exercises) {
    all += e.sets.length;
    if (data.exercise(e.exerciseId)?.primary.any(_legMuscles.contains) ?? false) legs += e.sets.length;
  }
  final minutes = estimateRoutine(r.exercises, routineId: r.id, workouts: data.workouts).minutes;
  return PlannedSession(
    kind: SessionKind.strength,
    weekday: weekday,
    title: r.name,
    minutes: ((minutes / 5).round() * 5).clamp(15, 180),
    rpe: 7,
    routineId: r.id,
    legHeavy: all > 0 && legs / all >= _legShare,
  );
}
