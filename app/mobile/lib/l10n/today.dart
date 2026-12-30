/// Pantalla «Hoy»: tarjetas, sugerencia de entrenamiento y mapa corporal pequeño.
library;

class TodayTexts {
  const TodayTexts();

  // --- Tarjetas ---
  String get food => 'Comida';
  String get training => 'Entrenamiento';
  String get muscles => 'Músculos';
  String get steps => 'Pasos';
  String get water => 'Agua';
  String get streak => 'Racha';
  String get weight => 'Peso';

  // --- Personalizar ---
  String get customize => 'Personalizar Hoy';
  String get customizeHint => 'Elige qué ver. Arrastra una fila desde su asa para cambiar el orden.';
  String get restoreOrder => 'Volver al orden original';
  String get emptyTitle => 'Ocultaste todas las tarjetas';
  String get emptyText => 'Elige qué quieres ver en esta pantalla.';

  // --- Entrenamiento ---
  String get inProgress => 'En curso';
  String get backToWorkout => 'Volver a la sesión';
  String get backToActivity => 'Volver a la actividad';
  String get start => 'Empezar';
  String get seeAndStart => 'Ver y empezar';
  String get goToCardio => 'Ir a grabar';
  String get answer => 'Responder';
  String get seePlan => 'Ver el plan';
  String get seeWhy => 'Ver por qué';
  String get seeSession => 'Ver la sesión';
  String otherOptions(int n) => n == 1 ? 'Otra opción' : 'Otras $n opciones';
  String get hideOptions => 'Ocultar opciones';

  String routineSize(int exercises, int sets) => '$exercises ${exercises == 1 ? 'ejercicio' : 'ejercicios'} · $sets ${sets == 1 ? 'serie' : 'series'}';
  String lastTook(String duration) => '$duration la última vez';
  String minutes(int n) => '$n min';

  String get reasonPlan => 'Es lo que tu plan tiene para hoy';
  String get reasonSecond => 'También es de hoy en tu plan: deja al menos 6 horas entre ambas';
  String get reasonProgram => 'Es la que sigue en tu programa';
  String reasonLast(String when) => 'La última vez fue $when';
  String get reasonNever => 'Aún no la has hecho';

  String get rest => 'Hoy toca descansar';
  String get restReason => 'Tu plan no tiene sesiones para hoy';
  String next(String session, String when) => 'Lo próximo: $session, $when';
  String get done => 'Listo por hoy';
  String did(String session, String duration) => 'Hiciste $session en $duration';

  String get buildWeek => 'Arma tu semana';
  String get buildWeekText => 'Responde 10 preguntas y te sugerimos fuerza y cardio a tu medida.';
  String get planReady => 'Tu semana sugerida está lista';
  String get planReadyText => 'Revísala, y acéptala o cámbiala.';
  String get chooseProgram => 'Elegir un programa';
  String get chooseProgramText => 'Rutinas armadas para 2 a 6 días por semana';
  String get newRoutine => 'Crear una rutina';
  String get newRoutineText => 'Eliges los ejercicios y sus series';
  String get free => 'Entrenamiento libre';
  String get freeText => 'Agregas los ejercicios a medida que los haces';

  // --- Mapa corporal ---
  String get last7Days => 'Últimos 7 días';
  String get noSets => 'Aún no hay series de fuerza en estos 7 días.';
  String partSets(String part, String sets) => '$part $sets';
  String without(String parts) => 'Sin series: $parts';
  String get allParts => 'Trabajaste todas las partes del cuerpo.';
  String get bandLow => 'menos de 5';
  String get bandMedium => '5 a 9';
  String get bandHigh => '10 o más series';
  String mapLabel(String summary) => 'Series por parte del cuerpo en los últimos 7 días. $summary';

  // --- Pasos, agua, racha y peso ---
  String goalOf(String goal) => 'de $goal';
  String get connect => 'Conectar';
  String get connectHint => 'Apple Salud';
  String get addGlass => 'Sumar 250 ml';
  String days(int n) => n == 1 ? '1 día' : '$n días';
  String get streakDone => 'Hoy ya cuenta';
  String get streakRest => 'Hoy es descanso';
  String get streakPending => 'Registra algo hoy';
  String get streakStart => 'Empieza hoy';
  String get noWeight => 'Sin registros';
  String get logWeight => 'Anotar mi peso';

  // --- Persona nueva ---
  String get setupTitle => 'Completa tu perfil';
  String get setupText => 'Con 10 preguntas armamos tu semana y ajustamos tus metas de comida.';
  String get dismiss => 'No mostrar más';
}

