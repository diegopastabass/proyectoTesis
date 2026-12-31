/// Plan semanal sugerido y sus razones.
library;

import '../core/cardio/activity.dart';
import '../core/strength/programs.dart';
import '../core/suggestions/profile.dart';
import '../core/suggestions/weekly_plan.dart';

class PlanTexts {
  const PlanTexts();

  // --- Sesiones ---
  String cardioTitle(Discipline d, CardioIntensity i) => switch (i) {
        CardioIntensity.intervals => '${_sport(d)}: intervalos',
        CardioIntensity.long => '${_sport(d)} largo',
        CardioIntensity.easy => d == Discipline.trekking ? 'Caminata o trekking suave' : '${_sport(d)} suave',
        CardioIntensity.race => 'Carrera',
      };
  static String _sport(Discipline d) => switch (d) { Discipline.running => 'Running', Discipline.cycling => 'Ciclismo', Discipline.trekking => 'Trekking', Discipline.other => 'Cardio' };

  String get withLegs => 'con pierna';
  String get noHeavyLegs => 'sin pierna pesada';
  String get apart => 'separada 6 h de la otra sesión';

  String whyLevel(Level level, Experience experience) => switch (experience) {
        Experience.beginner => 'Nivel principiante: llevas menos de 6 meses entrenando.',
        Experience.intermediate => 'Nivel intermedio: llevas entre 6 meses y 2 años entrenando.',
        Experience.advanced => 'Nivel avanzado: llevas más de 2 años entrenando.',
      };
  String whyStrengthGoal(String goal) => 'Orientación a la fuerza: tu objetivo es ${goal.toLowerCase()}, con el cardio como complemento.';
  String whyProgram(String program, String forWhom) => 'Fuerza: $program. $forWhom';
  String whyLongWeekday(int weekday) =>
      'La sesión larga quedó el ${const ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'][weekday - 1]} para respetar las otras reglas; '
      'muévela si el fin de semana te acomoda más.';
  String fitsDays(int days) => 'Calza con tus $days días de fuerza';
  String oneDayFree(int days) => 'Con $days días te queda uno libre';
  String get hardForBeginners => 'Exigente para quien recién empieza';
  String get madeForBeginners => 'Pensado para quien recién empieza';
  String matchesGoal(String goal) => 'Apunta a tu objetivo: $goal';
  String tooLong(int minutes) => 'Sesiones de unos $minutes min, más de lo que tienes';
  String easyOnLegs(int days) => 'Poca fatiga de pierna: convive con $days días de cardio';
  String capForBeginners(int days) => 'Para empezar, $days días de fuerza bastan: progresarás igual y te recuperarás mejor.';
  String capForCardio(int cardioDays, int days) => 'Con $cardioDays días de cardio te sugerimos $days días de fuerza: más días suman fatiga sin sumar resultados.';
  String get sameDayTip => 'Si haces fuerza y cardio el mismo día, sepáralos al menos 6 horas; si no se puede, cardio primero y fuerza después.';
  String get hardRun => 'tu fondo o tus series de carrera';
  String get hardRide => 'tu salida larga o tus intervalos en bici';
  String get hardSwim => 'tu sesión de natación más exigente';
  String get hardRace => 'tu sesión de competencia o simulacro';
  String avoidLegs(String session) => 'Evita la pierna pesada el día antes de $session.';
  String get eatEnough => 'Con tanto cardio, cuida comer suficiente: un déficit grande frena la ganancia de fuerza y músculo.';
  String get heavyLowReps => 'Pocas repeticiones con carga alta mejoran la economía de carrera sin ganar mucho peso.';
  String get whyStrengthOnly => 'Orientación a la fuerza: no indicaste deportes de resistencia.';
  String get whyFatLoss => 'Orientación equilibrada: para bajar de peso conviene sumar cardio sin dejar la fuerza, que ayuda a conservar el músculo.';
  String get whyBalanced => 'Orientación equilibrada: buscas mejorar en fuerza y en resistencia.';
  String get whyEndurance => 'Orientación a la resistencia: tu deporte es la prioridad y la fuerza lo apoya con pocas sesiones.';
  String get whyFourDays => 'Para empezar, 4 días de fuerza bastan: progresarás igual y te recuperarás mejor.';
  String get whySharedDay => 'Un día junta fuerza y cardio: hazlos separados al menos 6 horas para que interfieran menos.';
  String get sourceConcurrent => 'Revisión de metaanálisis sobre entrenamiento concurrente';
  String get sourceInterference => 'Guía de entrenamiento concurrente';
  String get sourceSessionRpe => 'Foster et al., 2001 (carga por RPE de la sesión)';
  String get sourceStrengthRpe => 'Day et al., 2004 (RPE en fuerza)';
  String get sourceAdherence => 'Rhodes et al., 2017 (adherencia a la fuerza)';
  String get sourceWorkloadRatio => 'Gabbett, 2016 (carga reciente y habitual)';
  String get sourceRatioLimits => 'Impellizzeri et al., 2020 (límites de esa comparación)';
  String get sourcePersonalization => 'Tong et al., 2021 (personalización)';
  String get sourceOwn => 'Regla propia de la app';
  String get whyEasyCardio => 'La mayor parte del cardio es suave y hay a lo más una sesión intensa: así sumas volumen sin acumular tanta fatiga.';
  String get whyApart => 'Fuerza y cardio van en días distintos o separados al menos 6 horas, para reducir la interferencia entre ambos.';
  String get whyLegs => 'No hay pierna pesada el día antes (ni el mismo día) de tu sesión larga o de intervalos.';
  String whyLegsClose(String days) => 'Con tus días no se pudo evitar pierna pesada cerca de una sesión exigente ($days): si llegas cansado, baja la carga de las piernas ese día.';
  String get whyLongWeekend => 'La sesión larga va el fin de semana, cuando suele haber más tiempo.';
  String programConfirm(int count, String names, String days) => 'Se crearán $count rutinas ($names) y quedará como tu programa. Días sugeridos: $days; puedes cambiarlos en Ajustes › Notificaciones.';
  String get useProgram => 'Usar programa';
  String programReady(int count) => 'Programa listo: $count rutinas creadas';
  String get programsTitle => 'Programas sugeridos';
  String get programsIntro => 'Responde y te sugerimos un programa. Al elegirlo se crean sus rutinas y la app te dice cuál toca cada día.';
  String get qStrengthDays => '¿Cuántos días a la semana quieres entrenar fuerza?';
  String nDays(int days) => '$days días';
  String get qStrengthTime => '¿Cuánto llevas entrenando fuerza?';
  String get qGoal => '¿Qué buscas?';
  String get qSessionTime => '¿Cuánto tiempo tienes por sesión?';
  String get ninetyOrMore => '90 min o más';
  String upTo(int minutes) => 'Hasta $minutes min';
  String get qEquipment => '¿Con qué equipo cuentas?';
  String get qCardioDays => '¿Cuántos días a la semana haces cardio?';
  String get none => 'Ninguno';
  String get sixOrMore => '6 o más';
  String get qCardioType => '¿Qué cardio haces?';
  String get suggestedForYou => 'Sugeridos para ti';
  String get noPrograms => 'Sin programas para esa combinación';
  String get noProgramsHint => 'Prueba con otro equipo o con menos días por semana.';
  String get strengthAndCardio => 'Fuerza y cardio';
  String get allLevels => 'todos los niveles';
  String get bestMatch => 'MEJOR OPCIÓN';
  String programLine(int days, int minutes, String levels) => '$days días · ~$minutes min · $levels';
  String seeRoutines(int count) => 'Ver rutinas ($count)';
  String get isCurrentProgram => 'Es tu programa actual';
  String get useThisProgram => 'Usar este programa';
  String levels(Iterable<Experience> levels) => [for (final l in levels) switch (l) { Experience.beginner => 'principiante', Experience.intermediate => 'intermedio', Experience.advanced => 'avanzado' }].join(' a ');
}

