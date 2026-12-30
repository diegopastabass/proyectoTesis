/// Lo que la app avisa durante la ruta (R26.2 a R26.4): cambios de paso en los intervalos, meta
/// cumplida y el resumen por voz cada cierta distancia o tiempo.
library;

import 'dart:convert';
import 'dart:math' as math;

import '../../l10n/l10n.dart';
import '../common/numbers.dart';
import 'activity.dart';
import 'route_plan.dart';

/// Preferencias de la voz (en el teléfono).
class VoicePrefs {
  const VoicePrefs({this.enabled = false, this.everyM = 1000, this.everyMin});

  factory VoicePrefs.fromJson(String? raw) {
    if (raw == null) return const VoicePrefs();
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return VoicePrefs(enabled: m['enabled'] == true, everyM: (m['everyM'] as num?)?.toInt(), everyMin: (m['everyMin'] as num?)?.toInt());
    } on Object {
      return const VoicePrefs();
    }
  }

  final bool enabled;

  /// Cada cuántos metros habla (null = no por distancia).
  final int? everyM;

  /// Cada cuántos minutos habla (null = no por tiempo).
  final int? everyMin;

  VoicePrefs copyWith({bool? enabled}) => VoicePrefs(enabled: enabled ?? this.enabled, everyM: everyM, everyMin: everyMin);

  String toJson() => jsonEncode({'enabled': enabled, 'everyM': everyM, 'everyMin': everyMin});

  @override
  bool operator ==(Object other) => other is VoicePrefs && other.enabled == enabled && other.everyM == everyM && other.everyMin == everyMin;

  @override
  int get hashCode => Object.hash(enabled, everyM, everyMin);
}

/// Avisos de la ruta.
sealed class RouteNews {
  const RouteNews();
}

/// Empezó otro paso de los intervalos.
class StepNews extends RouteNews {
  const StepNews(this.step, this.reps);

  final PlanStep step;
  final int reps;
}

/// Terminaron los intervalos.
class PlanDoneNews extends RouteNews {
  const PlanDoneNews();
}

/// Se cumplió la meta de distancia o de tiempo.
class GoalNews extends RouteNews {
  const GoalNews(this.plan);

  final RoutePlan plan;
}

/// Toca decir cómo va.
class SummaryNews extends RouteNews {
  const SummaryNews();
}

/// Avanza los pasos cumplidos y devuelve qué hay que avisar, del más viejo al más nuevo.
///
/// Un paso por tiempo termina justo a su hora aunque la app lo note tarde: el siguiente no
/// hereda el atraso.
List<RouteNews> advancePlan(Recording r, int now) {
  final out = <RouteNews>[];
  if (r.paused) return out;
  while (r.step != null && r.stepLeft(now) <= 0) {
    final t = r.step!.target;
    r.mark(now, meters: t.meters?.toDouble(), seconds: t.seconds);
    final next = r.step;
    out.add(next == null ? const PlanDoneNews() : StepNews(next, r.plan!.reps));
  }
  final plan = r.plan;
  if (plan != null && !r.goalDone) {
    final done = switch (plan.kind) {
      GoalKind.distance => r.metrics.distanceM >= plan.meters!,
      GoalKind.time => r.activeMs(now) >= plan.seconds! * 1000,
      _ => false,
    };
    if (done) {
      r.goalDone = true;
      out.add(GoalNews(plan));
    }
  }
  return out;
}

/// Cuándo toca el próximo resumen por voz. Al seguir una grabación ya empezada no repite los
/// kilómetros que ya pasaron.
class SummaryClock {
  int? _meters;
  int? _minutes;

  void reset() {
    _meters = null;
    _minutes = null;
  }

  /// true si se cruzó una distancia o un tiempo desde la última llamada.
  bool due(VoicePrefs prefs, Recording r, int now) {
    final m = prefs.everyM == null ? 0 : r.metrics.distanceM ~/ prefs.everyM!;
    final t = prefs.everyMin == null ? 0 : r.activeMs(now) ~/ (prefs.everyMin! * 60000);
    final crossed = (_meters != null && m > _meters!) || (_minutes != null && t > _minutes!);
    _meters = m;
    _minutes = t;
    return crossed;
  }
}

/// Lo que se dice en voz alta en un aviso.
String spokenNews(RouteNews news, Recording r, int now) {
  final t = l10n.route;
  return switch (news) {
    StepNews(:final step, :final reps) => t.sayStep(step, reps),
    PlanDoneNews() => t.sayPlanDone,
    GoalNews(:final plan) => t.sayGoalDone(plan),
    SummaryNews() => spokenSummary(r, now),
  };
}

/// "3 kilómetros. Tiempo, 16 minutos 30 segundos. Último kilómetro, 5 minutos 20 segundos.
/// Ritmo medio, 5 minutos 30 segundos por kilómetro. Faltan 2 kilómetros."
String spokenSummary(Recording r, int now) {
  final t = l10n.route;
  final s = r.stats(now);
  final last = r.metrics.splits.lastOrNull;
  final plan = r.plan;
  final left = plan == null || r.goalDone
      ? null
      : switch (plan.kind) {
          GoalKind.distance => t.sayLeft(meters: plan.meters! - s.distanceM),
          GoalKind.time => t.sayLeft(seconds: plan.seconds! - r.activeMs(now) ~/ 1000),
          GoalKind.pace => switch (paceGap(r, now)) { final gap? => t.sayPaceGap(gap, speed: r.discipline == Discipline.cycling), null => null },
          GoalKind.intervals => null,
        };
  return [
    t.sayDistance(s.distanceM),
    t.sayTime(s.durationS.round()),
    if (r.discipline == Discipline.cycling)
      t.saySpeed(round1(s.avgSpeedMs * 3.6))
    else ...[
      // El último kilómetro solo se dice recién terminado.
      if (last != null && last.distanceM == 1000 && s.distanceM - last.index * 1000 < 100) t.sayLastKm(last.movingS.round()),
      if (s.distanceM >= 200) t.sayPace(s.paceSPerKm.round()),
    ],
    if (r.discipline == Discipline.trekking && s.gainM >= 1) t.sayClimb(jsRound(s.gainM)),
    ?left,
  ].join(' ');
}

/// Cuánto más lento (positivo) o más rápido se va que el ritmo buscado: segundos por kilómetro
/// o, en bici, km/h. null con menos de 200 m: el promedio aún no dice nada.
double? paceGap(Recording r, int now) {
  final goal = r.plan?.paceS;
  final s = r.stats(now);
  if (goal == null || s.distanceM < 200 || s.movingS <= 0) return null;
  return r.discipline == Discipline.cycling ? round1(3600 / goal - s.avgSpeedMs * 3.6) : (s.paceSPerKm - goal).roundToDouble();
}

/// Hasta esta diferencia se va "al ritmo de la meta": segundos por kilómetro o km/h.
double paceTolerance({bool speed = false}) => speed ? 0.5 : 5;

/// Avance de la meta, de 0 a 1 (null si la meta es un ritmo o los intervalos ya terminaron).
double? goalProgress(Recording r, int now) {
  final plan = r.plan;
  if (plan == null) return null;
  return switch (plan.kind) {
    GoalKind.distance => math.min(1, r.metrics.distanceM / plan.meters!),
    GoalKind.time => math.min(1, r.activeMs(now) / (plan.seconds! * 1000)),
    GoalKind.pace => null,
    GoalKind.intervals => switch (r.step) {
        final s? => (1 - r.stepLeft(now) / (s.target.meters ?? s.target.seconds!)).clamp(0.0, 1.0),
        null => null,
      },
  };
}
