/// Nombres que se repiten en toda la app: nutrientes, comidas, músculos y equipo.
library;

import '../core/body/energy.dart';
import '../core/body/measurements.dart';
import '../core/cardio/activity.dart';
import '../core/cardio/fueling.dart';
import '../core/common/normalize.dart';
import '../core/common/units.dart';
import '../core/nutrition/models.dart';
import '../core/nutrition/units.dart';
import '../core/strength/programs.dart';
import '../core/suggestions/profile.dart';
import '../core/suggestions/weekly_plan.dart';
import '../platform/capability.dart';

class TermsTexts {
  const TermsTexts();

  String macro(MacroKey k) => switch (k) {
        MacroKey.kcal => 'Calorías',
        MacroKey.protein => 'Proteína',
        MacroKey.carbs => 'Carbohidratos',
        MacroKey.fat => 'Grasa',
        MacroKey.fiber => 'Fibra',
      };

  /// Abreviatura para las filas con todos los nutrientes.
  String macroShort(MacroKey k) => switch (k) {
        MacroKey.kcal => 'kcal',
        MacroKey.protein => 'P',
        MacroKey.carbs => 'C',
        MacroKey.fat => 'G',
        MacroKey.fiber => 'Fib',
      };

  String meal(MealSlot m) => switch (m) {
        MealSlot.desayuno => 'Desayuno',
        MealSlot.almuerzo => 'Almuerzo',
        MealSlot.once => 'Once',
        MealSlot.cena => 'Cena',
        MealSlot.snack => 'Snack',
      };

  /// Partes del cuerpo, por su id en `muscleGroups`.
  Map<String, String> get parts => const {
        'pecho': 'Pecho',
        'espalda': 'Espalda',
        'hombros': 'Hombros',
        'brazos': 'Brazos',
        'piernas': 'Piernas',
        'gluteos': 'Glúteos',
        'core': 'Core',
      };

  /// Músculos, por su id en el catálogo.
  Map<String, String> get muscles => const {
        'abdominals': 'Abdominales',
        'abductors': 'Abductores',
        'adductors': 'Aductores',
        'biceps': 'Bíceps',
        'calves': 'Pantorrillas',
        'chest': 'Pecho',
        'forearms': 'Antebrazos',
        'glutes': 'Glúteos',
        'hamstrings': 'Isquiotibiales',
        'lats': 'Dorsales',
        'lower back': 'Zona lumbar',
        'middle back': 'Espalda media',
        'neck': 'Cuello',
        'quadriceps': 'Cuádriceps',
        'shoulders': 'Hombros',
        'traps': 'Trapecio',
        'triceps': 'Tríceps',
      };

  /// Equipo de un ejercicio, por su id en el catálogo.
  Map<String, String> get equipment => const {
        'bands': 'Bandas',
        'barbell': 'Barra',
        'body only': 'Peso corporal',
        'cable': 'Polea',
        'dumbbell': 'Mancuernas',
        'e-z curl bar': 'Barra Z',
        'exercise ball': 'Balón suizo',
        'foam roll': 'Rodillo',
        'kettlebells': 'Kettlebell',
        'machine': 'Máquina',
        'medicine ball': 'Balón medicinal',
        'other': 'Otro',
      };
  String get noEquipment => 'Sin equipo';

  // --- Porciones ---
  /// Una porción guardada con uno de los nombres de la app; las que escribió la persona
  /// quedan como las puso.
  String portion(String stored) => stored;

  String unit(Unit u) => switch (u) {
        Unit.g => 'g',
        Unit.ml => 'ml',
        Unit.unidad => 'unidad',
        Unit.porcion => 'porción',
        Unit.taza => 'taza',
        Unit.vaso => 'vaso',
        Unit.cda => 'cda',
        Unit.cdta => 'cdta',
        Unit.rebanada => 'rebanada',
        Unit.lata => 'lata',
        Unit.scoop => 'scoop',
      };

  String servings(String n, {required bool one}) => '$n ${one ? 'porción' : 'porciones'}';

  // --- Perfil deportivo ---
  String experience(Experience e) => switch (e) {
        Experience.beginner => 'Menos de 6 meses',
        Experience.intermediate => '6 meses a 2 años',
        Experience.advanced => 'Más de 2 años',
      };

