/// Meta de una ruta (R26.4): una distancia, un tiempo, un ritmo o intervalos.
library;

import '../../l10n/l10n.dart';
import '../common/numbers.dart';
import 'activity.dart';

enum GoalKind { distance, time, pace, intervals }

/// Cuánto dura un paso: metros o segundos (uno de los dos).
class StepTarget {
  const StepTarget.meters(int this.meters) : seconds = null;
  const StepTarget.seconds(int this.seconds) : meters = null;

  static StepTarget? tryParse(Object? m) => switch (m) {
        {'m': final num m} when m > 0 => StepTarget.meters(m.toInt()),
        {'s': final num s} when s > 0 => StepTarget.seconds(s.toInt()),
        _ => null,
      };

  final int? meters;
  final int? seconds;

  Map<String, dynamic> toMap() => {'m': ?meters, 's': ?seconds};

  @override
  bool operator ==(Object other) => other is StepTarget && other.meters == meters && other.seconds == seconds;

  @override
  int get hashCode => Object.hash(meters, seconds);
}

/// Un paso de los intervalos: calentar, esfuerzo, descanso o vuelta a la calma.
class PlanStep {
  const PlanStep(this.kind, this.target, {this.rep = 0});

  final LapKind kind;
  final StepTarget target;

  /// Repetición (desde 1) en los pasos de esfuerzo y descanso.
  final int rep;
}

class RoutePlan {
  const RoutePlan.distance(int this.meters)
      : kind = GoalKind.distance,
        seconds = null,
        paceS = null,
        reps = 0,
        warmup = null,
        work = null,
        rest = null,
        cooldown = null;
  const RoutePlan.time(int this.seconds)
      : kind = GoalKind.time,
        meters = null,
        paceS = null,
        reps = 0,
        warmup = null,
        work = null,
        rest = null,
        cooldown = null;

  /// Ritmo en segundos por kilómetro (en bici se escribe y se muestra como velocidad).
  const RoutePlan.pace(double this.paceS)
      : kind = GoalKind.pace,
        meters = null,
        seconds = null,
        reps = 0,
        warmup = null,
        work = null,
        rest = null,
        cooldown = null;
  const RoutePlan.intervals({required this.reps, required StepTarget this.work, this.rest, this.warmup, this.cooldown})
      : kind = GoalKind.intervals,
        meters = null,
        paceS = null,
        seconds = null;

  /// null si no se entiende.
  static RoutePlan? tryParse(Object? data) {
    if (data is! Map) return null;
    final n = (data['v'] as num?)?.toInt() ?? 0;
    return switch (GoalKind.values.where((k) => k.name == data['k']).firstOrNull) {
      GoalKind.distance when n > 0 => RoutePlan.distance(n),
      GoalKind.time when n > 0 => RoutePlan.time(n),
      GoalKind.pace when n > 0 => RoutePlan.pace((data['v'] as num).toDouble()),
      GoalKind.intervals when n > 0 => switch (StepTarget.tryParse(data['work'])) {
          final work? => RoutePlan.intervals(
              reps: n,
              work: work,
              rest: StepTarget.tryParse(data['rest']),
              warmup: StepTarget.tryParse(data['warmup']),
              cooldown: StepTarget.tryParse(data['cooldown']),
            ),
          null => null,
        },
      _ => null,
    };
  }

  final GoalKind kind;
  final int? meters;

  final int? seconds;
  final double? paceS;
  final int reps;
  final StepTarget? warmup;
  final StepTarget? work;
  final StepTarget? rest;
  final StepTarget? cooldown;

  /// Pasos en orden. El último descanso se omite: después viene la vuelta a la calma.
  List<PlanStep> get steps => [
        if (warmup case final t?) PlanStep(LapKind.warmup, t),
        for (var i = 1; i <= reps; i++) ...[
          if (work case final t?) PlanStep(LapKind.work, t, rep: i),
          if (rest case final t? when i < reps) PlanStep(LapKind.rest, t, rep: i),
        ],
        if (cooldown case final t?) PlanStep(LapKind.cooldown, t),
      ];

  /// "5 km", "30 min", "5:30 /km" ("28 km/h" en bici) o "6 × 400 m".
  String summary(Discipline d) => l10n.route.planSummary(this, d);

  Map<String, dynamic> toMap() => {
        'k': kind.name,
        'v': meters ?? seconds ?? (paceS == null ? reps : round2(paceS!)),
        'work': ?work?.toMap(),
        'rest': ?rest?.toMap(),
        'warmup': ?warmup?.toMap(),
        'cooldown': ?cooldown?.toMap(),
      };

  @override
  bool operator ==(Object other) =>
      other is RoutePlan &&
      other.kind == kind &&
      other.meters == meters &&
      other.seconds == seconds &&
      other.paceS == paceS &&
      other.reps == reps &&
      other.work == work &&
      other.rest == rest &&
      other.warmup == warmup &&
      other.cooldown == cooldown;

  @override
  int get hashCode => Object.hash(kind, meters, seconds, paceS, reps, work, rest, warmup, cooldown);
}

/// Series de siempre para partir, por disciplina.
List<RoutePlan> intervalPresets(Discipline d) => switch (d) {
      Discipline.cycling => const [
          RoutePlan.intervals(reps: 4, work: StepTarget.seconds(240), rest: StepTarget.seconds(180), warmup: StepTarget.seconds(900), cooldown: StepTarget.seconds(600)),
          RoutePlan.intervals(reps: 8, work: StepTarget.seconds(60), rest: StepTarget.seconds(60), warmup: StepTarget.seconds(900), cooldown: StepTarget.seconds(600)),
          RoutePlan.intervals(reps: 2, work: StepTarget.seconds(1200), rest: StepTarget.seconds(300), warmup: StepTarget.seconds(900), cooldown: StepTarget.seconds(600)),
        ],
      Discipline.trekking => const [
          RoutePlan.intervals(reps: 5, work: StepTarget.seconds(180), rest: StepTarget.seconds(120), warmup: StepTarget.seconds(600), cooldown: StepTarget.seconds(600)),
        ],
      _ => const [
          RoutePlan.intervals(reps: 6, work: StepTarget.meters(400), rest: StepTarget.seconds(90), warmup: StepTarget.seconds(600), cooldown: StepTarget.seconds(300)),
          RoutePlan.intervals(reps: 4, work: StepTarget.meters(1000), rest: StepTarget.seconds(120), warmup: StepTarget.seconds(600), cooldown: StepTarget.seconds(300)),
          RoutePlan.intervals(reps: 10, work: StepTarget.seconds(60), rest: StepTarget.seconds(60), warmup: StepTarget.seconds(600), cooldown: StepTarget.seconds(300)),
        ],
    };
