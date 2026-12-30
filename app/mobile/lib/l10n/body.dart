/// Peso, medidas, fotos de progreso y perfil corporal.
library;

import '../core/body/energy.dart';
import '../core/body/progress.dart';

class BodyTexts {
  const BodyTexts();

  // --- Metas y perfil corporal ---
  String goalName(GoalType t) => switch (t) { GoalType.lose => 'Perder peso', GoalType.maintain => 'Mantener peso', GoalType.gain => 'Ganar masa muscular' };
  String goalShort(GoalType t) => switch (t) { GoalType.lose => 'Perder', GoalType.maintain => 'Mantener', GoalType.gain => 'Ganar' };
  String goalHint(GoalType t) => switch (t) { GoalType.lose => 'Peso objetivo menor al actual', GoalType.maintain => 'Peso que quieres sostener', GoalType.gain => 'Peso objetivo mayor al actual' };
  String goalVerb(GoalType t) => switch (t) { GoalType.lose => 'bajar de peso', GoalType.maintain => 'mantener el peso', GoalType.gain => 'subir de peso' };
  String targetKg(String kg) => 'Meta $kg kg';
  String get noTarget => 'Sin peso objetivo';
  String percentDone(int n) => '$n% logrado';
  (String, String) activity(ActivityLevel a) => switch (a) {
        ActivityLevel.sedentary => ('Sedentaria', 'Trabajo sentado y casi sin entrenar'),
        ActivityLevel.light => ('Ligera', '1 a 3 entrenamientos por semana'),
        ActivityLevel.moderate => ('Moderada', '3 a 5 entrenamientos por semana'),
        ActivityLevel.high => ('Alta', '6 o 7 entrenamientos por semana, o trabajo físico'),
        ActivityLevel.veryHigh => ('Muy alta', 'Dobles sesiones casi a diario, o trabajo muy físico'),
      };
  String heightRange(int min, int max) => 'La estatura va entre $min y $max cm.';
  String weightLimits(int min, int max) => 'El peso va entre $min y $max kg.';
  String toGoal(GoalType t, String kcal) => 'Para ${goalVerb(t)} · $kcal kcal';
  String suggestionHelp(GoalType t) => 'Meta: ${goalVerb(t)} (se cambia en Progreso), con ${switch (t) { GoalType.lose => '15 % menos calorías que tu gasto', GoalType.gain => '10 % más calorías que tu gasto', GoalType.maintain => 'las mismas calorías que tu gasto' }}. '
      'Proteína ${t == GoalType.lose ? '2,2–2,8' : '1,6–2,2'} g por kg (ISSN), grasa 20–30 % de las calorías, fibra 14 g cada 1000 kcal y el resto en carbohidratos.';
  String get logMeasurements => 'Registrar medidas';
  String get measurementsSaved => 'Medidas guardadas';
  String get measurements => 'Medidas';
  String get log => 'Registrar';
  String get measurementsHint => 'Anota la cintura, cadera o brazo cada 2–4 semanas: al ganar músculo y perder grasa el peso puede no moverse y las medidas sí.';
  String sinceStart(String change) => '$change cm desde el inicio  ';
  String get loggedMeasurements => 'Medidas registradas';
  String get seeRecords => 'Ver registros';
  String get measureHowTo => 'Medidas de hoy en centímetros. Llena solo las que quieras seguir; mide siempre en el mismo punto y a la misma hora.';
  String measureRange(int min, int max) => 'Escribe al menos una medida entre $min y $max cm.';
  String get noRecords => 'Sin registros.';
  String deleteMeasurements(String date) => 'Eliminar las medidas del $date';
  String measurementsDeleted(String date) => 'Medidas del $date eliminadas';
  String get progressPhoto => 'Foto de progreso';
  String get photoSaved => 'Foto guardada en el teléfono';
  String get progressPhotos => 'Fotos de progreso';
  String get add => 'Agregar';
  String get photosHint => 'Una foto cada pocas semanas, con la misma luz y postura, muestra cambios que la báscula no ve. Se guardan solo en este teléfono.';
  String get photosPrivate => 'Se guardan solo en este teléfono, no en la nube.';
  String photoFrom(String date) => 'Foto del $date';
  String get compare => 'Comparar antes y ahora';
  String get deletePhoto => 'Eliminar foto';
  String photoDeleted(String date) => 'Foto del $date eliminada';
  String beforeAndNowDays(int days) => 'Antes y ahora · $days días';
  String get beforeAndNow => 'Antes y ahora';
  String get before => 'Antes';
  String get now => 'Ahora';
  String get noWeightYet => 'Aún no registras tu peso';
  String get noWeightHint => 'Anota tu peso de hoy abajo; con unos pocos registros verás tu gráfica.';
  String get noRecordsInPeriod => 'Sin registros en este período.';
  String get weightChart => 'peso';
  String get secondWeight => 'Registra un segundo peso para ver la tendencia.';
  String deleteWeight(String date) => 'Eliminar el registro del $date';
  String weightDeleted(String date) => 'Peso del $date eliminado';
  String get goalReached => '¡Llegaste a tu meta!';
  String goalReachedAsk(String kg, String goal) => 'Pesas $kg kg y tu meta era $goal kg. ¿Quieres mantener este peso o ponerte una meta nueva?';
  String get maintain => 'Mantener';
  String get newGoal => 'Nueva meta';
  String get goalSavedNoProfile => 'Meta guardada. Completa tu perfil corporal (Ajustes › Perfil corporal) para ajustar tus calorías.';
  String goalSavedAdjusted(String min, String max) => 'Meta guardada. Tus objetivos se ajustaron a $min–$max kcal.';
  String get goalAchieved => '¡Meta lograda!';
  String get goalAchievedHint => '¿Quieres mantener este peso o ponerte una meta nueva? Al elegir, tus calorías se ajustan solas.';
  String maintainKg(String kg) => 'Mantener $kg kg';
  String get editGoal => 'Editar meta';
  String get goalStart => 'Inicio de la meta';
  String get whatsYourGoal => '¿Cuál es tu meta?';
  String targetWeight({required bool optional}) => 'Peso objetivo (kg)${optional ? ' · opcional' : ''}';
  String get targetExample => 'ej: 78';
  String since(String date) => 'Desde $date';
  String weightRangeError(String min, String max) => 'El peso debe estar entre $min y $max kg.';
  String goalDirection(String kg, String goal, {required bool lower}) => 'Tu último peso es $kg kg: para «$goal» la meta debería estar ${lower ? 'por debajo' : 'por encima'}.';
  String get goalAdjustHint => 'Al guardar, tus calorías y macros se ajustan a la meta (puedes deshacerlo).';
  String get currentWeight => 'Peso actual';
  String get changeSinceStart => 'Cambio desde el inicio';
  String get totalChange => 'Cambio total';
  String kgPerWeek(String kg) => '$kg kg por semana';
  String get towardGoal => 'Va hacia tu meta';
  String get awayFromGoal => 'Se aleja de tu meta';
  String get goalDone => 'Meta lograda';
  String get exactlyAtGoal => 'justo en la meta';
  String fromGoal(String kg, {required bool below}) => '$kg kg ${below ? 'bajo' : 'sobre'} la meta';
  String get differenceToGoal => 'Diferencia con la meta';
  String get toReachGoal => 'Para llegar a la meta';
  String get estimatedArrival => 'Llegada estimada';
  String get basedOnTrend => 'según tu tendencia';
  String get noTrend => 'sin tendencia hacia la meta';
  String get projectionHint => 'Proyección con la tendencia de las últimas 4 semanas';
  String get weightUpdated => 'Peso actualizado';
  String get weightLogged => 'Peso registrado';
  String get logWeight => 'Registrar peso';
  String get recordDate => 'Fecha del registro';
  String get updateThatDay => 'Actualizar el peso de ese día';
  String weightRange(String min, String max) => 'Ingresa un peso entre $min y $max kg.';
  String willReplace(String kg) => 'Ya hay un registro de $kg kg ese día; se reemplazará.';
  String get bodyProfile => 'Perfil corporal';
  String get birthDate => 'Fecha de nacimiento';
  String get profileSaved => 'Perfil guardado';
  String get rangesReplaced => 'Se reemplazarán los rangos de tus objetivos diarios.';
  String get apply => 'Aplicar';
  String get goalsUpdated => 'Objetivos actualizados';
  String get yourData => 'Tus datos';
  String get heightCm => 'Estatura (cm)';
  String get weightKg => 'Peso (kg)';
  String lastWeight(String date) => 'Último peso registrado: $date';
  String bornOn(String date, int age) => '$date · $age años';
  String get sexHint => 'Sexo (la fórmula usa valores distintos)';
  String get mapFigure => 'Figura del mapa de músculos';
  String get normalWeek => 'Actividad en una semana normal';
  String get activityWithoutRoutes => 'Cuenta tu día a día y tus entrenamientos de fuerza, sin las rutas que grabas en la app: el gasto de cada ruta se suma solo a la meta de ese día.';
  String get activityWithRoutes => 'Cuenta todos tus entrenamientos, rutas incluidas (sumar las rutas a la meta del día está desactivado en Ajustes).';
  String get saveProfile => 'Guardar perfil';
  String get estimatedExpenditure => 'Gasto calórico estimado';
  String get withFormula => 'Con la fórmula';
  String get completeYourData => 'Completa tus datos';
  String atRest(String kcal) => 'Reposo $kcal kcal';
  String get withYourLogs => 'Con tus registros';
  String daysLogged(int days, int total) => '$days de $total días registrados';
  String observedLine(int days, String sign, String kg) => '$days días · $sign$kg kg/sem';
  String expenditureNeeds(int days, int span, int weighIns, int covered) => 'Para medir tu gasto real hacen falta $days días con comidas registradas y al menos 3 pesajes que abarquen $span días, dentro de las últimas 4 semanas (llevas $weighIns ${weighIns == 1 ? 'pesaje' : 'pesajes'} en $covered días). Mientras, se usa la fórmula de Mifflin-St Jeor.';
  String expenditureHow(String kcal) => 'Tu gasto real es la ingesta promedio ($kcal kcal) menos el cambio de peso convertido en calorías. Los días anotados a medias no se cuentan.';
  String get suggestedGoals => 'Objetivos sugeridos';
  String get basedOnFormula => 'Según la fórmula';
  String get basedOnLogs => 'Según tus registros';
  String get missingData => 'Faltan datos';
  String get missingDataHint => 'Completa estatura, peso, fecha de nacimiento y sexo para calcular una sugerencia.';
  String todayRange(String range) => 'hoy $range';
  String get applyToGoals => 'Aplicar a mis objetivos';
}