  String trainingGoal(TrainingGoal g) => switch (g) {
        TrainingGoal.strength => 'Ser más fuerte',
        TrainingGoal.hypertrophy => 'Ganar músculo',
        TrainingGoal.both => 'Fuerza y músculo',
        TrainingGoal.endurance => 'Rendir en mi deporte de resistencia',
      };

  /// Con qué se puede entrenar.
  String gear(Equipment e) => switch (e) {
        Equipment.gym => 'Gimnasio completo',
        Equipment.dumbbells => 'Mancuernas y banco',
        Equipment.bodyweight => 'Peso corporal',
      };

  String cardioType(CardioType t) => switch (t) {
        CardioType.running => 'Correr',
        CardioType.cycling => 'Bicicleta',
        CardioType.swimming => 'Natación',
        CardioType.mixed => 'Mixto (HYROX, CrossFit…)',
      };

  String athleteGoal(AthleteGoal g) => switch (g) {
        AthleteGoal.strength => 'Ganar fuerza',
        AthleteGoal.muscle => 'Ganar músculo',
        AthleteGoal.hybrid => 'Fuerza y resistencia por igual',
        AthleteGoal.performance => 'Rendir mejor en mi deporte de resistencia',
        AthleteGoal.fatLoss => 'Bajar de peso',
      };

  String level(Level l) => switch (l) {
        Level.beginner => 'Principiante',
        Level.intermediate => 'Intermedio',
        Level.advanced => 'Avanzado',
      };

  String orientation(Orientation o) => switch (o) {
        Orientation.strength => 'Más fuerza',
        Orientation.balanced => 'Equilibrada',
        Orientation.endurance => 'Más resistencia',
      };

  // --- Cardio ---
  String discipline(Discipline d) => switch (d) {
        Discipline.running => 'Running',
        Discipline.cycling => 'Ciclismo',
        Discipline.trekking => 'Trekking',
        Discipline.other => 'Otro deporte',
      };

  String sport(OtherSport s) => switch (s) {
        OtherSport.elliptical => 'Elíptica',
        OtherSport.rowing => 'Remo',
        OtherSport.stairs => 'Escaladora',
        OtherSport.swimming => 'Natación',
        OtherSport.football => 'Fútbol',
        OtherSport.basketball => 'Básquetbol',
        OtherSport.volleyball => 'Vóleibol',
        OtherSport.tennis => 'Tenis',
        OtherSport.padel => 'Pádel',
        OtherSport.dance => 'Baile',
        OtherSport.martialArts => 'Artes marciales',
        OtherSport.jumpRope => 'Saltar la cuerda',
        OtherSport.walking => 'Caminata',
        OtherSport.another => 'Otro deporte',
      };

  /// La actividad como sustantivo: "tu carrera".
  String outing(Discipline d) => switch (d) {
        Discipline.running => 'carrera',
        Discipline.cycling => 'ruta en bici',
        Discipline.trekking => 'trekking',
        Discipline.other => 'sesión',
      };

  /// Título de una actividad sin nombre.
  String activityTitle(Discipline d, DayPart part) {
    final what = switch (d) { Discipline.running => 'Carrera', Discipline.cycling => 'Ruta en bici', Discipline.trekking => 'Trekking', Discipline.other => 'Sesión' };
    return switch (part) { DayPart.morning => '$what de la mañana', DayPart.afternoon => '$what de la tarde', DayPart.night => '$what de la noche' };
  }

  String intensity(CardioIntensity i) => switch (i) {
        CardioIntensity.easy => 'suave',
        CardioIntensity.long => 'larga',
        CardioIntensity.intervals => 'intervalos',
        CardioIntensity.race => 'carrera',
      };

  String intensityHint(CardioIntensity i) => switch (i) {
        CardioIntensity.easy => 'zona cómoda, puedes conversar',
        CardioIntensity.long => 'ritmo constante y cómodo',
        CardioIntensity.intervals => 'bloques intensos con pausas',
        CardioIntensity.race => 'para esto te preparaste',
      };

  String plannedDuration(PlannedDuration d) => switch (d) {
        PlannedDuration.under1h => 'Menos de 1 h',
        PlannedDuration.h1to2 => '1–2 h',
        PlannedDuration.h2to3 => '2–3 h',
        PlannedDuration.over3h => 'Más de 3 h',
      };

