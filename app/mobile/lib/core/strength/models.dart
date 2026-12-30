/// Modelo del módulo de fuerza (mismos documentos que la versión web).
///
/// Los pesos se guardan siempre en kg (`StrengthSet.kg`). Cada ejercicio de una
/// sesión o rutina guarda además la unidad en que se anotó (`unit`), para volver a
/// mostrar "45 lb" y proponer libras la próxima vez en esa máquina. Sin el campo
/// (documentos antiguos) se entiende kg.
///
/// Los campos que se agregaron después (modo, segundos, reserva, nota…) se escriben solo
/// cuando tienen algo: los documentos de siempre no cambian.
library;

import '../common/units.dart';

/// Calentamiento no cuenta como serie efectiva; al fallo sí. Un drop es la
/// bajada de peso sin descanso tras la serie anterior: suma volumen, pero forma
/// parte de esa serie (no se cuenta aparte).
enum SetType { normal, warmup, failure, drop }

SetType setTypeFrom(Object? v) => SetType.values.where((t) => t.name == v).firstOrNull ?? SetType.normal;

/// Cómo se anotan las series de un ejercicio (R22.9, R22.16). El nombre es parte de los
/// datos: no se cambia.
enum LogMode {
  /// Peso y repeticiones.
  weight,

  /// Peso del cuerpo y repeticiones, con lastre opcional (dominadas, fondos).
  bodyweight,

  /// Peso del cuerpo con ayuda de una banda o una máquina: la ayuda resta.
  assisted,

  /// Tiempo, con peso opcional (plancha).
  time,

  /// Distancia, con peso opcional (paseo del granjero).
  distance,

  /// Número de placa de una máquina sin unidad: nunca se convierte a kilos.
  plates;

  static LogMode from(Object? v) => values.where((m) => m.name == v).firstOrNull ?? weight;

  /// La segunda columna son repeticiones.
  bool get countsReps => this != time && this != distance;
}

class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    this.nameEn = '',
    this.aliases = const [],
    this.category = 'strength',
    this.equipment,
    this.primary = const [],
    this.secondary = const [],
    this.images = 0,
    this.custom = false,
    this.common = false,
  });

  final String id;

  /// Nombre a mostrar, en el idioma de la app (en español, si tiene).
  final String name;

  /// Nombre original del catálogo (inglés); vacío en ejercicios propios.
  final String nameEn;
  final List<String> aliases;
  final String category;
  final String? equipment;
  final List<String> primary;
  final List<String> secondary;

  /// Cantidad de imágenes (0 o 2: posición inicial y final).
  final int images;

  /// true si lo creó el usuario.
  final bool custom;

  /// De los más usados. Van primero en las listas.
  final bool common;
}

/// Serie guardada (de una rutina o de una sesión terminada). kg null = sin peso.
class StrengthSet {
  const StrengthSet({this.type = SetType.normal, this.kg, this.reps, this.repsMax, this.seconds, this.meters, this.assistKg, this.plates, this.reserve});

  /// Serie anotada en un modo: `first` es la primera columna (kg, lastre, ayuda o placa)
  /// y `second` la segunda (repeticiones, segundos o metros).
  factory StrengthSet.of(LogMode mode, {SetType type = SetType.normal, double? first, double? second, double? secondMax, int? reserve}) => StrengthSet(
        type: type,
        kg: mode == LogMode.assisted || mode == LogMode.plates ? null : first,
        assistKg: mode == LogMode.assisted ? first : null,
        plates: mode == LogMode.plates ? first : null,
        reps: mode.countsReps ? second : null,
        repsMax: mode.countsReps ? secondMax : null,
        seconds: mode == LogMode.time ? second : null,
        meters: mode == LogMode.distance ? second : null,
        reserve: reserve,
      );

  factory StrengthSet.fromMap(Object? data) {
    final m = data is Map ? data : const {};
    double? number(String key) => (m[key] as num?)?.toDouble();
    return StrengthSet(
      type: setTypeFrom(m['type']),
      kg: number('kg'),
      reps: number('reps'),
      repsMax: number('repsMax'),
      seconds: number('seconds'),
      meters: number('meters'),
      assistKg: number('assistKg'),
      plates: number('plates'),
      reserve: (m['reserve'] as num?)?.toInt(),
    );
  }

