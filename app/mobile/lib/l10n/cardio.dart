/// Grabación, historial y detalle de cardio, y comida en ruta.
library;

class CardioTexts {
  const CardioTexts();

  // --- Comida en ruta ---
  /// "1 unidad de Plátano (~23 g de carbohidratos)".
  String dose(String amount, String? unit, String item, int carbs) => '$amount${unit == null ? '' : ' $unit'} de $item (~$carbs g de carbohidratos)';
  String get genericCarbs => 'Carbohidratos en ruta';
  String fuelLine(int carbs, int rate) => '$carbs g de carbohidratos · $rate g/h';
  String ateTimes(int eaten, int total) => ' · comiste $eaten de $total veces';
  String times(int n) => n == 1 ? '1 vez' : '$n veces';
  String get nextTimeFuel => 'En rutas de más de una hora, comer 30 a 60 g de carbohidratos por hora ayuda a rendir y a recuperarte. La próxima vez puedes activar los recordatorios antes de iniciar.';
  String targetRaised(int kcal) => ' Hoy tu meta sube +$kcal kcal por esta ruta.';
  String get paceShort => 'ritmo';
  String activities(int n) => n == 1 ? 'actividad' : 'actividades';
  String get servingUnit => 'porción';
  String servingOf(int grams) => 'porción de $grams g';
  String get timeToEat => 'Hora de comer';
  String fuelAlertBody(String dose) => '$dose. Mantén presionado para marcarlo.';
  String fuelHintTitle(String sport) => 'Llevas una hora de $sport';
  String get fuelHintBody => 'Si vas a seguir, come algo: 30 a 60 g de carbohidratos por hora te ayudan a mantener la energía.';
  String gramsOfCarbs(int grams) => '$grams g de carbohidratos';
  String doseRate(int grams, int minutes) => '$grams g/h · cada $minutes min';
  String onTheRoute(String item) => '$item (en ruta)';
  String get fuelNotNeeded => 'En menos de una hora no hace falta comer: basta con agua. Si igual quieres, te recordamos.';
  String fuelRecommended(String duration, String range) => 'Para $duration se recomiendan $range de carbohidratos por hora.';
  String fuelLower(int last, int next) => 'La última vez te cayó pesado con $last g/h: bajamos a $next g/h. Prueba porciones más chicas, geles o bebida.';
  String fuelRaise(int last, int next) => 'La última vez te faltó energía con $last g/h: subimos a $next g/h.';
  String fuelTrainGut(int times, int next) => 'Te ha ido bien $times veces seguidas. Si quieres entrenar tu intestino, puedes probar $next g/h.';
  String fuelKeep(int last) => 'La última vez te fue bien con $last g/h: lo mantenemos.';
  String fuelSpaced(int minutes) => 'Omitiste varios avisos en tus últimas rutas: los espaciamos cada $minutes min.';
  String get editActivity => 'Editar actividad';
  String deleteAsk(String title) => '¿Eliminar "$title"? También se borra el respaldo.';
  String get activityDeleted => 'Actividad eliminada';
  String nowIs(String sport) => 'Ahora es $sport';
  String get activityNotFound => 'Actividad no encontrada.';
  String get shareImage => 'Compartir imagen';
  String get options => 'Opciones';
  String get editTitleAndDescription => 'Editar título y descripción';
  String get weightForCalories => 'Registra tu peso en Nutrición › Progreso para estimar las calorías.';
  String estimatedEffort(int effort) => 'Estimado: $effort/10';
  String get howHard => '¿Qué tan dura fue?';
  String get load => 'Carga';
  String get estimatedFromSpeed => 'Estimada por la velocidad';
  String get loadFormula => 'Esfuerzo × minutos';
  String get loadHint => 'Carga de la sesión: esfuerzo percibido (1–10) × minutos. Sirve para comparar fuerza y cardio.';
  String get fueling => 'Alimentación en ruta';
  String get addedToDiary => 'Sumado a tu registro del día.';
  String get elevationProfile => 'Perfil de altura';
  String get splits => 'Parciales por kilómetro';
  String get shareStory => 'Compartir imagen para historias';
  String get backedUp => 'Respaldada en tu cuenta';
  String get savedOnPhone => 'Guardada en el teléfono; se respalda al tener internet';
  String pendingBackup(int count) => '$count ${count == 1 ? 'actividad pendiente' : 'actividades pendientes'} de respaldo: se suben al tener internet.';
  String get noRoutesYet => 'Aún no grabas rutas';
  String get noRoutesHint => 'Toca Iniciar en Grabar: la app registra distancia, ritmo y desnivel con el GPS del teléfono.';
  String get noLocation => 'Sin permiso de ubicación no se puede grabar la ruta. Actívalo en Ajustes de iOS.';
  String get searchingGps => 'Buscando señal GPS…';
  String gpsReady(Object meters) => 'GPS listo · ±$meters m';
  String get locationWillAsk => 'Se pedirá permiso de ubicación al iniciar';
  String get locationOff => 'Ubicación desactivada';
  String get gpsOnIphone => 'El GPS funciona en el iPhone';
  String get checkingGps => 'Revisando el GPS…';
  String get backToRecording => 'Volver a la grabación';
  String startSport(String sport) => 'Iniciar $sport';
  String get continueCaps => 'CONTINUAR';
  String get startCaps => 'INICIAR';
  String get byHand => 'A mano';
  String get fromWatch => 'Del reloj';
  String get file => 'Archivo';
  String get latestActivities => 'Últimas actividades';
  String get backedUpShort => 'Respaldada';
  String get pendingShort => 'Pendiente de respaldo';
  String get sessionSaved => 'Sesión guardada. Ya cuenta en tu carga de la semana.';
  String get logByHand => 'Anotar a mano';
  String get saveSession => 'Guardar sesión';
  String get sessionData => 'Datos de la sesión';
  String get durationMin => 'Duración (min)';
  String get distanceKm => 'Distancia (km)';
  String get enterMinutes => 'Indica cuántos minutos duró.';
  String get howHardDidItFeel => '¿Qué tan dura la sentiste?';
  String get effortScale => '1 es muy suave y 10 es tu máximo.';
  String get pickEffort => 'Elige un valor para calcular tu carga.';
  String get watchSessions => 'Sesiones del reloj';
  String get connectWithHealth => 'Conectar con Salud';
  String get connectedToHealth => 'Conectado con Apple Salud';
  String get connectedHint => 'Las sesiones nuevas de ciclismo, running y trekking llegan solas. Solo leemos estos datos: nunca escribimos en Salud.';
  String get newSessions => 'Sesiones nuevas';
  String get bringSessions => 'Trae tus sesiones sin anotar nada';
  String get bringSessionsHint => 'Después de entrenar con tu reloj, la aplicación toma tus sesiones de la app Salud del teléfono.';
  String get whatFor => 'Para qué usamos estos datos';
  String get workouts => 'Entrenamientos';
  String get workoutsUse => 'Para sumar la sesión a tu historial.';
  String get durationAndDistance => 'Duración y distancia';
  String get durationUse => 'Para calcular tu carga de la semana.';
  String get heartRate => 'Pulso';
  String get heartRateUse => 'Para estimar el esfuerzo si no lo indicas.';
  String get withoutPermission => 'Sin permiso no leemos nada. Puedes seguir anotando tus sesiones a mano o conectar Salud más adelante en Ajustes.';
  String get revokeAnytime => 'Puedes quitar el permiso cuando quieras en Ajustes.';
  String get loadUpdated => 'Actualizamos tu carga de la semana';
  String get estimateFromPulse => 'Si no respondes, lo estimamos con tu pulso.';
  String get reviewSession => 'Revisa la sesión';
  String get uploadFile => 'Subir archivo';
  String get chooseAnother => 'Elegir otro archivo';
  String get chooseFit => 'Elige tu archivo .fit';
  String get fitHint => 'Lo exportas desde tu ciclocomputador o reloj. Puede pesar hasta 10 MB.';
  String get openFiles => 'Abrir mis archivos';
  String get cantUseFile => 'No pudimos usar este archivo';
  String get wrongFormat => '«salida_domingo.gpx» no es un archivo .fit. Exporta la sesión en formato .fit e inténtalo de nuevo.';
  String get whatYouGet => 'Qué obtienes';
  String get powerOverRide => 'Potencia a lo largo de la salida';
  String get cadence => 'Cadencia de pedaleo';
  String get heartRateZones => 'Pulso y zonas';
  String get bikeRide => 'Salida en bicicleta';
  String get fitFileLine => 'salida_domingo.fit · 2,4 MB';
  String averageMax(String average, String maximum) => 'Media $average · Máx. $maximum';
  String get averagePace => 'Ritmo medio';
  String get movingTime => 'Tiempo en movimiento';
  String get elevationGain => 'Desnivel positivo';
  String get totalTime => 'Tiempo total';
  String get averageSpeed => 'Velocidad media';
  String get maxSpeed => 'Velocidad máxima';
  String get elevationLoss => 'Desnivel negativo';
  String get maxAltitude => 'Altura máxima';
  String get climbPerHour => 'Ascenso por hora';
  String get pace => 'Ritmo';
  String get timeLabel => 'Tiempo';
  String get avgSpeedShort => 'Vel. media';
  String get waitingGps => 'Esperando señal del GPS…';
  String get osmMap => 'Mapa de OpenStreetMap';
  String get shareOnIphone => 'Compartir la imagen funciona en el iPhone.';
  String get storyImage => 'Imagen para historias';
  String get transparent => 'Transparente';
  String get darkBackground => 'Fondo oscuro';
  String get share => 'Compartir';
  String get shareHint => 'Se abre el menú para compartir de iOS: elige Instagram para ponerla en una historia o "Guardar imagen" para dejarla en Fotos. Con fondo transparente, la ruta y los datos quedan sobre tu foto.';
  String get noticesOff => 'Las notificaciones están desactivadas: verás los avisos solo en la pantalla de la ruta.';
  String get fuelingPitch => 'En rutas de más de 1 h conviene comer. Te recordamos cuándo.';
  String get fuelingSubtitle => 'Recordatorios para comer mientras entrenas';
  String get whatDoYouCarry => '¿Qué llevas?';
  String almostNoCarbs(String item) => '$item casi no tiene carbohidratos: elige otro o deja los gramos genéricos.';
  String get howLong => '¿Cuánto planeas que dure?';
  String suggestion(String plan) => 'Sugerencia: $plan';
  String get carbsPerHour => 'Carbohidratos por hora';
  String get above90 => 'Sobre 90 g/h solo conviene si ya lo has practicado: el intestino necesita acostumbrarse.';
  String get remindEvery => 'Avisar cada';
  String firstNotice(int minutes, String dose) => 'Primer aviso a los $minutes min. En cada aviso: $dose.';
  String get carbsInGrams => 'Carbohidratos (gramos)';
  String get carbsInGramsHint => 'Geles, barras, bebida, fruta… lo anotas en gramos de carbohidratos';
  String carbsPerUnit(int grams, String unit) => '$grams g de carbohidratos por $unit';
  String get backToGeneric => 'Volver a gramos genéricos';
  String get applyToRoute => 'Aplicar a esta ruta';
  String get saveAndTurnOn => 'Guardar y activar';
  String get removeNotices => 'Quitar los avisos en esta ruta';
  String get fuelingScience => 'Las cantidades siguen las guías del ACSM: se cuentan por hora y no por peso, porque el límite es lo que el intestino alcanza a absorber. Con tus respuestas al terminar, la próxima sugerencia se ajusta.';
  String eatIn(String time) => 'Comer en $time';
  String remindIn(int minutes) => 'Recordar en $minutes min';
  String get skip => 'Omitir';
  String get ate => 'Comí';
  String carbsShort(int grams) => '$grams g carbos';
  String get noAnswers => 'No respondiste avisos. Si comiste algo, anótalo aquí.';
  String eatenSummary(int eaten, int total, int rate, int planned) => 'Comiste $eaten de $total veces · $rate g/h (plan: $planned g/h)';
  String get carbsG => 'Carbohidratos (g)';
  String get howDidItSit => '¿Cómo te cayó lo que comiste?';
  String get howDidItSitHint => 'Con esto ajustamos la sugerencia de tu próxima ruta.';
  String get addToDiary => 'Sumar a mi registro (recomendado)';
  String addToDiaryBonus(int? kcal) => 'No se descuenta de tu día: tu meta de hoy sube +$kcal kcal por la ruta, y lo que comiste ya está contado ahí.';
  String get addToDiaryHint => 'Queda en tu diario, en «En ruta».';
  String get currentPace => 'Ritmo actual';
  String get elevationShort => 'Desnivel +';
  String get speed => 'Velocidad';
  String get altitude => 'Altura';
  String get minimizeRecording => 'Minimizar (sigue grabando)';
  String get turnOnFueling => 'Activar alimentación en ruta';
  String get noSignal => 'Sin señal';
  String get pausedCaps => 'EN PAUSA';
  String get timeCaps => 'TIEMPO';
  String get resume => 'Reanudar';
  String get pause => 'Pausar';
  String get canLock => 'Puedes bloquear el teléfono: la ruta se sigue grabando.';
  String get activitySaved => 'Actividad guardada';
  String get discardAsk => '¿Descartar esta actividad? La ruta no se guardará.';
  String get saveActivity => 'Guardar actividad';
  String get notesHint => '¿Cómo te sentiste? ¿Algo que recordar de la ruta?';
  String get effortHint => 'Esfuerzo de toda la sesión, de 1 a 10. Con esto se calcula tu carga de entrenamiento.';
  String veryShort(String distance) => 'La ruta es muy corta ($distance). Puedes guardarla igual o descartarla.';
  String get keepRecording => 'Seguir grabando';
  String get savedOffline => 'Se guarda en el teléfono aunque no tengas internet y se respalda en tu cuenta cuando haya conexión.';
  String bpm(int beats) => '$beats ppm';
  String get averagePulse => 'Pulso medio';
  String get power => 'Potencia';
  String get cadenceShort => 'Cadencia';
}

