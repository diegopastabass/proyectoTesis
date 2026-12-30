/// Sesión de entrenamiento en curso (se guarda en el dispositivo hasta terminarla).
library;

import 'dart:math' as math;

import '../../l10n/l10n.dart';
import '../common/date.dart';
import '../common/numbers.dart';
import '../common/units.dart';
import 'log_mode.dart';
import 'models.dart';
import 'stats.dart';
import 'weights.dart';

/// Serie en edición. kg y reps son texto para no pelear con el teclado ("52,").
///
/// Son las dos columnas de la tabla y su sentido depende de cómo se anota el ejercicio
/// ([DraftExercise.mode]): `kg` es el peso, el lastre, la ayuda o la placa, y `reps` las
/// repeticiones, el tiempo o los metros. Los pesos se escriben en la unidad del ejercicio
/// ([DraftExercise.unit]); los `target*` y todo lo que se guarda están en kg.
class DraftSet {
  const DraftSet({
    required this.key,
    this.type = SetType.normal,
    this.kg = '',
    this.reps = '',
    this.done = false,
    this.doneAt,
    this.targetKg,
    this.targetReps,
    this.targetRepsMax,
    this.reserve,
  });

  factory DraftSet.fromJson(Map<String, dynamic> j) => DraftSet(
        key: j['key'] as String? ?? newKey(),
        type: setTypeFrom(j['type']),
        kg: j['kg'] as String? ?? '',
        reps: j['reps'] as String? ?? '',
        done: j['done'] as bool? ?? false,
        doneAt: (j['doneAt'] as num?)?.toInt(),
        targetKg: (j['targetKg'] as num?)?.toDouble(),
        targetReps: (j['targetReps'] as num?)?.toDouble(),
        targetRepsMax: (j['targetRepsMax'] as num?)?.toDouble(),
        reserve: (j['reserve'] as num?)?.toInt(),
      );

  final String key;
  final SetType type;
  final String kg;
  final String reps;
  final bool done;

  /// Hora en que se marcó (ms). null si no está hecha.
  final int? doneAt;

  /// Valores de la rutina; sugerencia (placeholder) si no hay sesión anterior.
  final double? targetKg;
  final double? targetReps;

  /// Tope del rango de la rutina (8–12 → 12).
  final double? targetRepsMax;

  /// Repeticiones que quedaban en reserva (0 a 4; 4 = cuatro o más).
  final int? reserve;

  DraftSet copyWith({SetType? type, String? kg, String? reps, bool? done, int? doneAt, int? reserve}) => DraftSet(
        key: key,
        type: type ?? this.type,
        kg: kg ?? this.kg,
        reps: reps ?? this.reps,
        done: done ?? this.done,
        doneAt: (done ?? this.done) ? doneAt ?? this.doneAt : null,
        targetKg: targetKg,
        targetReps: targetReps,
        targetRepsMax: targetRepsMax,
        reserve: reserve ?? this.reserve,
      );

  /// La misma serie sin lo escrito (al cambiar de ejercicio).
  DraftSet cleared() => DraftSet(key: newKey(), type: type, targetReps: targetReps, targetRepsMax: targetRepsMax);

  Map<String, dynamic> toJson() => {
        'key': key,
        'type': type.name,
        'kg': kg,
        'reps': reps,
        'done': done,
        'doneAt': ?doneAt,
        'targetKg': targetKg,
        'targetReps': targetReps,
        'targetRepsMax': targetRepsMax,
        'reserve': ?reserve,
      };
}

class DraftExercise {
  const DraftExercise({
    required this.key,
    required this.exerciseId,
    required this.sets,
    this.restSec = defaultRestSec,
    this.unit = WeightUnit.kg,
    this.group,
    this.mode = LogMode.weight,
    this.pair = false,
    this.sum = false,
  });

  factory DraftExercise.fromJson(Map<String, dynamic> j) => DraftExercise(
        key: j['key'] as String? ?? newKey(),
        exerciseId: j['exerciseId'] as String,
        sets: [for (final s in j['sets'] as List? ?? const []) DraftSet.fromJson((s as Map).cast<String, dynamic>())],
        restSec: restFrom(j['restSec']) ?? defaultRestSec,
        unit: WeightUnit.from(j['unit']),
        group: j['group'] as String?,
        mode: LogMode.from(j['mode']),
        pair: j['pair'] as bool? ?? false,
        sum: j['sum'] as bool? ?? false,
      );

