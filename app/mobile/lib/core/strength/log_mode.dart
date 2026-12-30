/// Cómo se anota cada ejercicio (R22.9, R22.14, R22.16): modo por defecto, mancuernas,
/// peso del cuerpo, tiempo y repeticiones en reserva.
library;

import '../common/numbers.dart';
import '../common/units.dart';
import 'gyms.dart';
import 'models.dart';
import 'stats.dart';

// ---------------------------------------------------------------------------
// Modo por defecto
// ---------------------------------------------------------------------------

/// Ejercicios del catálogo que se sostienen en vez de repetirse.
const timedExercises = {
  'Plank',
  'Side_Bridge',
  'Isometric_Chest_Squeezes',
  'Isometric_Neck_Exercise_-_Front_And_Back',
  'Isometric_Neck_Exercise_-_Sides',
  'Isometric_Wipers',
  'Battling_Ropes',
  'Mountain_Climbers',
  'Flutter_Kicks',
  'Plate_Pinch',
  'Standing_Olympic_Plate_Hand_Squeeze',
  'Balance_Board',
  'Fast_Skipping',
  'Rope_Climb',
  'Downward_Facing_Balance',
  'Crucifix',
  'Linear_Acceleration_Wall_Drill',
};

/// Los que se hacen caminando o empujando una distancia.
const distanceExercises = {
  'Farmers_Walk',
  'Rickshaw_Carry',
  'Yoke_Walk',
  'Sled_Push',
  'Sled_Drag_-_Harness',
  'Backward_Drag',
  'Bear_Crawl_Sled_Drags',
  'Conans_Wheel',
  'Forward_Drag_with_Press',
  'Sled_Overhead_Backward_Walk',
  'Carioca_Quick_Step',
};

/// Parte del peso corporal que se mueve en cada repetición. En dominadas y fondos, todo el
/// cuerpo; en las flexiones, lo que midieron Wurm et al. (2010) según la altura de pies y
/// manos: 64 % en la normal, 70 % con los pies en alto y 55 % con las manos en alto. El
/// resto de los ejercicios sin peso cuenta sus series, pero no suma kilos.
const _bodyShare = {
  'Pullups': 1.0,
  'Chin-Up': 1.0,
  'V-Bar_Pullup': 1.0,
  'Wide-Grip_Rear_Pull-Up': 1.0,
  'Weighted_Pull_Ups': 1.0,
  'Muscle_Up': 1.0,
  'Kipping_Muscle_Up': 1.0,
  'Mixed_Grip_Chin': 1.0,
  'One_Arm_Chin-Up': 1.0,
  'Side_To_Side_Chins': 1.0,
  'Gironda_Sternum_Chins': 1.0,
  'London_Bridges': 1.0,
  'Rocky_Pull-Ups_Pulldowns': 1.0,
  'Band_Assisted_Pull-Up': 1.0,
  'Dips_-_Chest_Version': 1.0,
  'Dips_-_Triceps_Version': 1.0,
  'Parallel_Bar_Dip': 1.0,
  'Ring_Dips': 1.0,
  'Handstand_Push-Ups': 1.0,
  'Pushups': 0.64,
  'Push-Up_Wide': 0.64,
  'Push-Ups_-_Close_Triceps_Position': 0.64,
  'Pushups_Close_and_Wide_Hand_Positions': 0.64,
  'Clock_Push-Up': 0.64,
  'Close-Grip_Push-Up_off_of_a_Dumbbell': 0.64,
  'Plyo_Push-up': 0.64,
  'Suspended_Push-Up': 0.64,
  'Single-Arm_Push-Up': 0.64,
  'Push_Up_to_Side_Plank': 0.64,
  'Push-Ups_With_Feet_Elevated': 0.7,
  'Decline_Push-Up': 0.7,
  'Push-Ups_With_Feet_On_An_Exercise_Ball': 0.7,
  'Incline_Push-Up': 0.55,
  'Incline_Push-Up_Close-Grip': 0.55,
  'Incline_Push-Up_Medium': 0.55,
  'Incline_Push-Up_Reverse_Grip': 0.55,
  'Incline_Push-Up_Wide': 0.55,
};

double? bodyShare(String exerciseId) => _bodyShare[exerciseId];

/// Los ids que usan estas tablas, para comprobar que existen en el catálogo.
Set<String> get logModeIds => {...timedExercises, ...distanceExercises, ..._bodyShare.keys, ..._oneDumbbell};

