import 'dart:convert';
import 'dart:math' as math;

import 'package:asistente_deportivo/core/cardio/activity.dart';
import 'package:asistente_deportivo/core/cardio/coach.dart';
import 'package:asistente_deportivo/core/cardio/efforts.dart';
import 'package:asistente_deportivo/core/cardio/gear.dart';
import 'package:asistente_deportivo/core/cardio/motion.dart';
import 'package:asistente_deportivo/core/cardio/route_color.dart';
import 'package:asistente_deportivo/core/cardio/route_plan.dart';
import 'package:asistente_deportivo/core/cardio/track.dart';
import 'package:asistente_deportivo/core/cardio/trends.dart';
import 'package:asistente_deportivo/core/strength/records.dart';
import 'package:asistente_deportivo/core/training/load.dart';
import 'package:asistente_deportivo/core/training/recovery.dart';
import 'package:asistente_deportivo/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

const _t0 = 1767085200000;

/// Punto a `m` metros al norte del origen, `s` segundos después del inicio.
TrackPoint _p(double m, num s, {double? speed, double? alt, double accuracy = 5}) =>
    TrackPoint(lat: -33.45 + m / 111195, lng: -70.66, t: _t0 + (s * 1000).round(), speed: speed, alt: alt, accuracy: accuracy);

/// Ruta recta con tramos de (metros, m/s), un punto por segundo.
List<TrackPoint> _line(List<(double meters, double speed)> parts, {double from = 0, double at = 0}) {
  final out = [_p(from, at)];
  var m = from;
  var t = at;
  for (final (meters, speed) in parts) {
    final end = m + meters;
    while (m < end - 1e-6) {
      final step = math.min(speed, end - m);
      m += step;
      t += step / speed;
      out.add(_p(m, t, speed: speed));
    }
  }
  return out;
}

Recording _rec([Discipline d = Discipline.running]) => Recording(id: 'r', discipline: d, startedAt: _t0);

int _at(num s) => _t0 + (s * 1000).round();

CardioActivity _run(String id, int daysAgo, {double km = 5, Map<int, int>? efforts, Discipline d = Discipline.running, double gain = 0, String? gear, String today = '2026-12-30'}) {
  final start = DateTime.parse('${today}T08:00:00').subtract(Duration(days: daysAgo)).millisecondsSinceEpoch;
  return CardioActivity(
    id: id,
    discipline: d,
    title: id,
    startedAt: start,
    finishedAt: start + 1800000,
    stats: CardioStats(distanceM: km * 1000, durationS: 1800, movingS: 1800, gainM: gain),
    updatedAt: start,
    efforts: efforts,
    gearId: gear,
  );
}

