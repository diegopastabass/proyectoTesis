/// Rangos, medallas, marcas y desafío del mes (R20, R21).
library;

import 'package:asistente_deportivo/core/activity/calendar.dart';
import 'package:asistente_deportivo/core/awards/medals.dart';
import 'package:asistente_deportivo/core/awards/monthly.dart';
import 'package:asistente_deportivo/core/awards/ranks.dart';
import 'package:asistente_deportivo/core/body/energy.dart';
import 'package:asistente_deportivo/core/body/progress.dart';
import 'package:asistente_deportivo/core/cardio/activity.dart';
import 'package:asistente_deportivo/core/common/date.dart';
import 'package:asistente_deportivo/core/strength/catalog.dart';
import 'package:asistente_deportivo/core/strength/models.dart';
import 'package:asistente_deportivo/core/strength/records.dart';
import 'package:asistente_deportivo/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

/// Un ejercicio por parte, sin músculos de apoyo, para contar cada una por separado.
const _muscle = {
  'Barbell_Bench_Press_-_Medium_Grip': 'chest',
  'Bent_Over_Barbell_Row': 'lats',
  'Standing_Military_Press': 'shoulders',
  'Barbell_Curl': 'biceps',
  'Barbell_Squat': 'quadriceps',
  'Barbell_Hip_Thrust': 'glutes',
  'Crunches': 'abdominals',
  'Barbell_Deadlift': 'lower back',
};
const bench = 'Barbell_Bench_Press_-_Medium_Grip';
const squat = 'Barbell_Squat';
final _catalog = {for (final e in _muscle.entries) e.key: Exercise(id: e.key, name: e.key, primary: [e.value])};
Exercise? exerciseOf(String id) => _catalog[id];

const monday = '2026-01-05';
String week(int n) => addDays(monday, 7 * n);

int _ms(String date) => fromDateKey(date).add(const Duration(hours: 19)).millisecondsSinceEpoch;

Workout workout(String date, Map<String, int> sets, {double? kg, double reps = 5, String? id}) => Workout(
      id: id ?? 'w-$date',
      routineId: null,
      name: 'Sesión $date',
      date: date,
      startedAt: _ms(date),
      finishedAt: _ms(date) + 3600000,
      exercises: [
        for (final e in sets.entries) WorkoutExercise(exerciseId: e.key, name: e.key, sets: [for (var i = 0; i < e.value; i++) StrengthSet(kg: kg, reps: reps)]),
      ],
    );

CardioActivity run(String date, double km, {Discipline d = Discipline.running, double gain = 0, double speed = 3}) => CardioActivity(
      id: 'c-$date-$km',
      discipline: d,
      title: 'Ruta',
      startedAt: _ms(date),
      finishedAt: _ms(date) + (km * 1000 / speed * 1000).round(),
      stats: CardioStats(distanceM: km * 1000, durationS: km * 1000 / speed, movingS: km * 1000 / speed, gainM: gain),
      updatedAt: 0,
    );

Ranks ranksOf(List<Workout> list, String today, {List<WeightEntry> weights = const [], Sex? sex = Sex.male, List<RankPause> pauses = const []}) =>
    computeRanks(workouts: list, exercise: exerciseOf, today: today, weights: weights, sex: sex, pauses: pauses);

