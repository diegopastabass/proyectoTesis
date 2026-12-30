// Registro experto (etapa 4): cómo se anota cada ejercicio, gimnasios, ajuste de la serie que
// sigue, reemplazos, vista previa, correcciones del historial y archivos de otras apps.

import 'dart:convert';
import 'dart:io';

import 'package:asistente_deportivo/core/awards/ranks.dart';
import 'package:asistente_deportivo/core/common/date.dart';
import 'package:asistente_deportivo/core/common/units.dart';
import 'package:asistente_deportivo/core/strength/alternatives.dart';
import 'package:asistente_deportivo/core/strength/catalog.dart';
import 'package:asistente_deportivo/core/strength/export_csv.dart';
import 'package:asistente_deportivo/core/strength/gyms.dart';
import 'package:asistente_deportivo/core/strength/history.dart';
import 'package:asistente_deportivo/core/strength/import_csv.dart';
import 'package:asistente_deportivo/core/strength/insights.dart';
import 'package:asistente_deportivo/core/strength/log_mode.dart';
import 'package:asistente_deportivo/core/strength/models.dart';
import 'package:asistente_deportivo/core/strength/preview.dart';
import 'package:asistente_deportivo/core/strength/records.dart';
import 'package:asistente_deportivo/core/strength/session.dart';
import 'package:asistente_deportivo/core/strength/session_tools.dart';
import 'package:asistente_deportivo/core/strength/stats.dart';
import 'package:asistente_deportivo/core/strength/weights.dart';
import 'package:flutter_test/flutter_test.dart';

const bench = 'Barbell_Bench_Press_-_Medium_Grip';
const dumbbells = 'Dumbbell_Bench_Press';

Map<String, dynamic> _asset(String name) => jsonDecode(File('assets/data/$name.json').readAsStringSync()) as Map<String, dynamic>;

final all = buildExercises((_asset('exercises')['exercises'] as List).cast<Map<String, dynamic>>(), _asset('exercises_es'), restEs: _asset('exercises_es_rest'));
final byId = {for (final e in all) e.id: e};
final index = ExerciseIndex(all);

int at(String date, [int hour = 18]) => fromDateKey(date).add(Duration(hours: hour)).millisecondsSinceEpoch;

Workout session(String id, String date, List<WorkoutExercise> exercises, {String? routineId, int minutes = 60, String name = 'Sesión', String note = ''}) =>
    Workout(id: id, routineId: routineId, name: name, date: date, startedAt: at(date), finishedAt: at(date) + minutes * 60000, exercises: exercises, note: note);

WorkoutExercise done(String id, List<StrengthSet> sets, {LogMode mode = LogMode.weight, double? bodyKg, bool pair = false, WeightUnit unit = WeightUnit.kg}) =>
    WorkoutExercise(exerciseId: id, name: byId[id]?.name ?? id, sets: sets, mode: mode, bodyKg: bodyKg, pair: pair, unit: unit);

DraftExercise draft(String id, List<DraftSet> sets, {LogMode mode = LogMode.weight, bool pair = false, bool sum = false, WeightUnit unit = WeightUnit.kg}) =>
    DraftExercise(key: id, exerciseId: id, sets: sets, mode: mode, pair: pair, sum: sum, unit: unit);

DraftSet set_(String key, {String kg = '', String reps = '', bool ok = false, double? min, double? max, int? reserve, SetType type = SetType.normal}) =>
    DraftSet(key: key, kg: kg, reps: reps, done: ok, targetReps: min, targetRepsMax: max, reserve: reserve, type: type);

