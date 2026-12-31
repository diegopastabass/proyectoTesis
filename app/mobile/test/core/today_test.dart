import 'package:asistente_deportivo/core/cardio/activity.dart';
import 'package:asistente_deportivo/core/common/date.dart';
import 'package:asistente_deportivo/core/strength/models.dart';
import 'package:asistente_deportivo/core/strength/muscles.dart';
import 'package:asistente_deportivo/core/strength/plan.dart';
import 'package:asistente_deportivo/core/suggestions/alerts.dart';
import 'package:asistente_deportivo/core/suggestions/profile.dart';
import 'package:asistente_deportivo/core/suggestions/reason.dart';
import 'package:asistente_deportivo/core/suggestions/today.dart';
import 'package:asistente_deportivo/core/suggestions/weekly_plan.dart';
import 'package:asistente_deportivo/core/training/load.dart';
import 'package:asistente_deportivo/core/training/recovery.dart';
import 'package:flutter_test/flutter_test.dart';

/// Miércoles 11 de noviembre de 2026, 18:00.
final _now = DateTime(2026, 11, 11, 18);
const _today = '2026-11-11';

const _set = StrengthSet(kg: 50, reps: 8);

Routine _routine(String id, {int daysOld = 5, String exercise = 'press'}) => Routine(
      id: id,
      name: 'Rutina $id',
      exercises: [RoutineExercise(exerciseId: exercise, sets: const [StrengthSet(type: SetType.warmup, reps: 10), _set, _set, _set])],
      updatedAt: _now.subtract(Duration(days: daysOld)).millisecondsSinceEpoch,
    );

const _catalog = {
  'press': Exercise(id: 'press', name: 'Press', nameEn: 'Press', primary: ['chest'], secondary: ['triceps'], equipment: 'barbell'),
  'sentadilla': Exercise(id: 'sentadilla', name: 'Sentadilla', nameEn: 'Squat', primary: ['quadriceps'], secondary: ['glutes'], equipment: 'barbell'),
};

Workout _workout(String? routineId, String date, {String exercise = 'press', List<StrengthSet> sets = const [_set, _set, _set], int minutes = 52}) {
  final start = fromDateKey(date).add(const Duration(hours: 10)).millisecondsSinceEpoch;
  return Workout(
    id: 'w-$routineId-$date',
    routineId: routineId,
    name: 'Rutina $routineId',
    date: date,
    startedAt: start,
    finishedAt: start + minutes * 60000,
    exercises: [WorkoutExercise(exerciseId: exercise, name: exercise, sets: sets)],
  );
}

CardioActivity _run(String date) {
  final start = fromDateKey(date).add(const Duration(hours: 8)).millisecondsSinceEpoch;
  return CardioActivity(
    id: 'r-$date',
    discipline: Discipline.running,
    title: 'Carrera de la mañana',
    startedAt: start,
    finishedAt: start + 1800000,
    stats: const CardioStats(distanceM: 5000, movingS: 1800, durationS: 1800),
    updatedAt: start,
  );
}

PlannedSession _planned(SessionKind kind, int weekday) => PlannedSession(
      kind: kind,
      weekday: weekday,
      title: kind == SessionKind.strength ? 'Torso' : 'Running suave',
      minutes: 40,
      rpe: 4,
      discipline: kind == SessionKind.cardio ? Discipline.running : null,
      intensity: kind == SessionKind.cardio ? CardioIntensity.easy : null,
    );

WeeklyPlan _plan(List<PlannedSession> sessions) => WeeklyPlan(level: Level.beginner, orientation: Orientation.balanced, sessions: sessions, why: const <Reason>[]);

const _alert = FatigueAlert(
  id: 'a1',
  kind: AlertKind.loadSpike,
  severity: Severity.warning,
  title: 'Subiste bastante tu carga',
  text: 'Entrenaste más de lo habitual.',
  why: [],
  suggestion: 'Descansa bien.',
);

