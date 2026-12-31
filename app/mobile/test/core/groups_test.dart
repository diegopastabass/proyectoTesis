import 'dart:math';

import 'package:asistente_deportivo/core/activity/calendar.dart';
import 'package:asistente_deportivo/core/activity/reminders.dart';
import 'package:asistente_deportivo/core/cardio/activity.dart';
import 'package:asistente_deportivo/core/common/date.dart';
import 'package:asistente_deportivo/core/groups/group_challenge.dart';
import 'package:asistente_deportivo/core/strength/models.dart';
import 'package:asistente_deportivo/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lunes 4 al domingo 31 de enero.
GroupChallenge challenge({GroupMetric metric = GroupMetric.sessions, int target = 40, String from = '2027-01-04', String to = '2027-01-31', bool together = true}) =>
    GroupChallenge(code: 'ABCD2345', name: 'Enero en movimiento', metric: metric, target: target, from: from, to: to, owner: 'ana', together: together);

Workout lift(String date) => Workout(id: 'w$date', routineId: null, name: '', date: date, startedAt: 0, finishedAt: 1, exercises: const []);

CardioActivity outing(String date, double km) {
  final at = DateTime.parse(date).add(const Duration(hours: 8)).millisecondsSinceEpoch;
  return CardioActivity(id: 'c$date$km', discipline: Discipline.cycling, title: '', startedAt: at, finishedAt: at + 1000, updatedAt: at, stats: CardioStats(distanceM: km * 1000, durationS: 600, movingS: 600));
}

double value(GroupChallenge g, {String today = '2027-01-20', List<Workout> workouts = const [], List<CardioActivity> cardio = const [], List<LoggedDay> days = const [], bool? Function(String monday)? fullWeek}) =>
    groupValue(g, today: today, workouts: workouts, cardio: cardio, days: days, fullWeek: fullWeek ?? (_) => null);