class BodyTextsEn implements BodyTexts {
  const BodyTextsEn();

  // --- Metas y perfil corporal ---
  @override
  String goalName(GoalType t) => switch (t) { GoalType.lose => 'Lose weight', GoalType.maintain => 'Maintain weight', GoalType.gain => 'Build muscle' };
  @override
  String goalShort(GoalType t) => switch (t) { GoalType.lose => 'Lose', GoalType.maintain => 'Maintain', GoalType.gain => 'Gain' };
  @override
  String goalHint(GoalType t) => switch (t) { GoalType.lose => 'Target weight below your current one', GoalType.maintain => 'The weight you want to keep', GoalType.gain => 'Target weight above your current one' };
  @override
  String goalVerb(GoalType t) => switch (t) { GoalType.lose => 'lose weight', GoalType.maintain => 'maintain your weight', GoalType.gain => 'gain weight' };
  @override
  String targetKg(String kg) => 'Goal $kg kg';
  @override
  String get noTarget => 'No target weight';
  @override
  String percentDone(int n) => '$n% done';
  @override
  (String, String) activity(ActivityLevel a) => switch (a) {
        ActivityLevel.sedentary => ('Sedentary', 'Desk job and almost no training'),
        ActivityLevel.light => ('Light', '1 to 3 workouts a week'),
        ActivityLevel.moderate => ('Moderate', '3 to 5 workouts a week'),
        ActivityLevel.high => ('High', '6 or 7 workouts a week, or physical work'),
        ActivityLevel.veryHigh => ('Very high', 'Two sessions almost every day, or very physical work'),
      };
  @override
  String heightRange(int min, int max) => 'Height goes from $min to $max cm.';
  @override
  String weightLimits(int min, int max) => 'Weight goes from $min to $max kg.';
  @override
  String toGoal(GoalType t, String kcal) => 'To ${goalVerb(t)} · $kcal kcal';
  @override
  String suggestionHelp(GoalType t) => 'Goal: ${goalVerb(t)} (change it in Progress), with ${switch (t) { GoalType.lose => '15% fewer calories than you burn', GoalType.gain => '10% more calories than you burn', GoalType.maintain => 'the same calories you burn' }}. '
      'Protein ${t == GoalType.lose ? '2.2–2.8' : '1.6–2.2'} g per kg (ISSN), fat 20–30% of calories, fiber 14 g per 1,000 kcal and the rest from carbs.';

