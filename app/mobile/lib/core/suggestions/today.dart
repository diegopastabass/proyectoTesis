/// Qué entrenar hoy: una sola sugerencia con su razón, y el resto en orden detrás (R17.3).
///
/// 1. Una alerta de fatiga por ver: cambia lo que conviene hacer. El día de una carrera va después de ella.
/// 2. Las sesiones de hoy del plan semanal que falten o, sin plan, la rutina que sigue en
///    el programa.
/// 3. La rutina que la persona suele hacer este día.
/// 4. Si ya entrenó o hoy descansa, eso mismo, con lo próximo del plan.
/// 5. Las demás rutinas, primero las que trabajan lo que ya descansó y, entre ellas, la que
///    lleva más tiempo sin hacer.
/// 6. Sin rutinas: el cuestionario, un programa o crear una.
///
/// Si la persona eligió descansar o ir más suave (R35.3), eso manda: el descanso va primero y
/// lo planificado queda detrás; más suave, la misma sesión con menos trabajo.
///
/// La recuperación (R19.3) no cambia el plan por su cuenta: si la rutina que toca trabaja
/// músculos con carga y hay otra descansada, esa se ofrece primero y dice por qué; la del
/// plan queda detrás, a un toque.
library;

import '../../l10n/l10n.dart';
import '../cardio/activity.dart';
import '../common/date.dart';
import '../common/numbers.dart';
import '../strength/models.dart';
import '../strength/plan.dart';
import '../strength/routine_rank.dart';
import '../strength/stats.dart';
import '../training/recovery.dart';
import 'alerts.dart';
import 'readiness.dart';
import 'week_plan.dart';
import 'weekly_plan.dart';

enum TodayKind { alert, strength, cardio, rest, done, questionnaire, plan, program, newRoutine, free }

class TodaySuggestion {
  const TodaySuggestion(this.kind, {required this.title, this.detail, this.reason, this.routineId, this.workoutId, this.discipline, this.session, this.alert});

  final TodayKind kind;
  final String title;

  /// Tamaño y duración ("5 ejercicios · 16 series · 52 min la última vez").
  final String? detail;

  /// Por qué se sugiere.
  final String? reason;
  final String? routineId;

  /// La sesión de hoy, cuando ya se entrenó.
  final String? workoutId;
  final Discipline? discipline;

  /// La sesión del plan, en el cardio planificado: al empezar deja puesta su meta.
  final PlannedSession? session;
  final FatigueAlert? alert;

  @override
  String toString() => '${kind.name}: $title (${reason ?? '-'})';
}

class TodayContext {
  const TodayContext({
    required this.now,
    this.routines = const [],
    this.workouts = const [],
    this.cardio = const [],
    this.training = const TrainingPlan(),
    this.weekly,
    this.alerts = const [],
    this.answered = false,
    this.recovery = const {},
    this.exercise,
    this.sessionRoutine = const {},
    this.choice,
    this.volume = 0,
    this.deload = false,
  });

  final DateTime now;
  final List<Routine> routines;

  /// De la más reciente a la más antigua.
  final List<Workout> workouts;
  final List<CardioActivity> cardio;
  final TrainingPlan training;

  /// Lo que viene en siete días, sin lo que ya se hizo (ver `upcomingPlan`).
  final WeeklyPlan? weekly;

  /// Rutina de cada sesión de fuerza del plan (ver `sessionRoutines`).
  final Map<String, String> sessionRoutine;

  /// Lo que la persona decidió hacer hoy.
  final DayChoice? choice;

  /// Volumen del plan y si es una semana de descarga.
  final int volume;
  final bool deload;

  /// Alertas vigentes sin responder, de la más importante a la menos.
  final List<FatigueAlert> alerts;

  /// Ya respondió el cuestionario inicial.
  final bool answered;

  /// Recuperación de cada músculo (los que no aparecen están descansados) y el catálogo para
  /// saber qué trabaja cada rutina. Sin catálogo no se usa.
  final Map<String, MuscleRecovery> recovery;
  final Exercise? Function(String id)? exercise;
}

/// Una rutina que nunca se hizo deja de proponerse entre las primeras después de estos días.
const _newRoutineDays = 21;

/// Rutinas que se ofrecen detrás de la sugerencia.
const _maxRoutines = 4;

