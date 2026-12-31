/// Primer recorrido (CU-29): ingreso, términos, cuestionario, plan, primer registro y avisos.
library;

import '../core/suggestions/profile.dart';

class WelcomeTexts {
  const WelcomeTexts();

  // --- Ingreso ---
  String get tagline => 'Nutrición, fuerza y cardio';
  String get signInGoogle => 'Ingresar con Google';
  String get signInEmulator => 'Ingresar (emulador)';
  String get emulatorNote => 'Modo emulador: se crea una cuenta anónima local.';
  String get signInDemo => 'Ver la demostración';
  String get demoNote => 'Datos de prueba en memoria: se borran al cerrar la app.';

  // --- Términos ---
  String get terms => 'Términos de uso';
  String get beforeStarting => 'Antes de empezar';
  String get termsUpdated => 'Actualizamos los términos';
  String get termsUpdatedText => 'Ahora hay retos en grupo: en «Dónde quedan» dice qué ven las demás personas. Revísalo para seguir usando la app.';

  /// Título y texto de cada parte.
  List<(String, String)> get termsSections => const [
        ('Qué hace la app', 'Registra tus comidas y tus entrenamientos, y muestra cómo se relacionan. Sus metas y sugerencias son orientativas.'),
        (
          'No reemplaza a un profesional',
          'No entrega diagnósticos ni tratamientos. Si tienes una lesión o una condición de salud, consulta a un profesional antes de seguir una sugerencia.',
        ),
        (
          'Tus datos de salud',
          'Guardamos lo que registras: comidas, peso, medidas, entrenamientos y rutas. Son datos sensibles según la Ley N° 19.628, y se usan solo para mostrarte tu progreso y calcular tus metas.',
        ),
        (
          'Dónde quedan',
          'Tus registros se guardan en tu cuenta, en los servidores de Google Firebase. Las fotos de progreso quedan solo en tu teléfono. '
              'El asistente envía a Google Gemini el texto o la foto que le entregas, y solo cuando se lo pides. '
              'El mapa y el buscador de productos usan servicios externos, que reciben la zona que miras o el producto que buscas. '
              'Si entras a un reto en grupo, las demás personas ven el nombre que elijas y tu cifra, y nada más.',
        ),
        ('Tú decides', 'Puedes corregir o borrar cualquier registro cuando quieras.'),
      ];

  String get publishing => 'Lo que publicas';
  String get publishingText =>
      'Eres responsable de tus publicaciones. Solo puedes subir fotos propias o con permiso, y el contenido que no cumpla las normas se puede ocultar.';

  String termsVersion(String version) => 'Versión $version. Guardamos la versión que aceptas y la fecha.';
  String termsAccepted(String version, String date) => 'Aceptaste la versión $version el $date.';
  String get acceptTerms => 'Leí y acepto los términos de uso y el tratamiento de mis datos de salud.';
  String get acceptNotice => 'Entiendo el aviso legal: las sugerencias no son consejo médico.';
  String get accept => 'Aceptar y continuar';
  String get refuse => 'No acepto';
  String get refusedTitle => 'Son necesarios para continuar';
  String get refusedText => 'Sin aceptarlos no podemos guardar tus registros ni calcular tus metas. No guardamos ningún dato tuyo.';
  String get refusedUpdate => 'Sin aceptarlos no puedes seguir usando la app. Tus registros se conservan, por si cambias de opinión.';
  String get leave => 'Salir de mi cuenta';

  // --- Cuestionario ---
  String step(int n, int total) => 'Paso $n de $total';
  String get later => 'Lo haré después';
  String get experience => '¿Cuánta experiencia tienes entrenando?';
  String get goal => '¿Cuál es tu objetivo principal?';
  String get days => '¿Cuántos días puedes entrenar a la semana?';
  String get daysHelp => 'Sumando fuerza y cardio.';
  String dayCount(int n) => '$n días';
  String get minutes => '¿Cuánto tiempo tienes por sesión?';
  String minutesUpTo(int n) => 'Hasta $n min';
  String get minutesMore => '90 min o más';
  String get equipment => '¿Con qué equipamiento cuentas?';
  String get sports => '¿Qué deportes de resistencia practicas?';
  String get sportsHelp => 'Si solo haces fuerza, déjalo sin marcar.';
  String get you => 'Cuéntanos sobre ti';
  String get youHelp => 'Con esto estimamos tu gasto calórico (ecuación de Mifflin-St Jeor) y ajustamos tus metas.';
  String get age => 'Edad (años)';
  String get height => 'Estatura (cm)';
  String get weight => 'Peso (kg)';
  String get sex => 'Sexo';
  String get sexHelp => 'Solo para el cálculo del gasto en reposo.';
  String get figure => '¿Qué figura te representa mejor?';
  String get figureHelp => 'Es la del mapa de músculos. La cambias cuando quieras en Perfil corporal.';
  String get next => 'Continuar';
  String get seePlan => 'Ver mi plan';
  String checkData(String age, String height, String weight) =>
      'Revisa los datos: edad entre $age años, estatura entre $height cm y peso entre $weight kg.';
  String get answerAll => 'Responde todas las preguntas para continuar.';

