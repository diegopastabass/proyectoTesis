import '../core/suggestions/readiness.dart';
import '../core/suggestions/volume.dart';
import '../core/suggestions/week_plan.dart';
import '../core/suggestions/weekly_plan.dart';

/// El plan que se adapta (R29) y la preparación del día (R35).
class AdaptTexts {
  const AdaptTexts();

  static String _day(int weekday) => const ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'][weekday - 1];

  // --- Semana ---
  String get week => 'Tu semana';
  String get thisWeek => 'Esta semana';
  String get nextWeek => 'La próxima';
  String progress(int done, int expected) => '$done de $expected ${expected == 1 ? 'sesión' : 'sesiones'}';
  String get weekDone => 'Semana completa';
  String get deloadWeek => 'Semana de descarga';
  String get deloadWeekHint => 'Menos series y salidas más cortas y suaves, para llegar fresco a la siguiente.';
  String volumeTag(int volume) => volume > 0 ? 'Volumen +$volume' : 'Volumen −${-volume}';
  String get rest => 'Descanso';
  String doneOn(int weekday) => 'Hecha el ${_day(weekday)}';
  String get done => 'Hecha';
  String get late => 'Quedó pendiente';
  String get skipped => 'Saltada esta semana';
  String get added => 'Agregada por ti';
  String movedFrom(int weekday) => 'Estaba el ${_day(weekday)}';
  String get alsoDone => 'También hiciste';
  String get addSession => 'Agregar sesión';
  String get todayInPlan => 'Hoy en tu plan';
  String get useAsGoal => 'Usar como meta';
  String get whyThisPlan => 'Por qué este plan';
  String get leavePlan => 'Dejar el plan';
  String get changeAnswers => 'Cambiar mis respuestas';
  String get noPlan => 'Aún no tienes un plan';
  String get noPlanHint => 'Responde unas preguntas y la app arma tu semana de fuerza y cardio.';
  String get buildPlan => 'Armar mi semana';

  // --- Una sesión ---
  String get move => 'Mover a otro día';
  String get change => 'Cambiar por otra';
  String get skip => 'Saltar esta semana';
  String get skipShort => 'Saltar';
  String get resume => 'Retomarla';
  String get resumed => 'De vuelta en tu semana';
  String get remove => 'Quitar';
  String get removeEvery => 'Quitar de todas las semanas';
  String get start => 'Empezar';
  String get startToday => 'Hacerla hoy';
  String get everyWeek => 'Cambiarlo todas las semanas';
  String get addEveryWeek => 'Repetirla todas las semanas';
  String get everyWeekHint => 'Si no, el cambio vale solo para esta.';
  String get bestDay => 'Mejor día';
  String get chooseDay => 'Elige el día';
  String addTo(int weekday) => 'Agregar para el ${_day(weekday)}';
  String get useThis => 'Usar esta';
  String get duration => 'Duración';
  String get lessMinutes => 'Menos minutos';
  String get moreMinutes => 'Más minutos';
  String moved(int weekday) => 'Quedó para el ${_day(weekday)}';
  String get sessionSkipped => 'Saltada esta semana';
  String get sessionChanged => 'Sesión cambiada';
  String get sessionAdded => 'Sesión agregada';
  String get sessionRemoved => 'Sesión quitada';
  String conflict(PlanConflict c, String other) => switch (c) {
        PlanConflict.sameKind => 'Ese día ya tienes $other.',
        PlanConflict.legsBeforeHard => 'Queda pierna pesada el día antes de una sesión exigente ($other).',
        PlanConflict.legsWithHard => 'Junta pierna pesada y cardio exigente el mismo día ($other).',
        PlanConflict.sharedDay => 'Ese día también está $other: sepáralas 6 horas.',
        PlanConflict.legsBackToBack => 'Quedan dos días seguidos de pierna pesada ($other).',
        PlanConflict.hardBackToBack => 'Quedan dos sesiones exigentes de cardio seguidas ($other).',
        PlanConflict.legsAfterIntervals => 'Queda pierna pesada al día siguiente de los intervalos ($other).',
      };
  String get moveAnyway => 'Mover igual';
  String betterOn(int weekday) => 'Mejor el ${_day(weekday)}';
  String leaveOn(int weekday) => 'Dejarla el ${_day(weekday)}';
  String get joinsLoads => 'Junta cargas exigentes';

