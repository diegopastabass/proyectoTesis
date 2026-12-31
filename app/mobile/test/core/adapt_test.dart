// El plan que se adapta: la semana editable (R29.1), lo cumplido (R29.2), el ajuste de
// volumen (R29.3) y la preparación del día (R35).

import 'package:asistente_deportivo/core/cardio/activity.dart';
import 'package:asistente_deportivo/core/strength/models.dart';
import 'package:asistente_deportivo/core/strength/plan.dart';
import 'package:asistente_deportivo/core/strength/stats.dart';
import 'package:asistente_deportivo/core/suggestions/profile.dart';
import 'package:asistente_deportivo/core/suggestions/readiness.dart';
import 'package:asistente_deportivo/core/suggestions/volume.dart';
import 'package:asistente_deportivo/core/suggestions/week_plan.dart';
import 'package:asistente_deportivo/core/suggestions/weekly_plan.dart';
import 'package:flutter_test/flutter_test.dart';

const monday = '2026-12-28';

PlannedSession strength(String id, int weekday, {bool legs = false, int? routine}) =>
    PlannedSession(id: id, kind: SessionKind.strength, weekday: weekday, title: legs ? 'Pierna' : 'Torso', minutes: 60, rpe: 7, legHeavy: legs, routineIndex: routine);

PlannedSession cardio(String id, int weekday, CardioIntensity i, {int minutes = 45, Discipline d = Discipline.running}) =>
    PlannedSession(id: id, kind: SessionKind.cardio, weekday: weekday, minutes: minutes, rpe: i.rpe, discipline: d, intensity: i);

/// Lunes torso, martes intervalos, jueves pierna, sábado largo.
final plan = WeeklyPlan(
  level: Level.intermediate,
  orientation: Orientation.balanced,
  why: const [],
  sessions: [
    strength('a', 1, routine: 0),
    cardio('b', 2, CardioIntensity.intervals),
    strength('c', 4, legs: true, routine: 1),
    cardio('d', 6, CardioIntensity.long, minutes: 90),
  ],
);

int _at(String date, int hour) => DateTime.parse(date).add(Duration(hours: hour)).millisecondsSinceEpoch;

Workout workout(String id, String date, {String? routine}) =>
    Workout(id: id, routineId: routine, name: 'Sesión $id', date: date, startedAt: _at(date, 18), finishedAt: _at(date, 19), exercises: const []);

CardioActivity run(String id, String date, {int minutes = 45, Discipline d = Discipline.running}) => CardioActivity(
      id: id,
      discipline: d,
      title: 'Salida $id',
      startedAt: _at(date, 8),
      finishedAt: _at(date, 8) + minutes * 60000,
      stats: CardioStats(distanceM: minutes * 180, durationS: minutes * 60, movingS: minutes * 60),
      updatedAt: 1,
    );

