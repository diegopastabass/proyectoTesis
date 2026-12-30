/// Recuperación estimada de cada músculo (R19.1, R19.2).
///
/// Cada sesión deja una fatiga que baja en línea recta hasta desaparecer:
/// - **Fuerza**: las series del músculo por el esfuerzo de la sesión. Diez series dejan el
///   músculo sin margen y cinco a la mitad.
/// - **Cardio**: la carga de la actividad (esfuerzo × minutos) repartida entre los músculos
///   de las piernas según la disciplina. Bajar cerros suma a los cuádriceps, porque frenar
///   castiga más que subir.
/// - **Tiempo**: entre 24 y 96 horas según la fatiga. Con pocas series lejos del fallo se
///   recupera en un día; al fallo o con mucho volumen, en dos o tres (Morán-Navarro et al., 2017).
///
/// Es una estimación para ordenar lo que se sugiere, no un diagnóstico: la persona puede
/// corregirla ("lo siento cargado") y su palabra manda (R19.4).
library;

import 'dart:math' as math;

import '../../l10n/l10n.dart';
import '../cardio/activity.dart';
import '../common/date.dart';
import '../common/numbers.dart';
import '../strength/catalog.dart';
import '../strength/models.dart';
import '../strength/muscles.dart';
import '../strength/stats.dart';
import 'load.dart';

enum RecoveryState {
  /// Desde 85 %.
  ready,

  /// Entre 50 y 84 %.
  half,

  /// Menos de 50 %.
  tired;

  static RecoveryState of(double percent) => percent >= 85
      ? ready
      : percent >= 50
          ? half
          : tired;
}

/// Lo que la persona dijo de un músculo: "lo siento cargado" o "lo siento bien".
class MuscleFeel {
  const MuscleFeel({required this.loaded, required this.at});

  static MuscleFeel? fromMap(Object? data) {
    if (data is! Map || data['at'] is! num) return null;
    return MuscleFeel(loaded: data['loaded'] == true, at: (data['at'] as num).toInt());
  }

  final bool loaded;

  /// Cuándo lo dijo (ms).
  final int at;

  Map<String, dynamic> toMap() => {'loaded': loaded, 'at': at};
}

Map<String, MuscleFeel> feelsFromMap(Map<String, dynamic> data) => {
      for (final MapEntry(:key, :value) in data.entries) key: ?MuscleFeel.fromMap(value),
    };

/// La sesión que más pesa en el estado de un músculo.
class RecoveryCause {
  const RecoveryCause({required this.at, required this.kind, this.name = '', this.sets = 0, this.discipline, this.km = 0, this.minutes = 0});

  /// Cuándo terminó (ms).
  final int at;
  final LoadKind kind;
  final String name;

  /// Series del músculo, en fuerza.
  final double sets;
  final Discipline? discipline;
  final double km;
  final int minutes;

  String get date => toDateKey(DateTime.fromMillisecondsSinceEpoch(at));

  /// "los 12 km de ayer", "las 8 series del lunes".
  String describe(String today) {
    final when = l10n.muscles.ofDay(daysBetween(date, today), fromDateKey(date).weekday);
    return kind == LoadKind.strength
        ? l10n.muscles.causeSets(formatNumber(sets, maxFractionDigits: 0), when)
        : km >= 1
            ? l10n.muscles.causeKm(formatNumber(km, maxFractionDigits: km < 10 ? 1 : 0), when)
            : l10n.muscles.causeMinutes(minutes, when);
  }
}

class MuscleRecovery {
  const MuscleRecovery({required this.muscle, this.percent = 100, this.hoursLeft = 0, this.cause, this.feel});

  final String muscle;

  /// 0 = recién exigido, 100 = descansado.
  final double percent;

  /// Horas hasta quedar listo (0 si ya lo está).
  final int hoursLeft;
  final RecoveryCause? cause;

  /// Lo que dijo la persona, mientras siga pesando en el resultado.
  final MuscleFeel? feel;

  RecoveryState get state => RecoveryState.of(percent);
}