void main() {
  group('catálogo', () {
    test('los 739 ejercicios tienen nombre en español y ninguno se repite', () {
      final raw = {for (final e in (_asset('exercises')['exercises'] as List).cast<Map<String, dynamic>>()) e['id'] as String: e['name'] as String};
      expect(all, hasLength(raw.length));
      expect({for (final e in all) e.name}, hasLength(all.length));
      // Quedan iguales solo los que en español se dicen así.
      final same = [for (final e in all) if (e.name == raw[e.id]) e.name];
      expect(same.length, lessThan(12), reason: same.join(', '));
    });

    test('las tablas de modos y de importación usan ids que existen', () {
      expect(logModeIds.where((id) => !byId.containsKey(id)), isEmpty);
      expect(importIds.where((id) => !byId.containsKey(id)), isEmpty);
    });
  });

  group('cómo se anota', () {
    test('modo por defecto: plancha por tiempo, trineo por metros, dominadas con el cuerpo', () {
      expect(defaultLogMode(byId['Plank']), LogMode.time);
      expect(defaultLogMode(byId['Sled_Push']), LogMode.distance);
      expect(defaultLogMode(byId['Pullups']), LogMode.bodyweight);
      expect(defaultLogMode(byId[bench]), LogMode.weight);
      expect(defaultLogMode(null), LogMode.weight);
    });

    test('dos mancuernas: se guarda el peso de una y el volumen cuenta las dos', () {
      expect(usesTwoDumbbells(byId[dumbbells]), isTrue);
      expect(usesTwoDumbbells(byId['One-Arm_Dumbbell_Row']), isFalse);
      expect(usesTwoDumbbells(byId['Concentration_Curls']), isFalse);
      // Con «el de las dos», 60 escrito son 30 en cada mano.
      final e = draft(dumbbells, [set_('1', kg: '60', reps: '10', ok: true)], pair: true, sum: true);
      final saved = e.finished('Press');
      expect(saved.sets.single.kg, 30);
      expect(exerciseVolume(saved), 600);
      expect(e.showFirst(30), '60');
      // Lo que se guardó antes de esta versión no cambia.
      expect(exerciseVolume(done(dumbbells, const [StrengthSet(kg: 30, reps: 10)])), 300);
    });

    test('pasar de una a la suma convierte lo escrito: el peso sigue siendo el mismo', () {
      final e = draft(dumbbells, [set_('1', kg: '30', reps: '10')], pair: true);
      final sum = e.withPair(pair: true, sum: true);
      expect(sum.sets.single.kg, '60');
      expect(sum.read(sum.sets.single).kg, 30);
      expect(sum.withPair(pair: true, sum: false).sets.single.kg, '30');
    });

    test('peso corporal: el volumen suma la parte del cuerpo y el lastre; la ayuda resta', () {
      expect(bodyKgFor('Pullups', LogMode.bodyweight, 80), 80);
      expect(bodyKgFor('Pushups', LogMode.bodyweight, 80), closeTo(51.2, 0.01));
      expect(bodyKgFor('Crunches', LogMode.bodyweight, 80), isNull, reason: 'sin una medida confiable no se inventan kilos');
      expect(bodyKgFor('Pullups', LogMode.weight, 80), isNull);
      expect(exerciseVolume(done('Pullups', const [StrengthSet(kg: 10, reps: 5)], mode: LogMode.bodyweight, bodyKg: 80)), 450);
      expect(exerciseVolume(done('Pullups', const [StrengthSet(assistKg: 20, reps: 5)], mode: LogMode.assisted, bodyKg: 80)), 300);
    });

    test('el número de placa se guarda tal cual y no suma kilos', () {
      final e = draft('Leg_Extensions', [set_('1', kg: '8', reps: '12', ok: true)], mode: LogMode.plates, unit: WeightUnit.lb);
      final saved = e.finished('Extensión');
      expect((saved.sets.single.plates, saved.sets.single.kg, exerciseVolume(saved)), (8, null, 0));
      expect(setOneRepMax(saved.sets.single, saved), 0);
    });

    test('tiempo: «130» se lee 1:30 y vuelve a leerse igual', () {
      expect([for (final s in ['4', '45', '130', '1:30', '10230', '0130']) typedTime(s)], ['4', '45', '1:30', '1:30', '1:02:30', '1:30']);
      expect([for (final s in ['45', '1:30', '1:02:30', '', 'x']) parseSeconds(s)], [45, 90, 3750, null, null]);
      expect(secondsText(90), '1:30');
      expect(parseSeconds(secondsText(3723)), 3723);
      final e = draft('Plank', [set_('1', reps: '45')], mode: LogMode.time);
      expect(toggleDone(e.sets.single, null, exercise: e)!.reps, '0:45', reason: 'queda escrito como se lee');
    });

    test('cambiar de modo conserva lo escrito cuando tiene sentido', () {
      final e = draft('Leg_Extensions', [set_('1', kg: '8', reps: '12')]);
      expect(e.withMode(LogMode.plates).sets.single.kg, '8');
      final plank = draft('Plank', [set_('1', reps: '1:30')], mode: LogMode.time);
      expect(plank.withMode(LogMode.weight).sets.single.reps, '');
    });

    test('la sesión en curso y la guardada conservan modo, mancuernas y reserva', () {
      final w = ActiveWorkout(name: 'x', startedAt: 0, note: 'dormí poco', exercises: [
        draft('Pullups', [set_('1', kg: '10', reps: '5', ok: true, reserve: 2)], mode: LogMode.bodyweight),
        draft(dumbbells, [set_('2', kg: '40', reps: '8', ok: true)], pair: true, sum: true),
      ]);
      final again = ActiveWorkout.fromJson(jsonDecode(jsonEncode(w.toJson())) as Map<String, dynamic>);
      expect((again.exercises[0].mode, again.exercises[0].sets.single.reserve, again.exercises[1].sum, again.note), (LogMode.bodyweight, 2, true, 'dormí poco'));
      final saved = finishWorkout(again, 1000, (id) => id, bodyKg: (id, mode) => bodyKgFor(id, mode, 80));
      expect(saved.note, 'dormí poco');
      final e = WorkoutExercise.fromMap(jsonDecode(jsonEncode(saved.exercises[0].toMap())));
      expect((e.mode, e.bodyKg, e.sets.single.reserve), (LogMode.bodyweight, 80, 2));
      expect(WorkoutExercise.fromMap(jsonDecode(jsonEncode(saved.exercises[1].toMap()))).pair, isTrue);
    });

    test('la hora elegida al cerrar manda sobre la que traía la sesión', () {
      final w = ActiveWorkout(name: 'x', startedAt: 0, endsAt: 5000, exercises: [draft(bench, [set_('1', kg: '50', reps: '5', ok: true)])]);
      expect(finishWorkout(w, 9000, (id) => id).finishedAt, 5000);
      expect(finishWorkout(w, 9000, (id) => id, end: 7000).finishedAt, 7000);
    });
  });

  group('gimnasios', () {
    const gym = Gym(id: 'g', name: 'Uni', unit: WeightUnit.lb, machines: {'Leg_Extensions': MachineUnit.plates, 'Leg_Press': MachineUnit.kg});

    test('la unidad: la máquina, el lugar, la rutina, la última vez y lo preferido', () {
      final before = [session('a', '2026-12-01', [done('Triceps_Pushdown', const [StrengthSet(kg: 20, reps: 10)], unit: WeightUnit.lb)])];
      ExerciseSetup of(String id, {Gym? gym, WeightUnit? routine}) =>
          setupFor(id, byId[id], workouts: before, prefs: const ExercisePrefs(), gym: gym, routineUnit: routine);
      expect(of('Leg_Extensions', gym: gym).mode, LogMode.plates);
      expect(of('Leg_Press', gym: gym, routine: WeightUnit.lb).unit, WeightUnit.kg);
      expect(of(bench, gym: gym, routine: WeightUnit.kg).unit, WeightUnit.lb, reason: 'los discos son los del lugar');
      expect(of(bench, routine: WeightUnit.lb).unit, WeightUnit.lb);
      expect(of('Triceps_Pushdown').unit, WeightUnit.lb, reason: 'la última vez');
      expect(of(bench).unit, WeightUnit.kg);
    });

    test('guardar, elegir y borrar; el primero queda elegido', () {
      var gyms = const Gyms().save(gym);
      expect(gyms.active?.id, 'g');
      gyms = gyms.save(const Gym(id: 'h', name: 'Casa')).select('h');
      expect(gyms.active?.name, 'Casa');
      final again = Gyms.fromMap(jsonDecode(jsonEncode(gyms.toMap())) as Map<String, dynamic>);
      expect(again.active?.id, 'h');
      expect(again.list.first.machines, gym.machines);
      expect(again.remove('h').active?.id, 'g');
      expect(gym.withMachine('Leg_Press', null).machines.keys, ['Leg_Extensions']);
    });

    test('la calculadora usa solo los discos y barras del gimnasio', () {
      final own = gym.copyWith(unit: WeightUnit.kg).copyWith(bars: [15], plates: [20, 10]);
      expect(own.bars, [15]);
      expect(own.plates, [20, 10]);
      final load = platesFor(80, WeightUnit.kg, bar: 15, plates: own.plates);
      expect(load.perSide, [20, 10]);
      expect((load.loaded, load.exact), (75, false));
    });

    test('las preferencias se guardan y se leen iguales', () {
      final p = const ExercisePrefs().toggleFavorite(bench).copyWith(modes: {'Leg_Extensions': LogMode.plates}, pairs: {dumbbells: false}, sumDumbbells: true, askReserve: false);
      final q = ExercisePrefs.fromMap(jsonDecode(jsonEncode(p.toMap())) as Map<String, dynamic>);
      expect([q.favorites, q.modes, q.pairs, q.sumDumbbells, q.askReserve], [p.favorites, p.modes, p.pairs, true, false]);
      expect(q.factorOf(dumbbells, byId[dumbbells]), 1, reason: 'dijo que usa una sola');
      expect(q.toggleFavorite(bench).favorites, isEmpty);
    });
  });

  group('la serie que sigue', () {
    SetAdvice? advice(List<DraftSet> sets, {int index = 1, List<StrengthSet?> previous = const [null, null]}) => setAdvice(draft(bench, sets), index, previous, exercise: byId[bench]);

    test('faltaron dos repeticiones o más: baja al peso que permite el objetivo', () {
      final a = advice([set_('1', kg: '100', reps: '5', ok: true, min: 8, max: 10), set_('2', min: 8, max: 10)])!;
      expect((a.kind, a.goal), (AdviceKind.lower, 8));
      expect(a.kg, 90, reason: '100 × 5 equivale a cerca de 92 × 8, hacia abajo al disco');
    });

    test('nunca baja más de un 15 %', () {
      expect(advice([set_('1', kg: '100', reps: '1', ok: true, min: 12), set_('2', min: 12)])!.kg, 85);
    });

    test('con cuatro en reserva o dos sobre el tope, un salto más', () {
      expect(advice([set_('1', kg: '60', reps: '8', ok: true, min: 8, max: 10, reserve: 4), set_('2', min: 8, max: 10)])!.kind, AdviceKind.raise);
      final a = advice([set_('1', kg: '60', reps: '12', ok: true, min: 8, max: 10), set_('2', min: 8, max: 10)])!;
      expect((a.kind, a.kg), (AdviceKind.raise, 62.5));
    });

    test('si se cambió el peso a mano, la siguiente parte de ahí', () {
      const last = StrengthSet(kg: 60, reps: 8);
      final a = advice([set_('1', kg: '65', reps: '8', ok: true), set_('2')], previous: const [last, last])!;
      expect((a.kind, a.kg), (AdviceKind.follow, 65));
    });

    test('no opina si salió bien, si ya se escribió el peso, tras el fallo ni sin hacer la anterior', () {
      const last = StrengthSet(kg: 60, reps: 8);
      expect(advice([set_('1', kg: '60', reps: '8', ok: true), set_('2')], previous: const [last, last]), isNull);
      expect(advice([set_('1', kg: '100', reps: '3', ok: true, min: 8), set_('2', kg: '100', min: 8)]), isNull);
      expect(advice([set_('1', kg: '100', reps: '5', min: 8), set_('2', min: 8)]), isNull);
      expect(advice([set_('1', kg: '60', reps: '6', ok: true, min: 8, type: SetType.failure), set_('2', min: 8)], previous: const [last, last]), isNull);
    });

    test('la reserva se pregunta una vez, en la última serie, y no tras el fallo', () {
      DraftExercise e(List<DraftSet> sets) => draft(bench, sets);
      expect(reserveQuestionAt(e([set_('1', ok: true), set_('2')])), isNull);
      expect(reserveQuestionAt(e([set_('1', ok: true), set_('2', ok: true)])), 1);
      expect(reserveQuestionAt(e([set_('1', ok: true), set_('2', ok: true, reserve: 2)])), isNull);
      expect(reserveQuestionAt(e([set_('1', ok: true, type: SetType.failure)])), isNull);
      expect(reserveQuestionAt(draft('Plank', [set_('1', ok: true)], mode: LogMode.time)), isNull);
      expect(reserveToRpe(2), 8);
    });
  });

  group('récords al marcar, según el modo', () {
    ExerciseSession past(WorkoutExercise e) => summarizeExercise(session('a', '2026-12-01', [e]), e);

    test('más tiempo, más metros, placa más alta y menos ayuda', () {
      LiveRecord? live(LogMode mode, StrengthSet now, StrengthSet before) => liveRecordFor(mode, now, history: [past(done('x', [before], mode: mode))], doneToday: const []);
      expect(live(LogMode.time, const StrengthSet(seconds: 90), const StrengthSet(seconds: 60))!.kind, RecordKind.time);
      expect(live(LogMode.time, const StrengthSet(seconds: 50), const StrengthSet(seconds: 60)), isNull);
      expect(live(LogMode.distance, const StrengthSet(meters: 50), const StrengthSet(meters: 40))!.previousKg, 40);
      expect(live(LogMode.plates, const StrengthSet(plates: 9, reps: 8), const StrengthSet(plates: 8, reps: 10))!.kg, 9);
      expect(live(LogMode.assisted, const StrengthSet(assistKg: 15, reps: 5), const StrengthSet(assistKg: 20, reps: 5))!.kind, RecordKind.assist);
      expect(live(LogMode.assisted, const StrengthSet(assistKg: 25, reps: 5), const StrengthSet(assistKg: 20, reps: 5)), isNull);
    });

    test('sin lastre cuentan las repeticiones; si antes hubo lastre, no', () {
      final plain = past(done('Pullups', const [StrengthSet(reps: 8)], mode: LogMode.bodyweight));
      final loaded = past(done('Pullups', const [StrengthSet(kg: 10, reps: 5)], mode: LogMode.bodyweight));
      LiveRecord? live(List<ExerciseSession> h) => liveRecordFor(LogMode.bodyweight, const StrengthSet(reps: 10), history: h, doneToday: const []);
      expect(live([plain])!.kind, RecordKind.reps);
      expect(live([plain, loaded]), isNull);
    });

    test('lo anotado de otra forma no se compara', () {
      final kilos = past(done('Leg_Extensions', const [StrengthSet(kg: 40, reps: 10)]));
      expect(liveRecordFor(LogMode.plates, const StrengthSet(plates: 9, reps: 8), history: [kilos], doneToday: const []), isNull);
    });

    test('al terminar, el avance se dice en la medida del ejercicio', () {
      final before = session('a', '2026-12-01', [done('Plank', const [StrengthSet(seconds: 60)], mode: LogMode.time)]);
      final now = session('b', '2026-12-08', [done('Plank', const [StrengthSet(seconds: 75)], mode: LogMode.time)]);
      expect(workoutInsights(now, [before, now]).map((i) => i.text), contains(contains('1:15')));
    });

    test('el libro de marcas guarda tiempo, placa y menor ayuda', () {
      final r = {
        for (final x in strengthRecords([
          session('a', '2026-12-01', [
            done('Plank', const [StrengthSet(seconds: 60), StrengthSet(seconds: 80)], mode: LogMode.time),
            done('Pullups', const [StrengthSet(assistKg: 20, reps: 5), StrengthSet(assistKg: 15, reps: 4)], mode: LogMode.assisted, bodyKg: 80),
          ]),
        ]))
          x.exerciseId: x,
      };
      expect(r['Plank']!.time!.value, 80);
      expect((r['Pullups']!.assist!.value, r['Pullups']!.assist!.reps), (15, 4));
    });
  });

  group('cambiar y ordenar', () {
    test('las series hechas quedan en el original y las pendientes pasan al nuevo, sin pesos', () {
      final list = [
        draft(bench, [set_('1', kg: '60', reps: '8', ok: true), set_('2', kg: '60', min: 8, max: 10), set_('3', min: 8, max: 10)]),
        draft('Butterfly', [set_('4')]),
      ];
      final next = replaceExercise(list, 0, (pending) => draft(dumbbells, pending));
      expect([for (final e in next) (e.exerciseId, e.sets.length)], [(bench, 1), (dumbbells, 2), ('Butterfly', 1)]);
      expect(next[1].sets.every((s) => s.kg.isEmpty && s.targetReps == 8 && s.targetRepsMax == 10 && !s.done), isTrue);
      // Sin nada hecho, el original desaparece.
      expect(replaceExercise([list[1]], 0, (p) => draft(dumbbells, p)).single.exerciseId, dumbbells);
    });

    test('ordenar deja sueltos los que se alejan de su superserie', () {
      final list = [for (final id in ['a', 'b', 'c']) draft(id, [set_(id)]).withGroup(id == 'c' ? null : 'g')];
      final moved = moveExercise(list, 0, 2);
      expect([for (final e in moved) (e.exerciseId, e.group)], [('b', null), ('c', null), ('a', null)]);
    });

    test('alternativas: el mismo músculo, con el equipo que hay, y primero lo que ya hace', () {
      final used = [session('a', '2026-12-01', [done('Pushups', const [StrengthSet(reps: 20)], mode: LogMode.bodyweight)])];
      final gym = alternativesFor(byId[bench]!, all, workouts: used);
      expect(gym, hasLength(12));
      expect(gym.every((a) => a.exercise.primary.contains('chest')), isTrue);
      expect(gym.map((a) => a.exercise.id), contains('Pushups'));
      expect(gym.firstWhere((a) => a.exercise.id == 'Pushups').sessions, 1);
      final home = alternativesFor(byId[bench]!, all, equipment: const {'dumbbell'}, exclude: {dumbbells});
      expect(home.every((a) => const [null, 'body only', 'dumbbell'].contains(a.exercise.equipment)), isTrue);
      expect(home.map((a) => a.exercise.id), isNot(contains(dumbbells)));
    });

    test('marcar lo pendiente completa con la sugerencia; lo que no la tiene queda sin hacer', () {
      final last = [session('a', '2026-12-01', [done(bench, const [StrengthSet(kg: 60, reps: 8), StrengthSet(kg: 60, reps: 7)])])];
      final w = ActiveWorkout(name: 'x', startedAt: at('2026-12-08'), exercises: [
        draft(bench, [set_('1', ok: true, kg: '62.5', reps: '8'), set_('2')]),
        draft('Butterfly', [set_('3')]),
      ]);
      final all = markPendingSets(w, last, now: 5);
      expect((all.exercises[0].sets[1].done, all.exercises[0].sets[1].kg, all.exercises[0].sets[1].reps), (true, '60', '7'));
      expect(all.exercises[1].sets.single.done, isFalse);
    });
  });

  group('antes de empezar', () {
    const routine = Routine(id: 'r', name: 'Pecho', exercises: [
      RoutineExercise(exerciseId: bench, restSec: 120, sets: [StrengthSet(reps: 8), StrengthSet(reps: 8), StrengthSet(reps: 8)]),
      RoutineExercise(exerciseId: 'Butterfly', restSec: 60, sets: [StrengthSet(reps: 12), StrengthSet(reps: 12)]),
    ]);

    test('la duración sale de las sesiones hechas; sin ellas, de series y descansos', () {
      final first = estimateRoutine(routine.exercises);
      expect(first.fromHistory, isFalse);
      expect(first.minutes, inInclusiveRange(10, 15));
      final done2 = [for (final (i, m) in [50, 70, 62].indexed) session('w$i', '2026-12-0${i + 1}', const [], routineId: 'r', minutes: m)];
      final real = estimateRoutine(routine.exercises, routineId: 'r', workouts: done2);
      expect((real.fromHistory, real.minutes), (true, 60));
    });

    test('la rutina de hoy no guarda la de siempre: sin id propio, la sesión queda libre', () {
      expect(workoutFromRoutine(routine, 0).routineId, 'r');
      expect(workoutFromRoutine(const Routine(id: '', name: 'x', exercises: []), 0).routineId, isNull);
    });

    test('lo que cambió respecto de la rutina', () {
      expect(routineDiff(routine, [done(bench, const [StrengthSet(kg: 1, reps: 8), StrengthSet(kg: 1, reps: 8), StrengthSet(kg: 1, reps: 8)]), done('Butterfly', const [StrengthSet(kg: 1, reps: 8), StrengthSet(kg: 1, reps: 8)])]).isEmpty, isTrue);
      final d = routineDiff(routine, [done(dumbbells, const [StrengthSet(kg: 1, reps: 8)]), done(bench, const [StrengthSet(kg: 1, reps: 8)])]);
      expect([d.added, d.missing, d.sets, d.reordered], [[dumbbells], ['Butterfly'], [(bench, 3, 1)], false]);
    });

    test('actualizar la rutina conserva los rangos y el modo', () {
      const old = Routine(id: 'r', name: 'x', exercises: [RoutineExercise(exerciseId: 'Pullups', mode: LogMode.bodyweight, sets: [StrengthSet(reps: 6, repsMax: 8)])]);
      final w = session('a', '2026-12-01', [done('Pullups', const [StrengthSet(kg: 5, reps: 8, reserve: 1)], mode: LogMode.bodyweight)]);
      final e = routineExercisesFrom(w, old).single;
      expect((e.mode, e.sets.single.kg, e.sets.single.reps, e.sets.single.repsMax, e.sets.single.reserve), (LogMode.bodyweight, 5, 6, 8, null));
      final copy = RoutineExercise.fromMap(jsonDecode(jsonEncode(e.toMap())));
      expect((copy.mode, copy.sets.single.repsMax), (LogMode.bodyweight, 8));
    });
  });

  group('historial', () {
    final list = [
      session('c', '2026-12-20', [done('Barbell_Squat', const [StrengthSet(kg: 100, reps: 5)])], name: 'Pierna', note: 'rodilla bien'),
      session('b', '2026-11-20', [done(bench, const [StrengthSet(kg: 80, reps: 5)])], routineId: 'r', name: 'Pecho'),
      session('a', '2026-11-10', [done(bench, const [StrengthSet(kg: 70, reps: 5)])], name: 'Pecho'),
    ];
    List<String> ids(HistoryQuery q) => [for (final w in searchWorkouts(list, q, (id) => byId[id])) w.id];

    test('busca por ejercicio (en los dos idiomas), nota, músculo, rutina y mes', () {
      expect(ids(const HistoryQuery()), ['c', 'b', 'a']);
      expect(ids(const HistoryQuery(text: 'sentadilla')), ['c']);
      expect(ids(const HistoryQuery(text: 'bench press')), ['b', 'a']);
      expect(ids(const HistoryQuery(text: 'RODILLA')), ['c']);
      expect(ids(const HistoryQuery(part: 'pecho')), ['b', 'a']);
      expect(ids(const HistoryQuery(part: 'pecho', routineId: 'r')), ['b']);
      expect(ids(const HistoryQuery(month: '2026-12')), ['c']);
      expect(ids(const HistoryQuery(text: 'sentadilla', month: '2026-11')), isEmpty);
    });

    test('corregir sin cambios deja la sesión idéntica, también en libras', () {
      final w = session('x', '2026-12-01', [
        done(bench, const [StrengthSet(kg: 61.2349, reps: 8, reserve: 1), StrengthSet(type: SetType.drop, kg: 40.8233, reps: 10)], unit: WeightUnit.lb),
        done(dumbbells, const [StrengthSet(kg: 22, reps: 10)], pair: true),
        done('Plank', const [StrengthSet(seconds: 75)], mode: LogMode.time),
      ], note: 'n');
      final same = editedWorkout(w, draftOf(w, factorOf: (e) => e.pair ? 2 : 1), nameOf: (id) => byId[id]!.name, factorOf: (e) => e.pair ? 2 : 1);
      expect([for (final e in same.exercises) e.toMap()], [for (final e in w.exercises) e.toMap()]);
      expect((same.note, same.name, same.startedAt), (w.note, w.name, w.startedAt));
    });

    test('corregir un peso cambia solo ese, y mover la fecha mantiene la duración', () {
      final w = list[1];
      final d = draftOf(w);
      final e = d.exercises.single;
      final fixed = editedWorkout(w, d.copyWith(name: 'Pecho A', exercises: [e.withSets([e.sets.single.copyWith(kg: '60')])]), nameOf: (id) => byId[id]!.name);
      expect((fixed.id, fixed.name, fixed.exercises.single.sets.single.kg, fixed.exercises.single.sets.single.reps), ('b', 'Pecho A', 60, 5));
      final moved = movedWorkout(w, start: DateTime(2026, 11, 18, 7, 30), minutes: 45);
      expect((moved.date, moved.finishedAt - moved.startedAt), ('2026-11-18', 45 * 60000));
    });

    test('avisa el récord que se pierde, y nada si queda otra sesión igual', () {
      Workout with_(double kg) => session('b', '2026-11-20', [done(bench, [StrengthSet(kg: kg, reps: 5)])], routineId: 'r', name: 'Pecho');
      final lost = lostMarks(before: list, after: [list[0], with_(60), list[2]]);
      expect([for (final m in lost) (m.kind, m.before, m.after)], [(LostRecord.weight, 80, 70)]);
      expect(lostMarks(before: list, after: [list[0], with_(90), list[2]]), isEmpty);
    });

    test('avisa el rango que se pierde', () {
      Ranks ranks(List<Workout> w) => computeRanks(workouts: w, exercise: (id) => byId[id], today: '2026-12-28', weights: const [], sex: null, pauses: const []);
      final weeks = [
        for (var i = 0; i < 20; i++)
          session('w$i', addDays('2026-08-03', i * 7), [done(bench, [for (var k = 0; k < 12; k++) const StrengthSet(kg: 60, reps: 8)])]),
      ];
      final after = weeks.sublist(0, 2);
      final lost = lostMarks(before: weeks, after: after, ranksBefore: ranks(weeks), ranksAfter: ranks(after));
      expect(lost.where((m) => m.part == 'pecho').single.rankAfter!.index, lessThan(lost.where((m) => m.part == 'pecho').single.rankBefore!.index));
    });
  });

  group('traer el historial', () {
    const hevy = '''
"title","start_time","end_time","description","exercise_title","superset_id","exercise_notes","set_index","set_type","weight_kg","reps","distance_km","duration_seconds","rpe"
"Push","22 Dec 2026, 18:05","22 Dec 2026, 19:10","buen día","Bench Press (Barbell)",,"",0,"warmup",40,10,,,
"Push","22 Dec 2026, 18:05","22 Dec 2026, 19:10","buen día","Bench Press (Barbell)",,"",1,"normal",80,8,,,8
"Push","22 Dec 2026, 18:05","22 Dec 2026, 19:10","buen día","Plank",,"",0,"normal",,,,75,
''';
    const strong = '''
Date;Workout Name;Duration;Exercise Name;Set Order;Weight;Reps;Distance;Seconds;Notes;Workout Notes;RPE
2026-12-20 09:30:00;Mañana;45m;Squat (Barbell);1;100;5;0;0;;;
2026-12-20 09:30:00;Mañana;45m;Squat (Barbell);2;100;4;0;0;;;
2026-12-20 09:30:00;Mañana;45m;Aparato raro;1;30;12;0;0;;;
''';

    test('lee Hevy: fechas, calentamiento, esfuerzo y series por tiempo', () {
      final f = readImport(hevy);
      expect((f.source, f.unitKnown, f.skipped, f.workouts.length), (ImportSource.hevy, true, 0, 1));
      final w = f.workouts.single;
      expect((w.start, w.end, w.note), (DateTime(2026, 12, 22, 18, 5), DateTime(2026, 12, 22, 19, 10), 'buen día'));
      expect([for (final s in w.exercises.first.sets) (s.type, s.kg, s.reps, s.reserve)], [(SetType.warmup, 40, 10, null), (SetType.normal, 80, 8, 2)]);
      expect(w.exercises[1].sets.single.seconds, 75);
    });

    test('lee Strong, que no dice la unidad: los mismos números en libras', () {
      final f = readImport(strong, unit: WeightUnit.lb);
      expect((f.source, f.unitKnown), (ImportSource.strong, false));
      final w = f.workouts.single;
      expect(w.end!.difference(w.start).inMinutes, 45);
      expect(w.exercises.first.sets.first.kg, closeTo(45.36, 0.01));
      expect(f.names, {'Aparato raro': 1, 'Squat (Barbell)': 1});
    });

    test('reconoce los nombres; el dudoso se marca, y solo se traen los elegidos', () {
      expect((matchExercise('Bench Press (Barbell)', all, index).exerciseId, matchExercise('Bench Press (Barbell)', all, index).sure), (bench, true));
      expect(matchExercise('Squat (Barbell)', all, index).sure, isTrue);
      expect(matchExercise('Aparato raro', all, index).sure, isFalse);
      final f = readImport(strong);
      final list = importedWorkouts(f.workouts, {'Squat (Barbell)': 'Barbell_Squat', 'Aparato raro': null}, (id) => byId[id], fallbackName: 'Sesión');
      expect(list.single.exercises.map((e) => e.exerciseId), ['Barbell_Squat']);
      expect((list.single.date, list.single.name, list.single.finishedAt - list.single.startedAt), ('2026-12-20', 'Mañana', 45 * 60000));
    });

    test('lo que ya está no se repite', () {
      final f = readImport(strong);
      final saved = importedWorkouts(f.workouts, {'Squat (Barbell)': 'Barbell_Squat'}, (id) => byId[id], fallbackName: 'Sesión').single;
      final existing = Workout(id: 'x', routineId: null, name: saved.name, date: saved.date, startedAt: saved.startedAt, finishedAt: saved.finishedAt, exercises: saved.exercises);
      expect(newOnly(f, [existing]), isEmpty);
      expect(newOnly(f, const []), hasLength(1));
    });

    test('el archivo que exporta la app se puede volver a leer', () {
      final w = session('a', '2026-12-01', [
        done(bench, const [StrengthSet(type: SetType.warmup, kg: 30, reps: 10), StrengthSet(kg: 60, reps: 8, reserve: 2)]),
        done('Plank', const [StrengthSet(seconds: 60)], mode: LogMode.time),
      ], name: 'Pecho', note: 'bien');
      final f = readImport(workoutsCsv([w]));
      expect(f.source, ImportSource.own);
      final back = importedWorkouts(f.workouts, {for (final n in f.names.keys) n: matchExercise(n, all, index).exerciseId}, (id) => byId[id], fallbackName: 'Sesión').single;
      expect((back.date, back.name, back.note, back.finishedAt - back.startedAt), (w.date, w.name, w.note, 60 * 60000));
      expect([for (final e in back.exercises) (e.exerciseId, e.mode, e.sets.length)], [(bench, LogMode.weight, 2), ('Plank', LogMode.time, 1)]);
      expect(back.exercises.first.sets.last.reserve, 2);
      expect(newOnly(f, [w]), isEmpty);
    });

    test('un texto cualquiera no se confunde con un historial', () {
      for (final text in ['', 'hola', 'a,b\n1,2']) {
        expect(() => readImport(text), throwsA(isA<ImportException>()), reason: text);
      }
      expect(parseImportDate('5 ene 2026, 7:05 PM'), DateTime(2026, 1, 5, 19, 5));
      expect(parseImportMinutes('1h 15m'), 75);
    });
  });
}