class PlanTextsEn implements PlanTexts {
  const PlanTextsEn();

  // --- Sesiones ---
  @override
  String cardioTitle(Discipline d, CardioIntensity i) => switch (i) {
        CardioIntensity.intervals => switch (d) { Discipline.running => 'Running intervals', Discipline.cycling => 'Cycling intervals', Discipline.trekking => 'Hiking intervals', Discipline.other => 'Cardio intervals' },
        CardioIntensity.long => 'Long ${_outing(d)}',
        CardioIntensity.easy => d == Discipline.trekking ? 'Walk or easy hike' : 'Easy ${_outing(d)}',
        CardioIntensity.race => 'Race',
      };
  static String _outing(Discipline d) => switch (d) { Discipline.running => 'run', Discipline.cycling => 'ride', Discipline.trekking => 'hike', Discipline.other => 'cardio' };

  @override
  String get withLegs => 'with legs';
  @override
  String get noHeavyLegs => 'no heavy legs';
  @override
  String get apart => '6 h apart from the other session';

  @override
  String whyLevel(Level level, Experience experience) => switch (experience) {
        Experience.beginner => "Beginner level: you've been training for less than 6 months.",
        Experience.intermediate => "Intermediate level: you've been training for 6 months to 2 years.",
        Experience.advanced => "Advanced level: you've been training for more than 2 years.",
      };
  @override
  String whyStrengthGoal(String goal) => 'Focused on strength: your goal is to ${goal.toLowerCase()}, with cardio as a complement.';
  @override
  String whyProgram(String program, String forWhom) => 'Strength: $program. $forWhom';
  @override
  String whyLongWeekday(int weekday) =>
      'The long session landed on ${const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][weekday - 1]} to respect the other rules; '
      'move it if the weekend suits you better.';

