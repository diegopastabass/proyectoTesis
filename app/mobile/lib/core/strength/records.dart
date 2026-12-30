/// Libro de marcas (R21.2): lo mejor de cada ejercicio de fuerza y de cada disciplina.
library;

import '../cardio/activity.dart';
import '../common/units.dart';
import 'models.dart';
import 'stats.dart';

/// Una marca y la sesión en que se hizo.
class RecordMark {
  const RecordMark({required this.value, this.kg = 0, this.reps = 0, required this.date, required this.sourceId});

  /// Lo que se compara: kilos, 1RM estimado, volumen o repeticiones.
  final double value;
  final double kg;
  final double reps;
  final String date;

  /// Sesión de fuerza o actividad.
  final String sourceId;
}

/// Repeticiones que muestra la tabla de cada ejercicio.
const recordReps = [1, 2, 3, 4, 5, 6, 8, 10, 12];

class ExerciseRecords {
  ExerciseRecords({required this.exerciseId, required this.name, required this.unit});

  final String exerciseId;
  final String name;

  /// La unidad en que se anotó la última vez.
  WeightUnit unit;
  int sessions = 0;
  String lastDate = '';

  RecordMark? weight;
  RecordMark? oneRepMax;
  RecordMark? volume;

  /// Más repeticiones en una serie, para los ejercicios sin peso.
  RecordMark? reps;

  /// Serie más larga (segundos), de más distancia (metros) y placa más alta.
  RecordMark? time;
  RecordMark? distance;
  RecordMark? plates;

  /// Serie con menos ayuda (kilos).
  RecordMark? assist;

  /// Cómo se anotó la última vez.
  LogMode mode = LogMode.weight;

  /// Mejor peso levantado al menos esa cantidad de veces.
  final byReps = <int, RecordMark>{};

  /// La marca más reciente de las principales.
  String get latest => [weight, oneRepMax, volume, reps, time, distance, plates, assist].whereType<RecordMark>().fold('', (a, m) => m.date.compareTo(a) > 0 ? m.date : a);
}

/// Marcas de todos los ejercicios con series hechas, del que más se repite al que menos.
List<ExerciseRecords> strengthRecords(Iterable<Workout> workouts) {
  final sorted = sortWorkouts(workouts.toList());
  final out = <String, ExerciseRecords>{};
  RecordMark? better(RecordMark? a, RecordMark b) => b.value > 0 && b.value > (a?.value ?? 0) ? b : a;
  for (final w in sorted) {
    for (final we in w.exercises) {
      final sets = we.sets.where(isEffective).toList();
      if (sets.isEmpty) continue;
      final r = out.putIfAbsent(we.exerciseId, () => ExerciseRecords(exerciseId: we.exerciseId, name: we.name, unit: we.unit))
        ..unit = we.unit
        ..mode = we.mode
        ..sessions += 1
        ..lastDate = w.date;
      var volume = 0.0;
      for (final s in sets) {
        final kg = s.kg ?? 0, reps = s.reps ?? 0;
        volume += setVolume(s, we);
        RecordMark mark(double v) => RecordMark(value: v, kg: kg, reps: reps, date: w.date, sourceId: w.id);
        r
          ..weight = better(r.weight, mark(kg))
          ..oneRepMax = better(r.oneRepMax, mark(setOneRepMax(s, we)))
          ..reps = better(r.reps, mark(reps))
          ..time = better(r.time, mark(s.seconds ?? 0))
          ..distance = better(r.distance, mark(s.meters ?? 0))
          ..plates = better(r.plates, mark(s.plates ?? 0));
        if (s.assistKg case final help? when help < (r.assist?.value ?? double.infinity)) r.assist = mark(help);
        for (final n in recordReps) {
          if (reps >= n && kg > (r.byReps[n]?.value ?? 0)) r.byReps[n] = mark(kg);
        }
      }
      r.volume = better(r.volume, RecordMark(value: volume, date: w.date, sourceId: w.id));
    }
  }
  return out.values.toList()..sort((a, b) => b.sessions != a.sessions ? b.sessions.compareTo(a.sessions) : a.name.compareTo(b.name));
}

/// Marcas de una disciplina de cardio.
class CardioRecords {
  const CardioRecords({required this.discipline, this.distance, this.duration, this.climb, this.speed, required this.activities});

  final Discipline discipline;

  /// Metros, segundos en movimiento, metros de subida y velocidad media (m/s).
  final RecordMark? distance;
  final RecordMark? duration;
  final RecordMark? climb;
  final RecordMark? speed;
  final int activities;
}

/// Distancia desde la que cuenta la velocidad media: 200 m rápidos no son una marca.
double _minSpeedDistance(Discipline d) => d == Discipline.cycling ? 10000 : 3000;

List<CardioRecords> cardioRecords(Iterable<CardioActivity> activities) => [
      for (final d in Discipline.routes)
        if ([for (final a in activities) if (a.discipline == d) a] case final list when list.isNotEmpty)
          () {
            RecordMark? best(double Function(CardioActivity a) of) {
              RecordMark? top;
              for (final a in list) {
                final v = of(a);
                if (v > (top?.value ?? 0)) top = RecordMark(value: v, date: a.date, sourceId: a.id);
              }
              return top;
            }

            return CardioRecords(
              discipline: d,
              activities: list.length,
              distance: best((a) => a.stats.distanceM),
              duration: best((a) => a.stats.movingS),
              climb: best((a) => a.stats.gainM),
              speed: best((a) => a.stats.distanceM >= _minSpeedDistance(d) ? a.stats.avgSpeedMs : 0),
            );
          }(),
    ];
