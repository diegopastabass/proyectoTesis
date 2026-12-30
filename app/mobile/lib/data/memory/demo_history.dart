/// Meses de entrenamiento de ejemplo para el modo demostración: tres rutinas de fuerza por
/// semana con pesos que suben, dos salidas de cardio y algunas semanas flojas. Siempre es
/// el mismo para el mismo día.
library;

import '../../core/body/progress.dart';
import '../../core/cardio/activity.dart';
import '../../core/common/date.dart';
import '../../core/strength/models.dart';
import 'memory_backend.dart';

class DemoHistory {
  const DemoHistory({this.routines = const [], this.workouts = const [], this.cardio = const [], this.weights = const []});

  final List<Routine> routines;
  final List<Workout> workouts;
  final List<({CardioActivity activity, CardioTrack track})> cardio;
  final List<WeightEntry> weights;
}

/// Ejercicio de la demostración: series, repeticiones y el peso al empezar y ahora.
typedef _Lift = ({String id, String name, int sets, double reps, double from, double to});

const _push = <_Lift>[
  (id: 'Barbell_Bench_Press_-_Medium_Grip', name: 'Press de banca con barra', sets: 4, reps: 8, from: 40, to: 57.5),
  (id: 'Incline_Dumbbell_Press', name: 'Press inclinado con mancuernas', sets: 3, reps: 10, from: 12.5, to: 20),
  (id: 'Butterfly', name: 'Contractor de pecho', sets: 3, reps: 12, from: 25, to: 40),
  (id: 'Standing_Military_Press', name: 'Press militar de pie', sets: 3, reps: 8, from: 25, to: 37.5),
  (id: 'Side_Lateral_Raise', name: 'Elevaciones laterales', sets: 4, reps: 12, from: 6, to: 10),
  (id: 'Triceps_Pushdown', name: 'Extensión de tríceps en polea', sets: 3, reps: 12, from: 15, to: 25),
];
const _pull = <_Lift>[
  (id: 'Bent_Over_Barbell_Row', name: 'Remo con barra', sets: 4, reps: 8, from: 40, to: 60),
  (id: 'Wide-Grip_Lat_Pulldown', name: 'Jalón al pecho agarre ancho', sets: 4, reps: 10, from: 35, to: 52.5),
  (id: 'Seated_Cable_Rows', name: 'Remo en polea baja', sets: 3, reps: 10, from: 30, to: 45),
  (id: 'Face_Pull', name: 'Face pull', sets: 3, reps: 15, from: 10, to: 17.5),
  (id: 'Barbell_Curl', name: 'Curl con barra', sets: 4, reps: 10, from: 17.5, to: 27.5),
];
const _legs = <_Lift>[
  (id: 'Barbell_Squat', name: 'Sentadilla con barra', sets: 4, reps: 6, from: 50, to: 85),
  (id: 'Barbell_Hip_Thrust', name: 'Hip thrust con barra', sets: 4, reps: 10, from: 50, to: 95),
  (id: 'Lying_Leg_Curls', name: 'Curl femoral acostado', sets: 3, reps: 12, from: 20, to: 35),
  (id: 'Standing_Calf_Raises', name: 'Elevación de talones de pie', sets: 4, reps: 15, from: 40, to: 65),
  (id: 'Crunches', name: 'Abdominales', sets: 4, reps: 20, from: 0, to: 0),
];

const _days = [('demo-empuje', 'Empuje', _push, 1), ('demo-tiron', 'Tirón', _pull, 3), ('demo-pierna', 'Pierna', _legs, 5)];

/// `weeks` semanas que terminan la semana antepasada: los últimos días ya tienen sus propios
/// datos de ejemplo.
DemoHistory demoHistory(String today, int weeks) {
  if (weeks <= 0) return const DemoHistory();
  final monday = addDays(today, 1 - fromDateKey(today).weekday);

  List<StrengthSet> sets(_Lift l, double progress) {
    // De a 2,5 kg, como los discos.
    final kg = ((l.from + (l.to - l.from) * progress) / 2.5).round() * 2.5;
    return [
      for (var i = 0; i < l.sets; i++) StrengthSet(kg: l.to == 0 ? null : (l.to <= 10 ? (l.from + (l.to - l.from) * progress).roundToDouble() : kg), reps: l.reps - (i == l.sets - 1 ? 1 : 0)),
    ];
  }

  final workouts = <Workout>[];
  final cardio = <({CardioActivity activity, CardioTrack track})>[];
  final weights = <WeightEntry>[];
  for (var w = weeks; w >= 0; w--) {
    final progress = (weeks - w) / weeks;
    final start = addDays(monday, -7 * w);
    // Dos semanas de vacaciones a mitad de camino y una semana floja cada seis.
    final away = w == weeks ~/ 2 || w == weeks ~/ 2 + 1;
    for (final (index, (id, name, lifts, weekday)) in _days.indexed) {
      final date = addDays(start, weekday - 1);
      final ago = daysBetween(date, today);
      if (away || ago < 1 || ago == 2 || ago == 9 || (w % 6 == 4 && index == 1)) continue;
      final at = fromDateKey(date).add(const Duration(hours: 19)).millisecondsSinceEpoch;
      workouts.add(Workout(
        id: '$id-$w',
        routineId: id,
        name: name,
        date: date,
        startedAt: at,
        finishedAt: at + (52 + (w * 7 + index * 5) % 14) * 60000,
        rpe: 6 + (w + index) % 3,
        exercises: [for (final l in lifts) WorkoutExercise(exerciseId: l.id, name: l.name, sets: sets(l, progress), restSec: 90)],
      ));
    }
    if (!away) {
      final tuesday = daysBetween(addDays(start, 1), today);
      final saturday = daysBetween(addDays(start, 5), today);
      if (tuesday > 7) cardio.add(sampleCardio(Discipline.running, daysAgo: tuesday, km: 5 + (w % 3), speedMs: 2.7 + 0.4 * progress, rpe: 5, everyS: 12));
      if (saturday > 7) {
        final ride = w % 4 == 1;
        cardio.add(ride
            ? sampleCardio(Discipline.cycling, daysAgo: saturday, km: 28, speedMs: 6.8, climbM: 60, rpe: 5, everyS: 12)
            : sampleCardio(Discipline.running, daysAgo: saturday, km: 7 + 14.2 * progress * (w % 4 == 0 ? 1 : 0.7), speedMs: 2.6 + 0.35 * progress, climbM: 40, rpe: 6, everyS: 12));
      }
    }
    if (7 * w > 40) weights.add(WeightEntry(date: start, kg: 86.8 - 2.2 * progress + (w % 3) * 0.2));
  }
  return DemoHistory(
    workouts: workouts,
    cardio: cardio,
    weights: weights,
    routines: [
      for (final (id, name, lifts, _) in _days)
        Routine(id: id, name: name, updatedAt: 0, exercises: [for (final l in lifts) RoutineExercise(exerciseId: l.id, sets: sets(l, 1), restSec: 90)]),
    ],
  );
}
