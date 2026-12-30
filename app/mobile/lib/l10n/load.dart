/// Carga de entrenamiento, fatiga y sus alertas.
library;

class LoadTexts {
  const LoadTexts();

  // --- Esfuerzo ---
  /// Escala CR-10 de Foster (índice = valor).
  List<String> get rpe => const ['Reposo', 'Muy, muy suave', 'Suave', 'Moderado', 'Algo duro', 'Duro', 'Duro', 'Muy duro', 'Muy duro', 'Casi máximo', 'Máximo'];

  // --- Alertas de fatiga ---
  String strengthSession(String name) => 'fuerza ($name)';
  String get theCardio => 'el cardio';
  String get theStrength => 'la fuerza';

  /// `today`: la sesión que viene es de hoy; si no, de mañana.
  String crossFatigueTitle(String session, {required bool today}) => 'Vienes con mucha carga y ${today ? 'hoy' : 'mañana'} toca $session';
  String whyCrossFatigue(String session, {required bool today}) =>
      'Tu plan tiene $session ${today ? 'hoy' : 'mañana'}: combinar disciplinas con fatiga acumulada aumenta la interferencia.';

  /// `day`: "hoy", "ayer" o "el lunes".
  String gapText(String day, String first, String firstAt, String second, String secondAt, String gap) =>
      '${day[0].toUpperCase()}${day.substring(1)} hiciste $first ($firstAt) y $second ($secondAt) con $gap entre una y otra.';
  String recentUsual(int recent, int usual) => 'Reciente $recent · habitual $usual pts por día';
  String ratio(String value) => ' · razón $value';
  String easeStrength(String session) => 'Baja un 10 a 20 % el peso o una serie por ejercicio en $session, o muévela un día.';
  String get easeIntervals => 'Cambia los intervalos por una sesión suave, o muévelos un día.';
  String get easeLong => 'Acorta la sesión larga un 20 a 30 % y mantén un ritmo cómodo.';
  String get easeCardio => 'Mantén la intensidad cómoda: puedes conversar mientras entrenas.';
  String whyRatio(String ratio, String threshold, String source) => 'Tu carga de los últimos 7 días es $ratio veces la de tus últimas 6 semanas (el aviso parte en $threshold), sobre todo por $source.';
  String get whyLoad => 'La carga de cada sesión es el esfuerzo percibido por los minutos, igual para fuerza y cardio.';
  String get whyEstimated => 'Varias sesiones de la semana no tienen el esfuerzo anotado y se estimó: tómalo con más cautela.';
  String get whyNotDiagnosis => 'Es una señal de apoyo y no un diagnóstico: el uso de esta razón todavía se discute.';
  String get crossFatigueText => 'Subiste tu carga más rápido de lo habitual y viene una sesión de la otra disciplina. Sumarlas puede frenar tu recuperación.';
  String get loadSpikeTitle => 'Subiste bastante tu carga esta semana';
  String get loadSpikeText => 'Entrenaste más de lo que vienes acostumbrado. No es malo en sí, pero conviene cuidar la recuperación.';
  String get loadSpikeAdvice => 'Deja tu próxima sesión exigente para cuando te sientas recuperado y duerme bien estos días.';
  String get gapsTitle => 'Fuerza y cardio pegados varios días';
  String gapsText(String days) => 'Esta semana juntaste fuerza y cardio con poco tiempo entre ellos en días seguidos ($days).';
  String get whyGaps => 'Repetirlo varios días seguidos suma la interferencia y deja poco espacio para recuperarse.';
  String get gapsAdvice => 'Reorganiza tu semana: fuerza y cardio en días distintos, o uno en la mañana y el otro en la tarde.';
  String get gapTitle => 'Poco tiempo entre fuerza y cardio';
  String get gapAdvice => 'La próxima vez sepáralas al menos 6 horas o hazlas en días distintos; si van juntas, primero la que sea tu prioridad.';
  String whyDeficit(int pct) => 'Además, esta semana comiste en promedio un $pct % menos de lo que gastas: un déficit grande puede retrasar tu recuperación.';
  String get lowEnergyTitle => 'Estás comiendo bastante menos de lo que gastas';
  String lowEnergyText(String average, int pct, String expenditure) => 'En los últimos 7 días comiste en promedio $average, un $pct % bajo tu gasto estimado ($expenditure).';
  String get whyLowEnergy => 'Un déficit grande y sostenido puede retrasar la recuperación entre entrenamientos y frenar la ganancia de fuerza.';
  String get whyExpenditure => 'El gasto se estima con tus registros de comida y peso o, si aún no alcanzan, con la ecuación de Mifflin-St Jeor.';
  String get lowEnergyAdvice => 'Si no buscas bajar de peso rápido, suma una colación o una porción más en los días de entrenamiento.';
  String get fatigueAlert => 'Alerta de fatiga';
  String get zoneLow => 'Por debajo de lo habitual';
  String get zoneLowHint => 'Esta semana cargaste menos que de costumbre. Tienes margen para subir.';
  String get zoneNormal => 'Dentro de lo habitual';
  String get zoneNormalHint => 'Tu carga de la semana es parecida a lo que vienes haciendo.';
  String get zoneHigh => 'Aumento brusco';
  String get zoneHighHint => 'Esta semana subiste bastante tu carga. Conviene cuidar la recuperación.';
  String get zoneVeryHigh => 'Aumento muy brusco';
  String get zoneVeryHighHint => 'Tu carga subió mucho en poco tiempo. Es buen momento para bajar la intensidad.';
  String get pageTitle => 'Carga y fatiga cruzada';
  String get notEnoughData => 'Faltan datos para estimar tu fatiga';
  String notEnoughDataHint(int days) => 'Necesitamos unas 4 semanas de registros. Llevas $days días. Mientras tanto puedes ver tu carga semanal.';
  String get loadIntro => 'Carga de los últimos 7 días frente a tus últimas 6 semanas. Es una señal de apoyo, no un diagnóstico.';
  String get pointsHint => 'Los puntos de carga (pts) son tu esfuerzo, de 1 a 10, por los minutos de cada sesión. Así fuerza y cardio se suman en la misma medida.';
  String get thisWeeksLoad => 'Carga de esta semana';
  String get yourRatio => 'Tu razón aguda/crónica';
  String get ratioHint => 'La banda verde es lo habitual (0,8 a 1,3); la línea punteada, tu umbral de aviso.';
  String get loadOverTime => 'Tu carga en el tiempo';
  String lastWeeks(int weeks) => 'Últimas $weeks semanas';
  String lastDays(int days) => 'Últimos $days días';
  String get recentFatigue => 'Fatiga reciente';
  String get usual => 'Lo habitual';
  String get alertFrom => 'Avisar desde';
  String get alertFromHint => 'Cuántas veces tu carga de la semana puede superar a lo habitual antes de avisarte.';
  String thresholdValue(String value, {required bool suggested}) => '$value${suggested ? ' (sugerido)' : ''}';
  String get thresholdSource => '1,3 es el límite de lo habitual según Gabbett (2016).';
  String get assistantSays => 'Lo que dice el asistente';
  String get explainAgain => 'Volver a explicar';
  String get readingYourWeek => 'Leyendo tu semana…';
  String get assistantCanExplain => 'Puede explicarte con palabras simples de dónde viene tu carga y qué te conviene hacer.';
  String get explanationFailed => 'No se pudo preparar la explicación.';
  String get explainMyWeek => 'Explicar mi semana';
  String get demoExplanation => 'Modo demostración: texto de ejemplo con tus cifras.';
  String get whatIsSent => 'Al pedirla, se envían a Gemini (Google) las cifras de esta pantalla, sin tu nombre ni otros datos personales.';
  String get writtenByGemini => 'Escrito por Gemini con las cifras de esta pantalla (sin tus datos personales). Las cifras y las alertas son las de la app; es apoyo, no un diagnóstico.';
  String shareOfWeek(int pct) => '$pct % de la semana';
  String get whereFrom => 'De dónde viene la carga';
  String ratioChart(int days) => 'Razón aguda/crónica de los últimos $days días';
  String get weekSessions => 'Sesiones de la semana';
  String get noSessions => 'Sin sesiones en los últimos 7 días.';
  String sessionLine(String day, int minutes, int rpe, {required bool estimated}) => '$day · $minutes min · RPE $rpe${estimated ? ' estimado' : ''}';
  String get estimatedHint => 'Varias sesiones tienen el esfuerzo estimado. Anotarlo al terminar (o desde el detalle de la sesión) hace el cálculo más confiable.';
  String get alertGone => 'Esta alerta ya no está vigente';
  String get alertGoneHint => 'La respondiste o cambiaron tus datos.';
  String get seeMyLoad => 'Ver mi carga';
  String get notice => 'Aviso';
  String get backToSummary => 'Volver a mi resumen';
  String get followAdvice => 'Seguir la sugerencia';
  String get keepPlan => 'Mantener mi plan';
  String get sampleAlert => 'Alerta de ejemplo';
  String get sampleAlertHint => 'Calculada con datos simulados: seis semanas de ciclismo suave y una semana con mucho más, y pierna mañana.';
  String get alertPoint => 'aviso';
  String get weSuggest => 'Te sugerimos';
  String get whatWeNoticed => 'Qué notamos';
  String get noted => 'Anotado';
  String get notedHint => 'Cuando empieces esa sesión, ajusta la carga como te sugerimos. Tu plan semanal no cambia.';
  String get planUnchanged => 'Tu plan sigue igual';
  String get planUnchangedHint => 'No cambiamos nada. Si llegas cansado, escucha a tu cuerpo.';
  String get wontShowAgain => 'No te volveremos a mostrar este aviso.';
  String get notMedical => 'Es una señal de apoyo y no un diagnóstico médico.';
  String get pointsIn7Days => 'pts en 7 días';
  String get whySixHours => 'Se recomienda dejar al menos 6 horas entre fuerza y cardio (mejor 6 a 8) para que una no reste a la otra.';
  String get sampleRide => 'Ruta en bici';
  String get sampleWorkout => 'Cuerpo completo';
}

