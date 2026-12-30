/// Racha, calendario de actividad y pasos.
library;

import '../core/activity/calendar.dart';
import 'format.dart';

class ActivityTexts {
  const ActivityTexts();

  // --- Calendario y horas ---
  String kind(ActivityKind k) => switch (k) { ActivityKind.nutrition => 'Nutrición', ActivityKind.strength => 'Fuerza', ActivityKind.cardio => 'Cardio' };
  String countedToday(int left, String milestone) => 'Hoy ya sumaste. ${left == 1 ? 'Falta 1 día' : 'Faltan $left días'} para $milestone.';
  String markedDays(int n, ActivityKind? kind) => '$n ${n == 1 ? 'día' : 'días'} ${kind == null ? 'con registro' : 'de ${this.kind(kind).toLowerCase()}'}';
  String get shielded => 'protegido';
  String peakHour(int hour, String steps, int active) => 'Más activo entre las $hour:00 y las ${hour + 1}:00 ($steps pasos). $active ${active == 1 ? 'hora' : 'horas'} con movimiento (250 pasos o más).';
  List<String> get dayHours => const ['0 h', '6 h', '12 h', '18 h', '24 h'];
  String get oneWeek => '¡Una semana seguida!';
  String get oneMonth => '¡Un mes seguido!';
  String monthsInARow(int months) => '¡$months meses seguidos!';
  String daysInARow(int days) => '¡$days días seguidos!';
  String get restDays => 'Días de descanso';
  String restDaysHint(int max) => 'Esos días no necesitas registrar nada: la racha sigue sin sumar ni gastar el protector, y no llegan recordatorios de comidas ni de racha. Si igual registras algo, el día suma. Hasta $max por semana.';
  String get remindersPrompt => 'Activa recordatorios para no olvidar registrar y entrenar.';
  String get loggedLate => 'Registrado después del día siguiente: no suma a la racha.';
  String entries(int count, int n) => '$count ${n == 1 ? 'registro' : 'registros'}';
  String get noMeals => 'Sin comidas registradas';
  String get noWorkouts => 'Sin entrenamientos';
  String get startStreak => 'Registra una comida o un entrenamiento para empezar tu racha.';
  String get restToday => 'Hoy es tu día de descanso: la racha sigue aunque no registres nada.';
  String logToReach(int days) => 'Registra algo hoy para llegar a $days ${days == 1 ? 'día' : 'días'}.';
  String daysStreak(int days) => '$days ${days == 1 ? 'día' : 'días'} seguidos';
  String bestStreak(int days) => 'Mejor racha: $days ${days == 1 ? 'día' : 'días'}';
  String get toNextMilestone => 'Avance hacia el próximo hito';
  String get shieldUsed => 'Ya usaste el protector de esta semana: una falta más corta la racha.';
  String get shieldReady => 'Protector disponible: si un día de esta semana no registras nada, la racha no se corta.';
  String get noRestDays => 'Sin días de descanso';
  String restDaysList(String days) => 'Días de descanso: $days';
  String get previousMonth => 'Mes anterior';
  String get nextMonth => 'Mes siguiente';
  String get withLog => 'con registro';
  String get lateLog => 'registrado tarde';
  String get restDay => 'día de descanso';
  String get countsForStreak => 'Suma a la racha';
  String get hasLog => 'Con registro';
  String get lateLogTitle => 'Registrado tarde';
  String get shield => 'Protector';
  String get streakHelp => 'Un día suma a la racha si registras una comida, un entrenamiento o una ruta. Puedes completar el día anterior: lo que anotes hoy sobre ayer también cuenta. Cada semana (lunes a domingo) tienes un protector: una falta no corta la racha, aunque ese día no suma.';
  String get refreshSteps => 'Actualizar pasos';
  String get connectHealthHint => 'Conecta Apple Salud para ver los pasos que registran tu iPhone y tu reloj.';
  String get healthPermissionFailed => 'No se pudo abrir el permiso de Apple Salud.';
  String get connectAppleHealth => 'Conectar Apple Salud';
  String get readingHealth => 'Leyendo Apple Salud…';
  String get stepsToday => 'pasos hoy';
  String get stepsThatDay => 'pasos ese día';
  String get stepsLast7 => 'Pasos de los últimos 7 días';
  String get zeroSteps => '¿Ves 0 pasos? Revisa en la app Salud › tu perfil › Apps › NutriApp que esté permitido leer "Pasos".';
  String get connectHealthTitle => 'Conecta Apple Salud';
  String get connectFromDiary => 'Desde la tarjeta de pasos del Diario puedes dar el permiso para leerlos.';
  String get last7 => '7 días';
  String get last30 => '30 días';
  String get last90 => '90 días';
  String lastDays(int days) => 'Últimos $days días';
  String get tapADay => 'Toca un día para verlo arriba. La línea es tu meta.';
  String get dailyAverage => 'Promedio diario';
  String get noPreviousPeriod => 'sin periodo anterior';
  String vsPreviousDays(String sign, int pct, int days) => '$sign$pct % vs. los $days días anteriores';
  String get bestDay => 'Mejor día';
  String get daysOnGoal => 'Días con la meta';
  String ofTotal(int days, int total) => '$days de $total';
  String streakDays(int days) => 'Racha: $days ${days == 1 ? 'día' : 'días'}';
  String get dailyGoal => 'Meta diaria';
  String get stepsEvidence => 'Entre 7.000 y 8.000 pasos al día se asocian a mejor salud en adultos (Paluch et al., 2022).';
  String stepsSource({required bool noHeight}) => 'Pasos de Apple Salud (iPhone y reloj, sin duplicar). La distancia usa el largo de tu paso según tu estatura${noHeight ? ' (sin estatura en tu perfil se usan 0,75 m)' : ''}, y la energía, unas 0,5 kcal por kg y km caminado sobre el reposo: son aproximaciones.';
  String get stepsUnit => 'pasos';
  String goalReached(String goal) => 'Meta de $goal cumplida';
  String goalProgress(int pct, String goal, String left) => '$pct % de tu meta de $goal · faltan $left';
  String walkingKcal(int? kcal) => '≈ $kcal kcal caminando';
  String get byHour => 'Por hora';
  String get readingHours => 'Leyendo las horas…';
  String get stepsByHour => 'Pasos por hora';
  String get noHourlySteps => 'Sin pasos registrados por hora este día.';
  String stepsOn(String date, String steps) => '$date: $steps pasos';
}