  /// Cómo cayó lo que se comió en la ruta.
  String fuelFeeling(FuelFeeling f) => switch (f) {
        FuelFeeling.heavy => 'Me cayó pesado',
        FuelFeeling.good => 'Bien',
        FuelFeeling.lowEnergy => 'Me faltó energía',
      };

  // --- Cuerpo ---
  String sex(Sex s) => switch (s) { Sex.female => 'Mujer', Sex.male => 'Hombre' };

  String figure(BodyFigure f) => switch (f) {
        BodyFigure.female => 'Femenina',
        BodyFigure.male => 'Masculina',
        BodyFigure.neutral => 'Neutra',
      };

  String measure(BodyMeasure m) => switch (m) {
        BodyMeasure.waist => 'Cintura',
        BodyMeasure.hip => 'Cadera',
        BodyMeasure.chest => 'Pecho',
        BodyMeasure.arm => 'Brazo',
        BodyMeasure.thigh => 'Muslo',
        BodyMeasure.neck => 'Cuello',
        BodyMeasure.calf => 'Pantorrilla',
      };

  /// Dónde medir, para que las medidas sean comparables entre sí.
  String measureHint(BodyMeasure m) => switch (m) {
        BodyMeasure.waist => 'A la altura del ombligo, sin apretar',
        BodyMeasure.hip => 'En la parte más ancha de los glúteos',
        BodyMeasure.chest => 'A la altura de los pezones, tras exhalar',
        BodyMeasure.arm => 'En la parte más ancha, relajado',
        BodyMeasure.thigh => 'En la parte más ancha, de pie',
        BodyMeasure.neck => 'Bajo la nuez',
        BodyMeasure.calf => 'En la parte más ancha, de pie',
      };

  /// Nombre largo de la unidad de peso.
  String weightUnit(WeightUnit u) => switch (u) { WeightUnit.kg => 'kilos', WeightUnit.lb => 'libras' };

  // --- Funciones del teléfono ---
  String capability(Capability c) => switch (c) {
        Capability.health => 'Apple Salud',
        Capability.pedometer => 'Podómetro',
        Capability.location => 'Ubicación',
        Capability.camera => 'Cámara',
        Capability.notifications => 'Notificaciones',
      };

  String capabilityPurpose(Capability c) => switch (c) {
        Capability.health => 'Pasos, frecuencia cardiaca y entrenamientos del reloj',
        Capability.pedometer => 'Pasos contados por el iPhone en tiempo real',
        Capability.location => 'Ruta, distancia, ritmo y desnivel de las actividades de cardio',
        Capability.camera => 'Escanear el código de barras de un alimento',
        Capability.notifications => 'Recordatorios de comidas, entrenamientos y racha',
      };
}

class TermsTextsEn implements TermsTexts {
  const TermsTextsEn();

  @override
  String macro(MacroKey k) => switch (k) {
        MacroKey.kcal => 'Calories',
        MacroKey.protein => 'Protein',
        MacroKey.carbs => 'Carbs',
        MacroKey.fat => 'Fat',
        MacroKey.fiber => 'Fiber',
      };

  @override
  String macroShort(MacroKey k) => switch (k) {
        MacroKey.kcal => 'kcal',
        MacroKey.protein => 'P',
        MacroKey.carbs => 'C',
        MacroKey.fat => 'F',
        MacroKey.fiber => 'Fib',
      };

  @override
  String meal(MealSlot m) => switch (m) {
        MealSlot.desayuno => 'Breakfast',
        MealSlot.almuerzo => 'Lunch',
        MealSlot.once => 'Afternoon tea',
        MealSlot.cena => 'Dinner',
        MealSlot.snack => 'Snack',
      };

  @override
  Map<String, String> get parts => const {
        'pecho': 'Chest',
        'espalda': 'Back',
        'hombros': 'Shoulders',
        'brazos': 'Arms',
        'piernas': 'Legs',
        'gluteos': 'Glutes',
        'core': 'Core',
      };