void main() {
  group('pausa automática', () {
    test('se detiene tras 8 s quieto y vuelve al moverse', () {
      final d = MotionDetector(Discipline.running);
      for (final p in _line([(30, 3)])) {
        d.add(p);
      }
      expect(d.stoppedAt(_at(10)), isNull);
      for (var s = 11; s <= 25; s++) {
        d.add(_p(30, s, speed: 0));
      }
      expect(d.stoppedAt(_at(17)), isNull, reason: 'todavía puede ser un semáforo corto');
      expect(d.stoppedAt(_at(18)), _at(10), reason: 'cuenta desde que se detuvo');
      expect(d.movedAt, isNull);
      d.add(_p(33, 26, speed: 3));
      expect(d.movedAt, isNull, reason: 'un solo punto puede ser un salto del GPS');
      d.add(_p(36, 27, speed: 3));
      expect(d.movedAt, _at(25));
      expect(d.stoppedAt(_at(60)), isNull);
    });

    test('quedarse sin señal en un túnel no es detenerse', () {
      final d = MotionDetector(Discipline.cycling);
      for (final p in _line([(80, 8)])) {
        d.add(p);
      }
      expect(d.stoppedAt(_at(300)), isNull);
    });

    test('si lo último que se supo es que estaba quieta, se pausa aunque el GPS calle', () {
      final d = MotionDetector(Discipline.running);
      for (final p in [..._line([(30, 3)]), _p(30, 11, speed: 0)]) {
        d.add(p);
      }
      expect(d.stoppedAt(_at(20)), _at(10));
    });

    test('caminar lento por el cerro no cuenta como detenido', () {
      final d = MotionDetector(Discipline.trekking);
      for (final p in _line([(60, 0.5)])) {
        d.add(p);
      }
      expect(d.stoppedAt(_at(120)), isNull);
    });

    test('la pausa se pone hacia atrás y no cuenta el tiempo detenido', () {
      final r = _rec();
      _line([(30, 3)]).forEach(r.add);
      r.pause(_at(10), auto: true);
      expect(r.autoPaused, isTrue);
      expect(r.activeMs(_at(100)), 10000);
      r.resume(_at(40));
      expect(r.autoPaused, isFalse);
      expect(r.activeMs(_at(50)), 20000);
    });

    test('pausar a mano una pausa automática la vuelve manual', () {
      final r = _rec()..pause(_at(10), auto: true);
      r.pause(_at(30));
      expect(r.autoPaused, isFalse);
      expect(r.pausedAt, _at(10));
    });
  });

  group('vueltas e intervalos', () {
    test('cada marca cierra una vuelta y al final queda la última', () {
      final r = _rec();
      for (final p in _line([(300, 3)])) {
        r.add(p);
      }
      final first = r.mark(_at(100));
      expect(first.distanceM, closeTo(300, 1));
      expect(first.seconds, 100);
      for (final p in _line([(200, 4)], from: 300, at: 100).skip(1)) {
        r.add(p);
      }
      final laps = r.laps(_at(150));
      expect([for (final l in laps) l.seconds], [100, 50]);
      expect(laps.last.distanceM, closeTo(200, 1));
      expect([for (final l in laps) l.kind], [LapKind.manual, LapKind.manual]);
    });

    test('sin marcas no hay vueltas', () => expect(_rec().laps(_at(100)), isEmpty));

    test('los pasos van en orden y no hay descanso después del último esfuerzo', () {
      const p = RoutePlan.intervals(reps: 2, work: StepTarget.meters(400), rest: StepTarget.seconds(90), warmup: StepTarget.seconds(600), cooldown: StepTarget.seconds(300));
      expect([for (final s in p.steps) (s.kind, s.rep)],
          [(LapKind.warmup, 0), (LapKind.work, 1), (LapKind.rest, 1), (LapKind.work, 2), (LapKind.cooldown, 0)]);
    });

    test('un paso por tiempo termina a su hora aunque se note tarde', () {
      final r = _rec()..plan = const RoutePlan.intervals(reps: 2, work: StepTarget.seconds(60), rest: StepTarget.seconds(30));
      expect(advancePlan(r, _at(59)), isEmpty);
      final news = advancePlan(r, _at(65));
      expect(news.single, isA<StepNews>());
      expect((news.single as StepNews).step.kind, LapKind.rest);
      expect(r.stepLeft(_at(65)), 25, reason: 'el descanso empezó a los 60 s, no a los 65');
      // La app estuvo cerrada: pasaron los dos pasos que quedaban.
      expect([for (final n in advancePlan(r, _at(200))) n.runtimeType], [StepNews, PlanDoneNews]);
      expect(r.step, isNull);
      expect([for (final m in r.marks) m.activeS], [60, 90, 150]);
    });

    test('un paso por distancia espera los metros', () {
      final r = _rec()..plan = const RoutePlan.intervals(reps: 1, work: StepTarget.meters(200), cooldown: StepTarget.seconds(60));
      _line([(150, 3)]).forEach(r.add);
      expect(advancePlan(r, _at(50)), isEmpty);
      expect(r.stepLeft(_at(50)), closeTo(50, 1));
      _line([(60, 3)], from: 150, at: 50).skip(1).forEach(r.add);
      expect((advancePlan(r, _at(70)).single as StepNews).step.kind, LapKind.cooldown);
      expect(r.marks.single.distanceM, 200);
    });

    test('en pausa no avanza nada', () {
      final r = _rec()..plan = const RoutePlan.time(60);
      r.pause(_at(30));
      expect(advancePlan(r, _at(500)), isEmpty);
    });

    test('la meta se avisa una sola vez, también al reabrir la app', () {
      final r = _rec()..plan = const RoutePlan.distance(100);
      _line([(120, 3)]).forEach(r.add);
      expect(advancePlan(r, _at(40)).single, isA<GoalNews>());
      expect(advancePlan(r, _at(41)), isEmpty);
      final back = Recording.fromJson(jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>);
      expect(back.goalDone, isTrue);
      expect(advancePlan(back, _at(42)), isEmpty);
    });

    test('la grabación guardada conserva plan, vueltas y pausa automática', () {
      final r = _rec()..plan = const RoutePlan.intervals(reps: 3, work: StepTarget.meters(400), rest: StepTarget.seconds(90));
      _line([(420, 3)]).forEach(r.add);
      advancePlan(r, _at(140));
      r.pause(_at(150), auto: true);
      final back = Recording.fromJson(jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>);
      expect(back.plan, r.plan);
      expect(back.marks.single.distanceM, 400);
      expect(back.step?.kind, LapKind.rest);
      expect(back.autoPaused, isTrue);
    });

    test('una meta que no se entiende se ignora', () {
      expect(RoutePlan.tryParse(null), isNull);
      expect(RoutePlan.tryParse({'k': 'otra', 'v': 3}), isNull);
      expect(RoutePlan.tryParse({'k': 'intervals', 'v': 3}), isNull);
      for (final p in [const RoutePlan.distance(5000), const RoutePlan.time(1800), const RoutePlan.pace(330), const RoutePlan.pace(128.57), ...intervalPresets(Discipline.running), ...intervalPresets(Discipline.cycling)]) {
        expect(RoutePlan.tryParse(jsonDecode(jsonEncode(p.toMap()))), p);
      }
    });
  });

  group('voz', () {
    tearDown(() => useLanguage(AppLanguage.es));

    test('habla al cruzar cada kilómetro y no repite los anteriores', () {
      final clock = SummaryClock();
      const prefs = VoicePrefs(enabled: true);
      final r = _rec();
      _line([(900, 3)]).forEach(r.add);
      expect(clock.due(prefs, r, _at(300)), isFalse);
      _line([(150, 3)], from: 900, at: 300).skip(1).forEach(r.add);
      expect(clock.due(prefs, r, _at(350)), isTrue);
      expect(clock.due(prefs, r, _at(351)), isFalse);
      // La app se cerró y se volvió a abrir en el kilómetro 1: no lo dice otra vez.
      expect(SummaryClock().due(prefs, r, _at(352)), isFalse);
    });

    test('también cada ciertos minutos', () {
      final clock = SummaryClock();
      const prefs = VoicePrefs(enabled: true, everyM: null, everyMin: 5);
      final r = _rec();
      expect(clock.due(prefs, r, _at(299)), isFalse);
      expect(clock.due(prefs, r, _at(300)), isTrue);
    });

    test('dice distancia, tiempo, último kilómetro, ritmo y lo que falta', () {
      final r = _rec()..plan = const RoutePlan.distance(5000);
      _line([(1000, 3), (1005, 4)]).forEach(r.add);
      final said = spokenSummary(r, _at(585));
      expect(said, '2 kilómetros. Tiempo, 9 minutos 45 segundos. Último kilómetro, 4 minutos 10 segundos. Ritmo medio, 4 minutos 52 segundos por kilómetro. Te quedan 3 kilómetros.');
      useLanguage(AppLanguage.en);
      expect(spokenSummary(r, _at(585)), startsWith('2 kilometers. Time, 9 minutes 45 seconds.'));
    });

    test('en bici dice la velocidad', () {
      final r = _rec(Discipline.cycling);
      _line([(1000, 8)]).forEach(r.add);
      expect(spokenSummary(r, _at(125)), '1 kilómetro. Tiempo, 2 minutos 5 segundos. Velocidad media, 28,8 kilómetros por hora.');
    });

    test('con un ritmo de meta dice cuánto se aleja', () {
      final r = _rec()..plan = const RoutePlan.pace(300);
      _line([(600, 3)]).forEach(r.add);
      expect(paceGap(r, _at(200)), 33);
      expect(spokenSummary(r, _at(200)), endsWith('Vas 33 segundos por kilómetro más lento.'));
    });

    test('en bici la meta es una velocidad', () {
      final r = _rec(Discipline.cycling)..plan = const RoutePlan.pace(3600 / 30);
      _line([(1600, 8)]).forEach(r.add);
      expect(paceGap(r, _at(200)), closeTo(1.2, 0.01));
      expect(spokenSummary(r, _at(200)), endsWith('Vas 1,2 kilómetros por hora más lento.'));
      expect(l10n.route.paceGap(0.3, speed: true), 'Vas a la velocidad de tu meta');
    });

    test('los pasos se anuncian completos', () {
      const plan = RoutePlan.intervals(reps: 6, work: StepTarget.meters(400), rest: StepTarget.seconds(90), warmup: StepTarget.seconds(600));
      final r = _rec();
      expect(spokenNews(StepNews(plan.steps[0], 6), r, _at(1)), 'Calentamiento: 10 minutos.');
      expect(spokenNews(StepNews(plan.steps[1], 6), r, _at(1)), 'Esfuerzo 1 de 6: 400 metros.');
      expect(spokenNews(StepNews(plan.steps[2], 6), r, _at(1)), 'Descanso: 1 minuto 30 segundos.');
      expect(spokenNews(const GoalNews(RoutePlan.distance(5000)), r, _at(1)), 'Meta cumplida: 5 kilómetros.');
    });

    test('las metas se leen cortas', () {
      expect(const RoutePlan.distance(5000).summary(Discipline.running), '5 km');
      expect(const RoutePlan.time(5400).summary(Discipline.running), '1 h 30 min');
      expect(const RoutePlan.pace(330).summary(Discipline.running), '5:30 /km');
      expect(const RoutePlan.pace(3600 / 28).summary(Discipline.cycling), '28 km/h');
      expect(intervalPresets(Discipline.running).first.summary(Discipline.running), '6 × 400 m');
      expect(l10n.route.planDetail(intervalPresets(Discipline.running).first, Discipline.running), 'calentar 10 min · 6 × 400 m · descanso 90 s · calma 5 min');
    });
  });

  group('mejores marcas', () {
    test('a velocidad pareja da el tiempo exacto', () {
      final t = CardioTrack([_line([(5200, 4)])]);
      expect(bestEffort(t, 1000), 250);
      expect(bestEffort(t, 5000), 1250);
      expect(bestEffort(t, 10000), isNull);
    });

    test('encuentra el kilómetro más rápido en medio de la ruta', () {
      final t = CardioTrack([_line([(1500, 3), (1000, 5), (1500, 3)])]);
      expect(bestEffort(t, 1000), 200);
    });

    test('una pausa cuenta: no se puede mejorar una marca deteniendo la grabación', () {
      final t = CardioTrack([
        _line([(500, 4)]),
        _line([(500, 4)], from: 500, at: 125 + 60),
      ]);
      expect(bestEffort(t, 1000), 250 + 60);
    });

    test('un salto del GPS no deja una marca imposible', () {
      final seg = _line([(1200, 3)]);
      final t = CardioTrack([
        [...seg.take(100), for (final p in seg.skip(100)) TrackPoint(lat: p.lat + 900 / 111195, lng: p.lng, t: p.t)],
      ]);
      expect(bestEfforts(Discipline.running, t)[1000], greaterThan((1000 / 7.6).floor()));
    });

    test('se guardan con la actividad y se leen igual', () {
      final r = _rec();
      _line([(1100, 4)]).forEach(r.add);
      final done = finishRecording(r, now: _at(275));
      expect(done.activity.efforts, {1000: 250});
      final back = CardioActivity.fromMap('r', jsonDecode(jsonEncode(done.activity.toMap())) as Map<String, dynamic>);
      expect(back.efforts, {1000: 250});
    });

    test('la mejor de cada distancia y las que se mejoraron', () {
      final list = [
        _run('a', 30, efforts: {1000: 300, 5000: 1600}),
        _run('b', 10, efforts: {1000: 290, 5000: 1650}),
        _run('bici', 5, d: Discipline.cycling, efforts: {10000: 1200}),
      ];
      final marks = effortRecords(Discipline.running, list);
      expect([for (final m in marks) (m.meters, m.seconds, m.activityId)], [(1000, 290, 'b'), (5000, 1600, 'a')]);
      expect(brokenEfforts(list[1], list), [(meters: 1000, seconds: 290, before: 300)]);
      expect(brokenEfforts(list[0], list), hasLength(2), reason: 'la primera vez también es la mejor');
    });

    test('las actividades antiguas, sin este dato, se leen igual', () {
      final old = CardioActivity.fromMap('x', {'discipline': 'running', 'title': 'Antigua', 'startedAt': _t0, 'finishedAt': _t0 + 1, 'updatedAt': 5, 'stats': <String, dynamic>{}});
      expect(old.efforts, isNull);
      expect(old.laps, isEmpty);
      expect(old.manual, isFalse);
      expect(old.toMap().containsKey('efforts'), isFalse);
    });
  });

  group('a mano', () {
    CardioActivity manual({Discipline d = Discipline.other, OtherSport? sport = OtherSport.swimming, int seconds = 2400, double km = 0, int rpe = 6}) =>
        manualActivity(id: 'm', discipline: d, sport: sport, startedAt: _t0, seconds: seconds, km: km, rpe: rpe, now: _t0 + 9999999);

    test('suma a la carga con el esfuerzo que se indicó', () {
      expect(cardioSessionLoad(manual()).load, 240);
      expect(cardioSessionLoad(manual()).estimated, isFalse);
    });

    test('el gasto sale del deporte y del esfuerzo', () {
      expect(activityMet(manual(rpe: 3)), 5.8);
      expect(activityMet(manual(rpe: 6)), closeTo(7.8, 1e-9));
      expect(activityMet(manual(rpe: 9)), 9.8);
      expect(activityKcal(manual(rpe: 3), 70), (5.8 * 70 * 2400 / 3600).round());
      expect(activityNetKcal(manual(rpe: 3), 70), (4.8 * 70 * 2400 / 3600).round());
      expect(activityKcal(manual(), null), isNull);
    });

    test('running con distancia usa la velocidad, igual que con GPS', () {
      final a = manual(d: Discipline.running, sport: null, seconds: 1800, km: 5);
      expect(activityMet(a), metFor(Discipline.running, 10));
      expect(a.sportLabel, 'Running');
    });

    test('una carrera de 10 km sin el teléfono también vale como marca', () {
      expect(manual(d: Discipline.running, sport: null, seconds: 3000, km: 10).efforts, {10000: 3000});
      expect(manual(d: Discipline.running, sport: null, seconds: 3000, km: 9).efforts, isEmpty);
      expect(manual(km: 1).efforts, isEmpty);
    });

    test('se guarda y se lee completa', () {
      final a = manual();
      final back = CardioActivity.fromMap('m', jsonDecode(jsonEncode(a.toMap())) as Map<String, dynamic>);
      expect((back.manual, back.sport, back.discipline, back.title, back.rpe), (true, OtherSport.swimming, Discipline.other, 'Natación', 6));
    });

    test('nadar cansa la espalda y los hombros, no las piernas', () {
      final now = DateTime.fromMillisecondsSinceEpoch(_t0 + 3 * 3600000);
      final r = muscleRecovery(workouts: const [], activities: [manual()], exercise: (_) => null, now: now);
      expect(r.keys, containsAll(['lats', 'shoulders']));
      expect(r.containsKey('quadriceps'), isFalse);
    });

    test('de un deporte sin nombre no se supone qué músculos trabajó', () {
      final now = DateTime.fromMillisecondsSinceEpoch(_t0 + 3 * 3600000);
      expect(muscleRecovery(workouts: const [], activities: [manual(sport: OtherSport.another)], exercise: (_) => null, now: now), isEmpty);
    });
  });

  group('tendencias', () {
    const today = '2026-12-30';

    test('doce semanas con sus vacíos y la actual al final', () {
      final weeks = cardioTrend([_run('a', 0, km: 5), _run('b', 1, km: 3), _run('c', 14, km: 10), _run('viejo', 400)], today: today);
      expect(weeks, hasLength(12));
      expect(weeks.last.start, '2026-12-28');
      expect((weeks.last.count, weeks.last.meters), (2, 8000));
      expect(weeks[9].meters, 10000);
      expect(weeks[10].count, 0);
    });

    test('por mes y por disciplina', () {
      final months = cardioTrend([_run('a', 0), _run('b', 35, d: Discipline.cycling, km: 30)], today: today, monthly: true, discipline: Discipline.cycling);
      expect(months.last.start, '2026-12-01');
      expect(months.last.count, 0);
      expect(months[10].start, '2026-11-01');
      expect(TrendMetric.distance.of(months[10]), 30);
      expect(months.first.start, '2026-01-01');
    });

    test('compara cuatro semanas completas con las cuatro anteriores', () {
      final list = [for (var w = 1; w <= 4; w++) _run('n$w', 7 * w, km: 12), for (var w = 5; w <= 8; w++) _run('a$w', 7 * w, km: 10)];
      expect(trendChange(cardioTrend(list, today: today), TrendMetric.distance), 20);
      expect(trendChange(cardioTrend(const [], today: today), TrendMetric.distance), isNull);
      expect(l10n.route.trendChange(20), contains('20 % más'));
      expect(l10n.route.trendChange(-20), contains('20 % menos'));
      expect(l10n.route.trendChange(3), contains('parejas'));
    });
  });

  group('equipo', () {
    const shoes = Gear(id: 'z', name: 'Azules', discipline: Discipline.running, startKm: 100, limitKm: 110);

    test('suma los kilómetros de cada salida a los que ya tenía', () {
      final km = gearKm(shoes, [_run('a', 1, gear: 'z'), _run('b', 2, gear: 'z', km: 6), _run('c', 3, gear: 'otras')]);
      expect(km, 111);
      expect(gearWorn(shoes, km), isTrue);
      expect(gearWorn(shoes.copyWith(retired: true), km), isFalse);
      expect(gearWorn(shoes.copyWith(clearLimit: true), km), isFalse);
    });

    test('propone la de siempre o la única que hay', () {
      const bike = Gear(id: 'b', name: 'Ruta', discipline: Discipline.cycling);
      const other = Gear(id: 'z2', name: 'Rojas', discipline: Discipline.running);
      var list = const GearList().put(shoes).put(bike);
      expect(list.suggested(Discipline.running)?.id, 'z');
      expect(list.suggested(Discipline.trekking), isNull);
      list = list.put(other);
      expect(list.suggested(Discipline.running), isNull, reason: 'hay dos: que elija la persona');
      list = list.setUsual(Discipline.running, 'z2');
      expect(list.suggested(Discipline.running)?.id, 'z2');
      final back = GearList.fromMap(jsonDecode(jsonEncode(list.toMap())) as Map<String, dynamic>);
      expect(back.suggested(Discipline.running)?.name, 'Rojas');
      expect(back.byId('z')?.limitKm, 110);
      expect(back.remove('z2').suggested(Discipline.running)?.id, 'z');
      expect(back.put(other.copyWith(retired: true)).suggested(Discipline.running)?.id, 'z');
    });
  });

  group('ruta en color y fotos', () {
    test('lo rápido queda en el nivel más alto y la línea no tiene huecos', () {
      final route = colorRoute(CardioTrack([_line([(600, 2), (600, 5)])]), RouteMetric.pace)!;
      expect(route.runs.first.level, 0);
      expect(route.runs.last.level, colorLevels - 1);
      for (var i = 1; i < route.runs.length; i++) {
        expect(route.runs[i].points.first, route.runs[i - 1].points.last);
      }
      expect(route.low, closeTo(2, 0.1));
      expect(route.high, closeTo(5, 0.1));
    });

    test('una ruta pareja no se colorea', () {
      expect(colorRoute(CardioTrack([_line([(1000, 3)])]), RouteMetric.pace), isNull);
      expect(colorRoute(CardioTrack([_line([(1000, 3)])]), RouteMetric.altitude), isNull, reason: 'sin altura');
    });

    test('por altura', () {
      final climb = [for (var i = 0; i < 60; i++) _p(i * 5.0, i * 2, alt: 500.0 + i)];
      final route = colorRoute(CardioTrack([climb]), RouteMetric.altitude)!;
      expect(route.runs.first.level, 0);
      expect(route.runs.last.level, colorLevels - 1);
    });

    test('ubica una foto por su hora y por la parte de la ruta', () {
      final t = CardioTrack([_line([(500, 5)]), _line([(500, 5)], from: 500, at: 200)]);
      expect(positionAt(t, _at(50))!.lat, closeTo(_p(250, 0).lat, 1e-6));
      expect(positionAt(t, _at(150))!.lat, closeTo(_p(500, 0).lat, 1e-6), reason: 'en la pausa sigue en el mismo lugar');
      expect(positionAt(t, _at(9999))!.lat, closeTo(_p(1000, 0).lat, 1e-6));
      expect(positionAt(const CardioTrack([]), 0), isNull);
      expect(timeAtShare(t, 0.25), _at(50));
      expect(timeAtShare(t, 1), _at(300));
      expect(timeAtShare(t, 0), _at(0));
    });
  });

  test('los parciales se pueden cortar cada 500 m o cada 5 km', () {
    final t = CardioTrack([_line([(1750, 5)])]);
    expect([for (final s in splitsOf(t, every: 500)) s.distanceM.round()], [500, 500, 500, 250]);
    expect(splitsOf(t, every: 500).first.paceSPerKm, closeTo(200, 1));
    expect(splitsOf(t, every: 5000).single.distanceM, closeTo(1750, 1));
    expect([for (final s in splitsOf(t)) s.distanceM.round()], [1000, 750]);
  });

  test('las marcas de cardio no mezclan los deportes sin ruta', () {
    final list = [_run('a', 1), manualActivity(id: 'm', discipline: Discipline.other, sport: OtherSport.swimming, startedAt: _t0, seconds: 9000, rpe: 5, now: _t0)];
    expect([for (final r in cardioRecords(list)) r.discipline], [Discipline.running]);
  });
}