  // --- Plan semanal ---
  String get plan => 'Tu plan semanal';
  String get planEmpty => 'Primero, cuéntanos de ti';
  String get planEmptyText => 'Con 10 preguntas te armamos una semana de fuerza y cardio a tu medida.';
  String get answerQuestions => 'Responder el cuestionario';
  String get seeWeek => 'Ver mi semana';
  String get showInStrength => 'Mostrar en Fuerza';
  String get leavePlan => 'Dejar el plan sugerido';
  String get acceptPlan => 'Aceptar el plan';
  String get replacePlan => 'Reemplazar mi plan';
  String get myAnswers => 'Mis respuestas';
  String get notNow => 'Ahora no';
  String get planDone => 'Plan listo';
  String planDoneWith(int routines) => routines == 1 ? 'Plan listo: 1 rutina de fuerza creada' : 'Plan listo: $routines rutinas de fuerza creadas';
  String get currentPlan => 'Es tu plan de esta semana';
  String get currentPlanText => 'Es una sugerencia: si un día no puedes, entrena otro.';
  String get newPlan => 'Plan nuevo según tus respuestas';
  String get newPlanText => 'Si lo aceptas, reemplaza al plan que tienes ahora.';
  String get suggestedPlan => 'Plan sugerido según tus respuestas';
  String get suggestedPlanText => 'Tu plan de ahora tiene cambios tuyos. Si aceptas este, los reemplaza.';
  String planProfile(Level level, Orientation orientation) => switch (orientation) {
        Orientation.strength => '${_level(level)}, con más fuerza que resistencia',
        Orientation.balanced => '${_level(level)}, con fuerza y resistencia parejas',
        Orientation.endurance => '${_level(level)}, con más resistencia que fuerza',
      };
  static String _level(Level l) => switch (l) {
        Level.beginner => 'Nivel principiante',
        Level.intermediate => 'Nivel intermedio',
        Level.advanced => 'Nivel avanzado',
      };

  /// "3 sesiones de fuerza y 2 de ciclismo".
  String planSessions(int strength, int cardio, String cardioNames) {
    final base = '$strength ${strength == 1 ? 'sesión' : 'sesiones'} de fuerza';
    return cardio == 0 ? base : '$base y $cardio de $cardioNames';
  }

  String plannedLoad(String points) => 'Carga planificada: $points puntos por semana';
  String get plannedLoadHint => 'Esfuerzo planificado × minutos, la misma medida de la carga de entrenamiento';
  String get rest => 'Descanso';
  String get restText => 'Caminar o estirar suma sin cansar';
  String strengthSession(String title) => 'Fuerza: $title';
  String get whyPlan => '¿Por qué este plan?';
  String get planNotice => 'Es una sugerencia deportiva, no una prescripción médica. Si tienes una lesión o una condición de salud, consulta a un profesional.';
  String get otherPrograms => 'Ver otros programas de fuerza';

  // --- Primer registro ---
  String get ready => 'Todo listo';
  String get firstLog => '¿Qué quieres registrar primero?';
  String get firstLogText => 'Con un registro empieza tu racha. Después, el botón + te espera en todas las pantallas.';
  String get logFood => 'Una comida';
  String get logFoodText => 'Escrita, en una foto o con el código de barras';
  String get logWorkout => 'Una sesión de fuerza';
  String get logWorkoutText => 'Con una rutina o eligiendo ejercicios sobre la marcha';
  String get logCardio => 'Una actividad de cardio';
  String get logCardioText => 'Una carrera, una ruta en bici o una caminata';
  String get logWeight => 'Mi peso';
  String get logWeightText => 'Para ver cómo cambia con los días';
  String get goToday => 'Ir a Hoy';