  /// Superserie (ver [RoutineExercise.group]). null = ejercicio suelto.
  final String? group;

  final String key;
  final String exerciseId;
  final List<DraftSet> sets;

  /// Descanso tras cada serie, en segundos (0 = sin temporizador).
  final int restSec;

  /// Unidad en que se escriben los pesos de este ejercicio (la de la máquina).
  final WeightUnit unit;

  /// Cómo se anotan las series.
  final LogMode mode;

  /// Se hace con dos mancuernas. El peso que se guarda es el de una.
  final bool pair;

  /// Lo escrito es la suma de las dos mancuernas (D09).
  final bool sum;

  DraftExercise _copy({String? exerciseId, List<DraftSet>? sets, int? restSec, WeightUnit? unit, LogMode? mode, bool? pair, bool? sum}) => DraftExercise(
        key: key,
        exerciseId: exerciseId ?? this.exerciseId,
        sets: sets ?? this.sets,
        restSec: restSec ?? this.restSec,
        unit: unit ?? this.unit,
        group: group,
        mode: mode ?? this.mode,
        pair: pair ?? this.pair,
        sum: sum ?? this.sum,
      );

  DraftExercise withSets(List<DraftSet> sets) => _copy(sets: sets);

  DraftExercise withRest(int restSec) => _copy(restSec: restSec);

  DraftExercise withUnit(WeightUnit unit) => _copy(unit: unit);

  /// Cambia cómo se anota. Lo ya escrito se conserva cuando tiene sentido: "8" sigue siendo
  /// 8 al pasar de kilos a placa, pero "1:30" no es un número de repeticiones.
  DraftExercise withMode(LogMode to) {
    if (to == mode) return this;
    return _copy(mode: to).withSets([
      for (final s in sets)
        if (to == LogMode.time)
          s.copyWith(reps: typedTime(s.reps))
        else if (mode == LogMode.time)
          s.copyWith(reps: '')
        else
          s,
    ]);
  }

  /// Una o dos mancuernas, y si se escribe la suma. Lo escrito se convierte para que el peso
  /// siga siendo el mismo.
  DraftExercise withPair({required bool pair, required bool sum}) {
    final next = _copy(pair: pair, sum: pair && sum);
    if (next.sum == this.sum || mode == LogMode.plates) return next;
    return next.withSets([
      for (final s in sets) switch (parseAmount(s.kg)) { final v? => s.copyWith(kg: plainNumber(v * next._factor / _factor)), null => s },
    ]);
  }

  DraftExercise withGroup(String? group) =>
      DraftExercise(key: key, exerciseId: exerciseId, sets: sets, restSec: restSec, unit: unit, group: group, mode: mode, pair: pair, sum: sum);

  double get _factor => sum ? 2 : 1;

  /// Lo escrito en la primera columna, como se guarda: en kilos (los de una mancuerna) o el
  /// número de la placa. null si está vacío.
  double? readFirst(String text) {
    final v = parseAmount(text);
    if (v == null) return null;
    return mode == LogMode.plates ? v : toKg(v, unit) / _factor;
  }

  /// Un valor guardado de la primera columna, como se escribe en este ejercicio.
  String showFirst(double value) => plainNumber(mode == LogMode.plates ? value : displayWeight(value * _factor, unit));

  double? readSecond(String text) => mode == LogMode.time ? parseSeconds(text) : parseAmount(text);

  String showSecond(double value) => mode == LogMode.time ? secondsText(value) : plainNumber(value);

  /// La serie como queda guardada.
  StrengthSet read(DraftSet s) => StrengthSet.of(mode, type: s.type, first: readFirst(s.kg), second: readSecond(s.reps), reserve: s.reserve);

  /// Las series ya hechas, como un ejercicio terminado.
  WorkoutExercise finished(String name, {double? bodyKg}) => WorkoutExercise(
        exerciseId: exerciseId,
        name: name,
        sets: [
          for (final s in sets)
            if (s.done && !read(s).isEmpty) read(s),
        ],
        restSec: restSec,
        unit: unit,
        group: group,
        mode: mode,
        bodyKg: bodyKg,
        pair: pair,
      );