/// Sugerencias de hoy; la primera es la que se muestra. Nunca viene vacía.
List<TodaySuggestion> todaySuggestions(TodayContext c) {
  final t = l10n.today;
  final today = toDateKey(c.now);
  final weekday = c.now.weekday;
  final strengthToday = [for (final w in c.workouts) if (w.date == today) w];
  final cardioToday = [for (final a in c.cardio) if (a.date == today) a];
  final trained = strengthToday.isNotEmpty || cardioToday.isNotEmpty;
  final byId = {for (final r in c.routines) r.id: r};
  final next = byId[nextRoutineId(c.training, c.workouts)];
  final easier = c.choice == DayChoice.easier;
  final resting = c.choice == DayChoice.rest && !trained;
  final out = <TodaySuggestion>[];
  final listed = <String>{};

  final readiness = {
    if (c.exercise case final exercise?)
      for (final r in c.routines) r.id: routineReadiness(r, exercise, c.recovery),
  };
  RecoveryState stateOf(Routine r) => readiness[r.id]?.state ?? RecoveryState.ready;

  void routine(Routine r, String reason) {
    if (!listed.add(r.id)) return;
    final why = readiness[r.id]?.reason(today);
    final asToday = tunedRoutine(r, volume: c.training.routineIds.contains(r.id) ? c.volume : 0, light: easier || c.deload);
    out.add(TodaySuggestion(TodayKind.strength, title: r.name, detail: _size(asToday, c.workouts), reason: why == null ? reason : '$reason. $why.', routineId: r.id));
  }

  /// La rutina que toca. Si sus músculos siguen con carga y otra trabaja lo que ya descansó,
  /// esa va primero.
  void planned(Routine r, String reason) {
    if (stateOf(r) == RecoveryState.tired) {
      final why = readiness[r.id]!.reason(today);
      final other = _rested(c, r, today, (x) => stateOf(x) == RecoveryState.ready);
      if (why != null && other != null) routine(other, l10n.muscles.betterRested(why));
    }
    routine(r, reason);
  }

  final rest = TodaySuggestion(TodayKind.rest, title: t.rest, detail: _next(c, next, today), reason: resting ? l10n.adapt.restReason : t.restReason);
  if (resting) out.add(rest);

  // Quien ya decidió bajar la exigencia no necesita que se lo adviertan primero.
  final alert = c.alerts.where((a) => a.severity != Severity.info).firstOrNull;
  final warning = alert == null ? null : TodaySuggestion(TodayKind.alert, title: alert.title, detail: alert.suggestion ?? alert.text, alert: alert);
  // Y el día de la carrera nada va antes que ella.
  final racing = cardioToday.isEmpty && (c.weekly?.on(weekday).any((s) => s.intensity == CardioIntensity.race) ?? false);
  if (warning != null && !resting && !easier && !racing) out.add(warning);

  // Lo planificado para hoy que falta.
  var due = false;
  if (c.weekly case final plan?) {
    for (final s in plan.on(weekday)) {
      final pending = s.kind == SessionKind.strength ? strengthToday.isEmpty : cardioToday.isEmpty;
      if (!pending) continue;
      final reason = easier ? l10n.adapt.easierReason : (due ? t.reasonSecond : t.reasonPlan);
      final routineToday = byId[c.sessionRoutine[s.id]] ?? next;
      if (s.kind == SessionKind.cardio) {
        // En una semana de descarga ya viene más corta.
        final asToday = easier && !c.deload ? tunedSession(s, light: true) : s;
        out.add(TodaySuggestion(TodayKind.cardio, title: asToday.title, detail: sessionDetail(asToday.copyWith(sharedDay: false)), reason: reason, discipline: s.discipline, session: asToday));
      } else if (routineToday != null) {
        planned(routineToday, reason);
      } else {
        // El plan sigue, pero sus rutinas ya no están: se muestra lo que pide.
        out.add(TodaySuggestion(TodayKind.plan, title: s.title, detail: t.minutes(s.minutes), reason: reason));
      }
      due = true;
    }
  } else if (next != null && strengthToday.isEmpty && (c.training.weekdays.isEmpty || c.training.weekdays.contains(weekday))) {
    planned(next, easier ? l10n.adapt.easierReason : t.reasonProgram);
    due = true;
  }

  final ranks = rankRoutines(c.routines, c.workouts, today, programNext: next?.id);
  if (!due && !trained) {
    // Con costumbre de hacerla este día. En un día de descanso del plan no se insiste.
    final rests = _restsToday(c, weekday);
    if (ranks.where((r) => r.likely).firstOrNull case final usual? when !rests) {
      planned(usual.routine, usual.reason!);
      due = true;
    } else if (rests) {
      if (!resting) out.add(rest);
      due = true;
    }
  }
  if (trained && !due) {
    out.add(_done(c, strengthToday, cardioToday, next, today));
  }
  if (warning != null && !out.contains(warning)) out.add(warning);

  // Las demás rutinas: primero las descansadas; entre ellas, las que tienen una señal y
  // después por antigüedad.
  final more = [for (final r in ranks) if (!r.doneToday && !listed.contains(r.routine.id)) r];
  final signal = [for (final r in more) if (r.reason != null) r];
  final idle = [for (final r in more) if (r.reason == null) (rank: r, last: _lastDone(r.routine, c.workouts))]
    ..sort((a, b) => _idleDays(b.rank.routine, b.last, today).compareTo(_idleDays(a.rank.routine, a.last, today)));
  final others = [
    for (final r in signal) (r.routine, r.reason!),
    for (final r in idle) (r.rank.routine, r.last == null ? t.reasonNever : t.reasonLast(_ago(r.last!, today))),
  ];
  final rested = [for (final s in RecoveryState.values) ...others.where((o) => stateOf(o.$1) == s)];
  for (final (r, reason) in rested.take(_maxRoutines)) {
    routine(r, reason);
  }

  if (c.routines.isEmpty) {
    if (c.weekly == null) {
      out.add(c.answered
          ? TodaySuggestion(TodayKind.plan, title: t.planReady, detail: t.planReadyText)
          : TodaySuggestion(TodayKind.questionnaire, title: t.buildWeek, detail: t.buildWeekText));
    }
    out
      ..add(TodaySuggestion(TodayKind.program, title: t.chooseProgram, detail: t.chooseProgramText))
      ..add(TodaySuggestion(TodayKind.newRoutine, title: t.newRoutine, detail: t.newRoutineText));
  }
  out.add(TodaySuggestion(TodayKind.free, title: t.free, detail: t.freeText));
  return out;
}

