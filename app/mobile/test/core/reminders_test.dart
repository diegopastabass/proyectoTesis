import 'package:asistente_deportivo/core/activity/reminders.dart';
import 'package:asistente_deportivo/core/nutrition/models.dart';
import 'package:asistente_deportivo/core/progress/period.dart';
import 'package:asistente_deportivo/core/strength/models.dart';
import 'package:asistente_deportivo/core/strength/plan.dart';
import 'package:flutter_test/flutter_test.dart';

/// Miércoles 28 de octubre de 2026, 12:00.
final noon = DateTime(2026, 10, 28, 12);

const all = ReminderSettings(
  meals: {MealSlot.desayuno: 600, MealSlot.almuerzo: 900, MealSlot.cena: 1290},
  training: true,
  trainingAt: 1080,
  streak: true,
  streakAt: 1260,
);

String describe(PlannedReminder r) => '${r.at.day} ${r.at.hour}:${r.at.minute} ${r.kind.name}';

Workout workout(String date, String? routineId) =>
    Workout(id: 'w-$date', routineId: routineId, name: 'x', date: date, startedAt: 0, finishedAt: 0, exercises: const []);

void main() {
  group('recordatorios', () {
    test('las alertas de fatiga activadas no cuentan como recordatorios elegidos', () {
      const fresh = ReminderSettings();
      expect((fresh.any, fresh.reminds, fresh.configured), (true, false, false));
      expect(fresh.copyWith(streak: true).configured, isTrue);
      // Quien los apagó todos ya decidió: no se le vuelve a invitar.
      final off = ReminderSettings.fromJson(fresh.copyWith(fatigue: false, recap: false, groups: false).toJson());
      expect((off.any, off.configured), (false, true));
    });

    test('hoy solo programa lo que aún no pasó ni se registró', () {
      final today = planReminders(
        all,
        ReminderContext(now: noon, mealsLoggedToday: {MealSlot.almuerzo}, trainingWeekdays: {3}, streak: 4),
        days: 1,
      );
      expect(today.map(describe), ['28 18:0 training', '28 21:0 streak', '28 21:30 meal']);
      expect(today.last.route, '/registrar?d=2026-10-28&m=cena');
      expect(today.first.route, '/fuerza');
    });

    test('si ya entrenó o ya sumó a la racha, no avisa hoy', () {
      final today = planReminders(all, ReminderContext(now: noon, trainedToday: true, trainingWeekdays: {3}, streak: 4, activeToday: true), days: 1);
      expect(today.map((r) => r.kind), [ReminderKind.meal, ReminderKind.meal]);
    });

    test('el entrenamiento solo los días elegidos y nombra la rutina de hoy', () {
      final week = planReminders(
        const ReminderSettings(training: true),
        ReminderContext(now: noon, trainingWeekdays: {1, 3, 5}, nextRoutine: 'Torso A'),
      );
      expect(week.map((r) => r.at.day), [28, 30, 2]);
      expect(week.first.body, 'Te toca Torso A. ¡A darle!');
      expect(week[1].body, 'Tu sesión de fuerza te espera.');
    });

    test('la racha menciona los días y no avisa si no hay racha', () {
      final risk = planReminders(const ReminderSettings(streak: true), ReminderContext(now: noon, streak: 6), days: 2);
      expect(risk.map((r) => r.title), ['Tu racha de 6 días está en riesgo', 'Mantén tu racha']);
      expect(planReminders(const ReminderSettings(streak: true), ReminderContext(now: noon)), isEmpty);
    });

    test('los días de descanso de la racha no tienen avisos de comidas ni de racha', () {
      // Descanso el jueves 29: solo queda el entrenamiento de ese día.
      final week = planReminders(all, ReminderContext(now: noon, trainingWeekdays: {4}, streak: 4, restWeekdays: {4}), days: 2);
      expect(week.where((r) => r.at.day == 29).map((r) => r.kind), [ReminderKind.training]);
      expect(week.where((r) => r.at.day == 28).map((r) => r.kind).toSet(), {ReminderKind.meal, ReminderKind.streak});
    });

    test('el aviso de comida cuenta el día que se sumaría a la racha', () {
      final [lunch, ...] = planReminders(const ReminderSettings(meals: {MealSlot.almuerzo: 900}), ReminderContext(now: noon, streak: 6), days: 1);
      expect((lunch.title, lunch.body), ('¿Ya registraste el almuerzo?', 'Anótalo y sumas el día 7 de tu racha.'));
    });

    test('con un plan semanal avisa los días y las sesiones que quedan, de fuerza y de cardio', () {
      // Es miércoles 28: queda la salida de hoy, tirón el viernes 30 y dos cosas el domingo 1.
      final week = planReminders(
        const ReminderSettings(training: true, cardio: true, cardioAt: 450),
        ReminderContext(now: noon.subtract(const Duration(hours: 6)), trainingWeekdays: {1, 2, 3, 4}, nextRoutine: 'Torso A', sessions: const {
          3: [(name: 'Trote suave', cardio: true, minutes: 40)],
          5: [(name: 'Tirón', cardio: false, minutes: 60)],
          7: [(name: 'Pierna', cardio: false, minutes: 60), (name: 'Fondo', cardio: true, minutes: 80)],
        }),
      );
      expect(week.map(describe), ['28 7:30 cardio', '30 18:0 training', '1 7:30 cardio', '1 18:0 training']);
      expect(week.first.body, 'Trote suave, 40 min. Si hoy no puedes, cámbiala de día.');
      expect(week[1].body, 'Te toca Tirón. ¡A darle!');
    });

    test('sin plan, el cardio suena los días elegidos y se calla si ya salió', () {
      const s = ReminderSettings(cardio: true, cardioAt: 1140, cardioDays: {3, 6});
      expect(planReminders(s, ReminderContext(now: noon)).map(describe), ['28 19:0 cardio', '31 19:0 cardio']);
      expect(planReminders(s, ReminderContext(now: noon, cardioToday: true)).map(describe), ['31 19:0 cardio']);
    });

    test('el agua suena solo si va atrasado con la meta, hoy y mañana', () {
      const s = ReminderSettings(water: true);
      expect(waterTimes(3), [720, 900, 1080, 1260]);
      List<String> plan(double ml, {int goal = 2000}) => planReminders(s, ReminderContext(now: noon, waterMl: ml, waterGoalMl: goal)).map(describe).toList();
      expect(plan(0), ['28 15:0 water', '28 18:0 water', '28 21:0 water', '29 12:0 water', '29 15:0 water', '29 18:0 water', '29 21:0 water']);
      // A las 15:00 ya debería llevar la mitad: con 1200 ml vuelve a sonar a las 18:00.
      expect(plan(1200).first, '28 18:0 water');
      expect(plan(2000).first, '29 12:0 water', reason: 'meta cumplida');
      final [first, ...] = planReminders(s, ReminderContext(now: noon, waterMl: 500, waterGoalMl: 2000));
      expect(first.body, 'Llevas 500 ml de 2000.');
    });

    test('pesarse, los días elegidos y si aún no lo hizo', () {
      const s = ReminderSettings(weigh: true, weighAt: 800, weighDays: {3, 7});
      expect(planReminders(s, ReminderContext(now: noon)).map(describe), ['28 13:20 weigh', '1 13:20 weigh']);
      expect(planReminders(s, ReminderContext(now: noon, weighedToday: true)).map(describe), ['1 13:20 weigh']);
    });

    test('avisa que está el resumen de lo que cerró, y lleva a él', () {
      final week = Period.of(PeriodKind.week, '2026-10-28'), month = Period.of(PeriodKind.month, '2026-10-28');
      final context = ReminderContext(now: noon, recaps: {'2026-11-01': month, '2026-11-02': week});
      final all = planReminders(const ReminderSettings(), context);
      expect(all.map(describe), ['1 10:0 recap', '2 10:0 recap']);
      expect(all.map((r) => r.title), ['Tu octubre en resumen', 'Tu semana en resumen']);
      expect(all.last.route, '/progreso/resumen/week/2026-10-26');
      expect(planReminders(const ReminderSettings(recap: false), context), isEmpty);
    });

    test('la hora sugerida es media hora antes de lo habitual', () {
      int at(int day, int hour, int minute) => DateTime(2026, 10, day, hour, minute).millisecondsSinceEpoch;
      expect(usualNotice([at(1, 19, 0), at(3, 19, 20)]), isNull, reason: 'con dos sesiones aún no hay costumbre');
      expect(usualNotice([at(1, 19, 0), at(3, 19, 20), at(5, 19, 10), at(7, 8, 0)]), 18 * 60 + 45);
      expect(usualNotice([at(1, 5, 0), at(3, 5, 0), at(5, 5, 0)]), 6 * 60, reason: 'nunca de madrugada');
    });

    test('programa 7 días en orden y las preferencias se guardan y leen igual', () {
      final week = planReminders(all, ReminderContext(now: noon, trainingWeekdays: {1, 2, 3, 4, 5, 6, 7}, streak: 1));
      expect(week.length, lessThanOrEqualTo(64));
      expect(week.last.at.day, 3);
      expect([for (var i = 1; i < week.length; i++) !week[i].at.isBefore(week[i - 1].at)].every((x) => x), isTrue);
      expect(ReminderSettings.fromJson(all.toJson()).toJson(), all.toJson());
      const more = ReminderSettings(cardio: true, cardioAt: 420, cardioDays: {2, 6}, water: true, waterEvery: 2, weigh: true, weighAt: 430, weighDays: {1, 5}, recap: false);
      expect(ReminderSettings.fromJson(more.toJson()).toJson(), more.toJson());
      // Lo guardado antes de que existieran estos avisos sigue sirviendo.
      final old = ReminderSettings.fromJson(const {'training': true, 'trainingAt': 1000});
      expect((old.training, old.cardio, old.water, old.weigh, old.recap), (true, false, false, false, true));
      expect(old.weighDays, {1});
      expect(all.withMeal(MealSlot.desayuno, null).meals.keys, [MealSlot.almuerzo, MealSlot.cena]);
      expect(formatClock(1290), '21:30');
    });
  });

  group('plan de entrenamiento', () {
    const plan = TrainingPlan(weekdays: {1, 3, 5}, programId: 'fb3', routineIds: ['a', 'b'], startDate: '2026-10-01');

    test('toca la rutina siguiente a la última del programa', () {
      expect(nextRoutineId(plan, const []), 'a');
      expect(nextRoutineId(plan, [workout('2026-10-27', 'a')]), 'b');
      expect(nextRoutineId(plan, [workout('2026-10-27', null), workout('2026-10-26', 'b')]), 'a');
      // Lo anterior al inicio del programa no cuenta.
      expect(nextRoutineId(plan, [workout('2026-09-30', 'a')]), 'a');
      expect(nextRoutineId(const TrainingPlan(weekdays: {1}), const []), isNull);
    });

    test('se guarda y lee igual; sugiere días repartidos', () {
      expect(TrainingPlan.fromMap(plan.toMap()).toMap(), plan.toMap());
      expect(plan.withoutProgram().toMap(), {'weekdays': [1, 3, 5], 'programId': null, 'routineIds': const <String>[], 'startDate': null});
      expect([for (var d = 2; d <= 6; d++) defaultWeekdays(d).length], [2, 3, 4, 5, 6]);
    });
  });
}