  @override
  String fitsDays(int days) => 'Fits your $days strength days';
  @override
  String oneDayFree(int days) => 'With $days days you have one free';
  @override
  String get hardForBeginners => "Demanding if you're just starting out";
  @override
  String get madeForBeginners => 'Made for people who are just starting out';
  @override
  String matchesGoal(String goal) => 'Matches your goal: $goal';
  @override
  String tooLong(int minutes) => 'Sessions of about $minutes min, more than you have';
  @override
  String easyOnLegs(int days) => 'Little leg fatigue: works alongside $days days of cardio';
  @override
  String capForBeginners(int days) => "To begin with, $days days of strength are enough: you'll progress the same and recover better.";
  @override
  String capForCardio(int cardioDays, int days) => 'With $cardioDays days of cardio we suggest $days days of strength: more days add fatigue without adding results.';
  @override
  String get sameDayTip => "If you do strength and cardio on the same day, leave at least 6 hours between them; if you can't, do cardio first and strength later.";
  @override
  String get hardRun => 'your long run or running intervals';
  @override
  String get hardRide => 'your long ride or cycling intervals';
  @override
  String get hardSwim => 'your hardest swim';
  @override
  String get hardRace => 'your race or race simulation';
  @override
  String avoidLegs(String session) => 'Avoid heavy leg work the day before $session.';
  @override
  String get eatEnough => 'With this much cardio, make sure you eat enough: a large deficit holds back strength and muscle gains.';
  @override
  String get heavyLowReps => 'Low reps with heavy loads improve running economy without adding much weight.';
  @override
  String get whyStrengthOnly => "Focused on strength: you didn't pick any endurance sports.";
  @override
  String get whyFatLoss => 'Balanced: to lose weight it helps to add cardio without dropping strength, which helps you keep muscle.';
  @override
  String get whyBalanced => 'Balanced: you want to improve both strength and endurance.';
  @override
  String get whyEndurance => 'Focused on endurance: your sport comes first, and strength supports it with a few sessions.';
  @override
  String get whyFourDays => "To begin with, 4 days of strength are enough: you'll progress the same and recover better.";
  @override
  String get whySharedDay => 'One day has both strength and cardio: do them at least 6 hours apart so they interfere less.';
  @override
  String get sourceConcurrent => 'Review of meta-analyses on concurrent training';
  @override
  String get sourceInterference => 'Concurrent training guide';
  @override
  String get sourceSessionRpe => 'Foster et al., 2001 (load from session RPE)';
  @override
  String get sourceStrengthRpe => 'Day et al., 2004 (RPE in strength)';
  @override
  String get sourceAdherence => 'Rhodes et al., 2017 (adherence to strength training)';
  @override
  String get sourceWorkloadRatio => 'Gabbett, 2016 (recent and usual load)';
  @override
  String get sourceRatioLimits => 'Impellizzeri et al., 2020 (limits of that comparison)';
  @override
  String get sourcePersonalization => 'Tong et al., 2021 (personalization)';
  @override
  String get sourceOwn => "The app's own rule";
  @override
  String get whyEasyCardio => 'Most of the cardio is easy, with one hard session at most: you add volume without piling up as much fatigue.';
  @override
  String get whyApart => 'Strength and cardio go on different days or at least 6 hours apart, to reduce interference between them.';
  @override
  String get whyLegs => "There's no heavy leg work the day before (or on the day of) your long or interval session.";
  @override
  String whyLegsClose(String days) => "With your days, heavy leg work near a hard session couldn't be avoided ($days): if you're tired, lighten your leg work that day.";
  @override
  String get whyLongWeekend => "The long session goes on the weekend, when there's usually more time.";
  @override
  String programConfirm(int count, String names, String days) => '$count routines will be created ($names) and this will be your program. Suggested days: $days; you can change them in Settings › Notifications.';
  @override
  String get useProgram => 'Use program';
  @override
  String programReady(int count) => 'Program ready: $count routines created';
  @override
  String get programsTitle => 'Suggested programs';
  @override
  String get programsIntro => "Answer a few questions and we'll suggest a program. When you pick one, its routines are created and the app tells you which one is next each day.";
  @override
  String get qStrengthDays => 'How many days a week do you want to train strength?';
  @override
  String nDays(int days) => '$days days';
  @override
  String get qStrengthTime => 'How long have you been strength training?';
  @override
  String get qGoal => 'What are you after?';
  @override
  String get qSessionTime => 'How much time do you have per session?';
  @override
  String get ninetyOrMore => '90 min or more';
  @override
  String upTo(int minutes) => 'Up to $minutes min';
  @override
  String get qEquipment => 'What equipment do you have?';
  @override
  String get qCardioDays => 'How many days a week do you do cardio?';
  @override
  String get none => 'None';
  @override
  String get sixOrMore => '6 or more';
  @override
  String get qCardioType => 'What cardio do you do?';
  @override
  String get suggestedForYou => 'Suggested for you';
  @override
  String get noPrograms => 'No programs for that combination';
  @override
  String get noProgramsHint => 'Try other equipment or fewer days per week.';
  @override
  String get strengthAndCardio => 'Strength and cardio';
  @override
  String get allLevels => 'all levels';
  @override
  String get bestMatch => 'BEST MATCH';
  @override
  String programLine(int days, int minutes, String levels) => '$days days · ~$minutes min · $levels';
  @override
  String seeRoutines(int count) => 'See routines ($count)';
  @override
  String get isCurrentProgram => 'This is your current program';

  @override
  String get useThisProgram => 'Use this program';

  @override
  String levels(Iterable<Experience> levels) => [for (final l in levels) switch (l) { Experience.beginner => 'beginner', Experience.intermediate => 'intermediate', Experience.advanced => 'advanced' }].join(' to ');
}