/// Hoy es descanso según el plan semanal o los días elegidos para el programa.
bool _restsToday(TodayContext c, int weekday) => c.weekly != null
    ? c.weekly!.sessions.isNotEmpty && c.weekly!.on(weekday).isEmpty
    : c.training.weekdays.isNotEmpty && !c.training.weekdays.contains(weekday);

/// La rutina descansada que mejor reemplaza a `skip`: la que sigue en el programa o, fuera de
/// él, la que lleva más tiempo sin hacer. No cuenta la de hoy ni las que ya no se usan.
Routine? _rested(TodayContext c, Routine skip, String today, bool Function(Routine r) ready) {
  final order = c.training.routineIds;
  final from = order.indexOf(skip.id);
  int turn(Routine r) => order.contains(r.id) ? (order.indexOf(r.id) - from) % order.length : order.length;
  int idle(Routine r) => _idleDays(r, _lastDone(r, c.workouts), today);
  final options = [
    for (final r in c.routines)
      if (r.id != skip.id && r.exercises.isNotEmpty && ready(r) && idle(r) > 0) r,
  ]..sort((a, b) => turn(a) != turn(b) ? turn(a).compareTo(turn(b)) : idle(b).compareTo(idle(a)));
  return options.firstOrNull;
}

TodaySuggestion _done(TodayContext c, List<Workout> strength, List<CardioActivity> cardio, Routine? next, String today) {
  final t = l10n.today;
  final w = strength.firstOrNull;
  final did = w != null
      ? t.did(w.name, formatDuration(workoutTotals(w).durationMin))
      : t.did(cardio.first.title, formatDuration((cardio.first.stats.movingS / 60).round()));
  return TodaySuggestion(TodayKind.done, title: t.done, detail: did, reason: _next(c, next, today), workoutId: w?.id);
}

/// "Lo próximo: Empuje, el viernes". null sin plan ni días elegidos.
String? _next(TodayContext c, Routine? next, String today) {
  for (var k = 1; k <= 7; k++) {
    final weekday = (c.now.weekday - 1 + k) % 7 + 1;
    final String? session;
    if (c.weekly case final plan?) {
      final s = plan.on(weekday).firstOrNull;
      final own = s == null ? null : c.routines.where((r) => r.id == c.sessionRoutine[s.id]).firstOrNull;
      session = s == null ? null : (s.kind == SessionKind.strength ? (own ?? next)?.name ?? s.title : s.title);
    } else {
      session = c.training.weekdays.contains(weekday) ? next?.name : null;
    }
    if (session != null) return l10n.today.next(session, k == 1 ? l10n.format.tomorrow : l10n.format.onWeekday(weekday));
  }
  return null;
}

String _size(Routine r, List<Workout> workouts) {
  final t = l10n.today;
  final sets = r.exercises.fold(0, (n, e) => n + e.sets.where(countsAsSet).length);
  final last = workouts.where((w) => w.routineId == r.id).firstOrNull;
  final minutes = last == null ? 0 : workoutTotals(last).durationMin;
  return [
    t.routineSize(r.exercises.length, sets),
    // Una sesión olvidada abierta no dice cuánto toma la rutina.
    if (minutes >= 5 && minutes <= 240) t.lastTook(formatDuration(minutes)),
  ].join(' · ');
}

String? _lastDone(Routine r, List<Workout> workouts) => workouts.where((w) => w.routineId == r.id).firstOrNull?.date;

/// Días sin hacerla. Una que nunca se hizo cuenta desde que se creó y, si ya pasó un
/// tiempo, queda al final: probablemente no la usa.
int _idleDays(Routine r, String? last, String today) {
  if (last != null) return daysBetween(last, today);
  if (r.updatedAt <= 0) return 0;
  final age = daysBetween(toDateKey(DateTime.fromMillisecondsSinceEpoch(r.updatedAt)), today);
  return age > _newRoutineDays ? -1 : age + 1;
}

String _ago(String date, String today) {
  final days = daysBetween(date, today);
  final f = l10n.format;
  return switch (days) {
    <= 0 => f.today,
    1 => f.yesterday,
    < 14 => f.daysAgo(days),
    < 60 => f.weeksAgo(days ~/ 7),
    _ => f.monthsAgo(days ~/ 30),
  };
}