void main() {
  group('semana editable', () {
    PlanWeek week([Map<String, dynamic> saved = const {}]) => PlanWeek.of(plan, monday, saved);

    test('sin cambios es el plan; al mover algo guarda su propia copia', () {
      expect(week().edited, isFalse);
      final moved = week().move('c', 5);
      expect((moved.edited, moved.byId('c')!.weekday, moved.byId('c')!.from), (true, 5, 4));
      final saved = saveWeek(const {}, moved);
      expect(week(saved).byId('c')!.weekday, 5);
      // La siguiente sigue igual.
      expect(PlanWeek.of(plan, '2027-01-04', saved).byId('c')!.weekday, 4);
      // Volver a moverla recuerda de dónde salió.
      expect(moved.move('c', 7).byId('c')!.from, 4);
    });

    test('saltar, cambiar, agregar y quitar', () {
      var w = week().skip('a');
      expect(w.planned.map((s) => s.id), ['b', 'c', 'd']);
      expect(w.skip('a', skipped: false).planned, hasLength(4));
      w = w.replace('b', cardio('x', 1, CardioIntensity.easy));
      expect((w.byId('b')!.session.intensity, w.byId('b')!.weekday), (CardioIntensity.easy, 2));
      w = w.add(strength('n1', 2));
      expect(w.byId('b')!.session.sharedDay, isTrue, reason: 'el martes junta fuerza y cardio');
      expect(w.byId('n1')!.added, isTrue);
      expect(w.remove('n1').byId('b')!.session.sharedDay, isFalse);
    });

    test('las semanas viejas se olvidan y la respuesta al ajuste se conserva', () {
      final saved = {
        '2026-09-07': {'deload': true},
        '2026-12-21': {'deload': true},
        monday: {'answer': 'raise', 'why': ['x']},
      };
      final next = saveWeek(saved, week().move('a', 3));
      expect(next.keys, containsAll(['2026-12-21', monday]));
      expect(next.keys, isNot(contains('2026-09-07')));
      expect((next[monday] as Map)['answer'], 'raise');
    });

    test('al cambiar el plan que se repite, las semanas que pasaron conservan el suyo', () {
      final since = plan.accepted('2026-12-16');
      final saved = freezeWeeks({
        '2026-12-14': {'deload': true},
      }, since, '2026-12-30');
      expect(saved.keys, unorderedEquals(['2026-12-14', '2026-12-21']));
      final raised = since.withSessions(plan.sessions.take(2)).withVolume(1);
      final past = PlanWeek.of(raised, '2026-12-21', saved);
      expect((past.sessions.length, past.volume), (4, 0));
      expect(PlanWeek.of(raised, '2026-12-14', saved).deload, isTrue);
      final current = PlanWeek.of(raised, monday, saved);
      expect((current.sessions.length, current.volume), (2, 1));
      // Un plan nuevo olvida los cambios de esta semana en adelante.
      expect(forgetWeeks({...saved, monday: const {}}, '2026-12-30').keys, unorderedEquals(['2026-12-14', '2026-12-21']));
    });

    test('los planes guardados antes, sin identificador, reciben uno estable', () {
      final old = plan.toMap()..['sessions'] = [for (final s in plan.sessions) s.toMap()..remove('id')];
      expect(WeeklyPlan.fromMap(old)!.sessions.map((s) => s.id), ['s0', 's1', 's2', 's3']);
      expect(WeeklyPlan.fromMap(plan.withVolume(2).toMap())!.volume, 2);
    });
  });

  group('rutina de cada sesión', () {
    const training = TrainingPlan(programId: 'p', routineIds: ['r-pierna', 'r-torso']);
    WeeklyPlan of(List<PlannedSession> sessions) => WeeklyPlan(level: Level.intermediate, orientation: Orientation.strength, why: const [], programId: 'p', routineOffset: 1, sessions: sessions);

    test('con un día para cada una, cada día conserva la suya aunque falte otra', () {
      final p = of([strength('a', 1, routine: 0), strength('c', 4, routine: 1)]);
      expect(sessionRoutines(p.sessions, plan: p, training: training), {'a': 'r-torso', 'c': 'r-pierna'});
      expect(sessionRoutines([p.sessions.last], plan: p, training: training), {'c': 'r-pierna'});
    });

    test('con más días que rutinas se sigue la rotación, y la elegida manda', () {
      final p = of([strength('a', 1, routine: 1), strength('b', 3, routine: 0), strength('c', 5, routine: 1)]);
      final last = [workout('w', monday, routine: 'r-pierna')];
      expect(sessionRoutines(p.sessions.skip(1), plan: p, training: training, workouts: last), {'b': 'r-torso', 'c': 'r-pierna'});
      final own = PlannedSession(id: 'x', kind: SessionKind.strength, weekday: 6, minutes: 40, rpe: 7, routineId: 'mia');
      expect(sessionRoutines([own], plan: p, training: training), {'x': 'mia'});
      expect(sessionRoutines(p.sessions, plan: p, training: const TrainingPlan()), isEmpty);
      expect(sessionRoutines(p.sessions, plan: p, training: training, rotate: false), isEmpty);
      expect(sessionRoutines(p.sessions.take(1), plan: p, training: training, workouts: last, turns: 1), {'a': 'r-pierna'});
    });
  });

  group('cargas exigentes juntas', () {
    List<PlanConflict> on(String id, int day) => [for (final c in conflictsOn(plan.sessions.firstWhere((s) => s.id == id), day, plan.sessions)) c.kind];

    test('pierna el día antes de la salida larga', () {
      expect(on('c', 5), [PlanConflict.legsBeforeHard]);
      // Y al revés: mover el largo al viernes, con pierna el jueves.
      expect(on('d', 5), [PlanConflict.legsBeforeHard]);
    });

    test('mismo día, mismo tipo y el día después de los intervalos', () {
      expect(on('c', 6), [PlanConflict.legsWithHard]);
      expect(on('c', 1), contains(PlanConflict.sameKind));
      expect(on('c', 3), [PlanConflict.legsAfterIntervals]);
      expect(on('d', 3), [PlanConflict.hardBackToBack]);
      expect(on('a', 2), [PlanConflict.sharedDay]);
      expect(PlanConflict.sharedDay.warns, isFalse);
    });

    test('la semana da la vuelta: el domingo queda junto al lunes', () {
      expect(conflictsOn(strength('z', 7, legs: true), 7, [cardio('y', 1, CardioIntensity.long)]).single.kind, PlanConflict.legsBeforeHard);
    });

    test('propone el día que menos junta', () {
      final legs = plan.sessions.firstWhere((s) => s.id == 'c');
      expect(bestDay(legs, plan.sessions), 4);
      expect(bestDay(legs, plan.sessions, from: 5), 7);
      expect(bestDay(legs, plan.sessions, from: 5, except: {7}), 6);
      expect(bestDay(legs, plan.sessions, from: 7, except: {7}), isNull);
    });
  });

  group('lo cumplido', () {
    WeekProgress progress({List<Workout> workouts = const [], List<CardioActivity> cardio = const [], String today = '2026-12-31', PlanWeek? week}) =>
        weekProgress(week ?? PlanWeek.of(plan, monday, const {}), workouts: workouts, cardio: cardio, today: today, routines: const {'a': 'r-torso', 'c': 'r-pierna'});

    test('el mismo día y la misma rutina', () {
      final p = progress(workouts: [workout('w1', monday, routine: 'r-torso')], cardio: [run('c1', '2026-12-29')]);
      expect(p.done.map((k, v) => MapEntry(k, v.id)), {'a': 'w1', 'b': 'c1'});
      expect((p.doneCount, p.expected, p.extra.length), (2, 4, 0));
    });

    test('hecha otro día también cuenta, con la rutina que corresponde', () {
      final p = progress(workouts: [workout('w1', '2026-12-30', routine: 'r-pierna'), workout('w2', '2026-12-30', routine: 'r-torso')]);
      expect(p.done.map((k, v) => MapEntry(k, v.id)), {'c': 'w1', 'a': 'w2'});
    });

    test('una salida corta no cumple la larga, y otro deporte solo cumple una suave', () {
      expect(progress(cardio: [run('c1', '2027-01-02', minutes: 40)], today: '2027-01-02').done.keys, ['b']);
      final other = [run('c1', '2026-12-29', d: Discipline.cycling)];
      expect(progress(cardio: other).done, isEmpty);
      expect(progress(cardio: other).extra.single.id, 'c1');
      final easy = PlanWeek.of(plan, monday, const {}).replace('b', cardio('x', 2, CardioIntensity.easy));
      expect(progress(cardio: other, week: easy).done.keys, ['b']);
    });

    test('cada entrenamiento cumple una sola sesión', () {
      final p = progress(workouts: [workout('w1', monday), workout('w2', monday), workout('w3', monday)]);
      expect(p.doneCount, 2);
      expect(p.extra, hasLength(1));
    });

    test('pendiente de un día que pasó, saltada y por venir', () {
      final p = progress(week: PlanWeek.of(plan, monday, const {}).skip('b'));
      expect([for (final s in p.week.sessions) p.statusOf(s)], [SessionStatus.late, SessionStatus.skipped, SessionStatus.pending, SessionStatus.pending]);
      expect((p.expected, p.adherence), (3, 0));
      expect(p.late.single.id, 'a');
    });

    test('lo anterior al día en que empezó el plan no se esperaba', () {
      final p = progress(week: PlanWeek.of(plan.accepted('2026-12-30'), monday, const {}));
      expect([for (final s in p.week.sessions) p.statusOf(s)], [SessionStatus.before, SessionStatus.before, SessionStatus.pending, SessionStatus.pending]);
      expect((p.expected, p.late.length), (2, 0));
    });

    test('lo que viene: lo que falta de esta semana y el comienzo de la próxima', () {
      final p = progress(workouts: [workout('w1', '2026-12-30', routine: 'r-pierna')]);
      final next = upcomingPlan(plan, current: p, next: PlanWeek.of(plan, '2027-01-04', const {}));
      // Es jueves: la pierna de hoy ya se hizo el miércoles.
      expect(next.on(4), isEmpty);
      expect([for (final s in next.sessions) (s.weekday, s.id)], [(1, '+a'), (2, '+b'), (6, 'd')]);
      expect([for (final s in inOrderFrom(next.sessions, 4)) s.id], ['d', '+a', '+b']);
    });
  });

  group('volumen', () {
    StrengthSet set(double kg, [SetType type = SetType.normal]) => StrengthSet(type: type, kg: kg, reps: 8);
    final exercises = [
      RoutineExercise(exerciseId: 'a', sets: [set(20, SetType.warmup), set(60), set(60), set(60, SetType.failure), set(40, SetType.drop)]),
      RoutineExercise(exerciseId: 'b', sets: [set(30), set(30)]),
      RoutineExercise(exerciseId: 'c', sets: [set(10), set(10), set(10)]),
    ];
    List<int> count(List<RoutineExercise> l) => [for (final e in l) e.sets.where(countsAsSet).length];

    test('más suave: un tercio menos de series, sin drop sets y con los mismos kilos', () {
      final light = tunedExercises(exercises, light: true);
      expect(count(light), [2, 1, 2]);
      expect(light.first.sets.map((s) => s.type), [SetType.warmup, SetType.normal, SetType.normal]);
      expect(light.first.sets.last.kg, 60);
    });

    test('cada escalón suma una serie a dos ejercicios; hacia abajo quita una', () {
      expect(count(tunedExercises(exercises, volume: 1)), [4, 3, 3]);
      expect(count(tunedExercises(exercises, volume: 2)), [4, 3, 4]);
      expect(tunedExercises(exercises, volume: 1).first.sets.last.type, SetType.normal, reason: 'la serie extra no va al fallo');
      expect(count(tunedExercises(exercises, volume: -1)), [2, 2, 2]);
      expect(tunedExercises(exercises), same(exercises));
    });

    test('el cardio cambia en minutos y la descarga quita los intervalos', () {
      final long = plan.sessions.last, hard = plan.sessions[1];
      expect(tunedSession(long, volume: 1).minutes, 100);
      expect(tunedSession(long, volume: -1).minutes, 80);
      final light = tunedSession(hard, light: true);
      expect((light.intensity, light.minutes, light.rpe), (CardioIntensity.easy, 30, 3));
      expect(tunedSession(long.copyWith(km: 15), light: true).km, 10.5);
    });

    const good = WeekSummary(done: 5, expected: 5, averageRpe: 6);
    VolumeAdvice? advice(List<WeekSummary> weeks, {double? ratio, int volume = 0}) => volumeProposal(weeks, ratio: ratio, volume: volume)?.advice;

    test('sube con dos semanas completas y sin fatiga', () {
      expect(advice([good, good]), VolumeAdvice.raise);
      expect(advice([good]), VolumeAdvice.keep, reason: 'una sola semana no basta');
      expect(advice([good, good], volume: maxVolume), VolumeAdvice.keep);
      expect(advice([good, good], ratio: 0.6), VolumeAdvice.keep);
      expect(advice([const WeekSummary(done: 5, expected: 5, averageRpe: 7.5), good]), VolumeAdvice.keep);
    });

    test('descarga con señales de fatiga o tras seis semanas seguidas', () {
      expect(advice([const WeekSummary(done: 5, expected: 5, averageRpe: 8.6), good]), VolumeAdvice.deload);
      expect(advice([good, good], ratio: 1.4), VolumeAdvice.deload);
      expect(advice([const WeekSummary(done: 4, expected: 5, badDays: 3)]), VolumeAdvice.deload);
      expect(advice([for (var i = 0; i < 6; i++) good]), VolumeAdvice.deload);
      // Tras una suave se vuelve a lo normal, no se encadena otra.
      expect(advice([const WeekSummary(done: 4, expected: 4, averageRpe: 9, deload: true), good]), VolumeAdvice.keep);
    });

    test('baja si se quedó grande, hasta un mínimo', () {
      expect(advice([const WeekSummary(done: 2, expected: 5)]), VolumeAdvice.lower);
      expect(advice([const WeekSummary(done: 2, expected: 5)], volume: minVolume), VolumeAdvice.keep);
      expect(advice(const []), isNull);
      expect(advice([const WeekSummary(done: 0, expected: 0)]), isNull);
    });

    test('siempre dice por qué', () {
      for (final weeks in [
        [good, good],
        [good],
        [const WeekSummary(done: 1, expected: 5)],
        [for (var i = 0; i < 7; i++) good],
      ]) {
        expect(volumeProposal(weeks)!.why, isNotEmpty);
      }
    });
  });

  group('preparación', () {
    ReadinessLevel? level({Feel? feel, double? ratio, double? sleep, double? usual}) =>
        readiness(feel: feel, ratio: ratio, sleep: sleep == null ? null : SleepSummary(hours: sleep, usual: usual))?.level;

    test('lo que dice la persona es lo que más pesa', () {
      expect(level(feel: Feel.bad), ReadinessLevel.low);
      expect(level(feel: Feel.fair), ReadinessLevel.medium);
      expect(level(feel: Feel.good), ReadinessLevel.high);
      expect(level(feel: Feel.great, ratio: 1.4), ReadinessLevel.high);
      expect(level(feel: Feel.great, ratio: 1.7), ReadinessLevel.medium);
      expect(level(feel: Feel.bad, ratio: 1, sleep: 8), ReadinessLevel.low);
    });

    test('la carga y el sueño corto restan', () {
      expect(level(feel: Feel.good, ratio: 1.6, sleep: 5.5), ReadinessLevel.low);
      expect(level(feel: Feel.good, sleep: 4.5), ReadinessLevel.medium);
      expect(level(feel: Feel.good, sleep: 6.5, usual: 8.2), ReadinessLevel.medium);
      expect(level(feel: Feel.good, sleep: 7, usual: 8), ReadinessLevel.high);
    });

    test('funciona sin sueño y sin respuesta, y dice qué falta', () {
      final r = readiness(ratio: 1.35)!;
      expect((r.level, r.estimated), (ReadinessLevel.medium, true));
      expect(r.missing, {ReadinessFactor.feel, ReadinessFactor.sleep});
      expect(readiness(), isNull);
      expect(readiness(feel: Feel.good, ratio: 1.6)!.notes.first.factor, ReadinessFactor.load, reason: 'primero lo que más pesó');
    });

    test('propone según lo exigente del día', () {
      expect(advisedChoice(ReadinessLevel.high, demanding: true), DayChoice.same);
      expect(advisedChoice(ReadinessLevel.medium, demanding: true), DayChoice.easier);
      expect(advisedChoice(ReadinessLevel.medium, demanding: false), DayChoice.same);
      expect(advisedChoice(ReadinessLevel.low, demanding: true), DayChoice.rest);
    });

    test('las respuestas se guardan por día y las viejas se van', () {
      var saved = <String, dynamic>{};
      for (var i = 0; i < keptCheckins + 5; i++) {
        saved = saveCheckin(saved, DateTime(2026, 1, 1 + i).toIso8601String().substring(0, 10), const Checkin(feel: Feel.good));
      }
      expect(saved, hasLength(keptCheckins));
      expect(saved.containsKey('2026-01-01'), isFalse);
      saved = saveCheckin(saved, '2026-07-04', const Checkin());
      expect(saved.containsKey('2026-07-04'), isFalse);
      expect(Checkin.fromMap({'feel': 'great', 'choice': 'rest'}).choice, DayChoice.rest);
      expect(Checkin.fromMap('x').isEmpty, isTrue);
    });
  });

  group('sueño', () {
    final day = DateTime(2026, 12, 30);
    SleepSpan span(int fromHour, int minutes, {bool inBed = false, int back = 1}) {
      final start = DateTime(2026, 12, 30 - back, fromHour);
      return SleepSpan(start: start, end: start.add(Duration(minutes: minutes)), inBed: inBed);
    }

    test('suma los tramos sin repetir los que se tapan', () {
      // Reloj: 23 a 3 y 3:30 a 7; teléfono: 23 a 6.
      expect(nightHours([span(23, 240), span(23, 420), SleepSpan(start: DateTime(2026, 12, 30, 3, 30), end: DateTime(2026, 12, 30, 7))], day), 8);
    });

    test('sin reloj vale el tiempo en la cama', () {
      expect(nightHours([span(23, 480, inBed: true)], day), 8);
      expect(nightHours([span(23, 420), span(22, 600, inBed: true)], day), 7);
      expect(nightHours([span(16, 30)], day), isNull, reason: 'una siesta de la tarde anterior no es la noche');
      expect(nightHours(const [], day), isNull);
    });

    test('lo usual necesita varias noches', () {
      expect(sleepSummary([null, 8, 8]), isNull);
      expect(sleepSummary([6, 8, 8])!.usual, isNull);
      expect(sleepSummary([6, 7, 8, null, 9, 8, 7.5])!.usual, 8);
    });
  });
}