class LoadTextsEn implements LoadTexts {
  const LoadTextsEn();

  // --- Esfuerzo ---
  @override
  List<String> get rpe => const ['Rest', 'Very, very easy', 'Easy', 'Moderate', 'Somewhat hard', 'Hard', 'Hard', 'Very hard', 'Very hard', 'Almost maximal', 'Maximal'];

  // --- Alertas de fatiga ---
  @override
  String strengthSession(String name) => 'strength ($name)';
  @override
  String get theCardio => 'cardio';
  @override
  String get theStrength => 'strength';
  @override
  String crossFatigueTitle(String session, {required bool today}) => 'Your load is high and $session is up ${today ? 'today' : 'tomorrow'}';
  @override
  String whyCrossFatigue(String session, {required bool today}) =>
      'Your plan has $session ${today ? 'today' : 'tomorrow'}: mixing disciplines with built-up fatigue increases interference.';
  @override
  String gapText(String day, String first, String firstAt, String second, String secondAt, String gap) =>
      '${day[0].toUpperCase()}${day.substring(1)} you did $first ($firstAt) and $second ($secondAt) with $gap in between.';

  @override
  String recentUsual(int recent, int usual) => 'Recent $recent · usual $usual pts per day';
  @override
  String ratio(String value) => ' · ratio $value';