  // --- Avisos ---
  String get reminders => '¿Te avisamos?';
  String remindersText(String days) => 'Un aviso los días que toca entrenar ($days) y otro si falta anotar el almuerzo o la cena.';
  String get turnOn => 'Activar avisos';
  String get chooseReminders => 'Elegir cuáles';
  String get remindersOn => 'Avisos activados. Los cambias en Ajustes › Notificaciones.';
  String get remindersDenied => 'Sin permiso no llegarán los avisos. Puedes activarlo en Ajustes de iOS.';
}

class WelcomeTextsEn implements WelcomeTexts {
  const WelcomeTextsEn();

  @override
  String get tagline => 'Nutrition, strength and cardio';
  @override
  String get signInGoogle => 'Sign in with Google';
  @override
  String get signInEmulator => 'Sign in (emulator)';
  @override
  String get emulatorNote => 'Emulator mode: this creates a local anonymous account.';
  @override
  String get signInDemo => 'See the demo';
  @override
  String get demoNote => 'Sample data kept in memory: it is erased when you close the app.';

  @override
  String get terms => 'Terms of use';
  @override
  String get beforeStarting => 'Before you start';
  @override
  String get termsUpdated => 'We updated the terms';
  @override
  String get termsUpdatedText => 'There are now group challenges: “Where it is kept” says what the others see. Review it to keep using the app.';
  @override
  List<(String, String)> get termsSections => const [
        ('What the app does', 'It logs your meals and your workouts, and shows how they relate. Its goals and suggestions are a guide.'),
        (
          'It does not replace a professional',
          'It gives no diagnosis or treatment. If you have an injury or a health condition, ask a professional before following a suggestion.',
        ),
        (
          'Your health data',
          'We store what you log: meals, weight, measurements, workouts and routes. This is sensitive data under Chilean Law No. 19,628, and we use it only to show your progress and work out your goals.',
        ),
        (
          'Where it is kept',
          'Your logs are stored in your account, on Google Firebase servers. Progress photos stay only on your phone. '
              'The assistant sends Google Gemini the text or photo you give it, and only when you ask. '
              'The map and the product search use outside services, which receive the area you view or the product you look for. '
              'If you join a group challenge, the others see the name you choose and your figure, and nothing else.',
        ),
        ('You decide', 'You can correct or delete any log whenever you want.'),
      ];
  @override
  String get publishing => 'What you post';
  @override
  String get publishingText => 'You are responsible for your posts. Only upload photos that are yours or that you have permission to use. Content that breaks the rules may be hidden.';
  @override
  String termsVersion(String version) => 'Version $version. We store the version you accept and the date.';
  @override
  String termsAccepted(String version, String date) => 'You accepted version $version on $date.';
  @override
  String get acceptTerms => 'I have read and accept the terms of use and the processing of my health data.';
  @override
  String get acceptNotice => 'I understand the legal notice: suggestions are not medical advice.';
  @override
  String get accept => 'Accept and continue';
  @override
  String get refuse => "I don't accept";
  @override
  String get refusedTitle => 'They are required to continue';
  @override
  String get refusedText => "Without them we can't store your logs or work out your goals. We haven't stored any of your data.";
  @override
  String get refusedUpdate => "Without them you can't keep using the app. Your logs are kept in case you change your mind.";
  @override
  String get leave => 'Sign out';

  @override
  String step(int n, int total) => 'Step $n of $total';
  @override
  String get later => "I'll do it later";
  @override
  String get experience => 'How much training experience do you have?';
  @override
  String get goal => 'What is your main goal?';
  @override
  String get days => 'How many days a week can you train?';
  @override
  String get daysHelp => 'Counting both strength and cardio.';
  @override
  String dayCount(int n) => '$n days';
  @override
  String get minutes => 'How much time do you have per session?';
  @override
  String minutesUpTo(int n) => 'Up to $n min';
  @override
  String get minutesMore => '90 min or more';
  @override
  String get equipment => 'What equipment do you have?';
  @override
  String get sports => 'Which endurance sports do you do?';
  @override
  String get sportsHelp => 'If you only do strength, leave them blank.';
  @override
  String get you => 'Tell us about you';
  @override
  String get youHelp => 'We use this to estimate the calories you burn (Mifflin-St Jeor equation) and to adjust your goals.';
  @override
  String get age => 'Age (years)';
  @override
  String get height => 'Height (cm)';
  @override
  String get weight => 'Weight (kg)';
  @override
  String get sex => 'Sex';
  @override
  String get sexHelp => 'Only to work out the energy you use at rest.';
  @override
  String get figure => 'Which figure represents you best?';
  @override
  String get figureHelp => 'It is the one on the muscle map. You can change it anytime in Body profile.';
  @override
  String get next => 'Continue';
  @override
  String get seePlan => 'See my plan';
  @override
  String checkData(String age, String height, String weight) => 'Check your details: age between $age years, height between $height cm and weight between $weight kg.';
  @override
  String get answerAll => 'Answer every question to continue.';

