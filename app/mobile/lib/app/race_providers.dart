/// La carrera que se prepara (R34): las semanas que pide, el tiempo de llegada, la comida de ese
/// día y sus avisos.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/cardio/activity.dart';
import '../core/cardio/efforts.dart';
import '../core/cardio/fueling.dart';
import '../core/common/date.dart';
import '../core/strength/calendar.dart';
import '../core/suggestions/profile.dart';
import '../core/suggestions/race.dart';
import '../core/suggestions/race_day.dart';
import '../core/suggestions/reason.dart';
import '../core/suggestions/week_plan.dart';
import '../core/suggestions/weekly_plan.dart';
import '../data/repositories.dart';
import '../l10n/l10n.dart';
import 'cardio_providers.dart';
import 'language.dart';
import 'plan_providers.dart' show sessionFromRoutine;
import 'providers.dart';

/// Lo guardado: la meta y las carreras ya corridas.
final _raceDocProvider = Provider<Map<String, dynamic>>((ref) => ref.watch(settingsDocProvider(SettingsDoc.race)).value ?? const {});

/// La carrera en preparación; null si no hay.
final raceGoalProvider = Provider<RaceGoal?>((ref) => RaceGoal.fromMap(ref.watch(_raceDocProvider)));

/// Las que ya corrió, la más reciente primero.
final pastRacesProvider = Provider<List<RaceResult>>((ref) => _past(ref.watch(_raceDocProvider)).reversed.toList());

List<RaceResult> _past(Map<String, dynamic> doc) => [for (final r in doc['past'] is List ? doc['past'] as List : const []) ?RaceResult.fromMap(r)];

/// Tiempo de llegada estimado con las marcas recientes; null sin ninguna de 5 km o más. Las de la
/// propia carrera no cuentan: después se compara con lo que se había estimado.
final finishRangeProvider = Provider.family<FinishRange?, RaceDistance>((ref, distance) {
  final activities = ref.watch(cardioActivitiesProvider).value;
  final tomorrow = addDays(ref.watch(todayProvider), 1), race = ref.watch(raceGoalProvider)?.date;
  return activities == null ? null : _finish(distance, activities, race, tomorrow);
});

FinishRange? _finish(RaceDistance d, List<CardioActivity> activities, String? race, String tomorrow) {
  final until = race != null && race.compareTo(tomorrow) < 0 ? race : tomorrow;
  final from = addDays(until, -raceMarkDays);
  return finishRange(d, effortRecords(Discipline.running, activities.where((a) => a.date.compareTo(from) >= 0 && a.date.compareTo(until) < 0)));
}

/// El plan completo para una meta, con lo que hay registrado.
RacePlan buildRace(RaceGoal goal, {required List<CardioActivity> activities, required Iterable<PlannedSession> strength, required Map<String, dynamic> weeks, required String today}) => racePlan(
      goal,
      runs: runDays(activities),
      strength: strength,
      today: today,
      deloads: {
        for (final e in weeks.entries)
          if (e.value case {'deload': true}) e.key,
      },
      eventMinutes: switch (_finish(goal.distance, activities, goal.date, addDays(today, 1))) { final f? => (f.highS / 60).ceil(), _ => null },
    );

/// El plan de la carrera en marcha; null sin carrera o mientras cargan los registros.
final racePlanProvider = Provider<RacePlan?>((ref) {
  final goal = ref.watch(raceGoalProvider);
  final activities = ref.watch(cardioActivitiesProvider).value;
  final plan = ref.watch(weeklyPlanProvider).value;
  if (goal == null || activities == null || plan == null) return null;
  return buildRace(goal, activities: activities, strength: plan.strength, weeks: ref.watch(settingsDocProvider(SettingsDoc.weeks)).value ?? const {}, today: ref.watch(todayProvider));
});

/// Lo que pide la carrera en una semana (su lunes); null si no la toca.
final raceTemplateProvider = Provider.family<WeekTemplate?, String>((ref, monday) => ref.watch(racePlanProvider)?.template(monday));

/// Kilómetros corridos en una semana (su lunes).
final raceKmProvider = Provider.family<double, String>((ref, monday) {
  final sunday = addDays(monday, 6);
  return [
    for (final r in runDays(ref.watch(cardioActivitiesProvider).value ?? const []))
      if (r.date.compareTo(monday) >= 0 && r.date.compareTo(sunday) <= 0) r.km,
  ].fold(0, (a, km) => a + km);
});

/// Cómo le fue: la salida de ese día con la distancia de la carrera.
final raceResultProvider = Provider<RaceResult?>((ref) {
  final goal = ref.watch(raceGoalProvider);
  final activities = ref.watch(cardioActivitiesProvider).value;
  return goal == null || activities == null ? null : raceResult(goal, activities);
});

