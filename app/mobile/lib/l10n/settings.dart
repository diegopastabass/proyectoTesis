/// Ajustes, perfil corporal, notificaciones y créditos.
library;

class SettingsTexts {
  const SettingsTexts();

  // --- Idioma ---
  String get language => 'Idioma';
  String get languageSystem => 'El del iPhone';

  /// Cada idioma se nombra a sí mismo, para que se encuentre aunque la app esté en el otro.
  String get spanish => 'Español';
  String get english => 'English';
  String get languageHint => 'Tus notas, rutinas y alimentos propios quedan tal como los escribiste.';

  // --- Hoy y nutrición ---
  String get today => 'Hoy';
  String get customizeTodayHint => 'Qué tarjetas ver y en qué orden';

  // --- Términos ---
  String termsAccepted(String version, String date) => 'Versión $version, aceptada el $date';
  String get seeWelcome => 'Ver la bienvenida';
  String get seeWelcomeHint => 'El recorrido de una cuenta nueva: términos, cuestionario y plan';

  // --- Créditos ---
  String get credits => 'Créditos y licencias';
  String get creditsHint => 'De dónde salen las figuras, los ejercicios, los alimentos y los mapas';
  String get creditsIntro => 'NutriApp usa el trabajo de estas personas y proyectos. Gracias a todos.';
  String get creditFigures => 'Figuras del cuerpo';
  String get creditFiguresText =>
      'Ryan Graves, con licencia CC BY 4.0, en la versión simplificada de muscle_mapper. Las modificamos: se redujeron, se colorean según tus series y se derivó una figura neutra. El autor no respalda estos cambios.';
  String get creditExercises => 'Ejercicios';
  String get creditExercisesText => 'free-exercise-db, de dominio público: nombres, músculos, fotos e instrucciones. Los nombres en español son propios.';
  String get creditFoods => 'Alimentos';
  String get creditFoodsText =>
      'Valores por 100 g de USDA FoodData Central (dominio público) y revisión propia. Los productos con código de barras vienen de Open Food Facts, con licencia ODbL.';
  String get creditMaps => 'Mapas';
  String get creditMapsText => 'Los colaboradores de OpenStreetMap, con licencia ODbL.';
  String get creditCode => 'Programas';
  String get creditCodeText => 'La app está hecha con Flutter y otras librerías de código abierto.';
  String get creditCodeLink => 'Ver sus licencias';
  String openLink(String what) => 'Abrir la página de $what';
  String get turnOnSuggested => 'Activar los recordatorios sugeridos';
  String get meals => 'Comidas';
  String get mealsHint => 'Solo si aún no la registras ese día';
  String get training => 'Entrenamiento';
  String get trainingProgramHint => 'Dice qué rutina de tu programa sigue';
  String get trainingDaysHint => 'Los días que elijas, si aún no entrenas';
  String get cardioDaysHint => 'Los días que elijas, si aún no sales';
  String get planDaysHint => 'Los días de tu plan, con la sesión que toca';
  String get daysFromWeek => 'Los días salen de tu semana. Si mueves una sesión, el aviso se mueve con ella.';
  String get fatigueAlerts => 'Alertas de fatiga';
  String get fatigueAlertsHint => 'El día de una sesión exigente si vienes con mucha carga, 2 h antes de tu hora de entrenar';
  String get programDays => 'Días de tu programa';
  String get strengthDays => 'Días de fuerza';
  String get cardioDays => 'Días de cardio';
  String get waterAndWeight => 'Agua y peso';
  String get water => 'Agua';
  String get waterHint => 'De 9:00 a 21:00. Si vas al día con tu meta, no suena';
  String get howOften => 'Cada cuánto';
  String everyHours(int h) => 'Cada $h h';
  String get weighIn => 'Pesarme';
  String get weighInHint => 'Los días que elijas, si aún no te pesas';
  String get weighDays => 'Días para pesarte';
  String get progress => 'Progreso';
  String get recapReady => 'Resumen listo';
  String recapReadyHint(String time) => 'Al cerrar la semana, el mes y el año, a las $time';
  String get streakAtRisk => 'Racha en riesgo';
  String get streakAtRiskHint => 'Si llega la noche y aún no registras nada';
  String get nextReminders => 'Próximos avisos';
  String get remindersHow => 'Los avisos se programan en el teléfono para los próximos 7 días y se actualizan al registrar: si ya anotaste el almuerzo, entrenaste o te pesaste, el aviso de hoy no llega. Los del agua se programan para hoy y mañana. Las preferencias son de este dispositivo; los días de fuerza se comparten con tu cuenta.';
  String get notificationsAllowed => 'Notificaciones permitidas.';
  String get notificationsBlocked => 'iOS tiene bloqueadas las notificaciones de la app. Actívalas en Ajustes.';
  String get notificationsWillAsk => 'Al activar un recordatorio, iOS te pedirá permiso.';
  String get notificationsOnIphone => 'Las notificaciones funcionan en el iPhone. Aquí puedes revisar qué avisos se programarían.';
  String get allow => 'Permitir';
  String get signOutAsk => '¿Cerrar sesión?';
  String get signOut => 'Cerrar sesión';
  String get leave => 'Salir';
  String get bodyProfile => 'Perfil corporal';
  String get bodyProfileHint => 'Estatura, edad y actividad para estimar tu gasto calórico';
  String get weeklyPlan => 'Mi plan semanal';
  String get weeklyPlanHint => 'Cuestionario inicial y semana sugerida de fuerza y cardio';
  String get notificationsHint => 'Recordatorios de comidas, entrenamientos y racha';
  String get premiumPlan => 'Plan premium';
  String get mySubscription => 'Mi suscripción';
  String get premiumPlanHint => 'Qué incluye y cuánto cuesta';
  String get mySubscriptionHint => 'Plan, próximo cobro y cancelación';
  String get dataAndPrivacy => 'Mis datos y privacidad';
  String get dataAndPrivacyHint => 'Permisos, corrección de datos y eliminación de la cuenta';
  String get appearance => 'Apariencia';
  String get themeSystem => 'Sistema';
  String get themeLight => 'Claro';
  String get themeDark => 'Oscuro';
  String get units => 'Unidades';
  String get kilos => 'Kilos (kg)';
  String get pounds => 'Libras (lb)';
  String get unitsHint => 'Unidad para los ejercicios nuevos y los totales de Fuerza. Si una máquina está en la otra unidad, cámbiala en el menú del ejercicio (⋮) durante el entrenamiento: la app la recuerda para la próxima vez. Todo se guarda en kg, así que cambiar de unidad no altera tu historial.';
  String get routes => 'Rutas';
  String get routeBonus => 'Sumar las rutas a la meta del día';
  String get routeBonusHint => 'El gasto de cada ruta sube tus calorías y carbohidratos de ese día';
  String get lockScreenRoute => 'Ruta en la pantalla bloqueada';
  String get lockScreenRouteHint => 'Tiempo, distancia y cuándo comer, también en la isla dinámica';
  String get routeBonusNote => 'Si sumas las rutas, elige tu nivel de actividad en Perfil corporal sin contarlas, para no sumar dos veces el mismo gasto.';
  String get aiAssistant => 'Asistente de IA';
  String get aiOn => 'Activo, con Gemini de Google. Lee comidas en fotos o palabras, etiquetas y sesiones contadas, y traduce instrucciones. Solo envía algo cuando se lo pides.';
  String get aiDemo => 'Modo demostración: el asistente responde con ejemplos, sin enviar nada.';
  String get aiUnavailable => 'No está disponible en esta versión. Puedes registrar tus comidas y tus sesiones a mano.';
  String get systemIntegrations => 'Integraciones del sistema';
  String get integrationsHint => 'Apple Salud entrega los pasos del Diario. Los permisos se cambian en la app Salud › tu perfil › Apps › NutriApp, o en Ajustes de iOS.';
  String get data => 'Datos';
  String get dataHint => 'Tus registros se guardan en tu cuenta. Sin internet quedan en el teléfono y se envían al volver la conexión.';
  String get dataEmulator => 'Conectado al emulador local de Firebase (los datos se borran al detenerlo).';
  String get dataDemo => 'Modo demostración: los datos viven en memoria y se borran al cerrar la app.';
  String get connected => 'Conectado';
  String get activeStatus => 'Activo';
  String get noPermission => 'Sin permiso';
  String get connect => 'Conectar';
  String get askedWhenUsed => 'Se pide al usarla';
  String get notAvailableHere => 'No disponible aquí';
}