/// Lo mismo, para los deportes que se anotan a mano. De «Otro deporte» no se supone nada.
const _sportMuscles = {
  OtherSport.elliptical: {'quadriceps': 0.8, 'glutes': 0.7, 'hamstrings': 0.6, 'calves': 0.5},
  OtherSport.rowing: {'lats': 1.0, 'middle back': 0.9, 'quadriceps': 0.8, 'hamstrings': 0.6, 'glutes': 0.6, 'lower back': 0.6, 'biceps': 0.5},
  OtherSport.stairs: {'quadriceps': 1.0, 'glutes': 0.9, 'calves': 0.7, 'hamstrings': 0.5},
  OtherSport.swimming: {'shoulders': 1.0, 'lats': 1.0, 'triceps': 0.6, 'chest': 0.5, 'middle back': 0.5},
  OtherSport.football: {'quadriceps': 0.9, 'hamstrings': 0.9, 'calves': 0.9, 'glutes': 0.6, 'adductors': 0.6},
  OtherSport.basketball: {'quadriceps': 0.9, 'calves': 0.9, 'glutes': 0.6, 'hamstrings': 0.6},
  OtherSport.volleyball: {'quadriceps': 0.7, 'calves': 0.7, 'shoulders': 0.6},
  OtherSport.tennis: {'quadriceps': 0.7, 'calves': 0.7, 'shoulders': 0.7, 'forearms': 0.6},
  OtherSport.padel: {'quadriceps': 0.7, 'calves': 0.7, 'shoulders': 0.7, 'forearms': 0.6},
  OtherSport.dance: {'calves': 0.7, 'quadriceps': 0.6, 'glutes': 0.5},
  OtherSport.martialArts: {'shoulders': 0.8, 'quadriceps': 0.7, 'calves': 0.6, 'abdominals': 0.6},
  OtherSport.jumpRope: {'calves': 1.0, 'quadriceps': 0.6},
  OtherSport.walking: {'calves': 0.5, 'quadriceps': 0.4, 'glutes': 0.4},
};

/// Cuánto toca cada disciplina a cada músculo (1 = el que más trabaja).
const _cardioMuscles = {
  Discipline.running: {'calves': 1.0, 'quadriceps': 0.85, 'hamstrings': 0.85, 'glutes': 0.6},
  Discipline.cycling: {'quadriceps': 1.0, 'glutes': 0.7, 'hamstrings': 0.5, 'calves': 0.5},
  Discipline.trekking: {'quadriceps': 1.0, 'glutes': 0.8, 'calves': 0.8, 'hamstrings': 0.5},
};

/// Puntos de carga (esfuerzo × minutos) que pesan como una serie.
const _loadPerSet = 50.0;

/// Metros de bajada que pesan como una serie de cuádriceps, a pie.
const _descentPerSet = 200.0;

/// Series con las que un músculo queda sin margen.
const _fullSets = 10.0;

/// Fatiga que queda al decir "lo siento cargado", y las horas en que se va.
const _feltFatigue = 0.7;
const _feltHours = 48.0;

const _hourMs = 3600000;

/// Horas hasta desaparecer: 24 más unas cinco por serie, hasta 96.
double recoveryHours(double points) => math.min(96, 24 + 4.8 * points);

/// Series equivalentes: con el esfuerzo de siempre (6) cuentan tal cual; al máximo, un tercio más.
double _effort(int rpe) => 0.5 + rpe / 12;

class _Hit {
  const _Hit(this.points, this.cause);

  final double points;
  final RecoveryCause cause;
}

/// Estado de cada músculo del catálogo en `now`. Los que no aparecen están descansados.
Map<String, MuscleRecovery> muscleRecovery({
  required Iterable<Workout> workouts,
  required Iterable<CardioActivity> activities,
  required Exercise? Function(String id) exercise,
  required DateTime now,
  Map<String, MuscleFeel> feels = const {},
}) {
  final nowMs = now.millisecondsSinceEpoch;
  final from = nowMs - 96 * _hourMs;
  final hits = <String, List<_Hit>>{};

  for (final w in workouts) {
    if (w.finishedAt < from || w.startedAt > nowMs) continue;
    final sets = <String, double>{};
    for (final we in w.exercises) {
      final e = exercise(we.exerciseId);
      final n = we.sets.where(countsAsSet).length;
      if (e == null || n == 0) continue;
      muscleCredit(e).forEach((m, c) => sets[m] = (sets[m] ?? 0) + c * n);
    }
    final effort = _effort(w.rpe ?? defaultStrengthRpe);
    sets.forEach((m, n) => hits.putIfAbsent(m, () => []).add(_Hit(n * effort, RecoveryCause(at: w.finishedAt, kind: LoadKind.strength, name: w.name, sets: n))));
  }
  for (final a in activities) {
    if (a.finishedAt < from || a.startedAt > nowMs) continue;
    final load = cardioSessionLoad(a).load / _loadPerSet;
    final cause = RecoveryCause(
      at: a.finishedAt,
      kind: LoadKind.cardio,
      name: a.title,
      discipline: a.discipline,
      km: a.stats.distanceM / 1000,
      minutes: (a.stats.durationS / 60).round(),
    );
    final descent = a.discipline == Discipline.cycling ? 0.0 : a.stats.lossM / _descentPerSet;
    final muscles = _cardioMuscles[a.discipline] ?? _sportMuscles[a.sport] ?? const <String, double>{};
    muscles.forEach((m, share) {
      final points = load * share + (m == 'quadriceps' ? descent : 0);
      if (points > 0.5) hits.putIfAbsent(m, () => []).add(_Hit(points, cause));
    });
  }

  final out = <String, MuscleRecovery>{};
  for (final m in {...hits.keys, ...feels.keys}) {
    final feel = feels[m];
    var fatigue = 0.0;
    var left = 0.0;
    var top = 0.0;
    RecoveryCause? cause;
    for (final hit in hits[m] ?? const <_Hit>[]) {
      // "Lo siento bien" borra lo anterior a ese momento.
      if (feel != null && !feel.loaded && hit.cause.at <= feel.at) continue;
      final hours = recoveryHours(hit.points);
      final since = math.max(0, nowMs - hit.cause.at) / _hourMs;
      final now = math.min(1.0, hit.points / _fullSets) * math.max(0.0, 1 - since / hours);
      if (now <= 0) continue;
      fatigue += now;
      left = math.max(left, hours - since);
      if (now > top) {
        top = now;
        cause = hit.cause;
      }
    }
    var felt = false;
    if (feel != null && feel.loaded) {
      final since = math.max(0, nowMs - feel.at) / _hourMs;
      final reported = _feltFatigue * math.max(0.0, 1 - since / _feltHours);
      if (reported > fatigue) {
        fatigue = reported;
        left = math.max(left, _feltHours - since);
        felt = true;
      }
    } else if (feel != null) {
      felt = nowMs - feel.at < _feltHours * _hourMs;
    }
    final percent = 100.0 * (1 - math.min(1.0, fatigue));
    if (percent >= 99.5 && !felt) continue;
    out[m] = MuscleRecovery(
      muscle: m,
      percent: percent,
      hoursLeft: percent >= 85 ? 0 : _hoursToReady(fatigue, left),
      cause: cause,
      feel: felt ? feel : null,
    );
  }
  return out;
}