/// Con qué modo se anota un ejercicio mientras la persona no elija otro.
LogMode defaultLogMode(Exercise? e) {
  if (e == null) return LogMode.weight;
  if (timedExercises.contains(e.id)) return LogMode.time;
  if (distanceExercises.contains(e.id)) return LogMode.distance;
  if (e.id == 'Band_Assisted_Pull-Up') return LogMode.assisted;
  return e.equipment == 'body only' || bodyShare(e.id) != null ? LogMode.bodyweight : LogMode.weight;
}

// ---------------------------------------------------------------------------
// Mancuernas
// ---------------------------------------------------------------------------

/// Ejercicios con mancuerna que usan una sola (los «One-Arm» se reconocen por su id).
const _oneDumbbell = {
  'Bent-Arm_Dumbbell_Pullover',
  'Straight-Arm_Dumbbell_Pullover',
  'Calf_Raise_On_A_Dumbbell',
  'Close-Grip_Dumbbell_Press',
  'Concentration_Curls',
  'Standing_Concentration_Curl',
  'Dumbbell_Lying_Pronation',
  'Dumbbell_Lying_Supination',
  'Dumbbell_Seated_Box_Jump',
  'Dumbbell_Seated_One-Leg_Calf_Raise',
  'Dumbbell_Side_Bend',
  'External_Rotation',
  'Plie_Dumbbell_Squat',
  'Seated_Triceps_Press',
  'Single_Dumbbell_Raise',
  'Standing_Dumbbell_Triceps_Extension',
  'Vertical_Swing',
};

/// ¿Se hace con dos mancuernas? El volumen cuenta entonces las dos.
bool usesTwoDumbbells(Exercise? e) =>
    e != null && e.equipment == 'dumbbell' && !_oneDumbbell.contains(e.id) && !e.id.contains('One-Arm') && !e.id.contains('One_Arm');

// ---------------------------------------------------------------------------
// Lo que elige la persona
// ---------------------------------------------------------------------------

/// Preferencias sobre los ejercicios (`settings/exercises`).
class ExercisePrefs {
  const ExercisePrefs({this.favorites = const {}, this.modes = const {}, this.pairs = const {}, this.sumDumbbells = false, this.askReserve = true});

  factory ExercisePrefs.fromMap(Map<String, dynamic> data) {
    Map<String, T> map<T>(Object? raw, T? Function(Object? v) of) => {
          if (raw is Map)
            for (final e in raw.entries) '${e.key}': ?of(e.value),
        };
    return ExercisePrefs(
      favorites: {for (final id in data['favorites'] as List? ?? const []) '$id'},
      modes: map(data['modes'], (v) => LogMode.values.where((m) => m.name == v).firstOrNull),
      pairs: map(data['pairs'], (v) => v is bool ? v : null),
      sumDumbbells: data['sumDumbbells'] as bool? ?? false,
      askReserve: data['askReserve'] as bool? ?? true,
    );
  }

  final Set<String> favorites;

  /// Modo elegido a mano para un ejercicio.
  final Map<String, LogMode> modes;

  /// Una o dos mancuernas, si se corrigió lo que supone la app.
  final Map<String, bool> pairs;

  /// El peso de las mancuernas se anota como la suma de las dos (D09).
  final bool sumDumbbells;

  /// Preguntar cuántas repeticiones quedaban en la última serie (D10).
  final bool askReserve;

  LogMode modeOf(String id, Exercise? e) => modes[id] ?? defaultLogMode(e);

  bool pairOf(String id, Exercise? e) => pairs[id] ?? usesTwoDumbbells(e);

  /// Cuántas mancuernas suma el peso que se muestra: 2 si se anota la suma.
  double factorOf(String id, Exercise? e) => sumDumbbells && pairOf(id, e) ? 2 : 1;

  ExercisePrefs copyWith({Set<String>? favorites, Map<String, LogMode>? modes, Map<String, bool>? pairs, bool? sumDumbbells, bool? askReserve}) => ExercisePrefs(
        favorites: favorites ?? this.favorites,
        modes: modes ?? this.modes,
        pairs: pairs ?? this.pairs,
        sumDumbbells: sumDumbbells ?? this.sumDumbbells,
        askReserve: askReserve ?? this.askReserve,
      );

  ExercisePrefs toggleFavorite(String id) => copyWith(favorites: favorites.contains(id) ? ({...favorites}..remove(id)) : {...favorites, id});