class SettingsTextsEn implements SettingsTexts {
  const SettingsTextsEn();

  @override
  String get language => 'Language';
  @override
  String get languageSystem => "iPhone's language";
  @override
  String get spanish => 'Español';
  @override
  String get english => 'English';
  @override
  String get languageHint => 'Your notes, routines and own foods stay exactly as you wrote them.';

  @override
  String get today => 'Today';
  @override
  String get customizeTodayHint => 'Which cards to see and in what order';

  @override
  String termsAccepted(String version, String date) => 'Version $version, accepted on $date';
  @override
  String get seeWelcome => 'See the welcome';
  @override
  String get seeWelcomeHint => 'What a new account goes through: terms, questions and plan';

  @override
  String get credits => 'Credits and licenses';
  @override
  String get creditsHint => 'Where the figures, exercises, foods and maps come from';
  @override
  String get creditsIntro => 'NutriApp uses the work of these people and projects. Thank you all.';
  @override
  String get creditFigures => 'Body figures';
  @override
  String get creditFiguresText =>
      'Ryan Graves, licensed under CC BY 4.0, in the simplified version from muscle_mapper. We modified them: they were reduced, they are colored by your sets, and a neutral figure was derived. The author does not endorse these changes.';
  @override
  String get creditExercises => 'Exercises';
  @override
  String get creditExercisesText => 'free-exercise-db, in the public domain: names, muscles, photos and instructions. The Spanish names are our own.';
  @override
  String get creditFoods => 'Foods';
  @override
  String get creditFoodsText =>
      'Values per 100 g from USDA FoodData Central (public domain) and our own review. Products with a barcode come from Open Food Facts, licensed under ODbL.';
  @override
  String get creditMaps => 'Maps';
  @override
  String get creditMapsText => 'OpenStreetMap contributors, licensed under ODbL.';
  @override
  String get creditCode => 'Software';
  @override
  String get creditCodeText => 'The app is built with Flutter and other open source libraries.';
  @override
  String get creditCodeLink => 'See their licenses';
  @override
  String openLink(String what) => 'Open the page for $what';

