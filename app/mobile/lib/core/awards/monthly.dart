/// Desafío personal del mes (R21.4): se propone según lo que la persona ya hace, y ella lo
/// acepta, lo cambia o lo rechaza. Nunca habla de comer menos ni de bajar de peso.
library;

import 'dart:math' as math;

import '../../l10n/l10n.dart';
import '../activity/calendar.dart';
import '../cardio/activity.dart';
import '../common/date.dart';
import '../strength/models.dart';

enum ChallengeKind {
  /// Sesiones de fuerza o cardio.
  sessions,

  /// Kilómetros de cardio.
  km,

  /// Días con algo entrenado.
  activeDays,

  /// Días con comida registrada.
  loggedDays;

  static ChallengeKind? from(Object? name) => values.where((k) => k.name == name).firstOrNull;
}

/// Un objetivo para el mes.
class MonthlyGoal {
  const MonthlyGoal(this.kind, this.target);

  final ChallengeKind kind;
  final int target;

  String get title => l10n.awards.challengeTitle(kind, target);

  @override
  bool operator ==(Object other) => other is MonthlyGoal && other.kind == kind && other.target == target;

  @override
  int get hashCode => Object.hash(kind, target);
}

/// Lo que respondió la persona para un mes.
class MonthlyAnswer {
  const MonthlyAnswer({required this.month, this.goal});

  static MonthlyAnswer? fromMap(Map<String, dynamic> m) {
    final month = m['month'] as String?;
    if (month == null) return null;
    final kind = ChallengeKind.from(m['kind']);
    final target = (m['target'] as num?)?.toInt();
    return MonthlyAnswer(month: month, goal: kind == null || target == null ? null : MonthlyGoal(kind, target));
  }

  /// 'YYYY-MM'.
  final String month;

  /// null = no quiso desafío este mes.
  final MonthlyGoal? goal;

  Map<String, dynamic> toMap() => {'month': month, 'kind': ?goal?.kind.name, 'target': ?goal?.target};
}

/// Lo hecho en un mes, en cada medida.
class MonthTotals {
  const MonthTotals({this.sessions = 0, this.km = 0, this.activeDays = 0, this.loggedDays = 0});

  factory MonthTotals.of(String month, {required Iterable<Workout> workouts, required Iterable<CardioActivity> cardio, required Iterable<LoggedDay> days}) {
    final dates = <String>[for (final w in workouts) if (w.date.startsWith(month)) w.date];
    var km = 0.0;
    for (final a in cardio) {
      if (!a.date.startsWith(month)) continue;
      dates.add(a.date);
      km += a.stats.distanceM / 1000;
    }
    return MonthTotals(
      sessions: dates.length,
      km: km,
      activeDays: dates.toSet().length,
      loggedDays: days.where((d) => d.entries > 0 && d.date.startsWith(month)).length,
    );
  }

  final int sessions;
  final double km;
  final int activeDays;
  final int loggedDays;

  double of(ChallengeKind kind) => switch (kind) {
        ChallengeKind.sessions => sessions.toDouble(),
        ChallengeKind.km => km,
        ChallengeKind.activeDays => activeDays.toDouble(),
        ChallengeKind.loggedDays => loggedDays.toDouble(),
      };
}

String _month(String date) => date.substring(0, 7);

/// Lo que se puede proponer este mes: algo más que un mes normal de la persona (la mediana
/// de los tres anteriores), con un mínimo alcanzable. El primero cambia cada mes.
List<MonthlyGoal> monthlyGoals(String today, {required Iterable<Workout> workouts, required Iterable<CardioActivity> cardio, required Iterable<LoggedDay> days}) {
  final past = [
    for (var i = 1; i <= 3; i++) MonthTotals.of(_month(addMonths(today, -i)), workouts: workouts, cardio: cardio, days: days),
  ];
  final lastDay = daysBetween(monthStart(today), addMonths(today, 1));
  int target(ChallengeKind kind, {required int least, required int most, int step = 1}) {
    final values = [for (final m in past) m.of(kind)]..sort();
    final usual = values[1];
    final raw = math.max(least, (usual * 1.15).ceil());
    return math.min(most, (raw / step).ceil() * step);
  }

  final goals = [
    MonthlyGoal(ChallengeKind.sessions, target(ChallengeKind.sessions, least: 8, most: 24)),
    // Sin cardio en tres meses no se propone una distancia.
    if (past.any((m) => m.km > 0)) MonthlyGoal(ChallengeKind.km, target(ChallengeKind.km, least: 20, most: 300, step: 5)),
    MonthlyGoal(ChallengeKind.activeDays, target(ChallengeKind.activeDays, least: 8, most: 22)),
    MonthlyGoal(ChallengeKind.loggedDays, target(ChallengeKind.loggedDays, least: 15, most: lastDay)),
  ];
  final first = fromDateKey(today).month % goals.length;
  return [...goals.skip(first), ...goals.take(first)];
}

/// El desafío del mes en curso y cómo va.
class MonthlyChallenge {
  const MonthlyChallenge({required this.goal, required this.value, required this.accepted, required this.daysLeft});

  final MonthlyGoal goal;
  final double value;
  final bool accepted;

  /// Días que quedan, con hoy.
  final int daysLeft;

  double get progress => (value / goal.target).clamp(0, 1).toDouble();

  bool get done => value >= goal.target;
}

/// El desafío aceptado o, sin respuesta para este mes, el primero que se propone. null si
/// la persona no quiso.
MonthlyChallenge? monthlyChallenge(
  String today, {
  required MonthlyAnswer? answer,
  required Iterable<Workout> workouts,
  required Iterable<CardioActivity> cardio,
  required Iterable<LoggedDay> days,
}) {
  final month = _month(today);
  final answered = answer?.month == month;
  if (answered && answer!.goal == null) return null;
  final goal = answered ? answer!.goal! : monthlyGoals(today, workouts: workouts, cardio: cardio, days: days).first;
  return MonthlyChallenge(
    goal: goal,
    value: MonthTotals.of(month, workouts: workouts, cardio: cardio, days: days).of(goal.kind),
    accepted: answered,
    daysLeft: daysBetween(today, addMonths(today, 1)),
  );
}