class CardioTextsEn implements CardioTexts {
  const CardioTextsEn();

  // --- Comida en ruta ---
  @override
  String dose(String amount, String? unit, String item, int carbs) => '$amount ${unit == null ? '' : '$unit of '}$item (~$carbs g of carbs)';

  @override
  String get genericCarbs => 'Carbs on the go';

  @override
  String fuelLine(int carbs, int rate) => '$carbs g of carbs · $rate g/h';
  @override
  String ateTimes(int eaten, int total) => ' · you ate $eaten of $total times';
  @override
  String times(int n) => n == 1 ? 'once' : '$n times';
  @override
  String get nextTimeFuel => 'On routes longer than an hour, eating 30 to 60 g of carbs per hour helps you perform and recover. Next time you can turn on the reminders before you start.';
  @override
  String targetRaised(int kcal) => ' Today your target goes up by +$kcal kcal thanks to this route.';

  @override
  String get paceShort => 'pace';
  @override
  String activities(int n) => n == 1 ? 'activity' : 'activities';
  @override
  String get servingUnit => 'serving';
  @override
  String servingOf(int grams) => 'serving of $grams g';

  @override
  String get timeToEat => 'Time to eat';
  @override
  String fuelAlertBody(String dose) => '$dose. Press and hold to log it.';
  @override
  String fuelHintTitle(String sport) => "You've been out for an hour of $sport";
  @override
  String get fuelHintBody => "If you're going to keep going, eat something: 30 to 60 g of carbs per hour help you keep your energy up.";
  @override
  String gramsOfCarbs(int grams) => '$grams g of carbs';
  @override
  String doseRate(int grams, int minutes) => '$grams g/h · every $minutes min';
  @override
  String onTheRoute(String item) => '$item (on the go)';
  @override
  String get fuelNotNeeded => "Under an hour there's no need to eat: water is enough. If you want to anyway, we'll remind you.";
  @override
  String fuelRecommended(String duration, String range) => 'For $duration, $range of carbs per hour are recommended.';
  @override
  String fuelLower(int last, int next) => "Last time $last g/h felt heavy: we're going down to $next g/h. Try smaller portions, gels or a drink.";
  @override
  String fuelRaise(int last, int next) => "Last time you ran low on energy with $last g/h: we're going up to $next g/h.";
  @override
  String fuelTrainGut(int times, int next) => 'It has gone well $times times in a row. If you want to train your gut, you can try $next g/h.';
  @override
  String fuelKeep(int last) => "Last time $last g/h went well: we're keeping it.";
  @override
  String fuelSpaced(int minutes) => "You skipped several reminders on your last routes: we're spacing them every $minutes min.";
  @override
  String get editActivity => 'Edit activity';
  @override
  String deleteAsk(String title) => 'Delete "$title"? Its backup is deleted too.';
  @override
  String get activityDeleted => 'Activity deleted';
  @override
  String nowIs(String sport) => "It's now $sport";
  @override
  String get activityNotFound => 'Activity not found.';
  @override
  String get shareImage => 'Share image';
  @override
  String get options => 'Options';
  @override
  String get editTitleAndDescription => 'Edit title and description';
  @override
  String get weightForCalories => 'Log your weight in Progress to estimate calories.';
  @override
  String estimatedEffort(int effort) => 'Estimated: $effort/10';
  @override
  String get howHard => 'How hard was it?';
  @override
  String get load => 'Load';
  @override
  String get estimatedFromSpeed => 'Estimated from your speed';
  @override
  String get loadFormula => 'Effort × minutes';
  @override
  String get loadHint => 'Session load: perceived effort (1–10) × minutes. It lets you compare strength and cardio.';
  @override
  String get fueling => 'Fueling on the go';
  @override
  String get addedToDiary => "Added to that day's diary.";
  @override
  String get elevationProfile => 'Elevation profile';
  @override
  String get splits => 'Splits by kilometer';
  @override
  String get shareStory => 'Share image for stories';
  @override
  String get backedUp => 'Backed up to your account';
  @override
  String get savedOnPhone => "Saved on your phone; it's backed up when you're online";
  @override
  String pendingBackup(int count) => "$count ${count == 1 ? 'activity waiting' : 'activities waiting'} for backup: uploaded when you're online.";
  @override
  String get noRoutesYet => "You haven't recorded any routes yet";
  @override
  String get noRoutesHint => "Tap Start in Record: the app tracks distance, pace and elevation with your phone's GPS.";
  @override
  String get noLocation => "Routes can't be recorded without location access. Turn it on in iOS Settings.";
  @override
  String get searchingGps => 'Searching for GPS…';
  @override
  String gpsReady(Object meters) => 'GPS ready · ±$meters m';
  @override
  String get locationWillAsk => "You'll be asked for location access when you start";
  @override
  String get locationOff => 'Location is off';
  @override
  String get gpsOnIphone => 'GPS works on the iPhone';
  @override
  String get checkingGps => 'Checking the GPS…';
  @override
  String get backToRecording => 'Back to the recording';
  @override
  String startSport(String sport) => 'Start $sport';
  @override
  String get continueCaps => 'CONTINUE';
  @override
  String get startCaps => 'START';
  @override
  String get byHand => 'By hand';
  @override
  String get fromWatch => 'From watch';
  @override
  String get file => 'File';
  @override
  String get latestActivities => 'Latest activities';
  @override
  String get backedUpShort => 'Backed up';
  @override
  String get pendingShort => 'Waiting for backup';
  @override
  String get sessionSaved => 'Session saved. It already counts toward your weekly load.';
  @override
  String get logByHand => 'Log by hand';
  @override
  String get saveSession => 'Save session';
  @override
  String get sessionData => 'Session details';
  @override
  String get durationMin => 'Duration (min)';
  @override
  String get distanceKm => 'Distance (km)';
  @override
  String get enterMinutes => 'Enter how many minutes it lasted.';
  @override
  String get howHardDidItFeel => 'How hard did it feel?';
  @override
  String get effortScale => '1 is very easy and 10 is your maximum.';
  @override
  String get pickEffort => 'Pick a value to work out your load.';
  @override
  String get watchSessions => 'Watch sessions';
  @override
  String get connectWithHealth => 'Connect with Health';
  @override
  String get connectedToHealth => 'Connected to Apple Health';
  @override
  String get connectedHint => 'New cycling, running and hiking sessions arrive on their own. We only read this data: we never write to Health.';
  @override
  String get newSessions => 'New sessions';
  @override
  String get bringSessions => 'Bring in your sessions without logging anything';
  @override
  String get bringSessionsHint => 'After you train with your watch, the app picks up your sessions from the Health app on your phone.';
  @override
  String get whatFor => 'What we use this data for';
  @override
  String get workouts => 'Workouts';
  @override
  String get workoutsUse => 'To add the session to your history.';
  @override
  String get durationAndDistance => 'Duration and distance';
  @override
  String get durationUse => 'To work out your weekly load.';
  @override
  String get heartRate => 'Heart rate';
  @override
  String get heartRateUse => "To estimate the effort if you don't enter it.";
  @override
  String get withoutPermission => "Without permission we don't read anything. You can keep logging your sessions by hand or connect Health later in Settings.";
  @override
  String get revokeAnytime => 'You can take the permission away whenever you want in Settings.';
  @override
  String get loadUpdated => 'We updated your weekly load';
  @override
  String get estimateFromPulse => "If you don't answer, we'll estimate it from your heart rate.";
  @override
  String get reviewSession => 'Review the session';
  @override
  String get uploadFile => 'Upload file';
  @override
  String get chooseAnother => 'Choose another file';
  @override
  String get chooseFit => 'Choose your .fit file';
  @override
  String get fitHint => 'You export it from your bike computer or watch. It can be up to 10 MB.';
  @override
  String get openFiles => 'Open my files';
  @override
  String get cantUseFile => "We couldn't use this file";
  @override
  String get wrongFormat => "“sunday_ride.gpx” isn't a .fit file. Export the session as .fit and try again.";
  @override
  String get whatYouGet => 'What you get';
  @override
  String get powerOverRide => 'Power throughout the ride';
  @override
  String get cadence => 'Pedaling cadence';
  @override
  String get heartRateZones => 'Heart rate and zones';
  @override
  String get bikeRide => 'Bike ride';
  @override
  String get fitFileLine => 'sunday_ride.fit · 2.4 MB';
  @override
  String averageMax(String average, String maximum) => 'Avg. $average · Max. $maximum';
  @override
  String get averagePace => 'Average pace';
  @override
  String get movingTime => 'Moving time';
  @override
  String get elevationGain => 'Elevation gain';
  @override
  String get totalTime => 'Total time';
  @override
  String get averageSpeed => 'Average speed';
  @override
  String get maxSpeed => 'Top speed';
  @override
  String get elevationLoss => 'Elevation loss';
  @override
  String get maxAltitude => 'Highest point';
  @override
  String get climbPerHour => 'Climb per hour';
  @override
  String get pace => 'Pace';
  @override
  String get timeLabel => 'Time';
  @override
  String get avgSpeedShort => 'Avg. speed';
  @override
  String get waitingGps => 'Waiting for the GPS signal…';
  @override
  String get osmMap => 'OpenStreetMap map';
  @override
  String get shareOnIphone => 'Sharing the image works on the iPhone.';
  @override
  String get storyImage => 'Image for stories';
  @override
  String get transparent => 'Transparent';
  @override
  String get darkBackground => 'Dark background';
  @override
  String get share => 'Share';
  @override
  String get shareHint => 'The iOS share menu opens: choose Instagram to add it to a story, or "Save Image" to keep it in Photos. With a transparent background, the route and the data sit on top of your photo.';
  @override
  String get noticesOff => "Notifications are off: you'll only see the reminders on the route screen.";
  @override
  String get fuelingPitch => "On routes longer than 1 h it's a good idea to eat. We'll remind you when.";
  @override
  String get fuelingSubtitle => 'Reminders to eat while you train';
  @override
  String get whatDoYouCarry => 'What are you carrying?';
  @override
  String almostNoCarbs(String item) => '$item has almost no carbs: choose something else or keep the generic grams.';
  @override
  String get howLong => 'How long do you plan to be out?';
  @override
  String suggestion(String plan) => 'Suggestion: $plan';
  @override
  String get carbsPerHour => 'Carbs per hour';
  @override
  String get above90 => "Going above 90 g/h only makes sense if you've practiced it: your gut needs to get used to it.";
  @override
  String get remindEvery => 'Remind me every';
  @override
  String firstNotice(int minutes, String dose) => 'First reminder at $minutes min. Each reminder: $dose.';
  @override
  String get carbsInGrams => 'Carbs (grams)';
  @override
  String get carbsInGramsHint => 'Gels, bars, drinks, fruit… you log it in grams of carbs';
  @override
  String carbsPerUnit(int grams, String unit) => '$grams g of carbs per $unit';
  @override
  String get backToGeneric => 'Back to generic grams';
  @override
  String get applyToRoute => 'Apply to this route';
  @override
  String get saveAndTurnOn => 'Save and turn on';
  @override
  String get removeNotices => 'Remove the reminders for this route';
  @override
  String get fuelingScience => "The amounts follow the ACSM guidelines: they're counted per hour and not per body weight, because the limit is what your gut can absorb. Your answers at the end adjust the next suggestion.";
  @override
  String eatIn(String time) => 'Eat in $time';
  @override
  String remindIn(int minutes) => 'Remind me in $minutes min';
  @override
  String get skip => 'Skip';
  @override
  String get ate => 'I ate';
  @override
  String carbsShort(int grams) => '$grams g carbs';
  @override
  String get noAnswers => "You didn't answer any reminders. If you ate something, log it here.";
  @override
  String eatenSummary(int eaten, int total, int rate, int planned) => 'You ate $eaten of $total times · $rate g/h (plan: $planned g/h)';
  @override
  String get carbsG => 'Carbs (g)';
  @override
  String get howDidItSit => 'How did what you ate sit with you?';
  @override
  String get howDidItSitHint => 'We use this to adjust the suggestion for your next route.';
  @override
  String get addToDiary => 'Add to my diary (recommended)';
  @override
  String addToDiaryBonus(int? kcal) => "It isn't taken away from your day: today's target goes up by +$kcal kcal because of the route, and what you ate is already counted there.";
  @override
  String get addToDiaryHint => 'It goes to your diary, under “On the go”.';
  @override
  String get currentPace => 'Current pace';
  @override
  String get elevationShort => 'Elev. +';
  @override
  String get speed => 'Speed';
  @override
  String get altitude => 'Altitude';
  @override
  String get minimizeRecording => 'Minimize (keeps recording)';
  @override
  String get turnOnFueling => 'Turn on fueling on the go';
  @override
  String get noSignal => 'No signal';
  @override
  String get pausedCaps => 'PAUSED';
  @override
  String get timeCaps => 'TIME';
  @override
  String get resume => 'Resume';
  @override
  String get pause => 'Pause';
  @override
  String get canLock => 'You can lock your phone: the route keeps recording.';
  @override
  String get activitySaved => 'Activity saved';
  @override
  String get discardAsk => "Discard this activity? The route won't be saved.";
  @override
  String get saveActivity => 'Save activity';
  @override
  String get notesHint => 'How did you feel? Anything to remember about the route?';
  @override
  String get effortHint => "Effort for the whole session, from 1 to 10. It's used to work out your training load.";
  @override
  String veryShort(String distance) => 'The route is very short ($distance). You can save it anyway or discard it.';
  @override
  String get keepRecording => 'Keep recording';
  @override
  String get savedOffline => "It's saved on your phone even without internet, and backed up to your account when you're online.";

  @override
  String bpm(int beats) => '$beats bpm';
  @override
  String get averagePulse => 'Average heart rate';
  @override
  String get power => 'Power';
  @override
  String get cadenceShort => 'Cadence';
}