  @override
  String easeStrength(String session) => 'Take 10 to 20% off the weight, or one set per exercise, in $session, or move it by a day.';
  @override
  String get easeIntervals => 'Swap the intervals for an easy session, or move them by a day.';
  @override
  String get easeLong => 'Cut the long session by 20 to 30% and keep a comfortable pace.';
  @override
  String get easeCardio => 'Keep the intensity comfortable: you can hold a conversation while you train.';
  @override
  String whyRatio(String ratio, String threshold, String source) => 'Your load over the last 7 days is $ratio times that of your last 6 weeks (the alert starts at $threshold), mostly from $source.';
  @override
  String get whyLoad => 'The load of each session is perceived effort times minutes, the same for strength and cardio.';
  @override
  String get whyEstimated => 'Several sessions this week have no effort logged, so it was estimated: take this with a grain of salt.';
  @override
  String get whyNotDiagnosis => 'This is a supporting signal, not a diagnosis: the use of this ratio is still debated.';
  @override
  String get crossFatigueText => 'Your load went up faster than usual and a session of the other discipline is coming. Adding them up can slow your recovery.';
  @override
  String get loadSpikeTitle => 'Your load went up a lot this week';
  @override
  String get loadSpikeText => "You trained more than you're used to. That isn't bad in itself, but it's worth looking after your recovery.";
  @override
  String get loadSpikeAdvice => 'Leave your next hard session for when you feel recovered, and sleep well these days.';
  @override
  String get gapsTitle => 'Strength and cardio back to back for days';
  @override
  String gapsText(String days) => 'This week you did strength and cardio close together on consecutive days ($days).';
  @override
  String get whyGaps => 'Repeating it several days in a row adds up interference and leaves little room to recover.';
  @override
  String get gapsAdvice => 'Rearrange your week: strength and cardio on different days, or one in the morning and the other in the afternoon.';
  @override
  String get gapTitle => 'Too little time between strength and cardio';
  @override
  String get gapAdvice => 'Next time leave at least 6 hours between them or do them on different days; if they go together, start with the one that matters most to you.';
  @override
  String whyDeficit(int pct) => 'Also, this week you ate on average $pct% less than you burn: a large deficit can slow your recovery.';
  @override
  String get lowEnergyTitle => "You're eating a lot less than you burn";
  @override
  String lowEnergyText(String average, int pct, String expenditure) => 'Over the last 7 days you ate $average on average, $pct% below your estimated expenditure ($expenditure).';
  @override
  String get whyLowEnergy => 'A large, sustained deficit can slow recovery between workouts and hold back strength gains.';
  @override
  String get whyExpenditure => "Your expenditure is estimated from your food and weight logs or, if there aren't enough yet, with the Mifflin-St Jeor equation.";
  @override
  String get lowEnergyAdvice => "If you aren't trying to lose weight fast, add a snack or an extra serving on training days.";
  @override
  String get fatigueAlert => 'Fatigue alert';
  @override
  String get zoneLow => 'Below your usual';
  @override
  String get zoneLowHint => 'Your load was lower than usual this week. You have room to do more.';
  @override
  String get zoneNormal => 'Within your usual';
  @override
  String get zoneNormalHint => "This week's load is similar to what you've been doing.";
  @override
  String get zoneHigh => 'Sharp increase';
  @override
  String get zoneHighHint => "Your load went up a lot this week. It's worth looking after your recovery.";
  @override
  String get zoneVeryHigh => 'Very sharp increase';
  @override
  String get zoneVeryHighHint => "Your load went up a lot in a short time. It's a good moment to bring the intensity down.";
  @override
  String get pageTitle => 'Load and cross fatigue';
  @override
  String get notEnoughData => 'Not enough data to estimate your fatigue';
  @override
  String notEnoughDataHint(int days) => 'We need about 4 weeks of logs. You have $days days. In the meantime you can see your weekly load.';
  @override
  String get loadIntro => "Your load over the last 7 days against your last 6 weeks. It's a supporting signal, not a diagnosis.";
  @override
  String get pointsHint => 'Load points (pts) are your effort, from 1 to 10, times the minutes of each session. That way strength and cardio add up on the same scale.';
  @override
  String get thisWeeksLoad => "This week's load";
  @override
  String get yourRatio => 'Your acute/chronic ratio';
  @override
  String get ratioHint => 'The green band is the usual range (0.8 to 1.3); the dotted line is your alert threshold.';
  @override
  String get loadOverTime => 'Your load over time';
  @override
  String lastWeeks(int weeks) => 'Last $weeks weeks';
  @override
  String lastDays(int days) => 'Last $days days';
  @override
  String get recentFatigue => 'Recent fatigue';
  @override
  String get usual => 'Your usual';
  @override
  String get alertFrom => 'Alert me from';
  @override
  String get alertFromHint => 'How many times your weekly load can exceed your usual before we let you know.';
  @override
  String thresholdValue(String value, {required bool suggested}) => '$value${suggested ? ' (suggested)' : ''}';
  @override
  String get thresholdSource => '1.3 is the limit of the usual range according to Gabbett (2016).';
  @override
  String get assistantSays => 'What the assistant says';
  @override
  String get explainAgain => 'Explain it again';
  @override
  String get readingYourWeek => 'Reading your week…';
  @override
  String get assistantCanExplain => 'It can explain in plain words where your load comes from and what you should do.';
  @override
  String get explanationFailed => "The explanation couldn't be prepared.";
  @override
  String get explainMyWeek => 'Explain my week';
  @override
  String get demoExplanation => 'Demo mode: sample text with your numbers.';
  @override
  String get whatIsSent => 'When you ask for it, the numbers on this screen are sent to Gemini (Google), without your name or other personal details.';
  @override
  String get writtenByGemini => "Written by Gemini with the numbers on this screen (without your personal details). The numbers and alerts are the app's; this is support, not a diagnosis.";
  @override
  String shareOfWeek(int pct) => '$pct% of the week';
  @override
  String get whereFrom => 'Where the load comes from';
  @override
  String ratioChart(int days) => 'Acute/chronic ratio over the last $days days';
  @override
  String get weekSessions => "This week's sessions";
  @override
  String get noSessions => 'No sessions in the last 7 days.';
  @override
  String sessionLine(String day, int minutes, int rpe, {required bool estimated}) => '$day · $minutes min · RPE $rpe${estimated ? ' estimated' : ''}';
  @override
  String get estimatedHint => "Several sessions have an estimated effort. Setting it when you finish (or from the session's details) makes this more reliable.";
  @override
  String get alertGone => 'This alert no longer applies';
  @override
  String get alertGoneHint => 'You answered it or your data changed.';
  @override
  String get seeMyLoad => 'See my load';
  @override
  String get notice => 'Notice';
  @override
  String get backToSummary => 'Back to my summary';
  @override
  String get followAdvice => 'Follow the suggestion';
  @override
  String get keepPlan => 'Keep my plan';
  @override
  String get sampleAlert => 'Sample alert';
  @override
  String get sampleAlertHint => 'Worked out with simulated data: six weeks of easy cycling and one week with a lot more, and legs tomorrow.';
  @override
  String get alertPoint => 'alert';
  @override
  String get weSuggest => 'We suggest';
  @override
  String get whatWeNoticed => 'What we noticed';
  @override
  String get noted => 'Noted';
  @override
  String get notedHint => "When you start that session, adjust the load as we suggested. Your weekly plan doesn't change.";
  @override
  String get planUnchanged => 'Your plan stays the same';
  @override
  String get planUnchangedHint => "We didn't change anything. If you feel tired, listen to your body.";
  @override
  String get wontShowAgain => "We won't show you this notice again.";
  @override
  String get notMedical => 'This is a supporting signal, not a medical diagnosis.';

  @override
  String get pointsIn7Days => 'pts in 7 days';

  @override
  String get whySixHours => "It's recommended to leave at least 6 hours between strength and cardio (6 to 8 is better) so one doesn't take away from the other.";
  @override
  String get sampleRide => 'Bike ride';
  @override
  String get sampleWorkout => 'Full body';
}