class TodayTextsEn implements TodayTexts {
  const TodayTextsEn();

  @override
  String get food => 'Food';
  @override
  String get training => 'Training';
  @override
  String get muscles => 'Muscles';
  @override
  String get steps => 'Steps';
  @override
  String get water => 'Water';
  @override
  String get streak => 'Streak';
  @override
  String get weight => 'Weight';

  @override
  String get customize => 'Customize Today';
  @override
  String get customizeHint => 'Choose what to see. Drag a row by its handle to change the order.';
  @override
  String get restoreOrder => 'Restore the original order';
  @override
  String get emptyTitle => 'You hid every card';
  @override
  String get emptyText => 'Choose what you want to see on this screen.';

  @override
  String get inProgress => 'In progress';
  @override
  String get backToWorkout => 'Back to the workout';
  @override
  String get backToActivity => 'Back to the activity';
  @override
  String get start => 'Start';
  @override
  String get seeAndStart => 'See and start';
  @override
  String get goToCardio => 'Go record it';
  @override
  String get answer => 'Answer';
  @override
  String get seePlan => 'See the plan';
  @override
  String get seeWhy => 'See why';
  @override
  String get seeSession => 'See the workout';
  @override
  String otherOptions(int n) => n == 1 ? 'Another option' : '$n other options';
  @override
  String get hideOptions => 'Hide options';

  @override
  String routineSize(int exercises, int sets) => '$exercises ${exercises == 1 ? 'exercise' : 'exercises'} · $sets ${sets == 1 ? 'set' : 'sets'}';
  @override
  String lastTook(String duration) => '$duration last time';
  @override
  String minutes(int n) => '$n min';

  @override
  String get reasonPlan => "It's what your plan has for today";
  @override
  String get reasonSecond => 'Also in your plan for today: leave at least 6 hours between them';
  @override
  String get reasonProgram => "It's next in your program";
  @override
  String reasonLast(String when) => 'You last did it $when';
  @override
  String get reasonNever => "You haven't done it yet";

  @override
  String get rest => 'Today is a rest day';
  @override
  String get restReason => 'Your plan has nothing scheduled for today';
  @override
  String next(String session, String when) => 'Up next: $session, $when';
  @override
  String get done => 'Done for today';
  @override
  String did(String session, String duration) => 'You did $session in $duration';

  @override
  String get buildWeek => 'Build your week';
  @override
  String get buildWeekText => "Answer 10 questions and we'll suggest strength and cardio that fit you.";
  @override
  String get planReady => 'Your suggested week is ready';
  @override
  String get planReadyText => 'Take a look, then accept it or change it.';
  @override
  String get chooseProgram => 'Choose a program';
  @override
  String get chooseProgramText => 'Ready-made routines for 2 to 6 days a week';
  @override
  String get newRoutine => 'Create a routine';
  @override
  String get newRoutineText => 'You pick the exercises and their sets';
  @override
  String get free => 'Open workout';
  @override
  String get freeText => 'Add exercises as you do them';

  @override
  String get last7Days => 'Last 7 days';
  @override
  String get noSets => 'No strength sets in the last 7 days yet.';
  @override
  String partSets(String part, String sets) => '$part $sets';
  @override
  String without(String parts) => 'No sets: $parts';
  @override
  String get allParts => 'You worked every part of your body.';
  @override
  String get bandLow => 'under 5';
  @override
  String get bandMedium => '5 to 9';
  @override
  String get bandHigh => '10 or more sets';
  @override
  String mapLabel(String summary) => 'Sets per body part in the last 7 days. $summary';

  @override
  String goalOf(String goal) => 'of $goal';
  @override
  String get connect => 'Connect';
  @override
  String get connectHint => 'Apple Health';
  @override
  String get addGlass => 'Add 250 ml';
  @override
  String days(int n) => n == 1 ? '1 day' : '$n days';
  @override
  String get streakDone => 'Today counts already';
  @override
  String get streakRest => 'Today is a rest day';
  @override
  String get streakPending => 'Log something today';
  @override
  String get streakStart => 'Start today';
  @override
  String get noWeight => 'Nothing logged';
  @override
  String get logWeight => 'Log my weight';

  @override
  String get setupTitle => 'Complete your profile';
  @override
  String get setupText => 'With 10 questions we build your week and adjust your food goals.';
  @override
  String get dismiss => "Don't show again";
}