  Map<String, dynamic> toJson() => {
        'key': key,
        'exerciseId': exerciseId,
        'sets': sets.map((s) => s.toJson()).toList(),
        'restSec': restSec,
        'unit': unit.name,
        'group': ?group,
        if (mode != LogMode.weight) 'mode': mode.name,
        if (pair) 'pair': true,
        if (sum) 'sum': true,
      };
}

/// Descanso en curso: termina en `endsAt` (ms) y dura `seconds` en total (para la
/// barra de progreso). En pausa, `pausedLeft` guarda los ms que faltaban y
/// `endsAt` no se usa hasta reanudar.
class RestTimer {
  const RestTimer({required this.endsAt, required this.seconds, this.pausedLeft});

  final int endsAt;
  final int seconds;

  /// ms que faltaban al pausar (null = corriendo).
  final int? pausedLeft;

  bool get paused => pausedLeft != null;

  /// ms que faltan (0 si ya terminó).
  int leftMs(int now) => math.max(0, pausedLeft ?? endsAt - now);

  /// Segundos que faltan (0 si ya terminó).
  int remaining(int now) => (leftMs(now) / 1000).ceil();

  /// Parte que queda (1 = recién empieza), para la barra de progreso.
  double progress(int now) => seconds <= 0 ? 0 : (leftMs(now) / (seconds * 1000)).clamp(0.0, 1.0);

  RestTimer pause(int now) => paused ? this : RestTimer(endsAt: endsAt, seconds: seconds, pausedLeft: math.max(0, endsAt - now));

  RestTimer resume(int now) => paused ? RestTimer(endsAt: now + pausedLeft!, seconds: seconds) : this;
}

class ActiveWorkout {
  const ActiveWorkout({this.routineId, required this.name, required this.startedAt, this.endsAt, this.exercises = const [], this.rest, this.note = ''});

  factory ActiveWorkout.fromJson(Map<String, dynamic> j) => ActiveWorkout(
        routineId: j['routineId'] as String?,
        name: j['name'] as String? ?? l10n.strength.workout,
        startedAt: (j['startedAt'] as num).toInt(),
        endsAt: (j['endsAt'] as num?)?.toInt(),
        exercises: [
          for (final e in j['exercises'] as List? ?? const []) DraftExercise.fromJson((e as Map).cast<String, dynamic>()),
        ],
        rest: switch ((j['restEndsAt'], j['restSec'])) {
          (final num endsAt, final num seconds) =>
            RestTimer(endsAt: endsAt.toInt(), seconds: seconds.toInt(), pausedLeft: (j['restPausedLeft'] as num?)?.toInt()),
          _ => null,
        },
        note: j['note'] as String? ?? '',
      );

  final String? routineId;
  final String name;
  final int startedAt;

  /// Hora de término ya elegida (ms): una sesión que se cuenta después de hacerla.
  /// null en una sesión en vivo, que termina al tocar «Terminar».
  final int? endsAt;
  final List<DraftExercise> exercises;
  final RestTimer? rest;

  /// Lo que se va escribiendo sobre la sesión: no se pierde al cerrar la hoja de término.
  final String note;

  ActiveWorkout copyWith({String? name, List<DraftExercise>? exercises, String? note}) => ActiveWorkout(
        routineId: routineId,
        name: name ?? this.name,
        startedAt: startedAt,
        endsAt: endsAt,
        exercises: exercises ?? this.exercises,
        rest: rest,
        note: note ?? this.note,
      );

  ActiveWorkout withRest(RestTimer? rest) =>
      ActiveWorkout(routineId: routineId, name: name, startedAt: startedAt, endsAt: endsAt, exercises: exercises, rest: rest, note: note);

  Map<String, dynamic> toJson() => {
        'routineId': routineId,
        'name': name,
        'startedAt': startedAt,
        'endsAt': ?endsAt,
        'exercises': exercises.map((e) => e.toJson()).toList(),
        'restEndsAt': ?rest?.endsAt,
        'restSec': ?rest?.seconds,
        'restPausedLeft': ?rest?.pausedLeft,
        if (note.isNotEmpty) 'note': note,
      };
}

const _defaultSets = 3;
final _random = math.Random();