  @override
  String get plan => 'Your weekly plan';
  @override
  String get planEmpty => 'First, tell us about you';
  @override
  String get planEmptyText => 'With 10 questions we build a week of strength and cardio that fits you.';
  @override
  String get answerQuestions => 'Answer the questions';
  @override
  String get seeWeek => 'See my week';
  @override
  String get showInStrength => 'Show in Strength';
  @override
  String get leavePlan => 'Drop the suggested plan';
  @override
  String get acceptPlan => 'Accept the plan';
  @override
  String get replacePlan => 'Replace my plan';
  @override
  String get myAnswers => 'My answers';
  @override
  String get notNow => 'Not now';
  @override
  String get planDone => 'Plan ready';
  @override
  String planDoneWith(int routines) => routines == 1 ? 'Plan ready: 1 strength routine created' : 'Plan ready: $routines strength routines created';
  @override
  String get currentPlan => "It's your plan for this week";
  @override
  String get currentPlanText => "It's a suggestion: if you can't make it one day, train on another.";
  @override
  String get newPlan => 'New plan based on your answers';
  @override
  String get newPlanText => 'If you accept it, it replaces the plan you have now.';
  @override
  String get suggestedPlan => 'Suggested plan from your answers';
  @override
  String get suggestedPlanText => 'Your current plan has your own changes. If you accept this one, it replaces them.';
  @override
  String planProfile(Level level, Orientation orientation) => switch (orientation) {
        Orientation.strength => '${_level(level)}, with more strength than endurance',
        Orientation.balanced => '${_level(level)}, with strength and endurance in balance',
        Orientation.endurance => '${_level(level)}, with more endurance than strength',
      };
  static String _level(Level l) => switch (l) {
        Level.beginner => 'Beginner level',
        Level.intermediate => 'Intermediate level',
        Level.advanced => 'Advanced level',
      };
  @override
  String planSessions(int strength, int cardio, String cardioNames) {
    final base = '$strength strength ${strength == 1 ? 'session' : 'sessions'}';
    return cardio == 0 ? base : '$base and $cardio of $cardioNames';
  }

  @override
  String plannedLoad(String points) => 'Planned load: $points points a week';
  @override
  String get plannedLoadHint => 'Planned effort × minutes, the same measure as training load';
  @override
  String get rest => 'Rest';
  @override
  String get restText => 'Walking or stretching helps without tiring you out';
  @override
  String strengthSession(String title) => 'Strength: $title';
  @override
  String get whyPlan => 'Why this plan?';
  @override
  String get planNotice => 'This is a training suggestion, not a medical prescription. If you have an injury or a health condition, ask a professional.';
  @override
  String get otherPrograms => 'See other strength programs';

  @override
  String get ready => 'All set';
  @override
  String get firstLog => 'What do you want to log first?';
  @override
  String get firstLogText => 'One log starts your streak. After that, the + button is on every screen.';
  @override
  String get logFood => 'A meal';
  @override
  String get logFoodText => 'Typed, in a photo or with its barcode';
  @override
  String get logWorkout => 'A strength workout';
  @override
  String get logWorkoutText => 'With a routine, or picking exercises as you go';
  @override
  String get logCardio => 'A cardio activity';
  @override
  String get logCardioText => 'A run, a bike ride or a hike';
  @override
  String get logWeight => 'My weight';
  @override
  String get logWeightText => 'To see how it changes over time';
  @override
  String get goToday => 'Go to Today';

  @override
  String get reminders => 'Want reminders?';
  @override
  String remindersText(String days) => "One on the days you're due to train ($days), and another if lunch or dinner isn't logged yet.";
  @override
  String get turnOn => 'Turn on reminders';
  @override
  String get chooseReminders => 'Choose which';
  @override
  String get remindersOn => 'Reminders are on. Change them in Settings › Notifications.';
  @override
  String get remindersDenied => "Without permission, reminders won't arrive. You can allow them in iOS Settings.";
}