void main() {
  group('constancia', () {
    test('un punto por semana con 10 series, medio con 5 a 9, y hacer de más no suma', () {
      double points(int sets) => ranksOf([workout(week(0), {bench: sets})], week(0)).part('pecho').constancy;
      expect([points(4), points(5), points(9), points(10), points(30)], [0, 0.5, 0.5, 1, 1]);
    });

    test('llega a 50 y no pasa de Platino sola', () {
      final list = [for (var i = 0; i < 80; i++) workout(week(i), {bench: 10})];
      final p = ranksOf(list, week(79)).part('pecho');
      expect((p.constancy, p.strength, p.rank), (50, 0, Rank.platinum));
      expect(p.weeksToNext, isNull);
    });

    test('la del core vale el doble', () {
      final list = [for (var i = 0; i < 15; i++) workout(week(i), {'Crunches': 10})];
      final p = ranksOf(list, week(14)).part('core');
      expect((p.constancy, p.constancyCap, p.rank), (30, 100, Rank.gold));
    });

    test('las sesiones de la semana se suman aunque sean de días distintos', () {
      final list = [workout(week(0), {bench: 5}), workout(addDays(week(0), 3), {bench: 5})];
      expect(ranksOf(list, addDays(week(0), 6)).part('pecho').constancy, 1);
    });
  });

  group('fuerza', () {
    const body = [WeightEntry(date: monday, kg: 80)];

    test('mitad del tope, mitad de los puntos', () {
      // 1RM de una repetición = el peso. 78 kg con 80 kg de peso: 0,975 veces, la mitad de 1,95.
      final p = ranksOf([workout(monday, {bench: 1}, kg: 78, reps: 1)], monday, weights: body).part('pecho');
      expect(p.lift!.ratio, closeTo(0.975, 0.001));
      expect(p.strength, closeTo(25, 0.05));
      expect(p.strength, lessThanOrEqualTo(50));
    });

    test('se compara con el sexo, y sin indicarlo usa el promedio de los topes', () {
      double points(Sex? sex) => ranksOf([workout(monday, {bench: 1}, kg: 60, reps: 1)], monday, weights: body, sex: sex).part('pecho').strength;
      expect(points(Sex.female), greaterThan(points(Sex.male)));
      expect(points(null), inExclusiveRange(points(Sex.male), points(Sex.female)));
    });

    test('bajar de peso no sube el rango: cuenta el más alto del último año', () {
      final list = [workout(monday, {bench: 1}, kg: 78, reps: 1)];
      final later = addDays(monday, 90);
      final before = ranksOf(list, later, weights: body).part('pecho').strength;
      final after = ranksOf(list, later, weights: [...body, WeightEntry(date: addDays(monday, 80), kg: 65)]).part('pecho').strength;
      expect(after, before);
    });

    test('una marca de hace más de un año deja de contar', () {
      final list = [workout(monday, {bench: 1}, kg: 78, reps: 1)];
      expect(ranksOf(list, addDays(monday, 360), weights: body).part('pecho').strength, greaterThan(0));
      expect(ranksOf(list, addDays(monday, 400), weights: body).part('pecho').strength, 0);
    });

    test('sin peso corporal anotado no hay puntos de fuerza', () {
      expect(ranksOf([workout(monday, {bench: 1}, kg: 78, reps: 1)], monday).part('pecho').strength, 0);
    });

    test('solo cuentan los ejercicios de referencia', () {
      final p = ranksOf([workout(monday, {'Barbell_Deadlift': 1}, kg: 200, reps: 1)], monday, weights: body).part('espalda');
      expect(p.strength, 0);
    });
  });

  group('simulación acordada', () {
    /// Parte con 10 puntos de fuerza y suma 1 cada 4 semanas.
    ({List<Workout> list, List<WeightEntry> weights}) simulate(int weeks, int sets) => (
          list: [for (var i = 0; i < weeks; i++) workout(week(i), {bench: sets}, kg: (10 + i / 4) / 50 * 1.95 * 80, reps: 1)],
          weights: const [WeightEntry(date: monday, kg: 80)],
        );

    test('un año con 10 series o más da Diamante', () {
      final s = simulate(52, 10);
      expect(ranksOf(s.list, week(51), weights: s.weights).part('pecho').rank, Rank.diamond);
    });

    test('Plata a la cuarta semana, Oro a la 16 y Platino a la 32', () {
      final s = simulate(40, 10);
      final r = ranksOf(s.list, week(39), weights: s.weights).part('pecho').reached;
      int weekOf(Rank rank) => daysBetween(monday, r[rank]!.date) ~/ 7 + 1;
      expect(weekOf(Rank.silver), inInclusiveRange(4, 5));
      expect(weekOf(Rank.gold), inInclusiveRange(16, 17));
      expect(weekOf(Rank.platinum), inInclusiveRange(32, 33));
    });

    test('al parar baja a Platino en la octava semana y a Oro cerca de la 28', () {
      final s = simulate(52, 10);
      Rank after(int idle) => ranksOf(s.list, week(52 + idle), weights: s.weights).part('pecho').rank;
      expect(after(4), Rank.diamond);
      expect([for (var i = 1; i <= 10; i++) if (after(i) == Rank.platinum) i].first, inInclusiveRange(7, 9));
      expect(after(25), Rank.platinum);
      expect(after(28), Rank.gold);
    });
  });

  group('baja y regreso', () {
    final year = [for (var i = 0; i < 20; i++) workout(week(i), {bench: 10})];

    test('no baja las primeras cuatro semanas y después 1 por semana', () {
      double score(int idle) => ranksOf(year, week(20 + idle)).part('pecho').score;
      expect([score(0), score(4), score(5), score(7)], [20, 20, 19, 17]);
      expect(ranksOf(year, week(27)).part('pecho').idleWeeks, 7);
    });

    test('nunca baja de Bronce', () {
      final p = ranksOf(year, week(80)).part('pecho');
      expect((p.score, p.rank), (1, Rank.bronze));
    });

    test('al volver recupera 2 por semana hasta donde estaba', () {
      // Diez semanas sin entrenar: baja 6. Volver suma el punto de la semana y recupera 2.
      final back = [...year, for (var i = 30; i < 34; i++) workout(week(i), {bench: 10})];
      double score(int w) => ranksOf([for (final x in back) if (x.date.compareTo(week(w)) <= 0) x], week(w)).part('pecho').score;
      expect([score(29), score(30), score(31), score(32), score(33)], [15, 17, 20, 23, 24]);
    });

    test('una pausa detiene la baja', () {
      final pause = [RankPause(from: week(20), to: week(27))];
      expect(ranksOf(year, week(27), pauses: pause).part('pecho').score, 20);
      expect(ranksOf(year, week(40), pauses: [RankPause(from: week(20))]).part('pecho').score, 20);
      expect(RankPause.fromMap(RankPause(from: monday).toMap())!.to, isNull);
      expect(RankPause.fromMap({'from': 'x'}), isNull);
    });

    test('la semana en curso no cuenta como semana sin entrenar', () {
      expect(ranksOf(year, week(20)).part('pecho').idleWeeks, 0);
    });

    test('la medalla se conserva aunque el rango baje', () {
      final p = ranksOf(year, week(60)).part('pecho');
      expect(p.rank, Rank.bronze);
      expect(p.reached.keys, containsAll([Rank.bronze, Rank.silver]));
      expect(p.reached[Rank.silver]!.workoutId, 'w-${week(14)}');
    });
  });

  group('rango general y celebración', () {
    test('es el promedio de las siete partes', () {
      final all = {for (final id in _muscle.keys) id: 10};
      final r = ranksOf([for (var i = 0; i < 15; i++) workout(week(i), all)], week(14));
      // Seis partes con 15 y el core con 30.
      expect(r.score, closeTo((6 * 15 + 30) / 7, 0.01));
      expect(r.general, Rank.silver);
      expect(r.parts.map((p) => p.part), [for (final g in muscleGroups) g.id]);
    });

    test('mismo historial y misma fecha, mismo resultado (RNF-21)', () {
      final list = [for (var i = 0; i < 30; i++) workout(week(i), {bench: 8, squat: 12}, kg: 60)];
      const weights = [WeightEntry(date: monday, kg: 75)];
      final a = ranksOf(list, week(29), weights: weights);
      final b = ranksOf(list.reversed.toList(), week(29), weights: weights);
      expect(b.snapshot, a.snapshot);
      expect(b.score, a.score);
    });

    test('solo se celebra lo que supera lo ya visto', () {
      expect(newRanks({'general': 1, 'pecho': 2}, {'general': 1, 'pecho': 1}).map((n) => (n.key, n.rank)), [('pecho', Rank.silver)]);
      expect(newRanks({'pecho': 1}, {'pecho': 2}), isEmpty);
      expect(newRanks({'general': 2, 'pecho': 2}, const {}).map((n) => n.key), ['general', 'pecho']);
    });

    test('puntos que dejó una sesión', () {
      final before = [workout(week(0), {bench: 10})];
      final after = [...before, workout(week(1), {bench: 10, squat: 6})];
      expect(pointsEarned(ranksOf(after, week(1)), ranksOf(before, week(1))), {'pecho': 1.0, 'piernas': 0.5});
    });

    test('dice cuánto falta y en cuántas semanas', () {
      final p = ranksOf([for (var i = 0; i < 10; i++) workout(week(i), {bench: 10})], week(9)).part('pecho');
      expect((p.missing, p.weeksToNext), (5, 5));
      expect(ranksOf(const [], monday).isEmpty, isTrue);
    });
  });

  group('medallas', () {
    List<Medal> medals(List<Workout> workouts, String today, {List<CardioActivity> cardio = const [], List<LoggedDay> days = const [], List<WeightEntry> weights = const [], Sex? sex = Sex.male}) => buildMedals(
          ranks: ranksOf(workouts, today, weights: weights, sex: sex),
          workouts: workouts,
          cardio: cardio,
          days: days,
          exercise: exerciseOf,
          today: today,
          weights: weights,
          sex: sex,
        );
    Medal of(List<Medal> list, MedalKind kind, int level, {String key = ''}) => list.firstWhere((m) => m.kind == kind && m.level == level && m.key == key);

    test('los ids no se repiten y cada una tiene nombre y texto en los dos idiomas', () {
      final list = medals(const [], monday);
      expect({for (final m in list) m.id}.length, list.length);
      for (final language in AppLanguage.values) {
        useLanguage(language);
        for (final m in list) {
          expect(m.title, isNot(contains('null')), reason: m.id);
          expect(m.description, endsWith('.'), reason: m.id);
        }
      }
      useLanguage(AppLanguage.es);
      expect(list.where((m) => m.earned), isEmpty);
    });

    test('semana completa: las siete partes con 5 series, con la sesión que la cerró', () {
      final almost = {for (final id in _muscle.keys) if (id != 'Crunches') id: 5};
      final list = [workout(week(0), almost), workout(addDays(week(0), 2), {'Crunches': 5})];
      final m = of(medals(list, week(1)), MedalKind.fullWeek, 1);
      expect((m.date, m.workoutId), (addDays(week(0), 2), 'w-${addDays(week(0), 2)}'));
      expect(of(medals([list.first], week(1)), MedalKind.fullWeek, 1).earned, isFalse);
    });

    test('semana híbrida: dos de fuerza y dos de cardio', () {
      final w = [workout(week(0), {bench: 3}), workout(addDays(week(0), 2), {bench: 3})];
      final c = [run(addDays(week(0), 1), 5), run(addDays(week(0), 4), 5)];
      expect(of(medals(w, week(1), cardio: c), MedalKind.hybridWeek, 1).date, addDays(week(0), 4));
      expect(of(medals(w, week(1), cardio: [c.first]), MedalKind.hybridWeek, 1).earned, isFalse);
    });

    test('levantar el peso corporal exige haberlo levantado, no estimarlo', () {
      const weights = [WeightEntry(date: monday, kg: 80)];
      final estimated = medals([workout(monday, {bench: 1}, kg: 75, reps: 5)], monday, weights: weights);
      expect(of(estimated, MedalKind.lift, 2, key: 'pecho').earned, isFalse);
      final done = medals([workout(monday, {bench: 1}, kg: 80, reps: 1)], monday, weights: weights);
      expect(of(done, MedalKind.lift, 2, key: 'pecho').earned, isTrue);
      expect(of(done, MedalKind.lift, 3, key: 'pecho').progress, closeTo(1 / 1.5, 0.01));
    });

    test('completar el sexo en el perfil nunca quita una medalla', () {
      for (final key in bodyweightLifts.keys) {
        for (final sex in Sex.values) {
          for (var i = 0; i < 3; i++) {
            expect(liftMultiples(key, sex)[i], lessThanOrEqualTo(liftMultiples(key, null)[i]));
          }
        }
      }
    });

    test('distancias: solo corriendo y en una sola salida', () {
      final list = medals(const [], week(3), cardio: [run(week(0), 3), run(week(1), 10.02), run(week(2), 30, d: Discipline.cycling)]);
      expect(of(list, MedalKind.distance, 1).date, week(1));
      expect(of(list, MedalKind.distance, 2).earned, isTrue);
      expect(of(list, MedalKind.distance, 3).earned, isFalse);
      expect(of(list, MedalKind.cardioKm, 1).earned, isTrue);
    });

    test('marcas, sesiones y días registrados', () {
      final list = medals(
        [workout(week(0), {bench: 1}, kg: 60), workout(week(1), {bench: 1}, kg: 62.5), workout(week(2), {bench: 1}, kg: 60)],
        week(3),
        days: [for (var i = 0; i < 7; i++) LoggedDay(date: addDays(monday, i), entries: 2, kcal: i.isEven ? 900 : 3500)],
      );
      expect(of(list, MedalKind.records, 1).date, week(1));
      expect(of(list, MedalKind.records, 2).value, 1);
      expect(of(list, MedalKind.sessions, 1).date, week(0));
      // Da lo mismo cuánto se comió.
      expect(of(list, MedalKind.loggedDays, 1).date, addDays(monday, 6));
    });

    test('la vitrina separa obtenidas, en curso y por descubrir', () {
      final list = medals([for (var i = 0; i < 5; i++) workout(week(i), {bench: 10}, kg: 60)], week(4));
      final s = Showcase.of(list);
      expect(s.earned.first.date!.compareTo(s.earned.last.date!), greaterThanOrEqualTo(0));
      expect(s.inProgress.every((m) => m.value > 0 && !m.earned), isTrue);
      // Una sola por familia.
      expect({for (final m in s.inProgress) m.family}.length, s.inProgress.length);
      expect(s.earned.length + s.inProgress.length + s.toDiscover.length, list.length);
    });
  });

  group('marcas (R21.2)', () {
    test('mejor peso por repeticiones, 1RM y volumen', () {
      final list = strengthRecords([
        workout(week(0), {bench: 3}, kg: 60, reps: 8),
        workout(week(1), {bench: 1}, kg: 80, reps: 2),
        workout(week(1), {squat: 2}, kg: 100, reps: 5, id: 's'),
      ]);
      expect(list.first.exerciseId, bench);
      final b = list.first;
      expect((b.weight!.value, b.weight!.reps), (80, 2));
      expect((b.byReps[1]!.kg, b.byReps[2]!.kg, b.byReps[3]!.kg, b.byReps[8]!.kg), (80, 80, 60, 60));
      expect(b.byReps[10], isNull);
      expect((b.volume!.value, b.volume!.date), (1440, week(0)));
      expect((b.sessions, b.lastDate), (2, week(1)));
    });

    test('un ejercicio sin peso guarda sus repeticiones', () {
      final r = strengthRecords([workout(week(0), {'Crunches': 2}, reps: 20)]).single;
      expect((r.weight, r.oneRepMax, r.reps!.value), (null, null, 20));
    });

    test('cardio: distancia, tiempo, subida y velocidad desde una distancia mínima', () {
      final list = cardioRecords([run(week(0), 10, gain: 50), run(week(1), 1, speed: 6), run(week(2), 5, speed: 4, gain: 200)]);
      final r = list.single;
      expect(r.distance!.value, 10000);
      expect(r.speed!.value, closeTo(4, 0.01));
      expect((r.climb!.value, r.climb!.date), (200, week(2)));
      expect(r.activities, 3);
    });
  });

  group('desafío del mes (R21.4)', () {
    const today = '2026-04-10';
    final past = [for (final m in ['01', '02', '03']) for (var i = 1; i <= 10; i++) workout('2026-$m-${(i * 2).toString().padLeft(2, '0')}', {bench: 3})];

    test('se propone un poco más que un mes normal', () {
      final goals = monthlyGoals(today, workouts: past, cardio: const [], days: const []);
      final sessions = goals.firstWhere((g) => g.kind == ChallengeKind.sessions);
      expect(sessions.target, 12);
      // Sin cardio no se habla de kilómetros.
      expect(goals.where((g) => g.kind == ChallengeKind.km), isEmpty);
    });

    test('sin historial, algo alcanzable', () {
      final goals = monthlyGoals(today, workouts: const [], cardio: const [], days: const []);
      expect(goals.firstWhere((g) => g.kind == ChallengeKind.sessions).target, 8);
      expect(goals.every((g) => g.target <= 30), isTrue);
    });

    test('aceptar, avanzar y cumplir', () {
      const goal = MonthlyGoal(ChallengeKind.sessions, 2);
      const answer = MonthlyAnswer(month: '2026-04', goal: goal);
      expect(MonthlyAnswer.fromMap(answer.toMap())!.goal, goal);
      MonthlyChallenge? now(List<Workout> w, MonthlyAnswer? a) => monthlyChallenge(today, answer: a, workouts: w, cardio: const [], days: const []);
      final one = now([workout('2026-04-02', {bench: 3})], answer)!;
      expect((one.accepted, one.value, one.done, one.daysLeft), (true, 1, false, 21));
      expect(now([workout('2026-04-02', {bench: 3}), workout('2026-04-03', {bench: 3})], answer)!.done, isTrue);
      // Lo del mes pasado no responde por este.
      expect(now(past, const MonthlyAnswer(month: '2026-03', goal: goal))!.accepted, isFalse);
      // "Este mes no" se respeta.
      expect(now(past, const MonthlyAnswer(month: '2026-04')), isNull);
      expect(MonthlyAnswer.fromMap(const MonthlyAnswer(month: '2026-04').toMap())!.goal, isNull);
    });
  });
}