  // --- Ajuste de la semana ---
  String advice(VolumeAdvice a) => switch (a) {
        VolumeAdvice.raise => 'Puedes subir un poco',
        VolumeAdvice.keep => 'Sigue igual',
        VolumeAdvice.lower => 'Conviene un plan más corto',
        VolumeAdvice.deload => 'Te conviene una semana suave',
      };
  String adviceDetail(VolumeAdvice a) => switch (a) {
        VolumeAdvice.raise => 'Una serie más en dos ejercicios de cada rutina y 10 % más de minutos de cardio, desde esta semana.',
        VolumeAdvice.keep => 'El plan no cambia.',
        VolumeAdvice.lower => 'Una serie menos por ejercicio y 10 % menos de minutos de cardio, desde esta semana.',
        VolumeAdvice.deload => 'Un tercio menos de series y cardio más corto y sin intervalos, solo esta semana.',
      };
  String get weeklyAdjust => 'Ajuste de la semana';
  String get accept => 'Aceptar';
  String get keepAsIs => 'Dejarlo igual';
  String get seeWhy => 'Ver por qué';
  String get hideWhy => 'Ocultar las razones';
  String get adjusted => 'Listo: tu semana cambió';
  String get keptAsIs => 'Tu plan sigue igual';
  String answered(VolumeAdvice a) => switch (a) {
        VolumeAdvice.raise => 'Subiste un poco el volumen de tu plan.',
        VolumeAdvice.keep => 'Esta semana dejaste el plan igual.',
        VolumeAdvice.lower => 'Tu plan es más corto desde esta semana.',
        VolumeAdvice.deload => 'Esta semana va más suave.',
      };
  String whyDone(int done, int expected) => 'La semana pasada hiciste $done de $expected ${expected == 1 ? 'sesión' : 'sesiones'}.';
  String whyHardEffort(String rpe) => 'El esfuerzo medio de tus sesiones fue $rpe de 10.';
  String whyRatio(String ratio, String limit) => 'Tu carga reciente es $ratio veces la habitual y tu límite de aviso es $limit.';
  String whyBadDays(int days) => 'Te sentiste mal $days días de la semana.';
  String get whyDeload => 'Una semana con menos volumen baja la fatiga y no hace perder lo ganado. Suele usarse cada 4 a 6 semanas, por unos 7 días.';
  String get whyLower => 'Un plan más corto que sí se cumple sirve más que uno largo que queda a medias.';
  String get whyLowest => 'Ya está en su versión más corta. Mueve o salta lo que no calce, sin culpa.';
  String whyLongStreak(int weeks) => 'Llevas $weeks semanas seguidas cumpliendo, sin una más suave.';
  String get whyTwoWeeks => 'Son dos semanas seguidas casi completas.';
  String whyEasyEffort(String rpe) => 'Son dos semanas seguidas casi completas, con un esfuerzo medio de $rpe de 10.';
  String get whyRaise => 'Hay margen para sumar trabajo de a poco: el cambio es chico a propósito.';
  String get whyAfterDeload => 'Vienes de una semana suave: toca volver a lo normal.';
  String get whyKeep => 'No hay señales para subir ni para bajar.';