  final SetType type;

  /// Peso o lastre.
  final double? kg;

  /// En una rutina, el mínimo del rango objetivo ("8" de 8–12).
  final double? reps;

  /// Solo en rutinas: tope del rango. Al llegar a él en todas las series se sugiere subir el peso.
  final double? repsMax;

  /// Duración de la serie (plancha).
  final double? seconds;

  /// Distancia de la serie (paseo del granjero, trineo).
  final double? meters;

  /// Kilos de ayuda de la banda o la máquina (dominadas asistidas).
  final double? assistKg;

  /// Número de placa de una máquina que no indica su unidad.
  final double? plates;

  /// Repeticiones que quedaban en reserva: 0 a 4 (4 = cuatro o más). null = no se indicó.
  final int? reserve;

  /// Primera columna de la tabla en ese modo.
  double? first(LogMode mode) => switch (mode) { LogMode.assisted => assistKg, LogMode.plates => plates, _ => kg };

  /// Segunda columna: repeticiones, segundos o metros.
  double? second(LogMode mode) => switch (mode) { LogMode.time => seconds, LogMode.distance => meters, _ => reps };

  /// ¿Se hizo algo? Una serie sin repeticiones, tiempo ni distancia no se guarda.
  bool get isEmpty => (reps ?? 0) <= 0 && (seconds ?? 0) <= 0 && (meters ?? 0) <= 0;

  StrengthSet copyWith({SetType? type, double? kg, double? reps, double? repsMax, int? reserve}) => StrengthSet(
        type: type ?? this.type,
        kg: kg ?? this.kg,
        reps: reps ?? this.reps,
        repsMax: repsMax ?? this.repsMax,
        seconds: seconds,
        meters: meters,
        assistKg: assistKg,
        plates: plates,
        reserve: reserve ?? this.reserve,
      );

  Map<String, dynamic> toMap() => {
        'type': type.name,
        'kg': kg,
        'reps': reps,
        'repsMax': ?repsMax,
        'seconds': ?seconds,
        'meters': ?meters,
        'assistKg': ?assistKg,
        'plates': ?plates,
        'reserve': ?reserve,
      };

  @override
  bool operator ==(Object other) =>
      other is StrengthSet &&
      other.type == type &&
      other.kg == kg &&
      other.reps == reps &&
      other.repsMax == repsMax &&
      other.seconds == seconds &&
      other.meters == meters &&
      other.assistKg == assistKg &&
      other.plates == plates &&
      other.reserve == reserve;

  @override
  int get hashCode => Object.hash(type, kg, reps, repsMax, seconds, meters, assistKg, plates, reserve);

  @override
  String toString() => [
        'Set(${type.name}, $kg × $reps',
        if (seconds != null) '$seconds s',
        if (meters != null) '$meters m',
        if (assistKg != null) '−$assistKg kg',
        if (plates != null) 'placa $plates',
        if (reserve != null) 'reserva $reserve',
      ].join(', ').replaceFirst(RegExp(r'$'), ')');
}

List<StrengthSet> setsFrom(Object? data) => data is List ? data.map(StrengthSet.fromMap).toList() : <StrengthSet>[];

/// Descanso entre series cuando la rutina o la sesión no indica otro.
const defaultRestSec = 90;

int? restFrom(Object? v) => (v as num?)?.toInt();

class RoutineExercise {
  const RoutineExercise({required this.exerciseId, required this.sets, this.restSec, this.unit, this.group, this.mode});

  factory RoutineExercise.fromMap(Map<dynamic, dynamic> e) => RoutineExercise(
        exerciseId: e['exerciseId'] as String? ?? '',
        sets: setsFrom(e['sets']),
        restSec: restFrom(e['restSec']),
        unit: WeightUnit.tryParse(e['unit']),
        group: e['group'] as String?,
        mode: e['mode'] == null ? null : LogMode.from(e['mode']),
      );

