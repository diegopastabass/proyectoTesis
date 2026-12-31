import 'package:asistente_deportivo/core/cardio/activity.dart';
import 'package:asistente_deportivo/core/cardio/efforts.dart';
import 'package:asistente_deportivo/core/cardio/fueling.dart';
import 'package:asistente_deportivo/core/common/date.dart';
import 'package:asistente_deportivo/core/strength/calendar.dart';
import 'package:asistente_deportivo/core/suggestions/profile.dart';
import 'package:asistente_deportivo/core/suggestions/race.dart';
import 'package:asistente_deportivo/core/suggestions/race_day.dart';
import 'package:asistente_deportivo/core/suggestions/reason.dart';
import 'package:asistente_deportivo/core/suggestions/week_plan.dart';
import 'package:asistente_deportivo/core/suggestions/weekly_plan.dart';
import 'package:asistente_deportivo/l10n/l10n.dart';
import 'package:asistente_deportivo/l10n/race.dart';
import 'package:flutter_test/flutter_test.dart';

/// Un lunes.
const today = '2026-12-28';

/// Semanas iguales antes de `end`: una salida larga y el resto en partes.
List<RunDay> history(double week, double long, {int weeks = 12, int per = 3, double pace = 6.5, String end = today}) => [
      for (var w = 1; w <= weeks; w++)
        for (var k = 0; k < per; k++)
          () {
            final km = k == 0 ? long : (week - long) / (per - 1);
            return RunDay(addDays(end, -7 * w + 6 - k * 2), km, km * pace);
          }(),
    ];

PlannedSession lift(String title, int weekday, {bool legs = false}) =>
    PlannedSession(id: title, kind: SessionKind.strength, weekday: weekday, title: title, minutes: 60, rpe: 7, legHeavy: legs);

final strength = [lift('Empuje', 1), lift('Tirón', 3), lift('Pierna', 5, legs: true)];

/// La carrera, el domingo de `weeks` semanas más.
RaceGoal goalIn(int weeks, {RaceDistance d = RaceDistance.k10, int days = 3, String start = today, int weekday = 7}) =>
    RaceGoal(distance: d, date: addDays(start, 7 * (weeks - 1) + weekday - 1), days: days, start: start);

RacePlan plan(RaceGoal goal, List<RunDay> runs, {List<PlannedSession>? lifts, String at = today, Set<String> deloads = const {}}) =>
    racePlan(goal, runs: runs, strength: lifts ?? strength, today: at, deloads: deloads);

Iterable<PlannedSession> runsOf(RaceWeek w) => w.sessions.where((s) => s.race && s.id != RaceRun.event);
PlannedSession? runOf(RaceWeek w, String id) => w.sessions.where((s) => s.id == id).firstOrNull;

/// Lo pedido, corrido tal cual: `share` de los kilómetros de cada salida.
List<RunDay> asAsked(RacePlan p, RaceWeek w, {double share = 1}) => [
      for (final s in runsOf(w))
        if (runKm(s, p.base.pace) * share case final km when km > 0) RunDay(addDays(w.monday, s.weekday - 1), km, s.minutes * share),
    ];