  Map<String, dynamic> toMap() => {
        'favorites': favorites.toList(),
        'modes': {for (final e in modes.entries) e.key: e.value.name},
        'pairs': pairs,
        'sumDumbbells': sumDumbbells,
        'askReserve': askReserve,
      };
}

/// Cómo se anota un ejercicio en esta sesión, una vez resuelto todo lo anterior.
class ExerciseSetup {
  const ExerciseSetup({this.unit = WeightUnit.kg, this.mode = LogMode.weight, this.pair = false, this.sum = false});

  final WeightUnit unit;
  final LogMode mode;
  final bool pair;
  final bool sum;
}

/// Lo que se arma con discos o mancuernas del gimnasio: su unidad es la del lugar.
const _freeWeights = {'barbell', 'dumbbell', 'e-z curl bar', 'kettlebells'};

/// Resuelve la unidad y el modo de un ejercicio: primero lo que dice el gimnasio (la
/// máquina tiene su unidad), después la rutina, la última vez y lo preferido.
ExerciseSetup setupFor(
  String id,
  Exercise? exercise, {
  required List<Workout> workouts,
  required ExercisePrefs prefs,
  Gym? gym,
  WeightUnit preferred = WeightUnit.kg,
  WeightUnit? routineUnit,
  LogMode? routineMode,
}) {
  final machine = gym?.machines[id];
  final free = _freeWeights.contains(exercise?.equipment);
  final unit = machine?.unit ?? (free ? gym?.unit : null) ?? routineUnit ?? lastUnitFor(workouts, id) ?? gym?.unit ?? preferred;
  final mode = machine == MachineUnit.plates ? LogMode.plates : routineMode ?? prefs.modeOf(id, exercise);
  final pair = mode == LogMode.weight && prefs.pairOf(id, exercise);
  return ExerciseSetup(unit: unit, mode: mode, pair: pair, sum: pair && prefs.sumDumbbells);
}

/// Kilos del cuerpo que se mueven en cada repetición, con el peso de ese día.
double? bodyKgFor(String id, LogMode mode, double? weightKg) {
  if (weightKg == null || weightKg <= 0 || (mode != LogMode.bodyweight && mode != LogMode.assisted)) return null;
  final share = bodyShare(id);
  return share == null ? null : round1(weightKg * share);
}

// ---------------------------------------------------------------------------
// Tiempo
// ---------------------------------------------------------------------------

/// "45" → 45 s; "1:30" → 90 s; "90" → 90 s. null si está vacío o no es un tiempo.
double? parseSeconds(String text) {
  final t = text.trim();
  if (t.isEmpty) return null;
  final parts = t.split(':');
  if (parts.length > 3) return null;
  var total = 0;
  for (final p in parts) {
    final n = int.tryParse(p.isEmpty ? '0' : p);
    if (n == null || n < 0) return null;
    total = total * 60 + n;
  }
  return total.toDouble();
}

/// 45 → "0:45"; 90 → "1:30"; 3723 → "1:02:03".
String secondsText(double seconds) {
  final s = seconds.round();
  String two(int n) => n.toString().padLeft(2, '0');
  final h = s ~/ 3600, m = s % 3600 ~/ 60;
  return h > 0 ? '$h:${two(m)}:${two(s % 60)}' : '$m:${two(s % 60)}';
}

/// Lo que se ve al escribir solo con números: desde el tercero, los dos últimos son los
/// segundos ("130" se lee 1:30), así no hay que buscar los dos puntos en el teclado.
String typedTime(String text) {
  final digits = text.replaceAll(RegExp('[^0-9]'), '').replaceFirst(RegExp('^0+(?=[0-9]{3})'), '');
  if (digits.length < 3) return digits;
  final cut = digits.length > 6 ? digits.substring(digits.length - 6) : digits;
  final seconds = cut.substring(cut.length - 2);
  final rest = cut.substring(0, cut.length - 2);
  return rest.length > 2 ? '${rest.substring(0, rest.length - 2)}:${rest.substring(rest.length - 2)}:$seconds' : '$rest:$seconds';
}

// ---------------------------------------------------------------------------
// Repeticiones en reserva
// ---------------------------------------------------------------------------

/// "Cuatro o más": hasta ahí se pregunta.
const maxReserve = 4;

/// Esfuerzo de la serie en la escala RPE: 2 en reserva es RPE 8.
int reserveToRpe(int reserve) => 10 - reserve;