String newKey() => List.generate(8, (_) => _random.nextInt(36).toRadixString(36)).join();

/// Número escrito por el usuario (acepta coma decimal); null si está vacío o no es válido.
double? parseAmount(String s) {
  final n = parseNum(s);
  return n != null && n >= 0 ? n : null;
}

DraftSet _draftSet(SetType type, [double? targetKg, double? targetReps, double? targetRepsMax]) =>
    DraftSet(key: newKey(), type: type, targetKg: targetKg, targetReps: targetReps, targetRepsMax: targetRepsMax);

ActiveWorkout emptyWorkout(int now, [String? name]) => ActiveWorkout(name: name ?? l10n.strength.freeWorkout, startedAt: now);

/// Sesión desde una rutina. La unidad de cada ejercicio es la que indica la rutina
/// o, si no indica, la que entrega `unitFor` (la última usada o la preferida). `setup`
/// resuelve además el modo, las mancuernas y lo que dice el gimnasio (ver [setupFor]).
ActiveWorkout workoutFromRoutine(Routine routine, int now, {WeightUnit Function(String exerciseId)? unitFor, ExerciseSetup Function(RoutineExercise e)? setup}) => ActiveWorkout(
      routineId: routine.id.isEmpty ? null : routine.id,
      name: routine.name,
      startedAt: now,
      exercises: [
        for (final e in routine.exercises)
          () {
            final how = setup?.call(e) ?? ExerciseSetup(unit: e.unit ?? unitFor?.call(e.exerciseId) ?? WeightUnit.kg, mode: e.mode ?? LogMode.weight);
            return DraftExercise(
              key: newKey(),
              exerciseId: e.exerciseId,
              sets: [for (final s in e.sets) _draftSet(s.type, s.first(how.mode), s.second(how.mode), how.mode.countsReps ? s.repsMax : null)],
              restSec: e.restSec ?? defaultRestSec,
              unit: how.unit,
              group: e.group,
              mode: how.mode,
              pair: how.pair,
              sum: how.sum,
            );
          }(),
      ],
    );

/// Ejercicio que se suma a la sesión: con la estructura de la última vez.
DraftExercise newDraftExercise(String exerciseId, List<Workout> workouts, ExerciseSetup how) => DraftExercise(
      key: newKey(),
      exerciseId: exerciseId,
      sets: setsForNewExercise(exerciseId, workouts),
      restSec: restForNewExercise(exerciseId, workouts),
      unit: how.unit,
      mode: how.mode,
      pair: how.pair,
      sum: how.sum,
    );

/// Unidad al agregar un ejercicio: la de la última vez (la máquina suele ser la
/// misma) o la preferida.
WeightUnit unitForExercise(String exerciseId, List<Workout> workouts, {WeightUnit fallback = WeightUnit.kg}) =>
    lastUnitFor(workouts, exerciseId) ?? fallback;

/// Cambia la unidad del ejercicio. Con `convert` los pesos escritos se convierten
/// (100 kg → 220,5 lb); sin él se mantienen los números y cambia solo cómo se leen
/// (anotaste "100" mirando una máquina en libras).
DraftExercise switchUnit(DraftExercise e, WeightUnit to, {required bool convert}) {
  if (e.unit == to) return e;
  if (!convert) return e.withUnit(to);
  return e.withUnit(to).withSets([
    for (final s in e.sets)
      switch (parseAmount(s.kg)) {
        final v? => s.copyWith(kg: plainNumber(round1(convertWeight(v, e.unit, to)))),
        null => s,
      },
  ]);
}

/// Estructura de series al agregar un ejercicio: la de la última vez o 3 series normales.
List<DraftSet> setsForNewExercise(String exerciseId, List<Workout> workouts) {
  final last = lastSetsFor(workouts, exerciseId);
  if (last != null && last.isNotEmpty) return [for (final s in last) _draftSet(s.type)];
  return List.generate(_defaultSets, (_) => _draftSet(SetType.normal));
}

/// Descanso al agregar un ejercicio: el de la última vez o el por defecto.
int restForNewExercise(String exerciseId, List<Workout> workouts) => lastRestFor(workouts, exerciseId) ?? defaultRestSec;