  // --- Preparación ---
  String get readiness => 'Preparación de hoy';
  String get howDoYouFeel => '¿Cómo amaneciste?';
  String feel(Feel f) => switch (f) { Feel.bad => 'Mal', Feel.fair => 'Regular', Feel.good => 'Bien', Feel.great => 'Muy bien' };
  String level(ReadinessLevel l) => switch (l) { ReadinessLevel.low => 'Baja', ReadinessLevel.medium => 'Media', ReadinessLevel.high => 'Alta' };
  String feelNote(Feel f) => switch (f) {
        Feel.bad => 'Dijiste que amaneciste mal',
        Feel.fair => 'Dijiste que amaneciste regular',
        Feel.good => 'Dijiste que amaneciste bien',
        Feel.great => 'Dijiste que amaneciste muy bien',
      };
  String loadNoteVeryHigh(String ratio) => 'Entrenaste mucho más que lo habitual ($ratio veces)';
  String loadNoteHigh(String ratio) => 'Entrenaste más que lo habitual ($ratio veces)';
  String get loadNoteNormal => 'Tu carga reciente está en lo habitual';
  String get loadNoteLow => 'Vienes entrenando menos que lo habitual';
  String sleepNoteVeryShort(String slept) => 'Dormiste muy poco ($slept)';
  String sleepNoteShort(String slept) => 'Dormiste poco ($slept)';
  String sleepNoteLess(String slept, String less) => 'Dormiste $slept, $less menos que lo usual en ti';
  String sleepNoteFine(String slept) => 'Dormiste $slept';
  String get estimated => 'Estimada: falta que digas cómo te sientes';
  String missing(ReadinessFactor f) => switch (f) {
        ReadinessFactor.feel => 'Falta cómo te sientes',
        ReadinessFactor.load => 'Falta tu carga habitual: se conoce con 28 días de entrenamientos',
        ReadinessFactor.sleep => 'Falta tu sueño',
      };
  String get useSleep => 'Usar mi sueño de Apple Salud';
  String get useSleepHint => 'La app lee solo cuánto dormiste y no lo guarda. Sin reloj, el iPhone registra el tiempo en cama si usas un horario de sueño.';
  String get noSleepData => 'Apple Salud no tiene tu sueño de anoche';
  String get whatWeighed => 'Qué pesó';
  String get howItWorks => 'Cómo se calcula';
  String get rule => 'Lo que dices es lo que más pesa. La carga reciente y el sueño corto restan. Es una regla de la app para orientarte, no un diagnóstico: decides tú.';
  String choice(DayChoice c) => switch (c) { DayChoice.same => 'Seguir igual', DayChoice.easier => 'Más suave', DayChoice.rest => 'Descansar' };
  String chosen(DayChoice c) => switch (c) {
        DayChoice.same => 'Hoy sigues con lo planeado',
        DayChoice.easier => 'Hoy vas más suave',
        DayChoice.rest => 'Hoy descansas',
      };
  String advised(DayChoice c) => switch (c) {
        DayChoice.same => 'Puedes seguir con lo planeado.',
        DayChoice.easier => 'Conviene bajar la exigencia de hoy.',
        DayChoice.rest => 'Conviene descansar o dejarlo para otro día.',
      };
  String moveSession(String session, int weekday) => '¿Dejamos «$session» para el ${_day(weekday)}?';
  String moveTo(int weekday, {int? today}) => weekday == today ? 'Pasarla a hoy' : (weekday - 1 == today ? 'Pasarla a mañana' : 'Pasarla al ${_day(weekday)}');
  String skipSession(String session) => '¿Saltamos «$session» esta semana?';
  String get chooseAgain => 'Cambiar';
  String get easierReason => 'Más suave, como elegiste hoy';
  String get restReason => 'Elegiste descansar hoy';
  String lateSession(String session, int weekday) => 'Quedó pendiente: $session, del ${_day(weekday)}';
  String moreLate(int n) => n == 1 ? 'Y otra más en tu semana' : 'Y otras $n en tu semana';
  String sessionsOf(int n) => n == 1 ? '1 sesión' : '$n sesiones';
  String weekNote(int done, int expected) => '$done de $expected esta semana';
  String get lighterRoutine => 'Versión suave';
  String lighterRoutineHint(int sets) => sets == 1 ? 'Una serie menos. Deja 3 o más repeticiones en reserva.' : '$sets series menos. Deja 3 o más repeticiones en reserva.';
  String volumeHint(int sets) => sets > 0 ? (sets == 1 ? 'Con una serie más, por tu ajuste semanal.' : 'Con $sets series más, por tu ajuste semanal.') : (sets == -1 ? 'Con una serie menos, por tu ajuste semanal.' : 'Con ${-sets} series menos, por tu ajuste semanal.');
  String intensityName(CardioIntensity i) => switch (i) { CardioIntensity.easy => 'Suave', CardioIntensity.long => 'Larga', CardioIntensity.intervals => 'Intervalos', CardioIntensity.race => 'Carrera' };

  // --- Fuentes ---
  String get sourceSelfReport => 'Saw et al., 2016 (cómo se siente la persona)';
  String get sourceDeload => 'Bell et al., 2023 (consenso sobre semanas de descarga)';
  String get sourceSleep => 'Craven et al., 2022 (sueño y rendimiento)';
  String get sourceNutrition => 'Posición conjunta de la Academia de Nutrición, Dietitians of Canada y el ACSM, 2016';
}