  @override
  String get turnOnSuggested => 'Turn on the suggested reminders';
  @override
  String get meals => 'Meals';
  @override
  String get mealsHint => "Only if you haven't logged it that day";
  @override
  String get training => 'Training';
  @override
  String get trainingProgramHint => 'Tells you which routine of your program is next';
  @override
  String get trainingDaysHint => "On the days you choose, if you haven't trained yet";
  @override
  String get cardioDaysHint => "On the days you choose, if you haven't been out yet";
  @override
  String get planDaysHint => 'On the days of your plan, with the session that is due';
  @override
  String get daysFromWeek => 'The days come from your week. If you move a session, its reminder moves with it.';
  @override
  String get fatigueAlerts => 'Fatigue alerts';
  @override
  String get fatigueAlertsHint => 'On the day of a hard session if your load is high, 2 h before your training time';
  @override
  String get programDays => 'Days of your program';
  @override
  String get strengthDays => 'Strength days';
  @override
  String get cardioDays => 'Cardio days';
  @override
  String get waterAndWeight => 'Water and weight';
  @override
  String get water => 'Water';
  @override
  String get waterHint => "From 9:00 to 21:00. If you're on track for your goal, it stays quiet";
  @override
  String get howOften => 'How often';
  @override
  String everyHours(int h) => 'Every $h h';
  @override
  String get weighIn => 'Weigh-in';
  @override
  String get weighInHint => "On the days you choose, if you haven't weighed in yet";
  @override
  String get weighDays => 'Weigh-in days';
  @override
  String get progress => 'Progress';
  @override
  String get recapReady => 'Recap ready';
  @override
  String recapReadyHint(String time) => 'When a week, a month or a year closes, at $time';
  @override
  String get streakAtRisk => 'Streak at risk';
  @override
  String get streakAtRiskHint => "If the evening comes and you haven't logged anything";
  @override
  String get nextReminders => 'Next reminders';
  @override
  String get remindersHow => "Reminders are scheduled on your phone for the next 7 days and updated when you log: if you've already logged lunch, trained or weighed in, today's reminder doesn't arrive. Water reminders are scheduled for today and tomorrow. These preferences belong to this device; your strength days are shared with your account.";
  @override
  String get notificationsAllowed => 'Notifications allowed.';
  @override
  String get notificationsBlocked => "iOS is blocking the app's notifications. Turn them on in Settings.";
  @override
  String get notificationsWillAsk => 'When you turn on a reminder, iOS will ask for permission.';
  @override
  String get notificationsOnIphone => 'Notifications work on the iPhone. Here you can check which reminders would be scheduled.';
  @override
  String get allow => 'Allow';
  @override
  String get signOutAsk => 'Sign out?';
  @override
  String get signOut => 'Sign out';
  @override
  String get leave => 'Sign out';
  @override
  String get bodyProfile => 'Body profile';
  @override
  String get bodyProfileHint => 'Height, age and activity to estimate your calorie expenditure';
  @override
  String get weeklyPlan => 'My weekly plan';
  @override
  String get weeklyPlanHint => 'Questionnaire and suggested week of strength and cardio';
  @override
  String get notificationsHint => 'Reminders for meals, workouts and your streak';
  @override
  String get premiumPlan => 'Premium plan';
  @override
  String get mySubscription => 'My subscription';
  @override
  String get premiumPlanHint => "What's included and how much it costs";
  @override
  String get mySubscriptionHint => 'Plan, next charge and cancellation';
  @override
  String get dataAndPrivacy => 'My data and privacy';
  @override
  String get dataAndPrivacyHint => 'Permissions, corrections and account deletion';
  @override
  String get appearance => 'Appearance';
  @override
  String get themeSystem => 'System';
  @override
  String get themeLight => 'Light';
  @override
  String get themeDark => 'Dark';
  @override
  String get units => 'Units';
  @override
  String get kilos => 'Kilos (kg)';
  @override
  String get pounds => 'Pounds (lb)';
  @override
  String get unitsHint => "Unit for new exercises and for the totals in Strength. If a machine uses the other unit, change it in the exercise menu (⋮) during the workout: the app remembers it for next time. Everything is stored in kg, so changing the unit doesn't alter your history.";
  @override
  String get routes => 'Routes';
  @override
  String get routeBonus => "Add routes to the day's target";
  @override
  String get routeBonusHint => "What you burn on each route raises that day's calories and carbs";
  @override
  String get lockScreenRoute => 'Route on the lock screen';
  @override
  String get lockScreenRouteHint => 'Time, distance and when to eat, also on the Dynamic Island';
  @override
  String get routeBonusNote => "If you add routes, choose your activity level in Body profile without counting them, so the same expenditure isn't added twice.";
  @override
  String get aiAssistant => 'AI assistant';
  @override
  String get aiOn => "On, with Google's Gemini. It reads meals from photos or words, labels and sessions you describe, and translates instructions. It only sends something when you ask it to.";
  @override
  String get aiDemo => 'Demo mode: the assistant answers with examples and sends nothing.';
  @override
  String get aiUnavailable => 'Not available in this version. You can log your meals and sessions by hand.';
  @override
  String get systemIntegrations => 'System integrations';
  @override
  String get integrationsHint => 'Apple Health provides the steps in the Diary. Permissions are changed in the Health app › your profile › Apps › NutriApp, or in iOS Settings.';
  @override
  String get data => 'Data';
  @override
  String get dataHint => "Your logs are saved to your account. Without internet they stay on the phone and are sent when you're back online.";
  @override
  String get dataEmulator => 'Connected to the local Firebase emulator (data is erased when it stops).';
  @override
  String get dataDemo => 'Demo mode: data lives in memory and is erased when you close the app.';
  @override
  String get connected => 'Connected';
  @override
  String get activeStatus => 'On';
  @override
  String get noPermission => 'No permission';
  @override
  String get connect => 'Connect';
  @override
  String get askedWhenUsed => 'Asked for when you use it';
  @override
  String get notAvailableHere => 'Not available here';
}