/// Nueva serie al final: copia el tipo y la sugerencia de la última serie
/// (sin contar sus drops; un calentamiento o un drop dan una serie normal).
List<DraftSet> appendSet(List<DraftSet> sets) {
  final last = sets.lastWhere((s) => s.type != SetType.drop, orElse: () => const DraftSet(key: ''));
  final type = last.type == SetType.warmup || sets.lastOrNull?.type == SetType.drop ? SetType.normal : last.type;
  return [...sets, _draftSet(type, last.targetKg, last.targetReps, last.targetRepsMax)];
}

/// Peso sugerido para un drop en kg: 80 % del anterior, redondeado a 2,5 kg (o a
/// 0,5 kg en pesos bajos). En otra unidad, ver [dropWeight].
double? dropKg(double? kg) => dropWeight(kg, WeightUnit.kg);

/// Dónde va un drop nuevo de la serie `index`: después de ella y de sus drops.
int dropInsertIndex(List<SetType> types, int index) {
  var at = index + 1;
  while (at < types.length && types[at] == SetType.drop) {
    at++;
  }
  return at;
}

/// Agrega un drop a la serie `index` (después de sus drops), con el peso bajado
/// del último que se hizo o se sugirió en ese grupo. El peso escrito está en
/// `unit`; `fromKg` y la sugerencia que queda en el drop, en kg.
List<DraftSet> insertDrop(List<DraftSet> sets, int index, {double? fromKg, WeightUnit unit = WeightUnit.kg, double factor = 1}) {
  final at = dropInsertIndex([for (final s in sets) s.type], index);
  final before = sets[at - 1];
  final ref = before.targetKg ?? fromKg;
  final typed = parseAmount(before.kg);
  final value = typed != null ? typed / factor : (ref == null ? null : displayWeight(ref, unit));
  final drop = dropWeight(value, unit);
  return [...sets]..insert(at, _draftSet(SetType.drop, drop == null ? null : toKg(drop, unit)));
}

/// Descanso al marcar la serie `index`: ninguno si sigue un drop (va sin pausa) o
/// si el ejercicio no usa temporizador.
int? restAfter(DraftExercise e, int index) {
  if (e.restSec <= 0) return null;
  final next = e.sets.elementAtOrNull(index + 1);
  return next?.type == SetType.drop ? null : e.restSec;
}

/// Suma o resta segundos al descanso en curso (también en pausa); null si con eso termina.
RestTimer? adjustRest(RestTimer rest, int deltaSec, int now) {
  final seconds = math.max(1, rest.seconds + deltaSec);
  if (rest.paused) {
    final left = rest.pausedLeft! + deltaSec * 1000;
    return left <= 0 ? null : RestTimer(endsAt: rest.endsAt, seconds: seconds, pausedLeft: left);
  }
  final endsAt = rest.endsAt + deltaSec * 1000;
  if (endsAt <= now) return null;
  return RestTimer(endsAt: endsAt, seconds: seconds);
}

/// Sugerencia para una serie: lo que se hizo la última vez en esa serie o, si no
/// hay registro, lo que dice la rutina (la plantilla se queda atrás al progresar).
/// Con `progressKg` (ver [progressionKg]) se sugiere el peso nuevo con el mínimo del rango.
({double? kg, double? reps}) suggestion(DraftSet set, StrengthSet? previous, {double? progressKg, LogMode mode = LogMode.weight}) {
  final first = previous?.first(mode), second = previous?.second(mode);
  if (progressKg != null && set.type != SetType.warmup && set.type != SetType.drop) return (kg: progressKg, reps: set.targetReps ?? second);
  // Si la última vez se anotó de otro modo (en kg y ahora por placa), no sirve de guía.
  if (first != null || second != null) return (kg: first, reps: second);
  return (kg: set.targetKg, reps: set.targetReps);
}