/// Comida y agua para el día de la carrera. La cantidad parte de lo que ya le ha caído bien.
final raceFoodProvider = Provider<RaceFood?>((ref) {
  ref.watch(languageProvider);
  final goal = ref.watch(raceGoalProvider);
  if (goal == null) return null;
  final minutes = (ref.watch(finishRangeProvider(goal.distance))?.highS ?? goal.distance.km * (ref.watch(racePlanProvider)?.base.pace ?? 7) * 60) ~/ 60;
  final suggestion = suggestFuelPlan(
    Discipline.running,
    PlannedDuration.forMinutes(minutes.toDouble()),
    history: ref.watch(fuelHistoryProvider(Discipline.running)),
    item: ref.watch(fuelPrefsProvider(Discipline.running)).item,
  );
  return raceFood(goal.distance, minutes: minutes, plan: suggestion.plan, weightKg: ref.watch(weightsProvider).value?.lastOrNull?.kg);
});

/// Semanas sin correr desde las que se ofrece detener o rehacer el plan.
const _stalledDays = 14;

/// Días después de la carrera en que se pregunta cómo fue.
const _askResultDays = 14;

enum RaceNotice {
  /// Faltan siete días o menos.
  soon,
  today,

  /// Ya pasó: falta cerrarla.
  over,

  /// Dos semanas sin correr.
  stalled,
}

/// Lo que «Hoy» tiene que decir de la carrera; null si no hay nada pendiente.
final raceNoticeProvider = Provider<RaceNotice?>((ref) {
  final goal = ref.watch(raceGoalProvider);
  if (goal == null) return null;
  final today = ref.watch(todayProvider);
  final left = daysBetween(today, goal.date);
  if (left < 0) return left >= -_askResultDays ? RaceNotice.over : null;
  if (left == 0) return ref.watch(raceResultProvider) == null ? RaceNotice.today : RaceNotice.over;
  if (goal.pausedAt != null) return null;
  if (left <= 7) return RaceNotice.soon;
  return ref.watch(raceStalledProvider) ? RaceNotice.stalled : null;
});

/// El plan ya lleva dos semanas y en ellas no corrió nada.
final raceStalledProvider = Provider<bool>((ref) {
  final goal = ref.watch(raceGoalProvider);
  final activities = ref.watch(cardioActivitiesProvider).value;
  if (goal == null || activities == null || goal.pausedAt != null) return false;
  final today = ref.watch(todayProvider);
  if (daysBetween(goal.start, today) < _stalledDays || goal.date.compareTo(today) < 0) return false;
  final from = addDays(today, -_stalledDays);
  return !activities.any((a) => a.discipline == Discipline.running && a.date.compareTo(from) > 0);
});

// ---------------------------------------------------------------------------
// Acciones
// ---------------------------------------------------------------------------

class RaceActions {
  RaceActions(this._ref);

  final Ref _ref;

  String get _today => _ref.read(todayProvider);

  String get _uid => _ref.read(sessionUserProvider)!.uid;

  Future<Map<String, dynamic>> _doc() => readSettingsDoc(_ref, SettingsDoc.race);

  Future<Map<String, dynamic>> _weeks() => readSettingsDoc(_ref, SettingsDoc.weeks);

  Future<WeeklyPlan?> _plan() => _ref.read(backendProvider).profile.watchWeeklyPlan(_uid).first;

  Future<void> _savePlan(WeeklyPlan? plan) => _ref.read(backendProvider).profile.saveWeeklyPlan(_uid, plan);

  /// Lo que la carrera pide en cada semana, con lo guardado y no con lo que haya en pantalla.
  Future<WeekTemplates> templates(WeeklyPlan plan, Map<String, dynamic> weeks) async {
    final goal = RaceGoal.fromMap(await _doc());
    if (goal == null) return (_) => null;
    return buildRace(goal, activities: _ref.read(cardioActivitiesProvider).value ?? await _ref.read(cardioActivitiesProvider.future), strength: plan.strength, weeks: weeks, today: _today).template;
  }

  /// Para deshacer: vuelve a dejar la carrera, el plan y sus semanas como están ahora.
  Future<Future<void> Function()> snapshot() async {
    final race = await _doc(), weeks = await _weeks(), plan = await _plan();
    return () async {
      await saveSettingsDoc(_ref, SettingsDoc.weeks, weeks);
      await _savePlan(plan);
      await saveSettingsDoc(_ref, SettingsDoc.race, race);
    };
  }

  /// Empieza a preparar una carrera, o cambia la que ya estaba.
  Future<void> accept(RaceGoal goal) async {
    final doc = await _doc();
    final had = RaceGoal.fromMap(doc) != null;
    var plan = await _plan();
    var weeks = await _weeks();
    if (plan == null) {
      plan = await _basePlan();
      await _savePlan(plan);
    } else if (had) {
      // Lo que ya pasó queda como era. Si lo nuevo parte el próximo lunes, también esta semana.
      weeks = freezeWeeks(weeks, plan, goal.start.compareTo(_today) > 0 ? addDays(_today, 7) : _today, templates: await templates(plan, weeks));
    }
    await saveSettingsDoc(_ref, SettingsDoc.weeks, joinRace(weeks, goal.start));
    await _save(doc, goal);
  }