  @override
  Map<String, String> get muscles => const {
        'abdominals': 'Abs',
        'abductors': 'Abductors',
        'adductors': 'Adductors',
        'biceps': 'Biceps',
        'calves': 'Calves',
        'chest': 'Chest',
        'forearms': 'Forearms',
        'glutes': 'Glutes',
        'hamstrings': 'Hamstrings',
        'lats': 'Lats',
        'lower back': 'Lower back',
        'middle back': 'Middle back',
        'neck': 'Neck',
        'quadriceps': 'Quads',
        'shoulders': 'Shoulders',
        'traps': 'Traps',
        'triceps': 'Triceps',
      };

  @override
  Map<String, String> get equipment => const {
        'bands': 'Bands',
        'barbell': 'Barbell',
        'body only': 'Bodyweight',
        'cable': 'Cable',
        'dumbbell': 'Dumbbells',
        'e-z curl bar': 'EZ bar',
        'exercise ball': 'Exercise ball',
        'foam roll': 'Foam roller',
        'kettlebells': 'Kettlebell',
        'machine': 'Machine',
        'medicine ball': 'Medicine ball',
        'other': 'Other',
      };
  @override
  String get noEquipment => 'No equipment';

  @override
  String portion(String stored) => switch (normalize(stored)) {
        'unidad' => 'unit',
        'porcion' => 'serving',
        'pequeno' => 'small',
        'mediano' => 'medium',
        'grande' => 'large',
        'taza' => 'cup',
        'vaso' => 'glass',
        'cda' || 'cucharada' => 'tbsp',
        'cdta' || 'cucharadita' => 'tsp',
        'rebanada' => 'slice',
        'lamina' => 'slice',
        'lata' => 'can',
        'scoop' => 'scoop',
        'puñado' || 'punado' => 'handful',
        _ => stored,
      };

  @override
  String unit(Unit u) => switch (u) {
        Unit.g => 'g',
        Unit.ml => 'ml',
        Unit.unidad => 'unit',
        Unit.porcion => 'serving',
        Unit.taza => 'cup',
        Unit.vaso => 'glass',
        Unit.cda => 'tbsp',
        Unit.cdta => 'tsp',
        Unit.rebanada => 'slice',
        Unit.lata => 'can',
        Unit.scoop => 'scoop',
      };

  @override
  String servings(String n, {required bool one}) => '$n ${one ? 'serving' : 'servings'}';

  @override
  String experience(Experience e) => switch (e) {
        Experience.beginner => 'Less than 6 months',
        Experience.intermediate => '6 months to 2 years',
        Experience.advanced => 'More than 2 years',
      };

  @override
  String trainingGoal(TrainingGoal g) => switch (g) {
        TrainingGoal.strength => 'Get stronger',
        TrainingGoal.hypertrophy => 'Build muscle',
        TrainingGoal.both => 'Strength and muscle',
        TrainingGoal.endurance => 'Perform in my endurance sport',
      };

  @override
  String gear(Equipment e) => switch (e) {
        Equipment.gym => 'Full gym',
        Equipment.dumbbells => 'Dumbbells and a bench',
        Equipment.bodyweight => 'Bodyweight',
      };

  @override
  String cardioType(CardioType t) => switch (t) {
        CardioType.running => 'Running',
        CardioType.cycling => 'Cycling',
        CardioType.swimming => 'Swimming',
        CardioType.mixed => 'Mixed (HYROX, CrossFit…)',
      };

  @override
  String athleteGoal(AthleteGoal g) => switch (g) {
        AthleteGoal.strength => 'Gain strength',
        AthleteGoal.muscle => 'Build muscle',
        AthleteGoal.hybrid => 'Strength and endurance equally',
        AthleteGoal.performance => 'Perform better in my endurance sport',
        AthleteGoal.fatLoss => 'Lose weight',
      };

  @override
  String level(Level l) => switch (l) {
        Level.beginner => 'Beginner',
        Level.intermediate => 'Intermediate',
        Level.advanced => 'Advanced',
      };

  @override
  String orientation(Orientation o) => switch (o) {
        Orientation.strength => 'More strength',
        Orientation.balanced => 'Balanced',
        Orientation.endurance => 'More endurance',
      };

  @override
  String discipline(Discipline d) => switch (d) {
        Discipline.running => 'Running',
        Discipline.cycling => 'Cycling',
        Discipline.trekking => 'Hiking',
        Discipline.other => 'Other sport',
      };