class ActivityTextsEn implements ActivityTexts {
  const ActivityTextsEn();

  // --- Calendario y horas ---
  @override
  String kind(ActivityKind k) => switch (k) { ActivityKind.nutrition => 'Nutrition', ActivityKind.strength => 'Strength', ActivityKind.cardio => 'Cardio' };
  @override
  String countedToday(int left, String milestone) => 'Today already counts. $left more ${left == 1 ? 'day' : 'days'} until $milestone.';
  @override
  String markedDays(int n, ActivityKind? kind) => '$n ${n == 1 ? 'day' : 'days'} ${kind == null ? 'with entries' : 'of ${this.kind(kind).toLowerCase()}'}';
  @override
  String get shielded => 'protected by the shield';
  @override
  String peakHour(int hour, String steps, int active) => 'Most active between ${_hour(hour)} and ${_hour(hour + 1)} ($steps steps). $active ${active == 1 ? 'hour' : 'hours'} with movement (250 steps or more).';
  @override
  List<String> get dayHours => use24Hours ? const ['0:00', '6:00', '12:00', '18:00', '24:00'] : const ['12 AM', '6 AM', '12 PM', '6 PM', '12 AM'];
  static String _hour(int h) => const FormatTextsEn().clock(h * 60);

  @override
  String get oneWeek => 'A full week in a row!';
  @override
  String get oneMonth => 'A full month in a row!';
  @override
  String monthsInARow(int months) => '$months months in a row!';
  @override
  String daysInARow(int days) => '$days days in a row!';
  @override
  String get restDays => 'Rest days';
  @override
  String restDaysHint(int max) => "You don't need to log anything on those days: your streak goes on without growing or using the shield, and there are no meal or streak reminders. If you log something anyway, the day counts. Up to $max per week.";
  @override
  String get remindersPrompt => "Turn on reminders so you don't forget to log and train.";
  @override
  String get loggedLate => "Logged after the next day: it doesn't count toward your streak.";
  @override
  String entries(int count, int n) => '$count ${n == 1 ? 'entry' : 'entries'}';
  @override
  String get noMeals => 'No meals logged';
  @override
  String get noWorkouts => 'No workouts';
  @override
  String get startStreak => 'Log a meal or a workout to start your streak.';
  @override
  String get restToday => "Today is your rest day: your streak goes on even if you don't log anything.";
  @override
  String logToReach(int days) => 'Log something today to reach $days ${days == 1 ? 'day' : 'days'}.';
  @override
  String daysStreak(int days) => '$days ${days == 1 ? 'day' : 'days'} in a row';
  @override
  String bestStreak(int days) => 'Best streak: $days ${days == 1 ? 'day' : 'days'}';
  @override
  String get toNextMilestone => 'Progress to the next milestone';
  @override
  String get shieldUsed => "You've already used this week's shield: one more missed day breaks your streak.";
  @override
  String get shieldReady => "Shield available: if you miss a day this week, your streak doesn't break.";
  @override
  String get noRestDays => 'No rest days';
  @override
  String restDaysList(String days) => 'Rest days: $days';
  @override
  String get previousMonth => 'Previous month';
  @override
  String get nextMonth => 'Next month';
  @override
  String get withLog => 'with entries';
  @override
  String get lateLog => 'logged late';
  @override
  String get restDay => 'rest day';
  @override
  String get countsForStreak => 'Counts toward your streak';
  @override
  String get hasLog => 'With entries';
  @override
  String get lateLogTitle => 'Logged late';
  @override
  String get shield => 'Shield';
  @override
  String get streakHelp => "A day counts toward your streak if you log a meal, a workout or a route. You can fill in the day before: what you log today for yesterday counts too. Every week (Monday to Sunday) you have one shield: a missed day doesn't break your streak, although that day doesn't add to it.";
  @override
  String get refreshSteps => 'Refresh steps';
  @override
  String get connectHealthHint => 'Connect Apple Health to see the steps recorded by your iPhone and your watch.';
  @override
  String get healthPermissionFailed => "Couldn't open the Apple Health permission.";
  @override
  String get connectAppleHealth => 'Connect Apple Health';
  @override
  String get readingHealth => 'Reading Apple Health…';
  @override
  String get stepsToday => 'steps today';
  @override
  String get stepsThatDay => 'steps that day';
  @override
  String get stepsLast7 => 'Steps over the last 7 days';
  @override
  String get zeroSteps => 'Seeing 0 steps? In the Health app, go to your profile › Apps › NutriApp and check that reading "Steps" is allowed.';
  @override
  String get connectHealthTitle => 'Connect Apple Health';
  @override
  String get connectFromDiary => 'You can give permission to read them from the steps card in the Diary.';
  @override
  String get last7 => '7 days';
  @override
  String get last30 => '30 days';
  @override
  String get last90 => '90 days';
  @override
  String lastDays(int days) => 'Last $days days';
  @override
  String get tapADay => 'Tap a day to see it above. The line is your goal.';
  @override
  String get dailyAverage => 'Daily average';
  @override
  String get noPreviousPeriod => 'no previous period';
  @override
  String vsPreviousDays(String sign, int pct, int days) => '$sign$pct% vs. the previous $days days';
  @override
  String get bestDay => 'Best day';
  @override
  String get daysOnGoal => 'Days on goal';
  @override
  String ofTotal(int days, int total) => '$days of $total';
  @override
  String streakDays(int days) => 'Streak: $days ${days == 1 ? 'day' : 'days'}';
  @override
  String get dailyGoal => 'Daily goal';
  @override
  String get stepsEvidence => 'Between 7,000 and 8,000 steps a day are linked to better health in adults (Paluch et al., 2022).';
  @override
  String stepsSource({required bool noHeight}) => 'Steps from Apple Health (iPhone and watch, without duplicates). Distance uses your step length based on your height${noHeight ? ' (0.75 m if your profile has no height)' : ''}, and energy, about 0.5 kcal per kg and km walked above rest: these are estimates.';
  @override
  String get stepsUnit => 'steps';
  @override
  String goalReached(String goal) => 'Goal of $goal reached';
  @override
  String goalProgress(int pct, String goal, String left) => '$pct% of your goal of $goal · $left to go';
  @override
  String walkingKcal(int? kcal) => '≈ $kcal kcal from walking';
  @override
  String get byHour => 'By hour';
  @override
  String get readingHours => 'Reading the hours…';
  @override
  String get stepsByHour => 'Steps by hour';
  @override
  String get noHourlySteps => 'No hourly steps recorded on this day.';
  @override
  String stepsOn(String date, String steps) => '$date: $steps steps';
}