/// Doble progresión: si la última vez todas las series efectivas llegaron al tope
/// de su rango, se sugiere subir el peso (el más alto usado + `step`) y volver al
/// mínimo del rango. null si alguna serie no tiene rango o no llegó al tope.
/// `step` está en la unidad del ejercicio; el resultado, en kg.
double? progressionKg(DraftExercise e, List<StrengthSet?> previous, {double step = 2.5}) {
  if (e.mode != LogMode.weight && e.mode != LogMode.bodyweight) return null;
  var top = 0.0;
  var any = false;
  for (var i = 0; i < e.sets.length; i++) {
    final s = e.sets[i];
    if (s.type == SetType.warmup || s.type == SetType.drop) continue;
    final max = s.targetRepsMax;
    final p = i < previous.length ? previous[i] : null;
    if (max == null || p == null || (p.kg ?? 0) <= 0 || (p.reps ?? 0) < max) return null;
    top = math.max(top, p.kg!);
    any = true;
  }
  if (!any) return null;
  // Se sube desde el peso redondeado en la unidad de la máquina (45 lb y no 44,9).
  return toKg(displayWeight(top, e.unit) + step, e.unit);
}

/// Cuánto subir en kg: 5 en básicos de pierna con barra, 2 con mancuernas (cada
/// una) y 2,5 en el resto. En otra unidad, ver [progressionStepIn].
double progressionStep(Exercise? e) => progressionStepIn(e, WeightUnit.kg);

/// Rango escrito en el editor de rutinas: "8-12" → (8, 12); "10" → (10, null).
({double? min, double? max}) parseRepsRange(String text) {
  final parts = text.split(RegExp(r'\s*[-–]\s*'));
  final min = parseAmount(parts.first);
  final max = parts.length > 1 ? parseAmount(parts[1]) : null;
  if (min == null) return (min: null, max: null);
  return (min: min, max: max != null && max >= min ? max : null);
}

/// Rango para mostrar: "8–12", o "5" si el tope es igual al mínimo.
String repsRangeLabel(double? min, double? max) => max == null || max == min ? plainNumber(min) : '${plainNumber(min)}–${plainNumber(max)}';

/// Texto del rango para el editor: "8-12", o "10" sin tope.
String formatRepsRange(double? min, double? max) => max == null ? plainNumber(min) : '${plainNumber(min)}-${plainNumber(max)}';

/// Marca o desmarca una serie. Al marcarla, los campos vacíos se completan con la
/// sugerencia (convertida a `unit`). Devuelve null si no hay repeticiones con qué completarla.
DraftSet? toggleDone(DraftSet set, StrengthSet? previous, {double? progressKg, WeightUnit unit = WeightUnit.kg, int? now, DraftExercise? exercise}) {
  if (set.done) return set.copyWith(done: false);
  final e = exercise ?? DraftExercise(key: '', exerciseId: '', sets: const [], unit: unit);
  final hint = suggestion(set, previous, progressKg: progressKg, mode: e.mode);
  final kg = set.kg.trim().isNotEmpty ? set.kg : (hint.kg == null ? '' : e.showFirst(hint.kg!));
  final typed = set.reps.trim();
  // El tiempo queda escrito como se lee: "45" pasa a "0:45".
  final reps = typed.isEmpty ? (hint.reps == null ? '' : e.showSecond(hint.reps!)) : (e.mode == LogMode.time ? e.showSecond(e.readSecond(typed) ?? 0) : set.reps);
  final r = e.readSecond(reps);
  if (r == null || r <= 0) return null;
  return set.copyWith(kg: kg, reps: reps, done: true, doneAt: now);
}

/// Anterior de cada serie del ejercicio, según la última sesión con él. `earlier`
/// son las series del mismo ejercicio que ya van antes en esta sesión: si se anotó
/// en dos partes, la segunda sigue donde quedó la primera.
List<StrengthSet?> previousFor(DraftExercise exercise, List<Workout> workouts, int before, {List<DraftSet> earlier = const []}) {
  final last = lastSetsFor(workouts, exercise.exerciseId, before: before);
  final types = [for (final s in [...earlier, ...exercise.sets]) s.type];
  return [for (var i = 0; i < exercise.sets.length; i++) matchPrevious(last, types, earlier.length + i)];
}

/// Series del mismo ejercicio en las partes anteriores de la sesión (ver [previousFor]).
List<DraftSet> earlierSetsOf(ActiveWorkout w, int index) => [
      for (final e in w.exercises.take(index))
        if (e.exerciseId == w.exercises[index].exerciseId) ...e.sets,
    ];

/// Hora de la última serie marcada (ms), o null si no hay ninguna con hora.
int? lastSetAt(ActiveWorkout w) {
  int? last;
  for (final s in w.exercises.expand((e) => e.sets)) {
    if (s.done && s.doneAt != null && (last == null || s.doneAt! > last)) last = s.doneAt;
  }
  return last;
}