/// La fatiga baja en línea recta: faltan las horas hasta que quede en 15 %.
int _hoursToReady(double fatigue, double hoursLeft) => math.max(1, (hoursLeft * (1 - 0.15 / math.min(1.5, fatigue))).round());

/// Los músculos que mandan en cada parte: el estado de una parte es el del que está peor.
/// Los chicos (antebrazo, aductores, abductores) no la frenan.
const _mainMuscles = {
  'pecho': ['chest'],
  'espalda': ['lats', 'middle back', 'lower back'],
  'hombros': ['shoulders'],
  'brazos': ['biceps', 'triceps'],
  'piernas': ['quadriceps', 'hamstrings', 'calves'],
  'gluteos': ['glutes'],
  'core': ['abdominals'],
};

MuscleRecovery partRecovery(String part, Map<String, MuscleRecovery> recovery) => (_mainMuscles[part] ?? const <String>[])
    .map((m) => recovery[m] ?? MuscleRecovery(muscle: m))
    .fold(MuscleRecovery(muscle: part), (a, r) => r.percent < a.percent ? r : a);

/// Qué tan descansados están los músculos que pide una rutina (R19.3).
class Readiness {
  const Readiness({required this.percent, this.limiting});

  final double percent;

  /// El músculo que la frena, si alguno no está listo.
  final MuscleRecovery? limiting;

  RecoveryState get state => RecoveryState.of(percent);

  /// "Piernas a media recuperación por los 12 km de ayer"; null si está todo listo.
  String? reason(String today) {
    final r = limiting;
    if (r == null || r.state == RecoveryState.ready) return null;
    final part = partOfMuscle(r.muscle);
    // La parte solo si su nombre dice más que el músculo.
    final name = part == null ? muscleLabel(r.muscle) : part.label;
    if (r.feel?.loaded ?? false) return l10n.muscles.feltLoaded(name);
    return l10n.muscles.recoveringBecause(name, tired: r.state == RecoveryState.tired, cause: r.cause?.describe(today));
  }
}

/// Lo que descansaron los músculos principales de la rutina, según las series que les toca.
/// El que tiene menos de tres series no la frena.
Readiness routineReadiness(Routine r, Exercise? Function(String id) exercise, Map<String, MuscleRecovery> recovery) {
  final sets = <String, double>{};
  for (final re in r.exercises) {
    final e = exercise(re.exerciseId);
    if (e == null) continue;
    final n = re.sets.where(countsAsSet).length;
    for (final m in e.primary) {
      sets[m] = (sets[m] ?? 0) + n;
    }
  }
  final total = sets.values.fold(0.0, (a, n) => a + n);
  if (total == 0) return const Readiness(percent: 100);
  var percent = 0.0;
  MuscleRecovery? limiting;
  sets.forEach((m, n) {
    final state = recovery[m] ?? MuscleRecovery(muscle: m);
    percent += state.percent * n / total;
    if (n >= 3 && state.percent < (limiting?.percent ?? 85)) limiting = state;
  });
  // Un músculo que carga con buena parte de la rutina la frena aunque el resto esté listo.
  if (limiting case final l? when sets[l.muscle]! / total >= 0.3) percent = math.min(percent, l.percent);
  return Readiness(percent: percent, limiting: limiting);
}