  Future<void> _save(Map<String, dynamic> doc, RaceGoal? goal, {List<RaceResult>? past}) =>
      saveSettingsDoc(_ref, SettingsDoc.race, {...?goal?.toMap(), if ((past ?? _past(doc)) case final p when p.isNotEmpty) 'past': [for (final r in p) r.toMap()]});

  /// Quien no tiene un plan semanal conserva los días de su programa de fuerza.
  Future<WeeklyPlan> _basePlan() async {
    final profile = _ref.read(backendProvider).profile;
    final athlete = await profile.watchAthleteProfile(_uid).first;
    final training = await profile.watchTrainingPlan(_uid).first;
    final data = training.hasProgram ? await _strengthData() : null;
    final days = training.weekdays.toList()..sort();
    final ids = training.routineIds;
    final fixed = days.length == ids.length;
    return WeeklyPlan(
      level: athlete == null ? Level.beginner : classify(athlete).level,
      orientation: Orientation.endurance,
      programId: training.programId,
      forRace: true,
      why: [Reason(l10n.race.whyOnlyRace)],
      createdAt: _today,
      sessions: [
        if (training.hasProgram)
          for (final (i, day) in days.indexed)
            () {
              final routine = fixed ? data?.routines.where((r) => r.id == ids[i]).firstOrNull : null;
              final s = routine == null || data == null ? null : sessionFromRoutine(routine, data, weekday: day);
              return PlannedSession(
                id: 's$i',
                kind: SessionKind.strength,
                weekday: day,
                title: s?.title ?? '',
                minutes: s?.minutes ?? 60,
                rpe: 7,
                routineIndex: fixed ? i : null,
                legHeavy: s?.legHeavy ?? false,
              );
            }(),
      ],
    );
  }

  /// Las rutinas tal como están guardadas: lo que haya en pantalla puede venir atrasado.
  Future<StrengthData> _strengthData() async => StrengthData(
        routines: await _ref.read(backendProvider).strength.watchRoutines(_uid).first,
        workouts: _ref.read(workoutsProvider).value ?? const [],
        catalog: _ref.read(exercisesProvider).value ?? ExerciseCatalog(await _ref.read(exerciseCatalogProvider.future)),
      );

  /// Deja de pedir salidas hasta retomarlo.
  Future<void> pause() async {
    final doc = await _doc();
    final goal = RaceGoal.fromMap(doc);
    if (goal != null) await _save(doc, goal.copyWith(pausedAt: () => _today));
  }

  /// Cambia el nombre o la hora: las semanas siguen igual.
  Future<void> describe({String? name, int? Function()? timeMin}) async {
    final doc = await _doc();
    final goal = RaceGoal.fromMap(doc);
    if (goal != null) await _save(doc, goal.copyWith(name: name, timeMin: timeMin));
  }

  /// Deja la carrera. Con `result`, queda entre las que ya corrió. Vuelve el cardio del plan de
  /// siempre: desde esta semana o, si ya la corrió, desde la próxima.
  Future<void> leave({RaceResult? result}) async {
    final doc = await _doc();
    final goal = RaceGoal.fromMap(doc);
    final plan = await _plan();
    if (goal == null) return;
    if (plan != null) {
      final over = goal.date.compareTo(_today) <= 0;
      final weeks = freezeWeeks(await _weeks(), plan, over ? addDays(_today, 7) : _today, templates: await templates(plan, await _weeks()));
      await saveSettingsDoc(_ref, SettingsDoc.weeks, leaveRace(weeks, plan, over ? addDays(weekStart(_today), 7) : weekStart(_today)));
      if (plan.forRace) await _savePlan(null);
    }
    await _save(doc, null, past: [..._past(doc), ?result]);
  }

  /// Quita una carrera de las ya corridas.
  Future<void> forget(RaceResult result) async {
    final doc = await _doc();
    await _save(doc, RaceGoal.fromMap(doc), past: [for (final r in _past(doc)) if (r.date != result.date || r.distance != result.distance) r]);
  }

  /// Fija el día de una salida en todas las semanas que quedan.
  Future<void> fixDay(String id, int weekday) async {
    final doc = await _doc();
    final goal = RaceGoal.fromMap(doc);
    if (goal == null) return;
    // Con dos días por semana, la exigente y la suave comparten el suyo.
    if (goal.days == 2 && id == RaceRun.hard) id = RaceRun.easy(1);
    await _save(doc, goal.copyWith(fixed: {
      // Dos salidas no pueden pedir el mismo día.
      for (final e in goal.fixed.entries)
        if (e.value != weekday) e.key: e.value,
      id: weekday,
    }));
  }
}

final raceActionsProvider = Provider<RaceActions>(RaceActions.new);
