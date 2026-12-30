/// Traer el historial desde un archivo de Hevy, de Strong o de esta misma app (R23.9).
///
/// Las dos apps escriben un CSV con una fila por serie, pero ni los nombres de las columnas
/// ni las unidades son fijos: cambian con la versión y con los ajustes de cada persona. Por
/// eso las columnas se reconocen por varios nombres y el separador se deduce del encabezado.
///
/// Nada se guarda aquí: se arma lo que se traería, para revisarlo antes.
library;

import '../common/date.dart';
import '../common/normalize.dart';
import '../common/numbers.dart';
import '../common/units.dart';
import 'catalog.dart';
import 'log_mode.dart';
import 'models.dart';

enum ImportSource { hevy, strong, own, other }

class ImportedExercise {
  ImportedExercise(this.name, {this.group});

  final String name;

  /// Superserie, si venía indicada.
  final String? group;
  final sets = <StrengthSet>[];
}

class ImportedWorkout {
  ImportedWorkout({required this.name, required this.start, this.end, this.note = '', this.rpe});

  final String name;
  final DateTime start;
  DateTime? end;
  final String note;
  final int? rpe;
  final exercises = <ImportedExercise>[];
}

class ImportFile {
  const ImportFile({required this.source, required this.workouts, required this.skipped, required this.unitKnown});

  final ImportSource source;

  /// Del más antiguo al más reciente.
  final List<ImportedWorkout> workouts;

  /// Filas que no se pudieron leer.
  final int skipped;

  /// El archivo decía en qué unidad están los pesos; si no, hay que preguntarlo.
  final bool unitKnown;

  /// Nombres de ejercicio y en cuántas sesiones aparecen, del más usado al menos.
  Map<String, int> get names {
    final count = <String, int>{};
    for (final w in workouts) {
      for (final n in {for (final e in w.exercises) e.name}) {
        count[n] = (count[n] ?? 0) + 1;
      }
    }
    return {for (final e in count.entries.toList()..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key))) e.key: e.value};
  }
}

/// El archivo no es un historial que se pueda leer.
class ImportException implements Exception {
  const ImportException();
}

const _columns = <String, List<String>>{
  'title': ['title', 'workout name', 'workout', 'entrenamiento'],
  'start': ['start time', 'date', 'start', 'fecha'],
  'clock': ['time', 'hora'],
  'end': ['end time', 'end'],
  'duration': ['duration', 'workout duration', 'duracion', 'duracion min', 'duration min'],
  'note': ['description', 'workout notes', 'workout note', 'nota', 'note'],
  'effort': ['esfuerzo 1 10', 'effort 1 10'],
  'exercise': ['exercise title', 'exercise name', 'exercise', 'ejercicio'],
  'group': ['superset id'],
  'order': ['set order'],
  'type': ['set type', 'tipo', 'type'],
  'kg': ['weight kg', 'peso kg'],
  'lb': ['weight lbs', 'weight lb'],
  'weight': ['weight', 'peso'],
  'weightUnit': ['weight unit', 'unidad', 'unit'],
  'reps': ['reps', 'repetitions', 'repeticiones'],
  'km': ['distance km'],
  'miles': ['distance miles', 'distance mi'],
  'meters': ['distance m', 'distance meters', 'metros', 'meters'],
  'distance': ['distance'],
  'distanceUnit': ['distance unit'],
  'seconds': ['duration seconds', 'seconds', 'duration s', 'segundos'],
  'rpe': ['rpe'],
  'reserve': ['reserva reps', 'reps in reserve'],
  'assist': ['ayuda kg', 'assistance kg'],
  'plate': ['placa', 'plate'],
};

String _key(String header) => normalize(header.replaceAll(RegExp(r'[_()\-/.]'), ' ')).replaceAll(RegExp(' +'), ' ').trim();