  @override
  String sport(OtherSport s) => switch (s) {
        OtherSport.elliptical => 'Elliptical',
        OtherSport.rowing => 'Rowing',
        OtherSport.stairs => 'Stair climber',
        OtherSport.swimming => 'Swimming',
        OtherSport.football => 'Soccer',
        OtherSport.basketball => 'Basketball',
        OtherSport.volleyball => 'Volleyball',
        OtherSport.tennis => 'Tennis',
        OtherSport.padel => 'Padel',
        OtherSport.dance => 'Dancing',
        OtherSport.martialArts => 'Martial arts',
        OtherSport.jumpRope => 'Jump rope',
        OtherSport.walking => 'Walking',
        OtherSport.another => 'Other sport',
      };

  @override
  String outing(Discipline d) => switch (d) {
        Discipline.running => 'run',
        Discipline.cycling => 'ride',
        Discipline.trekking => 'hike',
        Discipline.other => 'session',
      };

  @override
  String activityTitle(Discipline d, DayPart part) {
    final when = switch (part) { DayPart.morning => 'Morning', DayPart.afternoon => 'Afternoon', DayPart.night => 'Night' };
    return '$when ${outing(d)}';
  }

  @override
  String intensity(CardioIntensity i) => switch (i) {
        CardioIntensity.easy => 'easy',
        CardioIntensity.long => 'long',
        CardioIntensity.intervals => 'intervals',
        CardioIntensity.race => 'race',
      };

  @override
  String intensityHint(CardioIntensity i) => switch (i) {
        CardioIntensity.easy => 'comfortable zone, you can hold a conversation',
        CardioIntensity.long => 'steady, comfortable pace',
        CardioIntensity.intervals => 'hard blocks with breaks',
        CardioIntensity.race => 'this is what you trained for',
      };

  @override
  String plannedDuration(PlannedDuration d) => switch (d) {
        PlannedDuration.under1h => 'Under 1 h',
        PlannedDuration.h1to2 => '1–2 h',
        PlannedDuration.h2to3 => '2–3 h',
        PlannedDuration.over3h => 'Over 3 h',
      };

  @override
  String fuelFeeling(FuelFeeling f) => switch (f) {
        FuelFeeling.heavy => 'It felt heavy',
        FuelFeeling.good => 'Good',
        FuelFeeling.lowEnergy => 'I ran low on energy',
      };

  @override
  String sex(Sex s) => switch (s) { Sex.female => 'Female', Sex.male => 'Male' };

  @override
  String figure(BodyFigure f) => switch (f) {
        BodyFigure.female => 'Feminine',
        BodyFigure.male => 'Masculine',
        BodyFigure.neutral => 'Neutral',
      };

  @override
  String measure(BodyMeasure m) => switch (m) {
        BodyMeasure.waist => 'Waist',
        BodyMeasure.hip => 'Hips',
        BodyMeasure.chest => 'Chest',
        BodyMeasure.arm => 'Arm',
        BodyMeasure.thigh => 'Thigh',
        BodyMeasure.neck => 'Neck',
        BodyMeasure.calf => 'Calf',
      };

  @override
  String measureHint(BodyMeasure m) => switch (m) {
        BodyMeasure.waist => 'At belly button height, without squeezing',
        BodyMeasure.hip => 'Around the widest part of your glutes',
        BodyMeasure.chest => 'At nipple height, after breathing out',
        BodyMeasure.arm => 'Around the widest part, relaxed',
        BodyMeasure.thigh => 'Around the widest part, standing',
        BodyMeasure.neck => "Below the Adam's apple",
        BodyMeasure.calf => 'Around the widest part, standing',
      };

  @override
  String weightUnit(WeightUnit u) => switch (u) { WeightUnit.kg => 'kilograms', WeightUnit.lb => 'pounds' };

  @override
  String capability(Capability c) => switch (c) {
        Capability.health => 'Apple Health',
        Capability.pedometer => 'Pedometer',
        Capability.location => 'Location',
        Capability.camera => 'Camera',
        Capability.notifications => 'Notifications',
      };

  @override
  String capabilityPurpose(Capability c) => switch (c) {
        Capability.health => 'Steps, heart rate and watch workouts',
        Capability.pedometer => 'Steps counted live by your iPhone',
        Capability.location => 'Route, distance, pace and elevation for cardio activities',
        Capability.camera => "Scan a food's barcode",
        Capability.notifications => 'Reminders for meals, workouts and your streak',
      };
}