  /// Superserie: los ejercicios con el mismo grupo se hacen seguidos y el
  /// descanso va al terminar la vuelta. null = ejercicio suelto.
  final String? group;

  final String exerciseId;
  final List<StrengthSet> sets;

  /// Descanso entre series en segundos (0 = sin temporizador; null = el por defecto).
  final int? restSec;

  /// Unidad de la máquina o las pesas de este ejercicio. null = no se indicó (se
  /// usa la de la última sesión o la preferida).
  final WeightUnit? unit;

  /// Cómo se anotan sus series. null = no se indicó (el de siempre para ese ejercicio).
  final LogMode? mode;

  RoutineExercise withSets(List<StrengthSet> sets) => RoutineExercise(exerciseId: exerciseId, sets: sets, restSec: restSec, unit: unit, group: group, mode: mode);

  Map<String, dynamic> toMap() => {
        'exerciseId': exerciseId,
        'sets': sets.map((s) => s.toMap()).toList(),
        'restSec': ?restSec,
        'unit': ?unit?.name,
        'group': ?group,
        'mode': ?mode?.name,
      };
}

/// Plantilla reutilizable: "Rutina de pecho", "Pierna A"…
class Routine {
  const Routine({required this.id, required this.name, required this.exercises, this.updatedAt = 0, this.note = '', this.folder = ''});

  factory Routine.fromMap(String id, Map<String, dynamic> data, {int updatedAt = 0}) => Routine(
        id: id,
        name: data['name'] as String? ?? '',
        exercises: [for (final e in data['exercises'] as List? ?? const []) RoutineExercise.fromMap(e as Map)],
        updatedAt: updatedAt,
        note: data['note'] as String? ?? '',
        folder: data['folder'] as String? ?? '',
      );

  final String id;
  final String name;
  final List<RoutineExercise> exercises;
  final int updatedAt;

  /// Indicaciones propias ("bajar lento, sin rebote").
  final String note;

  /// Carpeta en que se muestra; vacía = sin carpeta.
  final String folder;

  Routine copyWith({String? name, List<RoutineExercise>? exercises, String? note, String? folder}) => Routine(
        id: id,
        name: name ?? this.name,
        exercises: exercises ?? this.exercises,
        updatedAt: updatedAt,
        note: note ?? this.note,
        folder: folder ?? this.folder,
      );
}

class WorkoutExercise {
  const WorkoutExercise({
    required this.exerciseId,
    required this.name,
    required this.sets,
    this.restSec,
    this.unit = WeightUnit.kg,
    this.group,
    this.mode = LogMode.weight,
    this.bodyKg,
    this.pair = false,
  });

  factory WorkoutExercise.fromMap(Map<dynamic, dynamic> e) => WorkoutExercise(
        exerciseId: e['exerciseId'] as String? ?? '',
        name: e['name'] as String? ?? '',
        sets: setsFrom(e['sets']),
        restSec: restFrom(e['restSec']),
        unit: WeightUnit.from(e['unit']),
        group: e['group'] as String?,
        mode: LogMode.from(e['mode']),
        bodyKg: (e['bodyKg'] as num?)?.toDouble(),
        pair: e['pair'] as bool? ?? false,
      );

  /// Superserie con la que se hizo (ver [RoutineExercise.group]).
  final String? group;

  final String exerciseId;

  /// Copia del nombre al guardar, por si el ejercicio se borra o se renombra.
  final String name;
  final List<StrengthSet> sets;

  /// Descanso usado (se propone la próxima vez y al actualizar la rutina).
  final int? restSec;

  /// Unidad en que se anotó (los kg de las series ya están convertidos).
  final WeightUnit unit;

  /// Cómo se anotaron las series.
  final LogMode mode;

  /// Kilos del propio cuerpo que se mueven en cada repetición, con el peso de ese día:
  /// todo en una dominada, el 64 % en una flexión. null = no se sabe o no corresponde.
  final double? bodyKg;

  /// Se hizo con dos mancuernas y el peso anotado es el de una: el volumen cuenta las dos.
  final bool pair;