/// Sin marcar nada por este tiempo, se entiende que la sesión quedó abierta.
const openSessionMs = 30 * 60000;

/// Hora de término que conviene proponer si la sesión quedó abierta: la de la última
/// serie. null si no hay nada que preguntar (en vivo, o contada con su hora).
int? suggestedEnd(ActiveWorkout w, int now) {
  final last = lastSetAt(w);
  return w.endsAt == null && last != null && now - last >= openSessionMs ? last : null;
}

/// Sin marcar nada por este tiempo ya no es una sesión en curso, sino una olvidada:
/// ni su cronómetro ni "terminé ahora" significan algo.
const forgottenSessionMs = 6 * 3600000;

bool isForgotten(ActiveWorkout w, int now) => w.endsAt == null && now - (lastSetAt(w) ?? w.startedAt) >= forgottenSessionMs;

/// ¿El descanso en curso es el de esta serie? Lo es si fue la última en marcarse: al
/// desmarcarla, el descanso ya no corresponde.
bool restBelongsTo(ActiveWorkout w, DraftSet set) => w.rest != null && set.done && set.doneAt != null && set.doneAt == lastSetAt(w);

int pendingSets(ActiveWorkout w) => w.exercises.fold(0, (n, e) => n + e.sets.where((s) => !s.done).length);

int doneSets(ActiveWorkout w) => w.exercises.fold(0, (n, e) => n + e.sets.where((s) => s.done).length);

/// Kilos del cuerpo que se mueven en un ejercicio, según cómo se anota (ver [bodyKgFor]).
typedef BodyKg = double? Function(String exerciseId, LogMode mode);

/// Volumen de las series marcadas, sin calentamiento (en kg).
double activeVolume(ActiveWorkout w, {BodyKg? bodyKg}) =>
    w.exercises.fold(0, (sum, e) => sum + exerciseVolume(e.finished('', bodyKg: bodyKg?.call(e.exerciseId, e.mode))));

/// Convierte la sesión en curso en lo que se guarda: solo series hechas y ejercicios
/// con alguna. Termina en `end` (lo que se eligió al cerrar); si no se indica, en la hora
/// que ya traía la sesión o en `now`.
NewWorkout finishWorkout(ActiveWorkout w, int now, String Function(String exerciseId) nameOf, {int? rpe, BodyKg? bodyKg, int? end}) => NewWorkout(
      routineId: w.routineId,
      name: w.name,
      date: toDateKey(DateTime.fromMillisecondsSinceEpoch(w.startedAt)),
      startedAt: w.startedAt,
      finishedAt: math.max(w.startedAt, end ?? w.endsAt ?? now),
      exercises: [
        for (final e in w.exercises)
          if (e.finished(nameOf(e.exerciseId), bodyKg: bodyKg?.call(e.exerciseId, e.mode)) case final done when done.sets.isNotEmpty) done,
      ],
      rpe: rpe,
      note: w.note.trim(),
    );

/// Ejercicios y series de una sesión, para actualizar la rutina con lo que se hizo.
/// Si la serie de la rutina tenía un rango de repeticiones, se conserva el rango y
/// se actualiza solo el peso.
List<RoutineExercise> routineExercisesFrom(NewWorkout w, [Routine? routine]) {
  final before = {for (final e in routine?.exercises ?? const <RoutineExercise>[]) e.exerciseId: e.sets};
  return [
    for (final e in w.exercises)
      RoutineExercise(
          exerciseId: e.exerciseId,
          restSec: e.restSec ?? routine?.exercises.where((x) => x.exerciseId == e.exerciseId).firstOrNull?.restSec,
          unit: e.unit,
          group: e.group,
          mode: e.mode == LogMode.weight ? null : e.mode,
          sets: [
        for (var i = 0; i < e.sets.length; i++)
          () {
            final s = e.sets[i];
            final old = before[e.exerciseId]?.elementAtOrNull(i);
            final keep = old?.repsMax != null && old!.type == s.type;
            return StrengthSet.of(e.mode, type: s.type, first: s.first(e.mode), second: keep ? old.reps : s.second(e.mode), secondMax: keep ? old.repsMax : null);
          }(),
      ]),
  ];
}