/// Celdas de un CSV, con comillas y saltos de línea dentro de ellas.
List<List<String>> parseCsv(String text) {
  final src = text.startsWith('﻿') ? text.substring(1) : text;
  final head = src.split('\n').first;
  int count(String s) => s.allMatches(head).length;
  final sep = ([(',', count(',')), (';', count(';')), ('\t', count('\t'))]..sort((a, b) => b.$2.compareTo(a.$2))).first.$1;
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  void endCell() {
    row.add(cell.toString().trim());
    cell.clear();
  }

  void endRow() {
    endCell();
    if (row.any((c) => c.isNotEmpty)) rows.add(row);
    row = [];
  }

  for (var i = 0; i < src.length; i++) {
    final ch = src[i];
    if (quoted) {
      if (ch != '"') {
        cell.write(ch);
      } else if (i + 1 < src.length && src[i + 1] == '"') {
        cell.write('"');
        i++;
      } else {
        quoted = false;
      }
    } else if (ch == '"') {
      quoted = true;
    } else if (ch == sep) {
      endCell();
    } else if (ch == '\n') {
      endRow();
    } else if (ch != '\r') {
      cell.write(ch);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) endRow();
  return rows;
}

const _months = {
  'jan': 1, 'ene': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'abr': 4, 'may': 5, 'jun': 6, //
  'jul': 7, 'aug': 8, 'ago': 8, 'sep': 9, 'set': 9, 'oct': 10, 'nov': 11, 'dec': 12, 'dic': 12,
};

/// Fecha y hora en los formatos que usan estos archivos: "2026-12-24 18:30:00",
/// "24 Dec 2026, 18:30", "Dec 24, 2026, 6:30 PM", "24/12/2026 18:30". null si no se entiende.
DateTime? parseImportDate(String text, [String clock = '']) {
  final t = stripAccents('$text $clock'.replaceAll(RegExp('[,.]'), ' ').replaceAll(RegExp(r'(?<=\d)T(?=\d)'), ' ').toLowerCase());
  final time = RegExp(r'(\d{1,2}):(\d{2})(?::\d{2})?\s*(am|pm|a m|p m)?').firstMatch(t);
  var hour = int.tryParse(time?.group(1) ?? '') ?? 12;
  final minute = int.tryParse(time?.group(2) ?? '') ?? 0;
  final half = time?.group(3)?.replaceAll(' ', '');
  if (half == 'pm' && hour < 12) hour += 12;
  if (half == 'am' && hour == 12) hour = 0;
  final date = time == null ? t : t.replaceFirst(time.group(0)!, ' ');
  int? y, m, d;
  if (RegExp(r'(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(date) case final iso?) {
    y = int.parse(iso.group(1)!);
    m = int.parse(iso.group(2)!);
    d = int.parse(iso.group(3)!);
  } else if (RegExp(r'(\d{1,2})[/-](\d{1,2})[/-](\d{4})').firstMatch(date) case final slash?) {
    final a = int.parse(slash.group(1)!), b = int.parse(slash.group(2)!);
    y = int.parse(slash.group(3)!);
    // Día y mes, salvo que el segundo número no pueda ser un mes.
    (d, m) = b > 12 ? (b, a) : (a, b);
  } else {
    y = int.tryParse(RegExp(r'\b(\d{4})\b').firstMatch(date)?.group(1) ?? '');
    d = int.tryParse(RegExp(r'\b(\d{1,2})\b').firstMatch(date)?.group(1) ?? '');
    for (final w in RegExp('[a-z]{3,}').allMatches(date)) {
      m ??= _months[w.group(0)!.substring(0, 3)];
    }
  }
  if (y == null || m == null || d == null || m < 1 || m > 12 || d < 1 || d > 31 || hour > 23 || minute > 59) return null;
  final out = DateTime(y, m, d, hour, minute);
  return out.day == d ? out : null;
}

/// "1h 5m", "45m", "65" (minutos si es chico, segundos si no). null si no se entiende.
int? parseImportMinutes(String text) {
  final t = text.trim().toLowerCase();
  if (t.isEmpty) return null;
  final h = RegExp(r'(\d+)\s*h').firstMatch(t), m = RegExp(r'(\d+)\s*m').firstMatch(t);
  if (h != null || m != null) return (int.tryParse(h?.group(1) ?? '') ?? 0) * 60 + (int.tryParse(m?.group(1) ?? '') ?? 0);
  final n = parseNum(t);
  return n == null ? null : (n > 600 ? (n / 60).round() : n.round());
}

SetType? _type(String type, String order) {
  final t = '${normalize(type)} ${normalize(order)}';
  if (t.contains('rest')) return null;
  if (t.contains('warm') || t.contains('calent') || normalize(order) == 'w') return SetType.warmup;
  if (t.contains('drop') || normalize(order) == 'd') return SetType.drop;
  if (t.contains('fail') || t.contains('fallo') || normalize(order) == 'f') return SetType.failure;
  return SetType.normal;
}

/// Lee el archivo. `unit` es la de los pesos cuando el archivo no lo dice.
ImportFile readImport(String text, {WeightUnit unit = WeightUnit.kg}) {
  final rows = parseCsv(text);
  if (rows.length < 2) throw const ImportException();
  final header = [for (final h in rows.first) _key(h)];
  final at = <String, int>{
    for (final c in _columns.entries)
      if (header.indexWhere(c.value.contains) case final i when i >= 0) c.key: i,
  };
  if (!at.containsKey('exercise') || !at.containsKey('start') || !(at.containsKey('reps') || at.containsKey('seconds'))) throw const ImportException();
  final source = header.contains('exercise title')
      ? ImportSource.hevy
      : header.contains('set order')
          ? ImportSource.strong
          : at.containsKey('effort')
              ? ImportSource.own
              : ImportSource.other;
  final unitKnown = at.containsKey('kg') || at.containsKey('lb') || at.containsKey('weightUnit');
  final sessions = <String, ImportedWorkout>{};
  var skipped = 0;
  for (final r in rows.skip(1)) {
    String cell(String name) => at[name] == null || at[name]! >= r.length ? '' : r[at[name]!];
    final type = _type(cell('type'), cell('order'));
    // Strong intercala filas con el descanso y con la nota del ejercicio.
    if (type == null || normalize(cell('order')) == 'note') continue;
    final start = parseImportDate(cell('start'), cell('clock'));
    final name = cell('exercise');
    if (start == null || name.isEmpty) {
      skipped++;
      continue;
    }
    double? positive(String c) => switch (parseNum(cell(c))) { final v? when v > 0 => v, _ => null };
    final rowUnit = normalize(cell('weightUnit')).startsWith('lb') ? WeightUnit.lb : (cell('weightUnit').isEmpty ? unit : WeightUnit.kg);
    final kg = positive('kg') ?? switch (positive('lb')) { final v? => toKg(v, WeightUnit.lb), null => null } ?? switch (positive('weight')) { final v? => toKg(v, rowUnit), null => null };
    final distance = positive('distance');
    final miles = normalize(cell('distanceUnit')).startsWith('mi') || normalize(cell('distanceUnit')) == 'mi';
    final meters = positive('meters') ??
        switch (positive('km')) { final v? => v * 1000, null => null } ??
        switch (positive('miles')) { final v? => v * mPerMile, null => null } ??
        (distance == null ? null : (miles ? distance * mPerMile : (distance < 50 ? distance * 1000 : distance)));
    final rpe = positive('rpe');
    final set = StrengthSet(
      type: type,
      kg: kg,
      reps: positive('reps'),
      seconds: positive('seconds'),
      meters: meters,
      assistKg: positive('assist'),
      plates: positive('plate'),
      reserve: parseNum(cell('reserve'))?.round() ?? (rpe == null ? null : (10 - rpe).round().clamp(0, maxReserve)),
    );
    if (set.isEmpty) {
      skipped++;
      continue;
    }
    final title = cell('title');
    final w = sessions.putIfAbsent('$start|$title', () {
      final end = parseImportDate(cell('end'));
      final minutes = parseImportMinutes(cell('duration'));
      return ImportedWorkout(
        name: title,
        start: start,
        end: end != null && end.isAfter(start) ? end : (minutes == null || minutes <= 0 ? null : start.add(Duration(minutes: minutes))),
        note: cell('note'),
        rpe: parseNum(cell('effort'))?.round(),
      );
    });
    final group = cell('group').isEmpty ? null : cell('group');
    // El mismo ejercicio dos veces seguidas es uno solo; separado por otro, son dos partes.
    if (w.exercises.isEmpty || w.exercises.last.name != name) w.exercises.add(ImportedExercise(name, group: group));
    w.exercises.last.sets.add(set);
  }
  if (sessions.isEmpty) throw const ImportException();
  return ImportFile(
    source: source,
    workouts: sessions.values.toList()..sort((a, b) => a.start.compareTo(b.start)),
    skipped: skipped,
    unitKnown: unitKnown,
  );
}

// ---------------------------------------------------------------------------
// Calzar los nombres con el catálogo
// ---------------------------------------------------------------------------

/// Cómo se llaman en Hevy y en Strong los ejercicios más usados. Lo de entre paréntesis es
/// el equipo.
const _known = <String, String>{
  'bench press barbell': 'Barbell_Bench_Press_-_Medium_Grip',
  'bench press dumbbell': 'Dumbbell_Bench_Press',
  'bench press smith machine': 'Smith_Machine_Bench_Press',
  'incline bench press barbell': 'Barbell_Incline_Bench_Press_-_Medium_Grip',
  'incline bench press dumbbell': 'Incline_Dumbbell_Press',
  'decline bench press barbell': 'Decline_Barbell_Bench_Press',
  'decline bench press dumbbell': 'Decline_Dumbbell_Bench_Press',
  'bench press close grip barbell': 'Close-Grip_Barbell_Bench_Press',
  'close grip bench press barbell': 'Close-Grip_Barbell_Bench_Press',
  'chest press machine': 'Leverage_Chest_Press',
  'chest fly dumbbell': 'Dumbbell_Flyes',
  'chest fly machine': 'Butterfly',
  'butterfly pec deck': 'Butterfly',
  'pec deck machine': 'Butterfly',
  'cable fly crossovers': 'Cable_Crossover',
  'cable crossover': 'Cable_Crossover',
  'incline chest fly dumbbell': 'Incline_Dumbbell_Flyes',
  'push up': 'Pushups',
  'chest dip': 'Dips_-_Chest_Version',
  'triceps dip': 'Dips_-_Triceps_Version',
  'bench dip': 'Bench_Dips',
  'pull up': 'Pullups',
  'pull up assisted': 'Band_Assisted_Pull-Up',
  'chin up': 'Chin-Up',
  'pull up weighted': 'Weighted_Pull_Ups',
  'lat pulldown cable': 'Wide-Grip_Lat_Pulldown',
  'lat pulldown machine': 'Wide-Grip_Lat_Pulldown',
  'lat pulldown close grip cable': 'Close-Grip_Front_Lat_Pulldown',
  'bent over row barbell': 'Bent_Over_Barbell_Row',
  'bent over row dumbbell': 'Bent_Over_Two-Dumbbell_Row',
  'pendlay row barbell': 'Bent_Over_Barbell_Row',
  'dumbbell row': 'One-Arm_Dumbbell_Row',
  'bent over one arm row dumbbell': 'One-Arm_Dumbbell_Row',
  'seated cable row v grip cable': 'Seated_Cable_Rows',
  'seated cable row bar grip': 'Seated_Cable_Rows',
  'seated row cable': 'Seated_Cable_Rows',
  'seated row machine': 'Leverage_Iso_Row',
  'iso lateral row machine': 'Leverage_Iso_Row',
  't bar row': 'T-Bar_Row_with_Handle',
  'inverted row': 'Inverted_Row',
  'straight arm lat pulldown cable': 'Straight-Arm_Pulldown',
  'face pull': 'Face_Pull',
  'face pull cable': 'Face_Pull',
  'rear delt reverse fly dumbbell': 'Reverse_Flyes',
  'reverse fly dumbbell': 'Reverse_Flyes',
  'rear delt reverse fly machine': 'Reverse_Machine_Flyes',
  'reverse fly machine': 'Reverse_Machine_Flyes',
  'back extension hyperextension': 'Hyperextensions_Back_Extensions',
  'back extension': 'Hyperextensions_Back_Extensions',
  'squat barbell': 'Barbell_Squat',
  'full squat barbell': 'Barbell_Full_Squat',
  'front squat barbell': 'Front_Barbell_Squat',
  'squat smith machine': 'Smith_Machine_Squat',
  'squat dumbbell': 'Dumbbell_Squat',
  'squat bodyweight': 'Bodyweight_Squat',
  'goblet squat': 'Goblet_Squat',
  'goblet squat kettlebell': 'Goblet_Squat',
  'hack squat machine': 'Hack_Squat',
  'hack squat': 'Hack_Squat',
  'leg press machine': 'Leg_Press',
  'leg press': 'Leg_Press',
  'leg press horizontal machine': 'Leg_Press',
  'leg extension machine': 'Leg_Extensions',
  'lying leg curl machine': 'Lying_Leg_Curls',
  'seated leg curl machine': 'Seated_Leg_Curl',
  'deadlift barbell': 'Barbell_Deadlift',
  'romanian deadlift barbell': 'Romanian_Deadlift',
  'romanian deadlift dumbbell': 'Stiff-Legged_Dumbbell_Deadlift',
  'stiff leg deadlift barbell': 'Stiff-Legged_Barbell_Deadlift',
  'sumo deadlift': 'Sumo_Deadlift',
  'sumo deadlift barbell': 'Sumo_Deadlift',
  'deadlift trap bar': 'Trap_Bar_Deadlift',
  'good morning barbell': 'Good_Morning',
  'lunge barbell': 'Barbell_Lunge',
  'lunge dumbbell': 'Dumbbell_Lunges',
  'walking lunge dumbbell': 'Dumbbell_Lunges',
  'bulgarian split squat': 'Split_Squat_with_Dumbbells',
  'hip thrust barbell': 'Barbell_Hip_Thrust',
  'glute bridge barbell': 'Barbell_Glute_Bridge',
  'cable pull through': 'Pull_Through',
  'hip adduction machine': 'Thigh_Adductor',
  'hip adductor machine': 'Thigh_Adductor',
  'hip abduction machine': 'Thigh_Abductor',
  'hip abductor machine': 'Thigh_Abductor',
  'standing calf raise machine': 'Standing_Calf_Raises',
  'standing calf raise': 'Standing_Calf_Raises',
  'seated calf raise': 'Seated_Calf_Raise',
  'seated calf raise machine': 'Seated_Calf_Raise',
  'calf press on leg press': 'Calf_Press_On_The_Leg_Press_Machine',
  'calf press machine': 'Calf_Press_On_The_Leg_Press_Machine',
  'overhead press barbell': 'Standing_Military_Press',
  'standing military press barbell': 'Standing_Military_Press',
  'seated overhead press barbell': 'Barbell_Shoulder_Press',
  'shoulder press dumbbell': 'Dumbbell_Shoulder_Press',
  'seated overhead press dumbbell': 'Seated_Dumbbell_Press',
  'overhead press dumbbell': 'Dumbbell_Shoulder_Press',
  'arnold press dumbbell': 'Arnold_Dumbbell_Press',
  'seated shoulder press machine': 'Machine_Shoulder_Military_Press',
  'shoulder press machine': 'Machine_Shoulder_Military_Press',
  'push press': 'Push_Press',
  'lateral raise dumbbell': 'Side_Lateral_Raise',
  'lateral raise cable': 'Cable_Seated_Lateral_Raise',
  'front raise dumbbell': 'Front_Dumbbell_Raise',
  'upright row barbell': 'Upright_Barbell_Row',
  'shrug barbell': 'Barbell_Shrug',
  'shrug dumbbell': 'Dumbbell_Shrug',
  'bicep curl barbell': 'Barbell_Curl',
  'bicep curl dumbbell': 'Dumbbell_Bicep_Curl',
  'bicep curl cable': 'Standing_Biceps_Cable_Curl',
  'ez bar biceps curl': 'EZ-Bar_Curl',
  'hammer curl dumbbell': 'Hammer_Curls',
  'hammer curl cable': 'Cable_Hammer_Curls_-_Rope_Attachment',
  'preacher curl barbell': 'Preacher_Curl',
  'preacher curl machine': 'Machine_Preacher_Curls',
  'concentration curl': 'Concentration_Curls',
  'concentration curl dumbbell': 'Concentration_Curls',
  'seated incline curl dumbbell': 'Incline_Dumbbell_Curl',
  'incline curl dumbbell': 'Incline_Dumbbell_Curl',
  'triceps pushdown': 'Triceps_Pushdown',
  'triceps pushdown cable straight bar': 'Triceps_Pushdown',
  'triceps rope pushdown': 'Triceps_Pushdown_-_Rope_Attachment',
  'skullcrusher barbell': 'EZ-Bar_Skullcrusher',
  'triceps extension dumbbell': 'Standing_Dumbbell_Triceps_Extension',
  'overhead triceps extension cable': 'Cable_Rope_Overhead_Triceps_Extension',
  'triceps extension cable': 'Cable_Rope_Overhead_Triceps_Extension',
  'triceps kickback dumbbell': 'Tricep_Dumbbell_Kickback',
  'crunch': 'Crunches',
  'crunch cable': 'Cable_Crunch',
  'cable crunch': 'Cable_Crunch',
  'hanging leg raise': 'Hanging_Leg_Raise',
  'plank': 'Plank',
  'russian twist bodyweight': 'Russian_Twist',
  'ab wheel': 'Ab_Roller',
  'power clean': 'Power_Clean',
  'clean and jerk barbell': 'Clean_and_Jerk',
  'snatch barbell': 'Snatch',
  'kettlebell swing': 'One-Arm_Kettlebell_Swings',
  'farmers walk': 'Farmers_Walk',
};

/// Los ids que usa la tabla, para comprobar que existen en el catálogo.
Iterable<String> get importIds => _known.values;

const _equipment = {
  'barbell': 'barbell',
  'dumbbell': 'dumbbell',
  'cable': 'cable',
  'machine': 'machine',
  'smith machine': 'machine',
  'kettlebell': 'kettlebells',
  'bodyweight': 'body only',
  'band': 'bands',
  'ez bar': 'e-z curl bar',
};

class ExerciseMatch {
  const ExerciseMatch(this.exerciseId, {required this.sure});

  /// null si no se encontró nada parecido.
  final String? exerciseId;

  /// Es el mismo ejercicio; si no, es solo una propuesta que conviene revisar.
  final bool sure;
}

/// El ejercicio del catálogo que corresponde a un nombre del archivo.
ExerciseMatch matchExercise(String name, Iterable<Exercise> catalog, ExerciseIndex index) {
  final full = _key(name).replaceAll("'", '');
  if (_known[full] case final id? when catalog.any((e) => e.id == id)) return ExerciseMatch(id, sure: true);
  for (final e in catalog) {
    if (_key(e.name) == full || (e.nameEn.isNotEmpty && _key(e.nameEn) == full) || e.aliases.any((a) => _key(a) == full)) return ExerciseMatch(e.id, sure: true);
  }
  final inside = RegExp(r'\(([^)]*)\)').firstMatch(name)?.group(1);
  final equipment = inside == null ? null : _equipment[_key(inside)];
  final base = name.replaceAll(RegExp(r'\([^)]*\)'), '').trim();
  final results = index.search(query: base, limit: 30);
  final best = results.where((e) => equipment == null || e.equipment == equipment).firstOrNull ?? results.firstOrNull;
  return ExerciseMatch(best?.id, sure: false);
}

// ---------------------------------------------------------------------------
// Lo que se guardaría
// ---------------------------------------------------------------------------

/// Minutos de margen para dar por repetida una sesión con la misma hora de inicio.
const _sameStartMinutes = 2;

bool _exists(ImportedWorkout w, List<Workout> existing) =>
    existing.any((x) => (x.startedAt - w.start.millisecondsSinceEpoch).abs() <= _sameStartMinutes * 60000);

/// Las sesiones del archivo que todavía no están en el historial.
List<ImportedWorkout> newOnly(ImportFile file, List<Workout> existing) => [for (final w in file.workouts) if (!_exists(w, existing)) w];

/// Convierte las sesiones. `matches`: nombre en el archivo → id del ejercicio; los que no
/// están (o van a null) se dejan fuera.
List<NewWorkout> importedWorkouts(
  List<ImportedWorkout> workouts,
  Map<String, String?> matches,
  Exercise? Function(String id) exerciseOf, {
  required String fallbackName,
  WeightUnit unit = WeightUnit.kg,
}) {
  final out = <NewWorkout>[];
  for (final w in workouts) {
    final groups = <String, int>{};
    for (final e in w.exercises) {
      if (e.group != null) groups[e.group!] = (groups[e.group!] ?? 0) + 1;
    }
    final exercises = <WorkoutExercise>[];
    for (final e in w.exercises) {
      final id = matches[e.name];
      if (id == null) continue;
      final exercise = exerciseOf(id);
      final mode = _modeOf(e.sets, defaultLogMode(exercise));
      exercises.add(WorkoutExercise(
        exerciseId: id,
        name: exercise?.name ?? e.name,
        sets: e.sets,
        unit: unit,
        group: e.group != null && groups[e.group]! > 1 ? 'i${e.group}' : null,
        mode: mode,
        pair: mode == LogMode.weight && usesTwoDumbbells(exercise),
      ));
    }
    if (exercises.isEmpty) continue;
    final start = w.start.millisecondsSinceEpoch;
    out.add(NewWorkout(
      routineId: null,
      name: w.name.isEmpty ? fallbackName : w.name,
      date: toDateKey(w.start),
      startedAt: start,
      finishedAt: (w.end ?? w.start.add(const Duration(hours: 1))).millisecondsSinceEpoch,
      exercises: exercises,
      rpe: w.rpe,
      note: w.note,
    ));
  }
  return out;
}

LogMode _modeOf(List<StrengthSet> sets, LogMode usual) {
  bool any(double? Function(StrengthSet s) of) => sets.any((s) => (of(s) ?? 0) > 0);
  if (any((s) => s.plates)) return LogMode.plates;
  if (any((s) => s.assistKg)) return LogMode.assisted;
  if (!any((s) => s.reps)) return any((s) => s.seconds) ? LogMode.time : LogMode.distance;
  return usual == LogMode.bodyweight || (usual == LogMode.assisted && !any((s) => s.kg)) ? LogMode.bodyweight : LogMode.weight;
}