  WorkoutExercise _copy({String? exerciseId, String? name, List<StrengthSet>? sets, WeightUnit? unit}) => WorkoutExercise(
        exerciseId: exerciseId ?? this.exerciseId,
        name: name ?? this.name,
        sets: sets ?? this.sets,
        restSec: restSec,
        unit: unit ?? this.unit,
        group: group,
        mode: mode,
        bodyKg: bodyKg,
        pair: pair,
      );

  WorkoutExercise named(String name) => _copy(name: name);

  WorkoutExercise withSets(List<StrengthSet> sets) => _copy(sets: sets);

  WorkoutExercise withUnit(WeightUnit unit, List<StrengthSet> sets) => _copy(unit: unit, sets: sets);

  /// Las mismas series en otro ejercicio (al unir dos).
  WorkoutExercise movedTo(String exerciseId, String name) => _copy(exerciseId: exerciseId, name: name);

  Map<String, dynamic> toMap() => {
        'exerciseId': exerciseId,
        'name': name,
        'sets': sets.map((s) => s.toMap()).toList(),
        'restSec': ?restSec,
        // Solo se escribe si no es kg: los documentos de siempre no cambian.
        if (unit != WeightUnit.kg) 'unit': unit.name,
        'group': ?group,
        if (mode != LogMode.weight) 'mode': mode.name,
        'bodyKg': ?bodyKg,
        if (pair) 'pair': true,
      };

  @override
  bool operator ==(Object other) =>
      other is WorkoutExercise &&
      other.exerciseId == exerciseId &&
      other.name == name &&
      other.restSec == restSec &&
      other.unit == unit &&
      other.group == group &&
      other.mode == mode &&
      other.bodyKg == bodyKg &&
      other.pair == pair &&
      _listEquals(other.sets, sets);

  @override
  int get hashCode => Object.hash(exerciseId, name, restSec, unit, mode, bodyKg, pair, Object.hashAll(sets));
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Datos de una sesión terminada, antes de guardarla.
class NewWorkout {
  const NewWorkout({
    required this.routineId,
    required this.name,
    required this.date,
    required this.startedAt,
    required this.finishedAt,
    required this.exercises,
    this.rpe,
    this.note = '',
  });

  final String? routineId;
  final String name;

  /// YYYY-MM-DD local del inicio.
  final String date;
  final int startedAt;
  final int finishedAt;
  final List<WorkoutExercise> exercises;

  /// Esfuerzo percibido de la sesión (escala CR-10 de Foster, 1–10). null = no se indicó.
  final int? rpe;

  /// Cómo fue, con palabras propias.
  final String note;

  Map<String, dynamic> toMap() => {
        'routineId': routineId,
        'name': name,
        'date': date,
        'startedAt': startedAt,
        'finishedAt': finishedAt,
        'exercises': exercises.map((e) => e.toMap()).toList(),
        'rpe': ?rpe,
        if (note.isNotEmpty) 'note': note,
      };
}

/// Sesión terminada. Solo guarda las series marcadas como hechas.
class Workout extends NewWorkout {
  const Workout({
    required this.id,
    required super.routineId,
    required super.name,
    required super.date,
    required super.startedAt,
    required super.finishedAt,
    required super.exercises,
    super.rpe,
    super.note,
  });

  factory Workout.fromNew(String id, NewWorkout w) => Workout(
        id: id,
        routineId: w.routineId,
        name: w.name,
        date: w.date,
        startedAt: w.startedAt,
        finishedAt: w.finishedAt,
        exercises: w.exercises,
        rpe: w.rpe,
        note: w.note,
      );

  final String id;

  Workout copyWith({String? name, String? date, int? startedAt, int? finishedAt, List<WorkoutExercise>? exercises, int? rpe, String? note}) => Workout(
        id: id,
        routineId: routineId,
        name: name ?? this.name,
        date: date ?? this.date,
        startedAt: startedAt ?? this.startedAt,
        finishedAt: finishedAt ?? this.finishedAt,
        exercises: exercises ?? this.exercises,
        rpe: rpe ?? this.rpe,
        note: note ?? this.note,
      );

  Workout withExercises(List<WorkoutExercise> exercises) => copyWith(exercises: exercises);

  Workout withRpe(int rpe) => copyWith(rpe: rpe);
}