  @override
  String get logMeasurements => 'Log measurements';
  @override
  String get measurementsSaved => 'Measurements saved';
  @override
  String get measurements => 'Measurements';
  @override
  String get log => 'Log';
  @override
  String get measurementsHint => 'Log your waist, hips or arm every 2–4 weeks: when you gain muscle and lose fat, your weight may not move but your measurements will.';
  @override
  String sinceStart(String change) => '$change cm since the start  ';
  @override
  String get loggedMeasurements => 'Logged measurements';
  @override
  String get seeRecords => 'See records';
  @override
  String get measureHowTo => "Today's measurements in centimeters. Fill in only the ones you want to follow; always measure at the same spot and at the same time of day.";
  @override
  String measureRange(int min, int max) => 'Enter at least one measurement between $min and $max cm.';
  @override
  String get noRecords => 'No records.';
  @override
  String deleteMeasurements(String date) => 'Delete the measurements from $date';
  @override
  String measurementsDeleted(String date) => 'Measurements from $date deleted';
  @override
  String get progressPhoto => 'Progress photo';
  @override
  String get photoSaved => 'Photo saved on your phone';
  @override
  String get progressPhotos => 'Progress photos';
  @override
  String get add => 'Add';
  @override
  String get photosHint => "One photo every few weeks, with the same light and pose, shows changes the scale can't see. They're kept only on this phone.";
  @override
  String get photosPrivate => "They're kept only on this phone, not in the cloud.";
  @override
  String photoFrom(String date) => 'Photo from $date';
  @override
  String get compare => 'Compare before and now';
  @override
  String get deletePhoto => 'Delete photo';
  @override
  String photoDeleted(String date) => 'Photo from $date deleted';
  @override
  String beforeAndNowDays(int days) => 'Before and now · $days days';
  @override
  String get beforeAndNow => 'Before and now';
  @override
  String get before => 'Before';
  @override
  String get now => 'Now';
  @override
  String get noWeightYet => "You haven't logged your weight yet";
  @override
  String get noWeightHint => "Log today's weight below; after a few entries you'll see your chart.";
  @override
  String get noRecordsInPeriod => 'No records in this period.';
  @override
  String get weightChart => 'weight';
  @override
  String get secondWeight => 'Log a second weight to see the trend.';
  @override
  String deleteWeight(String date) => 'Delete the entry from $date';
  @override
  String weightDeleted(String date) => 'Weight from $date deleted';
  @override
  String get goalReached => 'You reached your goal!';
  @override
  String goalReachedAsk(String kg, String goal) => 'You weigh $kg kg and your goal was $goal kg. Do you want to maintain this weight or set a new goal?';
  @override
  String get maintain => 'Maintain';
  @override
  String get newGoal => 'New goal';
  @override
  String get goalSavedNoProfile => 'Goal saved. Complete your body profile (Settings › Body profile) to adjust your calories.';
  @override
  String goalSavedAdjusted(String min, String max) => 'Goal saved. Your targets were adjusted to $min–$max kcal.';
  @override
  String get goalAchieved => 'Goal achieved!';
  @override
  String get goalAchievedHint => 'Do you want to maintain this weight or set a new goal? Your calories adjust on their own when you choose.';
  @override
  String maintainKg(String kg) => 'Maintain $kg kg';
  @override
  String get editGoal => 'Edit goal';
  @override
  String get goalStart => 'Goal start date';
  @override
  String get whatsYourGoal => "What's your goal?";
  @override
  String targetWeight({required bool optional}) => 'Target weight (kg)${optional ? ' · optional' : ''}';
  @override
  String get targetExample => 'e.g. 78';
  @override
  String since(String date) => 'Since $date';
  @override
  String weightRangeError(String min, String max) => 'The weight must be between $min and $max kg.';
  @override
  String goalDirection(String kg, String goal, {required bool lower}) => 'Your latest weight is $kg kg: to “$goal”, the goal should be ${lower ? 'lower' : 'higher'}.';
  @override
  String get goalAdjustHint => 'When you save, your calories and macros adjust to the goal (you can undo it).';
  @override
  String get currentWeight => 'Current weight';
  @override
  String get changeSinceStart => 'Change since the start';
  @override
  String get totalChange => 'Total change';
  @override
  String kgPerWeek(String kg) => '$kg kg per week';
  @override
  String get towardGoal => 'Heading toward your goal';
  @override
  String get awayFromGoal => 'Moving away from your goal';
  @override
  String get goalDone => 'Goal achieved';
  @override
  String get exactlyAtGoal => 'right on the goal';
  @override
  String fromGoal(String kg, {required bool below}) => '$kg kg ${below ? 'below' : 'above'} the goal';
  @override
  String get differenceToGoal => 'Difference from the goal';
  @override
  String get toReachGoal => 'To reach the goal';
  @override
  String get estimatedArrival => 'Estimated arrival';
  @override
  String get basedOnTrend => 'based on your trend';
  @override
  String get noTrend => 'no trend toward the goal';
  @override
  String get projectionHint => 'Projection based on the trend of the last 4 weeks';
  @override
  String get weightUpdated => 'Weight updated';
  @override
  String get weightLogged => 'Weight logged';
  @override
  String get logWeight => 'Log weight';
  @override
  String get recordDate => 'Date of the entry';
  @override
  String get updateThatDay => "Update that day's weight";
  @override
  String weightRange(String min, String max) => 'Enter a weight between $min and $max kg.';
  @override
  String willReplace(String kg) => "There's already an entry of $kg kg on that day; it will be replaced.";
  @override
  String get bodyProfile => 'Body profile';
  @override
  String get birthDate => 'Date of birth';
  @override
  String get profileSaved => 'Profile saved';
  @override
  String get rangesReplaced => 'The ranges of your daily goals will be replaced.';
  @override
  String get apply => 'Apply';
  @override
  String get goalsUpdated => 'Goals updated';
  @override
  String get yourData => 'Your details';
  @override
  String get heightCm => 'Height (cm)';
  @override
  String get weightKg => 'Weight (kg)';
  @override
  String lastWeight(String date) => 'Latest logged weight: $date';
  @override
  String bornOn(String date, int age) => '$date · $age years old';
  @override
  String get sexHint => 'Sex (the formula uses different values)';
  @override
  String get mapFigure => 'Figure for the muscle map';
  @override
  String get normalWeek => 'Activity in a normal week';
  @override
  String get activityWithoutRoutes => "Count your daily life and your strength workouts, without the routes you record in the app: what you burn on each route is added only to that day's target.";
  @override
  String get activityWithRoutes => "Count all your training, routes included (adding routes to the day's target is turned off in Settings).";
  @override
  String get saveProfile => 'Save profile';
  @override
  String get estimatedExpenditure => 'Estimated calorie expenditure';
  @override
  String get withFormula => 'With the formula';
  @override
  String get completeYourData => 'Complete your details';
  @override
  String atRest(String kcal) => 'At rest $kcal kcal';
  @override
  String get withYourLogs => 'With your logs';
  @override
  String daysLogged(int days, int total) => '$days of $total days logged';
  @override
  String observedLine(int days, String sign, String kg) => '$days days · $sign$kg kg/wk';
  @override
  String expenditureNeeds(int days, int span, int weighIns, int covered) => 'Measuring your real expenditure takes $days days with logged meals and at least 3 weigh-ins spanning $span days, within the last 4 weeks (you have $weighIns ${weighIns == 1 ? 'weigh-in' : 'weigh-ins'} over $covered days). Meanwhile, the Mifflin-St Jeor equation is used.';
  @override
  String expenditureHow(String kcal) => "Your real expenditure is your average intake ($kcal kcal) minus your weight change converted to calories. Partly logged days don't count.";
  @override
  String get suggestedGoals => 'Suggested goals';
  @override
  String get basedOnFormula => 'Based on the formula';
  @override
  String get basedOnLogs => 'Based on your logs';
  @override
  String get missingData => 'Missing data';
  @override
  String get missingDataHint => 'Fill in your height, weight, date of birth and sex to get a suggestion.';
  @override
  String todayRange(String range) => 'today $range';
  @override
  String get applyToGoals => 'Apply to my goals';
}