void main() {
  tearDown(() => useLanguage(AppLanguage.es));

  group('la cifra de cada persona', () {
    test('sesiones: fuerza y cardio, solo dentro de las fechas', () {
      final workouts = [lift('2027-01-03'), lift('2027-01-04'), lift('2027-01-20'), lift('2027-02-01')];
      final cardio = [outing('2027-01-05', 5), outing('2027-01-31', 5)];
      expect(value(challenge(), workouts: workouts, cardio: cardio), 3, reason: 'hoy es 20: lo del 31 aún no cuenta');
      expect(value(challenge(), today: '2027-02-10', workouts: workouts, cardio: cardio), 4);
    });

    test('kilómetros, con un decimal', () {
      expect(value(challenge(metric: GroupMetric.km), cardio: [outing('2027-01-05', 5.26), outing('2027-01-06', 10.11), outing('2026-12-30', 50)]), 15.4);
    });

    test('días anotados: cuántos, no qué', () {
      LoggedDay day(String date, int entries) => LoggedDay(date: date, entries: entries, kcal: 500);
      expect(value(challenge(metric: GroupMetric.loggedDays), days: [day('2027-01-04', 3), day('2027-01-05', 0), day('2027-01-06', 1)]), 2);
    });

    test('semanas completas: el plan propio o, sin plan, tres días', () {
      final g = challenge(metric: GroupMetric.fullWeeks, target: 4);
      final workouts = [lift('2027-01-04'), lift('2027-01-06'), lift('2027-01-08'), lift('2027-01-11'), lift('2027-01-13')];
      expect(value(g, today: '2027-01-31', workouts: workouts), 1);
      // Con plan manda lo que el plan pedía.
      expect(value(g, today: '2027-01-31', workouts: workouts, fullWeek: (m) => m == '2027-01-11' ? true : (m == '2027-01-04' ? false : null)), 1);
      expect(value(g, today: '2027-01-31', workouts: workouts, fullWeek: (_) => true), 4);
      // Las semanas a medias dentro del reto no cuentan.
      expect(value(challenge(metric: GroupMetric.fullWeeks, from: '2027-01-06', to: '2027-01-19'), today: '2027-01-31', workouts: workouts, fullWeek: (_) => true), 1);
    });
  });

  group('el grupo', () {
    const ana = GroupMember(id: 'ana', name: 'Ana', value: 18), beto = GroupMember(id: 'beto', name: 'beto', value: 12), cami = GroupMember(id: 'cami', name: 'Cami', value: 5);

    test('entre todos se suma; cumplir es llegar juntos', () {
      final p = GroupProgress(challenge(), const [ana, beto, cami]);
      expect((p.total, p.share, p.done), (35, 35 / 40, false));
      expect(GroupProgress(challenge(target: 35), const [ana, beto, cami]).done, isTrue);
      expect(GroupProgress(challenge(target: 35), const [ana, beto, cami]).share, 1);
    });

    test('por persona, cumple cuando llegan todas', () {
      final g = challenge(target: 12, together: false);
      final p = GroupProgress(g, const [ana, beto, cami]);
      expect((p.reached, p.done), (2, false));
      expect(p.share, closeTo((1 + 1 + 5 / 12) / 3, 1e-9));
      expect(GroupProgress(g, const [ana, beto]).done, isTrue);
      expect(GroupProgress(g, const []).done, isFalse);
    });

    test('el orden no es un ranking: primero yo, después por nombre', () {
      final p = GroupProgress(challenge(), const [ana, beto, cami]);
      expect(p.ordered('cami').map((m) => m.id), ['cami', 'ana', 'beto']);
      expect(p.ordered('nadie').map((m) => m.id), ['ana', 'beto', 'cami']);
    });

    test('fechas: antes, durante, el último día y después', () {
      final g = challenge();
      expect((g.started('2027-01-03'), g.open('2027-01-03')), (false, false));
      expect((g.days, g.daysLeft('2027-01-31'), g.daysLeft('2027-02-01')), (28, 1, 0));
      expect((g.ended('2027-01-31'), g.ended('2027-02-01')), (false, true));
      // Lo que se anota tarde todavía cuenta dos días.
      expect((g.open('2027-02-02'), g.open('2027-02-03')), (true, false));
    });
  });

  group('el código', () {
    test('son ocho, sin letras que se confunden, y no se repiten', () {
      final codes = {for (var i = 0; i < 2000; i++) newCode()};
      expect(codes, hasLength(2000));
      for (final c in codes) {
        expect(c, matches(r'^[A-HJKMNP-Z2-9]{8}$'), reason: 'el mismo filtro que las reglas de la base');
        expect(parseCode(formatCode(c)), c);
      }
      expect(newCode(Random(1)), newCode(Random(1)));
    });

    test('se entiende con o sin guion, en minúsculas o dentro de la invitación', () {
      for (final text in ['ABCD2345', 'abcd-2345', ' ABCD 2345 ', 'abcd–2345']) {
        expect(parseCode(text), 'ABCD2345', reason: text);
      }
      for (final lang in AppLanguage.values) {
        useLanguage(lang);
        expect(parseCode(l10n.groups.invitation('Reto GYMS-2234', '40 sesiones', 'ABCD-2345', where: 'Logros')), 'ABCD2345');
      }
      for (final text in ['', 'ABCD234', 'ABCD-23456', 'ABCD-1O0I', 'hola qué tal']) {
        expect(parseCode(text), isNull, reason: text);
      }
    });
  });

  group('lo que se guarda', () {
    test('del grupo solo salen un nombre y una cifra', () {
      expect(const GroupMember(id: 'ana', name: 'Ana', value: 3).toMap().keys, ['name', 'value']);
      expect(challenge().toMap().keys.toSet(), {'name', 'metric', 'target', 'from', 'to', 'owner', 'together'});
    });

    test('va y vuelve; lo dañado no rompe nada', () {
      final g = challenge(together: false);
      expect(GroupChallenge.fromMap(g.code, g.toMap())!.toMap(), g.toMap());
      for (final change in <Map<String, dynamic>>[
        {'metric': 'weight'},
        {'target': 0},
        {'target': 'mucho'},
        {'from': 'ayer'},
        {'to': '2026-01-01'},
        {'owner': null},
        {'name': 7},
      ]) {
        expect(GroupChallenge.fromMap('ABCD2345', {...g.toMap(), ...change}), isNull, reason: '$change');
      }
      expect(GroupChallenge.fromMap('ABCD2345', null), isNull);
      final odd = GroupMember.fromMap('x', const {'value': -4});
      expect((odd.name, odd.value), ('?', 0));
      expect(GroupMember.fromMap('x', const {'name': 'Ana', 'value': double.nan}).value, 0);
      expect(JoinedGroup.fromMap(const {'code': 'corto'}), isNull);
      const j = JoinedGroup(code: 'ABCD2345', joinedAt: '2027-01-04', muted: true);
      expect(JoinedGroup.fromMap(j.toMap())!.toMap(), j.toMap());
    });

    test('los nombres se limpian y se cortan sin partir un emoji', () {
      expect(cleanName('  Ana   María ', 24), 'Ana María');
      expect(cleanName('🦦' * 30, 24), '🦦' * 24);
      expect(cleanName('   ', 24), '');
    });
  });

  test('avisa la tarde antes de que termine, y se puede apagar', () {
    final now = DateTime(2027, 1, 28, 9);
    final c = ReminderContext(now: now, groupEnds: const [(date: '2027-01-30', code: 'ABCD2345', name: 'Enero en movimiento')]);
    final r = planReminders(const ReminderSettings(), c).where((r) => r.kind == ReminderKind.group).single;
    expect((toDateKey(r.at), r.at.hour, r.route), ('2027-01-30', 18, '/retos/ABCD2345'));
    expect(r.title, 'Mañana termina «Enero en movimiento»');
    expect(planReminders(const ReminderSettings(groups: false), c), isEmpty);
    expect(ReminderSettings.fromJson(const {}).groups, isTrue);
    expect(ReminderSettings.fromJson(const ReminderSettings(groups: false).toJson()).groups, isFalse);
  });

  test('los textos no hablan de puestos, de ganar ni de peso como meta, en los dos idiomas', () {
    for (final lang in AppLanguage.values) {
      useLanguage(lang);
      final all = [
        for (final m in GroupMetric.values) ...[l10n.groups.metric(m), l10n.groups.metricHint(m), l10n.groups.goal(m, 1, together: true), l10n.groups.goal(m, 12, together: false)],
        l10n.groups.reached(1, 4),
        l10n.groups.reached(2, 4),
        l10n.groups.intro,
        l10n.groups.eachHint,
        l10n.groups.nobody,
      ].join(' ').toLowerCase();
      expect(all, isNot(matches(RegExp(r'ranking|puesto|gan[aó]|perd|último|winner|losing|\bbeat\b|behind'))));
    }
    expect(challenge(target: 1, together: false).goalText, '1 workout per person');
    useLanguage(AppLanguage.es);
    expect(challenge().goalText, '40 sesiones entre todo el grupo');
  });
}