List<TodaySuggestion> _suggest({
  List<Routine>? routines,
  List<Workout> workouts = const [],
  List<CardioActivity> cardio = const [],
  TrainingPlan training = const TrainingPlan(),
  WeeklyPlan? weekly,
  List<FatigueAlert> alerts = const [],
  bool answered = true,
  Map<String, MuscleRecovery> recovery = const {},
}) =>
    todaySuggestions(TodayContext(
      now: _now,
      routines: routines ?? [_routine('A'), _routine('B')],
      workouts: [...workouts]..sort((a, b) => b.startedAt.compareTo(a.startedAt)),
      cardio: cardio,
      training: training,
      weekly: weekly,
      alerts: alerts,
      answered: answered,
      recovery: recovery,
      exercise: (id) => _catalog[id],
    ));

void main() {
  const program = TrainingPlan(programId: 'p', routineIds: ['A', 'B'], weekdays: {1, 3, 5});

  group('qué entrenar hoy', () {
    test('la rutina que sigue en el programa, si hoy es día de entrenar', () {
      final s = _suggest(training: program, workouts: [_workout('A', '2026-11-09')]).first;
      expect((s.kind, s.routineId), (TodayKind.strength, 'B'));
      expect(s.reason, 'Es la que sigue en tu programa');
      expect(s.detail, '1 ejercicio · 3 series', reason: 'el calentamiento no cuenta y nunca se ha hecho');
    });

    test('dice cuánto tomó la última vez', () {
      final s = _suggest(training: program, workouts: [_workout('A', '2026-11-06'), _workout('B', '2026-11-09')]).first;
      expect((s.routineId, s.detail), ('A', '1 ejercicio · 3 series · 52 min la última vez'));
    });

    test('fuera de los días del programa toca descansar, y dice qué viene', () {
      final s = _suggest(training: const TrainingPlan(programId: 'p', routineIds: ['A', 'B'], weekdays: {2, 5})).first;
      expect((s.kind, s.reason, s.detail), (TodayKind.rest, 'Tu plan no tiene sesiones para hoy', 'Lo próximo: Rutina A, el viernes'));
    });

    test('las dos sesiones del plan semanal, con la separación entre ellas', () {
      final list = _suggest(training: program, weekly: _plan([_planned(SessionKind.strength, 3), _planned(SessionKind.cardio, 3)]));
      expect([list[0].kind, list[1].kind], [TodayKind.strength, TodayKind.cardio]);
      expect(list[0].reason, 'Es lo que tu plan tiene para hoy');
      expect(list[1].reason, contains('al menos 6 horas'));
      expect(list[1].detail, '40 min · zona cómoda, puedes conversar');
    });

    test('hecha la fuerza, queda el cardio del plan', () {
      final s = _suggest(training: program, weekly: _plan([_planned(SessionKind.strength, 3), _planned(SessionKind.cardio, 3)]), workouts: [_workout('A', _today)]).first;
      expect((s.kind, s.discipline), (TodayKind.cardio, Discipline.running));
    });

    test('con todo hecho lo reconoce y muestra lo próximo', () {
      final s = _suggest(
        training: program,
        weekly: _plan([_planned(SessionKind.strength, 3), _planned(SessionKind.cardio, 4)]),
        workouts: [_workout('A', _today)],
      ).first;
      expect((s.kind, s.workoutId), (TodayKind.done, 'w-A-$_today'));
      expect(s.detail, 'Hiciste Rutina A en 52 min');
      expect(s.reason, 'Lo próximo: Running suave, mañana');
    });

    test('una carrera sin plan también es entrenar', () {
      final s = _suggest(cardio: [_run(_today)]).first;
      expect((s.kind, s.detail), (TodayKind.done, 'Hiciste Carrera de la mañana en 30 min'));
    });

    test('sin plan, la de costumbre para este día', () {
      final s = _suggest(workouts: [for (var k = 1; k <= 3; k++) _workout('B', addDays(_today, -7 * k))]).first;
      expect((s.routineId, s.reason), ('B', 'Los miércoles: las últimas 3 semanas'));
    });

    test('sin costumbre ni plan, la que lleva más tiempo sin hacer', () {
      final list = _suggest(workouts: [_workout('A', addDays(_today, -2)), _workout('B', addDays(_today, -5))]);
      expect([for (final s in list.take(2)) (s.routineId, s.reason)], [('B', 'La última vez fue hace 5 días'), ('A', 'La última vez fue hace 2 días')]);
    });

    test('una rutina recién creada se propone; una vieja que nunca se usó queda al final', () {
      final list = _suggest(routines: [_routine('A', daysOld: 90), _routine('B', daysOld: 1), _routine('C')], workouts: [_workout('C', addDays(_today, -1))]);
      expect([for (final s in list.take(3)) s.routineId], ['B', 'C', 'A']);
    });
  });

  group('la recuperación ordena lo que se sugiere (R19.3)', () {
    MuscleRecovery state(String muscle, double percent, {MuscleFeel? feel}) => MuscleRecovery(
          muscle: muscle,
          percent: percent,
          hoursLeft: 40,
          cause: RecoveryCause(at: _now.subtract(const Duration(days: 1)).millisecondsSinceEpoch, kind: LoadKind.strength, sets: 10),
          feel: feel,
        );
    final routines = [_routine('A'), _routine('B', exercise: 'sentadilla')];
    final done = [_workout('A', '2026-11-04'), _workout('B', '2026-11-02')];

    test('si lo que toca trabaja algo con carga, primero va la que ya descansó, y la del plan queda detrás', () {
      final list = _suggest(routines: routines, training: program, workouts: done, recovery: {'quadriceps': state('quadriceps', 30)});
      expect([list[0].routineId, list[1].routineId], ['A', 'B']);
      expect(list[0].reason, 'Piernas con carga por las 10 series de ayer: esta rutina trabaja lo que ya descansó');
      expect(list[1].reason, 'Es la que sigue en tu programa. Piernas con carga por las 10 series de ayer.');
    });

    test('a media recuperación se mantiene el plan y se avisa', () {
      final s = _suggest(routines: routines, training: program, workouts: done, recovery: {'quadriceps': state('quadriceps', 70)}).first;
      expect((s.routineId, s.reason), ('B', 'Es la que sigue en tu programa. Piernas a media recuperación por las 10 series de ayer.'));
    });

    test('sin otra rutina descansada, el plan no cambia', () {
      final both = {'quadriceps': state('quadriceps', 30), 'chest': state('chest', 40)};
      expect(_suggest(routines: routines, training: program, workouts: done, recovery: both).first.routineId, 'B');
    });

    test('las demás van de la más descansada a la que tiene más carga', () {
      final list = _suggest(routines: [_routine('C'), ...routines], workouts: [], recovery: {'chest': state('chest', 20)});
      expect([for (final s in list) ?s.routineId], ['B', 'C', 'A']);
    });

    test('lo que dice la persona manda, y se le recuerda', () {
      final feel = MuscleFeel(loaded: true, at: _now.millisecondsSinceEpoch);
      final list = _suggest(routines: routines, training: program, workouts: done, recovery: {'quadriceps': state('quadriceps', 30, feel: feel)});
      expect(list.first.reason, startsWith('Nos dijiste que sientes carga en piernas'));
    });
  });

  group('alertas y casos sin datos', () {
    test('una alerta por ver va primero y la rutina queda detrás', () {
      final list = _suggest(training: program, alerts: [_alert]);
      expect((list[0].kind, list[0].detail), (TodayKind.alert, 'Descansa bien.'));
      expect(list[1].routineId, 'A');
    });

    test('el día de la carrera la alerta queda detrás; ya corrida, vuelve a ir primero', () {
      final weekly = _plan([PlannedSession(kind: SessionKind.cardio, weekday: _now.weekday, title: 'Carrera de 10 km', minutes: 55, rpe: 9, discipline: Discipline.running, intensity: CardioIntensity.race, race: true)]);
      final list = _suggest(weekly: weekly, alerts: [_alert]);
      expect(list.take(2).map((s) => s.kind), [TodayKind.cardio, TodayKind.alert]);
      final at = _now.subtract(const Duration(hours: 3)).millisecondsSinceEpoch;
      final done = CardioActivity(id: 'c', discipline: Discipline.running, title: 'Carrera', startedAt: at, finishedAt: at + 3300000, updatedAt: at, stats: const CardioStats(distanceM: 10000, durationS: 3300, movingS: 3300));
      expect(_suggest(weekly: weekly, alerts: [_alert], cardio: [done]).first.kind, TodayKind.alert);
    });

    test('una alerta informativa no desplaza al entrenamiento', () {
      const info = FatigueAlert(id: 'i', kind: AlertKind.lowEnergy, severity: Severity.info, title: 'Comes poco', text: '', why: []);
      expect(_suggest(training: program, alerts: [info]).first.kind, TodayKind.strength);
    });

    test('sin rutinas ofrece el cuestionario o elegir una', () {
      final list = _suggest(routines: [], answered: false);
      expect([for (final s in list) s.kind], [TodayKind.questionnaire, TodayKind.program, TodayKind.newRoutine, TodayKind.free]);
      expect(_suggest(routines: []).first.kind, TodayKind.plan, reason: 'ya respondió: su plan está listo');
    });

    test('cada rutina aparece una sola vez', () {
      final ids = [for (final s in _suggest(training: program, workouts: [_workout('A', '2026-11-04'), _workout('A', '2026-10-28')])) if (s.routineId != null) s.routineId];
      expect(ids.toSet().length, ids.length);
    });
  });

  group('series por músculo', () {
    const press = Exercise(id: 'press', name: 'Press banca', primary: ['chest'], secondary: ['shoulders', 'triceps']);
    const row = Exercise(id: 'remo', name: 'Remo', primary: ['middle back'], secondary: ['lats', 'biceps']);
    Exercise? find(String id) => {'press': press, 'remo': row}[id];

    test('1 por el principal y media por cada secundario, sin calentamiento ni descendentes', () {
      final s = muscleSets([
        _workout('A', _today, sets: const [StrengthSet(type: SetType.warmup, reps: 12), _set, _set, _set, StrengthSet(type: SetType.drop, kg: 30, reps: 8), StrengthSet(type: SetType.failure, kg: 45, reps: 9)]),
      ], find);
      expect((s.muscle('chest'), s.muscle('triceps'), s.muscle('biceps')), (4, 2, 0));
      expect((s.part('pecho'), s.part('hombros'), s.part('brazos'), s.part('piernas')), (4, 2, 2, 0));
    });

    test('una serie cuenta una vez por parte aunque trabaje dos de sus músculos', () {
      final s = muscleSets([_workout('A', _today, exercise: 'remo')], find);
      expect((s.muscle('middle back'), s.muscle('lats'), s.part('espalda')), (3, 1.5, 3));
    });

    test('la semana son 7 días con hoy', () {
      final s = weekMuscleSets([_workout('A', _today), _workout('A', addDays(_today, -6)), _workout('A', addDays(_today, -7))], find, _today);
      expect((s.workouts, s.muscle('chest')), (2, 6));
    });

    test('un ejercicio que ya no existe no cuenta ni falla', () => expect(muscleSets([_workout('A', _today, exercise: 'borrado')], find).isEmpty, isTrue));

    test('tramos de menos de 5, 5 a 9 y 10 o más', () {
      expect([for (final n in [0.0, 0.5, 4.5, 5.0, 9.5, 10.0]) SetBand.of(n)], [SetBand.none, SetBand.low, SetBand.low, SetBand.medium, SetBand.medium, SetBand.high]);
    });
  });
}