class AdaptTextsEn implements AdaptTexts {
  const AdaptTextsEn();

  static String _day(int weekday) => const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][weekday - 1];

  // --- Semana ---
  @override
  String get week => 'Your week';
  @override
  String get thisWeek => 'This week';
  @override
  String get nextWeek => 'Next week';
  @override
  String progress(int done, int expected) => '$done of $expected ${expected == 1 ? 'session' : 'sessions'}';
  @override
  String get weekDone => 'Week complete';
  @override
  String get deloadWeek => 'Deload week';
  @override
  String get deloadWeekHint => 'Fewer sets and shorter, easier outings, so you reach the next one fresh.';
  @override
  String volumeTag(int volume) => volume > 0 ? 'Volume +$volume' : 'Volume −${-volume}';
  @override
  String get rest => 'Rest';
  @override
  String doneOn(int weekday) => 'Done on ${_day(weekday)}';
  @override
  String get done => 'Done';
  @override
  String get late => 'Still to do';
  @override
  String get skipped => 'Skipped this week';
  @override
  String get added => 'Added by you';
  @override
  String movedFrom(int weekday) => 'Was on ${_day(weekday)}';
  @override
  String get alsoDone => 'You also did';
  @override
  String get addSession => 'Add session';
  @override
  String get todayInPlan => 'Today in your plan';
  @override
  String get useAsGoal => 'Set as goal';
  @override
  String get whyThisPlan => 'Why this plan';
  @override
  String get leavePlan => 'Leave the plan';
  @override
  String get changeAnswers => 'Change my answers';
  @override
  String get noPlan => "You don't have a plan yet";
  @override
  String get noPlanHint => 'Answer a few questions and the app builds your strength and cardio week.';
  @override
  String get buildPlan => 'Build my week';

  // --- Una sesión ---
  @override
  String get move => 'Move to another day';
  @override
  String get change => 'Swap for another';
  @override
  String get skip => 'Skip this week';
  @override
  String get skipShort => 'Skip';
  @override
  String get resume => 'Bring it back';
  @override
  String get resumed => 'Back in your week';
  @override
  String get remove => 'Remove';
  @override
  String get removeEvery => 'Remove from every week';
  @override
  String get start => 'Start';
  @override
  String get startToday => 'Do it today';
  @override
  String get everyWeek => 'Change it every week';
  @override
  String get addEveryWeek => 'Repeat it every week';
  @override
  String get everyWeekHint => 'Otherwise, it only changes this one.';
  @override
  String get bestDay => 'Best day';
  @override
  String get chooseDay => 'Choose the day';
  @override
  String addTo(int weekday) => 'Add on ${_day(weekday)}';
  @override
  String get useThis => 'Use this one';
  @override
  String get duration => 'Duration';
  @override
  String get lessMinutes => 'Fewer minutes';
  @override
  String get moreMinutes => 'More minutes';
  @override
  String moved(int weekday) => 'Moved to ${_day(weekday)}';
  @override
  String get sessionSkipped => 'Skipped this week';
  @override
  String get sessionChanged => 'Session swapped';
  @override
  String get sessionAdded => 'Session added';
  @override
  String get sessionRemoved => 'Session removed';
  @override
  String conflict(PlanConflict c, String other) => switch (c) {
        PlanConflict.sameKind => 'You already have $other that day.',
        PlanConflict.legsBeforeHard => 'It leaves heavy legs the day before a demanding session ($other).',
        PlanConflict.legsWithHard => 'It puts heavy legs and demanding cardio on the same day ($other).',
        PlanConflict.sharedDay => 'That day also has $other: keep them 6 hours apart.',
        PlanConflict.legsBackToBack => 'It leaves two heavy leg days in a row ($other).',
        PlanConflict.hardBackToBack => 'It leaves two demanding cardio sessions in a row ($other).',
        PlanConflict.legsAfterIntervals => 'It leaves heavy legs the day after intervals ($other).',
      };
  @override
  String get moveAnyway => 'Move anyway';
  @override
  String betterOn(int weekday) => 'Better on ${_day(weekday)}';
  @override
  String leaveOn(int weekday) => 'Leave it on ${_day(weekday)}';
  @override
  String get joinsLoads => 'Stacks demanding loads';

  // --- Ajuste de la semana ---
  @override
  String advice(VolumeAdvice a) => switch (a) {
        VolumeAdvice.raise => 'You can go up a little',
        VolumeAdvice.keep => 'Stay the same',
        VolumeAdvice.lower => 'A shorter plan would suit you',
        VolumeAdvice.deload => 'An easy week would suit you',
      };
  @override
  String adviceDetail(VolumeAdvice a) => switch (a) {
        VolumeAdvice.raise => 'One more set in two exercises of each routine and 10% more cardio minutes, starting this week.',
        VolumeAdvice.keep => "The plan doesn't change.",
        VolumeAdvice.lower => 'One set fewer per exercise and 10% fewer cardio minutes, starting this week.',
        VolumeAdvice.deload => 'A third fewer sets and shorter cardio without intervals, only this week.',
      };
  @override
  String get weeklyAdjust => 'Weekly adjustment';
  @override
  String get accept => 'Accept';
  @override
  String get keepAsIs => 'Leave it as is';
  @override
  String get seeWhy => 'See why';
  @override
  String get hideWhy => 'Hide the reasons';
  @override
  String get adjusted => 'Done: your week changed';
  @override
  String get keptAsIs => 'Your plan stays the same';
  @override
  String answered(VolumeAdvice a) => switch (a) {
        VolumeAdvice.raise => "You raised your plan's volume a little.",
        VolumeAdvice.keep => 'You left the plan as is this week.',
        VolumeAdvice.lower => 'Your plan is shorter from this week on.',
        VolumeAdvice.deload => 'This week is easier.',
      };
  @override
  String whyDone(int done, int expected) => 'Last week you did $done of $expected ${expected == 1 ? 'session' : 'sessions'}.';
  @override
  String whyHardEffort(String rpe) => 'The average effort of your sessions was $rpe out of 10.';
  @override
  String whyRatio(String ratio, String limit) => 'Your recent load is $ratio times your usual, and your alert limit is $limit.';
  @override
  String whyBadDays(int days) => 'You felt bad on $days days of the week.';
  @override
  String get whyDeload => "A week with less volume lowers fatigue and doesn't undo your progress. It's usually done every 4 to 6 weeks, for about 7 days.";
  @override
  String get whyLower => "A shorter plan you follow is worth more than a long one left halfway.";
  @override
  String get whyLowest => "It's already at its shortest. Move or skip what doesn't fit, no guilt.";
  @override
  String whyLongStreak(int weeks) => "You've gone $weeks weeks in a row on plan, without an easier one.";
  @override
  String get whyTwoWeeks => "That's two almost complete weeks in a row.";
  @override
  String whyEasyEffort(String rpe) => "That's two almost complete weeks in a row, with an average effort of $rpe out of 10.";
  @override
  String get whyRaise => "There's room to add work little by little: the change is small on purpose.";
  @override
  String get whyAfterDeload => "You're coming from an easy week: time to get back to normal.";
  @override
  String get whyKeep => 'There are no signs to go up or down.';

  // --- Preparación ---
  @override
  String get readiness => "Today's readiness";
  @override
  String get howDoYouFeel => 'How did you wake up?';
  @override
  String feel(Feel f) => switch (f) { Feel.bad => 'Bad', Feel.fair => 'So-so', Feel.good => 'Good', Feel.great => 'Great' };
  @override
  String level(ReadinessLevel l) => switch (l) { ReadinessLevel.low => 'Low', ReadinessLevel.medium => 'Medium', ReadinessLevel.high => 'High' };
  @override
  String feelNote(Feel f) => switch (f) {
        Feel.bad => 'You said you woke up feeling bad',
        Feel.fair => 'You said you woke up feeling so-so',
        Feel.good => 'You said you woke up feeling good',
        Feel.great => 'You said you woke up feeling great',
      };
  @override
  String loadNoteVeryHigh(String ratio) => 'You trained much more than usual ($ratio times)';
  @override
  String loadNoteHigh(String ratio) => 'You trained more than usual ($ratio times)';
  @override
  String get loadNoteNormal => 'Your recent load is as usual';
  @override
  String get loadNoteLow => "You've been training less than usual";
  @override
  String sleepNoteVeryShort(String slept) => 'You slept very little ($slept)';
  @override
  String sleepNoteShort(String slept) => 'You slept little ($slept)';
  @override
  String sleepNoteLess(String slept, String less) => 'You slept $slept, $less less than your usual';
  @override
  String sleepNoteFine(String slept) => 'You slept $slept';
  @override
  String get estimated => "Estimated: you haven't said how you feel";
  @override
  String missing(ReadinessFactor f) => switch (f) {
        ReadinessFactor.feel => 'Missing: how you feel',
        ReadinessFactor.load => 'Missing: your usual load, known after 28 days of training',
        ReadinessFactor.sleep => 'Missing: your sleep',
      };
  @override
  String get useSleep => 'Use my sleep from Apple Health';
  @override
  String get useSleepHint => "The app only reads how long you slept and doesn't store it. Without a watch, the iPhone logs time in bed if you use a sleep schedule.";
  @override
  String get noSleepData => "Apple Health doesn't have last night's sleep";
  @override
  String get whatWeighed => 'What weighed in';
  @override
  String get howItWorks => "How it's calculated";
  @override
  String get rule => "What you say weighs the most. Recent load and short sleep take away. It's an app rule to guide you, not a diagnosis: you decide.";
  @override
  String choice(DayChoice c) => switch (c) { DayChoice.same => 'Stick to it', DayChoice.easier => 'Easier', DayChoice.rest => 'Rest' };
  @override
  String chosen(DayChoice c) => switch (c) {
        DayChoice.same => "Today you're sticking to the plan",
        DayChoice.easier => "Today you're taking it easier",
        DayChoice.rest => "Today you're resting",
      };
  @override
  String advised(DayChoice c) => switch (c) {
        DayChoice.same => 'You can stick to what was planned.',
        DayChoice.easier => "It's better to make today easier.",
        DayChoice.rest => "It's better to rest or leave it for another day.",
      };
  @override
  String moveSession(String session, int weekday) => 'Shall we leave “$session” for ${_day(weekday)}?';
  @override
  String moveTo(int weekday, {int? today}) => weekday == today ? 'Move it to today' : (weekday - 1 == today ? 'Move it to tomorrow' : 'Move it to ${_day(weekday)}');
  @override
  String skipSession(String session) => 'Shall we skip “$session” this week?';
  @override
  String get chooseAgain => 'Change';
  @override
  String get easierReason => 'Easier, as you chose today';
  @override
  String get restReason => 'You chose to rest today';
  @override
  String lateSession(String session, int weekday) => 'Still to do: $session, from ${_day(weekday)}';
  @override
  String moreLate(int n) => n == 1 ? 'And one more in your week' : 'And $n more in your week';
  @override
  String sessionsOf(int n) => n == 1 ? '1 session' : '$n sessions';
  @override
  String weekNote(int done, int expected) => '$done of $expected this week';
  @override
  String get lighterRoutine => 'Easier version';
  @override
  String lighterRoutineHint(int sets) => sets == 1 ? 'One set fewer. Leave 3 or more reps in reserve.' : '$sets sets fewer. Leave 3 or more reps in reserve.';
  @override
  String volumeHint(int sets) => sets > 0 ? (sets == 1 ? 'With one more set, from your weekly adjustment.' : 'With $sets more sets, from your weekly adjustment.') : (sets == -1 ? 'With one set fewer, from your weekly adjustment.' : 'With ${-sets} sets fewer, from your weekly adjustment.');
  @override
  String intensityName(CardioIntensity i) => switch (i) { CardioIntensity.easy => 'Easy', CardioIntensity.long => 'Long', CardioIntensity.intervals => 'Intervals', CardioIntensity.race => 'Race' };

  // --- Fuentes ---
  @override
  String get sourceSelfReport => 'Saw et al., 2016 (how the person feels)';
  @override
  String get sourceDeload => 'Bell et al., 2023 (consensus on deload weeks)';
  @override
  String get sourceSleep => 'Craven et al., 2022 (sleep and performance)';
  @override
  String get sourceNutrition => 'Joint position of the Academy of Nutrition, Dietitians of Canada and the ACSM, 2016';
}