void main() {
  group('Lo que corre hoy', () {
    test('promedia las últimas semanas y toma la salida más larga del mes', () {
      final b = raceBase(history(24, 10), today);
      expect(b.km, closeTo(24, 0.1));
      expect(b.longKm, 10);
      expect(b.runs, 3);
      expect(b.pace, 6.5);
      expect(b.step, isNull);
      expect(b.returning, isFalse);
    });

    test('sin salidas parte alternando trote y caminata', () {
      final b = raceBase(const [], today);
      expect(b.step, 0);
      expect(b.longKm, 0);
    });

    test('lo que la persona escribe cuenta si es más que lo grabado', () {
      expect(raceBase(const [], today, km: 25, longKm: 10).step, isNull);
      expect(raceBase(const [], today, km: 25, longKm: 10).km, 25);
      expect(raceBase(history(24, 10), today, km: 5, longKm: 2).km, closeTo(24, 0.1));
    });

    test('después de una pausa parte con la mitad de lo que hacía', () {
      final before = [for (final r in history(40, 16, weeks: 12)) if (r.date.compareTo(addDays(today, -28)) < 0) r];
      final b = raceBase(before, today);
      expect(b.returning, isTrue);
      expect(b.km, closeTo(20, 1));
      expect(b.longKm, lessThanOrEqualTo(8));
    });

    test('quien va en el trote y caminata sigue en su semana, salvo que ya corra más', () {
      final jogs = [for (var i = 1; i <= 6; i++) RunDay(addDays(today, -2 * i), 4.2, 38)];
      expect(raceBase(jogs, today, at: 4).step, 4);
      expect(raceBase([...jogs, RunDay(addDays(today, -1), 7, 45)], today, at: 4).step, isNull);
      expect(raceBase(jogs, today, at: 4, longKm: 8).step, isNull);
    });

    test('un plan que parte el lunes siguiente cuenta hasta hoy', () {
      // Jueves: la semana en curso lleva una salida de tres.
      const thursday = '2026-12-31';
      final runs = [...history(24, 10), const RunDay('2026-12-29', 7, 45)];
      final p = plan(goalIn(10, start: '2027-01-04'), runs, at: thursday);
      expect(p.base.km, greaterThan(22));
    });
  });

  group('Cuánto sube', () {
    // Cada distancia con quien recién parte, quien corre poco, normal y mucho, y de 2 a 6 días.
    final profiles = <(double, double)>[(6, 4), (10, 5), (18, 8), (30, 12), (50, 20), (12, 11)];

    test('nunca más de 10 % por semana ni una salida que se dispare', () {
      var checked = 0;
      for (final d in RaceDistance.values) {
        for (final (week, long) in profiles) {
          for (var days = d.minDays; days <= maxRaceDays; days++) {
            for (final n in const [3, 6, 11, 17, 26]) {
              final p = plan(goalIn(n, d: d, days: days), history(week, long));
              final why = '${d.name} $week/$long, $days días, $n semanas';
              var most = p.base.km, longest = p.base.longKm;
              for (final w in p.weeks) {
                final km = p.kmOf(w);
                // Con pocos kilómetros, lo mínimo que se puede agendar es kilómetro y medio más.
                if (w.phase != RacePhase.race) expect(km, lessThanOrEqualTo(most * 1.1 > most + 1.5 ? most * 1.1 + 0.01 : most + 1.51), reason: '$why, semana ${w.number}');
                for (final s in runsOf(w)) {
                  final own = runKm(s, p.base.pace);
                  expect(own, lessThanOrEqualTo(longest * 1.1 + 0.8), reason: '$why, semana ${w.number}: ${s.id}');
                }
                most = km > most ? km : most;
                longest = w.longKm > longest ? w.longKm : longest;
                checked++;
              }
            }
          }
        }
      }
      expect(checked, greaterThan(5000));
    });

    test('la larga es la más larga, y todas caben en sus días', () {
      for (final d in RaceDistance.values) {
        for (final (week, long) in profiles) {
          for (var days = d.minDays; days <= maxRaceDays; days++) {
            final p = plan(goalIn(14, d: d, days: days), history(week, long));
            for (final w in p.weeks) {
              final runs = runsOf(w).toList();
              expect(runs.length, lessThanOrEqualTo(days), reason: '${d.name} $week/$long, $days días, semana ${w.number}');
              expect(runs.map((s) => s.weekday).toSet().length, runs.length, reason: 'dos salidas el mismo día');
              if (w.phase == RacePhase.race) continue;
              for (final s in runs) {
                if (s.intensity == CardioIntensity.easy && w.longKm > 0) expect(s.km, lessThanOrEqualTo(w.longKm));
                if (s.km case final km?) expect(km, greaterThanOrEqualTo(3));
              }
              expect(runs.where((s) => s.intensity == CardioIntensity.intervals).length, lessThanOrEqualTo(1));
            }
          }
        }
      }
    });

    test('una semana de cada cuatro es de respiro y antes de la carrera baja', () {
      final p = plan(goalIn(16, d: RaceDistance.half, days: 4), history(24, 10));
      final rests = [for (final (i, w) in p.weeks.indexed) if (w.phase == RacePhase.breather) i];
      expect(rests, isNotEmpty);
      expect(rests.first, greaterThanOrEqualTo(3));
      for (final i in rests) {
        expect(p.kmOf(p.weeks[i]), lessThan(p.kmOf(p.weeks[i - 1]) * 0.9));
      }
      for (final (a, b) in [for (var i = 1; i < rests.length; i++) (rests[i - 1], rests[i])]) {
        expect(b - a, 4);
      }
      final peak = p.weeks.indexWhere((w) => w.phase == RacePhase.peak);
      expect(p.kmOf(p.weeks[peak]), closeTo(p.top.km, 1.5));
      expect(p.kmOf(p.weeks[peak + 1]), lessThan(p.kmOf(p.weeks[peak]) * 0.8));
      expect(p.weeks.last.phase, RacePhase.race);
    });

    test('con poco volumen todo es suave: lo exigente parte en 15 km', () {
      final low = plan(goalIn(6, d: RaceDistance.k5), history(8, 4));
      expect(low.weeks.first.sessions.where((s) => s.intensity == CardioIntensity.intervals), isEmpty);
      final p = plan(goalIn(12), history(24, 8));
      expect(p.weeks.where((w) => w.phase == RacePhase.build).every((w) => runOf(w, RaceRun.hard)?.intensity == CardioIntensity.intervals), isTrue);
    });
  });

  group('Si alcanza el tiempo', () {
    test('con base y semanas suficientes, sí', () {
      final p = plan(goalIn(12, d: RaceDistance.half, days: 4), history(28, 12));
      expect(p.outlook.enough, isTrue);
      expect(p.outlook.laterDate, isNull);
      expect(p.outlook.shorter, isNull);
    });

    test('si no, la fecha y la distancia que propone sí alcanzan', () {
      var short = 0;
      for (final d in RaceDistance.values) {
        for (final (week, long) in const [(0.0, 0.0), (8.0, 4.0), (18.0, 8.0), (30.0, 12.0)]) {
          for (final n in const [2, 4, 8, 12]) {
            final goal = goalIn(n, d: d, days: 4);
            final runs = week == 0 ? const <RunDay>[] : history(week, long);
            final p = plan(goal, runs);
            if (p.outlook.enough) continue;
            short++;
            final later = p.outlook.laterDate!;
            expect(fromDateKey(later).weekday, goal.weekday);
            expect(plan(goal.copyWith(date: later), runs).outlook.enough, isTrue, reason: '${d.name} $week/$long en $n semanas → $later');
            expect(plan(goal.copyWith(date: addDays(later, -7)), runs).outlook.enough, isFalse, reason: 'una semana antes no alcanzaba');
            if (p.outlook.shorter case final s?) {
              expect(s.meters, lessThan(d.meters));
              expect(plan(goal.copyWith(distance: s), runs).outlook.enough, isTrue);
            }
          }
        }
      }
      expect(short, greaterThan(15));
    });

    test('desde cero, nueve semanas dejan trotando 30 minutos: alcanza para 5 km', () {
      expect(plan(goalIn(9, d: RaceDistance.k5), const []).outlook.enough, isTrue);
      expect(plan(goalIn(9, d: RaceDistance.k5), const []).outlook.onlyStart, isTrue);
      expect(plan(goalIn(5, d: RaceDistance.k5), const []).outlook.enough, isFalse);
      // Con dos días por semana avanza más lento.
      expect(plan(goalIn(9, d: RaceDistance.k5, days: 2), const []).outlook.enough, isFalse);
    });

    test('quien ya corre la distancia puede hacerlo en poco tiempo', () {
      expect(plan(goalIn(3), history(35, 14, per: 4)).outlook.enough, isTrue);
    });
  });

  group('Con la fuerza de la semana', () {
    test('la pierna pesada no queda ese día ni el anterior a lo exigente', () {
      final weeks = <List<PlannedSession>>[
        const [],
        strength,
        [lift('Pierna', 2, legs: true), lift('Empuje', 4), lift('Tirón', 5), lift('Pierna B', 6, legs: true)],
        [lift('Pierna A', 1, legs: true), lift('Torso A', 2), lift('Pierna B', 4, legs: true), lift('Torso B', 5)],
        [lift('Todo', 1, legs: true), lift('Todo B', 3, legs: true), lift('Todo C', 5, legs: true)],
      ];
      for (final (i, lifts) in weeks.indexed) {
        for (final days in const [2, 3, 4]) {
          final p = plan(goalIn(12, days: days), history(24, 8), lifts: lifts);
          final legs = {for (final s in p.strength) if (s.legHeavy) s.weekday};
          for (final w in p.weeks.where((w) => w.phase == RacePhase.build)) {
            // Con pierna tres veces por semana solo hay lugar para separar la larga.
            for (final s in runsOf(w).where((s) => s.id == RaceRun.long || (s.intensity == CardioIntensity.intervals && i < 4))) {
              expect(legs.contains(s.weekday), isFalse, reason: 'semana $i, $days días: ${s.id} el mismo día que la pierna');
              expect(legs.contains((s.weekday + 5) % 7 + 1), isFalse, reason: 'semana $i, $days días: ${s.id} al día siguiente de la pierna');
            }
          }
        }
      }
    });

    test('si hace falta, cambia la pierna de día y lo dice', () {
      final lifts = [lift('Pierna', 2, legs: true), lift('Empuje', 4), lift('Tirón', 5), lift('Pierna B', 6, legs: true)];
      final p = plan(goalIn(12), history(24, 8), lifts: lifts);
      expect(p.moved, isNotEmpty);
      expect(p.strength.map((s) => s.title).toSet(), lifts.map((s) => s.title).toSet());
      expect(p.strength.map((s) => s.weekday).toSet(), lifts.map((s) => s.weekday).toSet());
    });

    test('la fuerza de siempre no se toca si no topa', () {
      final p = plan(goalIn(12), history(24, 8));
      expect(p.moved, isEmpty);
      expect([for (final s in p.weeks.first.sessions) if (!s.race) (s.title, s.weekday)], [('Empuje', 1), ('Tirón', 3), ('Pierna', 5)]);
    });

    test('respeta los días que la persona fijó', () {
      final p = plan(goalIn(12).copyWith(fixed: {RaceRun.long: 6}), history(24, 8));
      for (final w in p.weeks.where((w) => w.phase == RacePhase.build)) {
        expect(runOf(w, RaceRun.long)!.weekday, 6);
      }
      // Dos en el mismo día no se puede: se olvida y se vuelve a ordenar.
      final both = plan(goalIn(12).copyWith(fixed: {RaceRun.long: 6, RaceRun.hard: 6}), history(24, 8));
      expect(runsOf(both.weeks.first).map((s) => s.weekday).toSet().length, runsOf(both.weeks.first).length);
    });

    test('ni pierna pesada en los cuatro días previos ni fuerza el día anterior, caiga cuando caiga', () {
      for (var weekday = 1; weekday <= 7; weekday++) {
        final goal = goalIn(8, weekday: weekday);
        final p = plan(goal, history(24, 8), lifts: [for (var d = 1; d <= 6; d++) lift('S$d', d, legs: d.isEven)]);
        final all = [for (final w in p.weeks) for (final s in w.sessions) (s: s, left: daysBetween(addDays(w.monday, s.weekday - 1), goal.date))];
        expect(all.where((e) => e.s.kind == SessionKind.strength && (e.left == 0 || e.left == 1)), isEmpty, reason: 'día $weekday');
        expect(all.where((e) => e.s.legHeavy && e.left >= 0 && e.left <= 4), isEmpty, reason: 'día $weekday');
        // El día antes se descansa de correr y la carrera está en su día.
        expect(all.where((e) => e.s.race && e.left == 1), isEmpty, reason: 'día $weekday');
        final event = all.singleWhere((e) => e.s.id == RaceRun.event);
        expect(event.left, 0);
        expect(event.s.km, 10);
        expect(event.s.intensity, CardioIntensity.race);
      }
    });
  });

  group('Se ajusta con lo que pasó', () {
    final goal = goalIn(12, days: 4);
    final past = history(24, 8);

    /// El plan mirado al lunes siguiente de una semana en que se hizo `share` de lo pedido.
    RacePlan after(double share, {bool deload = false}) {
      final p = plan(goal, past);
      return plan(goal, [...past, ...asAsked(p, p.weeks.first, share: share)], at: '2027-01-04', deloads: {if (deload) today});
    }

    test('cumplida, sigue subiendo; a medias, repite; perdida, baja', () {
      final done = after(1), half = after(0.65), lost = after(0.2);
      expect(done.weeks[1].change!.note, RaceNote.onTrack);
      expect(half.weeks[1].change!.note, RaceNote.repeat);
      expect(lost.weeks[1].change!.note, RaceNote.back);
      expect(done.kmOf(done.weeks[1]), greaterThan(half.kmOf(half.weeks[1])));
      expect(half.kmOf(half.weeks[1]), greaterThan(lost.kmOf(lost.weeks[1])));
      // Repetir es repetir: ni un kilómetro más que la semana anterior.
      expect(half.kmOf(half.weeks[1]), closeTo(half.kmOf(half.weeks[0]), 0.5));
      expect(lost.kmOf(lost.weeks[1]), lessThan(lost.kmOf(lost.weeks[0])));
      expect(done.weeks.first.done, closeTo(done.kmOf(done.weeks.first), 0.5));
    });

    test('una semana de descarga aceptada no cuenta como perdida', () {
      final p = after(0.65, deload: true);
      expect(p.weeks[1].change!.note, RaceNote.afterDeload);
      expect(p.kmOf(p.weeks[1]), closeTo(p.weeks[1].level.km, 1));
    });

    test('dos semanas perdidas bajan más que una', () {
      final p = plan(goal, past);
      final one = plan(goal, [...past, ...asAsked(p, p.weeks[0])], at: '2027-01-11');
      final two = plan(goal, past, at: '2027-01-11');
      expect(two.kmOf(two.weeks[2]), lessThan(one.kmOf(one.weeks[2])));
      expect(two.weeks[2].change!.note, RaceNote.back);
    });

    test('lo que ya pasó no cambia aunque después corra otra cosa', () {
      final p = after(1);
      final later = plan(goal, [...past, ...asAsked(p, p.weeks[0]), ...asAsked(p, p.weeks[1], share: 0.3)], at: '2027-01-11');
      expect(later.kmOf(later.weeks[0]), p.kmOf(p.weeks[0]));
      expect(later.kmOf(later.weeks[1]), p.kmOf(p.weeks[1]));
    });

    test('el trote y caminata avanza con dos de tres salidas y se queda con una', () {
      final g = goalIn(12, d: RaceDistance.k5);
      final p = plan(g, const []);
      final all = asAsked(p, p.weeks.first);
      expect(all, hasLength(3));
      final next = plan(g, all.take(2).toList(), at: '2027-01-04'), same = plan(g, all.take(1).toList(), at: '2027-01-04');
      expect(next.weeks[1].step, 1);
      expect(next.weeks[1].change!.note, RaceNote.onTrack);
      expect(next.weeks[1].change!.inRuns, isTrue);
      expect(same.weeks[1].step, 0);
      expect(same.weeks[1].change!.note, RaceNote.repeat);
    });

    test('si en el comienzo corre 7 km de una vez, deja las caminatas', () {
      final p = plan(goalIn(12), [const RunDay('2026-12-30', 7, 45)], at: '2027-01-04');
      expect(p.weeks[0].step, 0);
      expect(p.weeks[1].step, isNull);
      expect(p.weeks[1].change!.note, RaceNote.running);
      expect(runsOf(p.weeks[1]).every((s) => !s.runWalk), isTrue);
      expect(p.weeks[1].longKm, greaterThan(3));
    });

    test('al cambiar la meta a medio camino sigue desde donde iba', () {
      final p = plan(goal, past);
      final next = continueRace(goalIn(16, d: RaceDistance.half, start: '2027-01-25', days: 4), p);
      expect(next.baseKm, closeTo(p.weeks[4].level.km, 0.01));
      expect(next.baseLong, closeTo(p.weeks[4].level.long, 0.01));
      // De una pausa vuelve con lo que corre ahora.
      final paused = plan(goal.copyWith(pausedAt: () => '2027-01-12'), past);
      final back = continueRace(goalIn(16, start: '2027-03-01').copyWith(pausedAt: () => '2027-01-12'), paused);
      expect(back.pausedAt, isNull);
      expect(back.baseKm, isNull);
      expect(continueRace(goal, null), same(goal));
    });

    test('detenido, desde ese lunes solo queda la fuerza', () {
      final p = plan(goal.copyWith(pausedAt: () => '2027-01-13'), past);
      expect(p.template('2027-01-04')!.sessions.any((s) => s.race), isTrue);
      expect(p.template('2027-01-11')!.sessions.any((s) => s.race), isFalse);
      expect(p.template('2027-01-11')!.sessions, hasLength(3));
      // Fuera de sus semanas, la carrera no toca nada.
      expect(plan(goal, past).template('2026-12-21'), isNull);
      expect(plan(goal, past).template('2027-05-03'), isNull);
    });
  });

  group('Con la semana que la persona edita', () {
    const next = '2027-01-04';
    const ride = PlannedSession(id: 'bici', kind: SessionKind.cardio, weekday: 6, minutes: 60, rpe: 4, discipline: Discipline.cycling, intensity: CardioIntensity.easy);
    final weekly = WeeklyPlan(level: Level.intermediate, orientation: Orientation.balanced, why: const [], sessions: [...strength, ride], createdAt: '2026-11-02');
    final race = plan(goalIn(12), history(24, 8), lifts: [...weekly.strength]);
    PlanWeek week([Map<String, dynamic> saved = const {}, String monday = today]) => PlanWeek.of(weekly, monday, saved, template: race.template(monday));
    WeekSession long(PlanWeek w) => w.sessions.firstWhere((s) => s.id == RaceRun.long);

    test('las salidas de la carrera toman el lugar del cardio de siempre', () {
      expect(week().sessions.map((s) => s.id), isNot(contains('bici')));
      expect(week().sessions.where((s) => s.session.race), hasLength(3));
      expect(week().edited, isFalse);
      expect(PlanWeek.of(weekly, today, const {}).sessions.map((s) => s.id), contains('bici'), reason: 'sin carrera, la de siempre');
    });

    test('lo que movió conserva su día, con los kilómetros que toquen ahora', () {
      final saved = saveWeek(const {}, week(const {}, next).move(RaceRun.long, 6));
      final before = long(week(saved, next));
      expect(before.weekday, 6);
      // La semana anterior se perdió: el lunes la larga pide menos, y sigue en sábado.
      final less = plan(goalIn(12), history(24, 8), lifts: [...weekly.strength], at: next);
      final now = long(PlanWeek.of(weekly, next, saved, template: less.template(next)));
      expect(now.weekday, 6);
      expect(now.session.km, runOf(less.weekOf(next)!, RaceRun.long)!.km);
      expect(now.session.km, lessThan(before.session.km!));
    });

    test('empezar la carrera cambia el cardio de las semanas ya tocadas, no lo que movió de fuerza', () {
      final own = saveWeek(const {}, PlanWeek.of(weekly, next, const {}).move('Empuje', 2));
      final joined = joinRace(own, today);
      final w = week(joined, next);
      expect(w.byId('Empuje')!.weekday, 2);
      expect(w.sessions.where((s) => s.session.race), hasLength(3));
      expect(w.sessions.map((s) => s.id), isNot(contains('bici')));
      // Y al dejarla, vuelve la bicicleta y lo movido sigue movido.
      final left = PlanWeek.of(weekly, next, leaveRace(joined, weekly, today));
      expect(left.sessions.where((s) => s.session.race), isEmpty);
      expect(left.sessions.map((s) => s.id), contains('bici'));
      expect(left.byId('Empuje')!.weekday, 2);
    });

    test('las semanas que pasaron quedan con lo que pedía la carrera', () {
      final frozen = freezeWeeks(const {}, weekly, '2027-01-25', templates: race.template);
      final w = PlanWeek.of(weekly, next, frozen);
      expect([for (final s in w.sessions) if (s.session.race) s.id], [for (final s in race.weekOf(next)!.runs) s.id]);
      final breather = race.weeks.firstWhere((w) => w.phase == RacePhase.breather).monday;
      expect(PlanWeek.of(weekly, breather, frozen).light, isTrue);
      // Las de antes de la carrera, con el plan de siempre.
      expect(PlanWeek.of(weekly, '2026-12-21', frozen).sessions.map((s) => s.id), contains('bici'));
    });

    test('el ajuste de volumen no toca la carrera; una semana suave aceptada, sí', () {
      final run = runOf(race.weeks.first, RaceRun.long)!, hard = runOf(race.weeks.first, RaceRun.hard)!;
      expect(tunedSession(run, volume: 2).km, run.km);
      expect(tunedSession(hard, volume: -2).goal, same(hard.goal));
      expect(tunedSession(run, light: true).km, lessThan(run.km!));
      expect(tunedSession(hard, light: true).intensity, CardioIntensity.easy);
      // La carrera misma y el trote y caminata no cambian.
      final event = race.weeks.last.sessions.firstWhere((s) => s.id == RaceRun.event);
      expect(tunedSession(event, light: true).km, 10);
      final jog = runsOf(plan(goalIn(9, d: RaceDistance.k5), const []).weeks.first).first;
      expect(tunedSession(jog, light: true).goal, same(jog.goal));
    });

    test('al grabar, la meta es la de la sesión: kilómetros o bloques', () {
      final run = runOf(race.weeks.first, RaceRun.long)!, hard = runOf(race.weeks.first, RaceRun.hard)!;
      expect(outingGoal(hard), same(hard.goal));
      expect(outingGoal(run).meters, run.km! * 1000);
    });

    test('una salida cumple si llega a los kilómetros, y la carrera solo entera', () {
      CardioActivity out(String date, double km, {Discipline d = Discipline.running}) {
        final at = DateTime.parse(date).add(const Duration(hours: 8)).millisecondsSinceEpoch;
        return CardioActivity(id: '$date$km', discipline: d, title: '', startedAt: at, finishedAt: at + 1000, updatedAt: at, stats: CardioStats(distanceM: km * 1000, durationS: km * 360, movingS: km * 360));
      }

      SessionStatus status(String id, int week, List<CardioActivity> outings) {
        final w = race.weeks[week];
        final p = weekProgress(PlanWeek.of(weekly, w.monday, const {}, template: race.template(w.monday)), today: addDays(w.monday, 6), workouts: const [], cardio: outings);
        return p.statusOf(p.week.sessions.firstWhere((s) => s.id == id));
      }

      final sunday = addDays(today, 6);
      expect(status(RaceRun.long, 0, [out(sunday, 7.5)]), SessionStatus.done);
      expect(status(RaceRun.long, 0, [out(sunday, 3)]), isNot(SessionStatus.done));
      expect(status(RaceRun.long, 0, [out(sunday, 20, d: Discipline.cycling)]), isNot(SessionStatus.done));
      expect(status(RaceRun.event, 11, [out(race.goal.date, 9)]), isNot(SessionStatus.done));
      expect(status(RaceRun.event, 11, [out(race.goal.date, 10)]), SessionStatus.done);
    });
  });

  group('La meta guardada', () {
    test('va y vuelve entera', () {
      final g = RaceGoal(distance: RaceDistance.half, date: '2027-05-02', days: 4, start: today, name: 'Media de la costa', timeMin: 510, baseKm: 22, baseLong: 9, step: 3, fixed: const {RaceRun.long: 6}, pausedAt: '2027-02-01');
      final back = RaceGoal.fromMap(g.toMap())!;
      expect(back.toMap(), g.toMap());
      expect(back.weekday, 7);
      expect(back.raceMonday, '2027-04-26');
    });

    test('datos dañados o viejos no rompen nada', () {
      expect(RaceGoal.fromMap(const {}), isNull);
      expect(RaceGoal.fromMap(const {'distance': 'ultra', 'date': '2027-05-02'}), isNull);
      expect(RaceGoal.fromMap(const {'distance': 'k10', 'date': 'mañana', 'start': today}), isNull);
      final odd = RaceGoal.fromMap(const {'distance': 'marathon', 'date': '2027-05-02', 'start': today, 'days': 40, 'fixed': {'race-long': 9, 'race-hard': 'x'}, 'step': 99, 'baseKm': 'mucho'});
      if (odd != null) {
        expect(odd.days, inInclusiveRange(RaceDistance.marathon.minDays, maxRaceDays));
        expect(odd.fixed, isEmpty);
        expect(() => plan(odd, const []), returnsNormally);
      }
      expect(RaceResult.fromMap(const {'distance': 5}), isNull);
    });

    test('el plan parte hoy si es lunes; si no, el próximo, salvo que la carrera ya esté encima', () {
      expect(raceStart(today, '2027-03-07'), today);
      expect(raceStart('2026-12-31', '2027-03-07'), '2027-01-04');
      expect(raceStart('2026-12-31', '2027-01-03'), today);
    });

    test('un plan de un año se calcula al instante', () {
      final sw = Stopwatch()..start();
      for (var i = 0; i < 20; i++) {
        plan(goalIn(maxRaceWeeks, d: RaceDistance.marathon, days: 6), history(10, 5));
      }
      expect(sw.elapsedMilliseconds / 20, lessThan(120));
    });
  });

  group('Tiempo de llegada', () {
    EffortMark mark(int km, double minutes) => EffortMark(meters: km * 1000, seconds: (minutes * 60).round(), date: '2026-12-01', activityId: 'a');

    test('es un rango que contiene la marca de esa distancia', () {
      final r = finishRange(RaceDistance.k10, [mark(10, 52)])!;
      expect(r.lowS, lessThanOrEqualTo(52 * 60));
      expect(r.highS, greaterThan(r.lowS));
      expect((r.highS - r.lowS) / r.lowS, greaterThanOrEqualTo(0.029));
    });

    test('desde 5 km estima más lento por kilómetro en lo más largo', () {
      final marks = [mark(5, 25)];
      final half = finishRange(RaceDistance.half, marks)!, marathon = finishRange(RaceDistance.marathon, marks)!;
      expect(half.lowS / RaceDistance.half.km, greaterThan(25 * 60 / 5));
      expect(marathon.lowS / RaceDistance.marathon.km, greaterThan(half.lowS / RaceDistance.half.km));
      // 25:00 en 5 km: entre 1:53 y 2:01 en la media.
      expect(half.lowS / 60, inInclusiveRange(112, 118));
      expect(half.highS / 60, inInclusiveRange(115, 122));
    });

    test('sin marcas de 5 km o más no inventa', () {
      expect(finishRange(RaceDistance.k10, const []), isNull);
      expect(finishRange(RaceDistance.k10, [mark(3, 13)]), isNull);
    });
  });

  group('Comida y agua', () {
    RaceFood food(RaceDistance d, int minutes, {double? kg}) =>
        raceFood(d, minutes: minutes, plan: suggestFuelPlan(Discipline.running, PlannedDuration.forMinutes(minutes.toDouble())).plan, weightKg: kg);

    test('en gramos si se sabe el peso, y solo carga antes de lo largo', () {
      final f = food(RaceDistance.half, 125, kg: 70);
      expect(f.load, isTrue);
      expect(f.loadG, (700, 840));
      expect(f.waterMl, (350, 700));
      expect(f.fuel, RaceFuel.plan);
      expect(f.doses, isNotEmpty);
      expect(f.doses.every((m) => m > 0 && m < 125), isTrue);
      final short = food(RaceDistance.k5, 28, kg: 70);
      expect(short.load, isFalse);
      expect(short.fuel, RaceFuel.nothing);
      expect(short.doses, isEmpty);
      expect(food(RaceDistance.k10, 58).fuel, RaceFuel.sips);
    });

    test('sin peso no hay gramos, pero sí cuánto por kilo', () {
      final f = food(RaceDistance.marathon, 260);
      expect(f.loadG, isNull);
      expect(f.breakfastG, isNull);
      expect(f.waterMl, isNull);
      expect(f.proteinG, isNull);
      expect(f.breakfastGperKg, greaterThan(0));
    });
  });

  group('Textos', () {
    tearDown(() => useLanguage(AppLanguage.es));

    test('cada ajuste dice qué pasó, en los dos idiomas', () {
      for (final lang in AppLanguage.values) {
        useLanguage(lang);
        final seen = <String>{};
        for (final n in RaceNote.values) {
          final text = l10n.race.change(RaceChange(n, done: 12.4, asked: 23.8), RacePhase.build);
          expect(text, isNotEmpty);
          expect(seen.add(text), isTrue, reason: text);
        }
        expect(l10n.race.change(const RaceChange(RaceNote.repeat, done: 1, asked: 3, inRuns: true), RacePhase.start), contains('1'));
        for (final r in l10n.race.rules) {
          if (r.source != null) expect(Sources.label(r.source!), isNotEmpty);
        }
      }
      expect(const RaceTexts().rules.length, const RaceTextsEn().rules.length);
      expect([for (final r in const RaceTexts().rules) r.source], [for (final r in const RaceTextsEn().rules) r.source]);
    });

    test('la sesión dice los kilómetros o los bloques', () {
      final p = plan(goalIn(12), history(24, 8));
      expect(sessionSize(runOf(p.weeks.first, RaceRun.long)!), endsWith('km'));
      expect(sessionSize(runOf(p.weeks.first, RaceRun.hard)!), contains('×'));
      expect(weekStart(p.goal.date), p.goal.raceMonday);
      expect(runDays(const <CardioActivity>[]), isEmpty);
    });
  });
}
