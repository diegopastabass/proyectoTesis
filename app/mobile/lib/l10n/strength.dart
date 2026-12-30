/// Rutinas, entrenamiento, historial y progreso de fuerza.
library;

import '../core/strength/models.dart';

class StrengthTexts {
  const StrengthTexts();

  // --- Avances al terminar ---
  String get earlierToday => 'hoy más temprano';
  String get lastWeek => 'la semana pasada';
  String moreSets(int sets, String exercise, String when) => 'Hoy hiciste $sets ${sets == 1 ? 'serie' : 'series'} más de $exercise que la última vez ($when).';

  // --- Orden de las rutinas ---
  /// Por qué una rutina va primero: "Los lunes: las últimas 3 semanas".
  String usualWeekday(int weekday, int weeks) => 'Los ${_weekdays[weekday - 1]}: las últimas $weeks semanas';
  String usuallyOn(int weekday) => 'Sueles hacerla los ${_weekdays[weekday - 1]}';
  static const _weekdays = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábados', 'domingos'];

  // --- Exportar ---
  String setType(SetType t) => switch (t) {
        SetType.normal => 'Normal',
        SetType.warmup => 'Calentamiento',
        SetType.failure => 'Al fallo',
        SetType.drop => 'Drop',
      };
  List<String> get csvHeader => const [
        'Fecha',
        'Hora',
        'Entrenamiento',
        'Duración (min)',
        'Esfuerzo (1-10)',
        'Ejercicio',
        'Superserie',
        'Serie',
        'Tipo',
        'Peso',
        'Unidad',
        'Peso (kg)',
        'Repeticiones',
        'Volumen (kg)',
      ];

  // --- Nombres de las sesiones sin rutina ---
  String get freeWorkout => 'Entrenamiento libre';
  String get describedSession => 'Sesión contada';

  // --- Series, curvas y unidades ---
  String setsOf(int done, int total) => '$done/$total series';
  String setCount(int n) => n == 1 ? '1 serie' : '$n series';
  String andMore(String names, int more) => '$names y $more más';
  (String, String) metric(String name) => switch (name) {
        'e1rm' => ('1RM est.', 'Fuerza máxima estimada con tus series de hasta 10 repeticiones (fórmula de Epley)'),
        'maxKg' => ('Peso máx.', 'Mayor peso de la sesión'),
        'volume' => ('Volumen', 'Peso × repeticiones de las series efectivas'),
        _ => ('Reps máx.', 'Más repeticiones en una serie'),
      };
  String wrongUnitHint(String to, String from) => 'Úsalo si la máquina estaba en $to y quedó anotado en $from. Los números se mantienen y cambia la unidad';
  String becomes(String before, String after, String kg) => ': $before pasa a $after ($kg)';
  String get curvesRecalculated => 'Las curvas de progreso se recalculan.';
  String get yes => 'Sí';
  String newRecord(String exercise, String weight, String reps) => 'Nuevo récord en $exercise: $weight × $reps.';
  String moreWeight(String exercise, String weight, String before) => 'Subiste el peso en $exercise: $weight (antes $before).';
  String moreRepsAt(String exercise, String weight, String reps, String before) => 'Más repeticiones en $exercise con $weight: $reps (antes $before).';
  String moreReps(String exercise, String reps, String before) => 'Más repeticiones en $exercise: $reps (antes $before).';
  String bestOneRepMax(String exercise, String weight) => 'Mejor 1RM estimado en $exercise: $weight.';
  String moreVolume(int pct, String exercise) => 'Moviste $pct % más volumen en $exercise que la última vez.';
  String get firstWorkout => '¡Primer entrenamiento registrado! Desde ahora verás aquí cómo avanzas.';
  String firstTimeLogging(String exercise) => 'Primera vez registrando $exercise.';
  String newExercises(int count, String names) => 'Sumaste $count ejercicios nuevos: $names.';
  String totalVolumeUp(int pct, String workout, String when) => 'Volumen total $pct % mayor que la última vez que hiciste $workout ($when).';
  String weeksInARow(int weeks) => 'Llevas $weeks semanas seguidas entrenando.';
  String moreThanLastWeek(int now, int before) => 'Ya llevas $now entrenamientos esta semana, más que en toda la semana pasada ($before).';
  String workoutNumber(int n) => '¡Completaste tu entrenamiento número $n!';
  String get doneToday => 'Hecha hoy';
  String get nextInProgram => 'Toca en tu programa';
  String get usuallyFollows => 'Suele venir después de la anterior';
  String get workout => 'Entrenamiento';
  String get barOnly => 'Solo la barra';
  String get restReady => 'Descanso listo';
  String restPill(String left, {required bool paused}) => '${paused ? 'En pausa' : 'Descanso'} $left';
  String get supersetHint => 'Superserie: se hace seguido de los otros ejercicios del grupo; el descanso va al terminar la vuelta';
  String optionsOf(String name) => 'Opciones de $name';
  String get addNote => 'Agregar nota';
  String get editNote => 'Editar nota';
  String get addWarmup => 'Agregar calentamiento';
  String get leaveSuperset => 'Quitar de la superserie';
  String get supersetWithNext => 'Superserie con el siguiente';
  String logIn(String units, String symbol) => 'Anotar en $units ($symbol)';
  String get plateCalculator => 'Calcular discos';
  String get moveUp => 'Subir';
  String get moveDown => 'Bajar';
  String get remove => 'Quitar';
  String get addSet => 'Agregar serie';
  String weightsIn(String units) => 'Pesos en $units. Toca para cambiar';
  String inUnit(String symbol) => 'En $symbol';
  String get colSet => 'SERIE';
  String get colPrevious => 'ANTERIOR';
  String setTypeHint(String type) => '$type. Toca para ver las opciones';
  String unmarkSet(String set) => 'Desmarcar serie $set';
  String markSet(String set) => 'Marcar serie $set como hecha';
  String setOptions(String set) => 'Opciones de la serie $set';
  String get exerciseNotFound => 'Ejercicio no encontrado.';
  String get addNoteLong => 'Agregar una nota (ajuste de la máquina, agarre…)';
  String get noExerciseHistory => 'Aún no registras este ejercicio. Agrégalo a una rutina o a un entrenamiento para ver tu progreso.';
  String get bestSet => 'Mejor serie';
  String get estimatedOneRm => '1RM estimado';
  String get mostReps => 'Más repeticiones';
  String get mostVolume => 'Mayor volumen';
  String metricOf(String metric, String exercise) => '$metric de $exercise';
  String bestSetLine(String set, int sets) => 'Mejor serie $set · $sets series';
  String get needSecondSession => 'Con una segunda sesión verás la curva.';
  String nSets(int sets) => '$sets series';
  String get instructionsFailed => 'No se pudieron cargar. Revisa tu conexión.';
  String get noInstructions => 'Sin instrucciones.';
  String get translating => 'Traduciendo al español…';
  String translationFailed(String reason) => 'No se pudieron traducir. $reason';
  String get seeTranslated => 'Ver en español';
  String get translatedByAssistant => 'Traducidas por el asistente';
  String get seeOriginal => 'Ver original';
  String noteOf(String exercise) => 'Nota de $exercise';
  String get noteDeleted => 'Nota borrada';
  String get noteSaved => 'Nota guardada';
  String get noteHint => 'Aparece cada vez que hagas este ejercicio. Sirve para el ajuste de la máquina, el agarre o lo que quieras recordar.';
  String get noteExample => 'Ej.: asiento en 4, agarre cerrado';
  String get deleteNote => 'Borrar nota';
  String exercisePose(String exercise, {required bool first}) => '$exercise: posición ${first ? 'inicial' : 'final'}';
  String get pauseAnimation => 'Pausar animación';
  String get playAnimation => 'Reproducir animación';
  String get searchExercise => 'Buscar en español o inglés…';
  String get alreadyAdded => 'Ya agregado';
  String get createExerciseTitle => 'Crear ejercicio';
  String get exerciseCreated => 'Ejercicio creado';
  String get exerciseNameExample => 'Ej.: Remo en máquina del gimnasio';
  String get mainMuscle => 'Músculo principal';
  String get equipment => 'Equipo';
  String get ownExerciseHint => 'Los ejercicios propios son privados y no tienen imagen.';
  String get catalog => 'Catálogo';
  String get newExercise => 'Nuevo ejercicio';
  String get loadingCatalog => 'Cargando catálogo…';
  String get createExercise => 'Crear un ejercicio propio';
  String get timesDone => 'Sesiones en que lo hiciste';
  String get showMore => 'Mostrar más';
  String catalogCredit(int count) => '$count ejercicios. Catálogo e imágenes de ';
  String get catalogNames => ' (dominio público). Los nombres en español de los ejercicios más comunes son propios; el resto aparece en inglés.';
  String get exportOnIphone => 'Exportar funciona en el iPhone.';
  String get export => 'Exportar';
  String get noWorkoutsYet => 'Aún no terminas ningún entrenamiento';
  String get noWorkoutsHint => 'Cuando termines uno, aparecerá aquí con su volumen total y tus avances.';
  String monthWorkouts(String month, int count) => '$month · $count ${count == 1 ? 'entrenamiento' : 'entrenamientos'}';
  String workoutSummary(int exercises, int sets, String duration) => '$exercises ejercicios · $sets series · $duration';
  String get routineNotFound => 'Rutina no encontrada.';
  String get routineSaved => 'Rutina guardada';
  String get replaceWorkoutWithRoutine => 'Ya tienes un entrenamiento en curso. ¿Descartarlo y empezar esta rutina?';
  String get editRoutine => 'Editar rutina';
  String get deleteRoutine => 'Eliminar rutina';
  String get saveAndStart => 'Guardar y empezar';
  String get routineName => 'Nombre de la rutina';
  String get routineNameExample => 'Rutina de pecho, Pierna A, Torso…';
  String get addExercisesToRoutine => 'Agrega ejercicios a la rutina';
  String get routineHint => 'Define las series de cada uno: las de calentamiento (C), las efectivas, los drop sets (D) y, si quieres, los kilos, repeticiones y el descanso.';
  String routineDeleted(String name) => 'Rutina «$name» eliminada';
  String copyOf(String name) => '$name (copia)';
  String get routineDuplicated => 'Rutina duplicada';
  String get gesturesTitle => 'Tus rutinas, como una lista de canciones';
  String get gestureTap => 'Toca';
  String get gestureTapHint => 'una rutina para empezarla.';
  String get gestureRight => 'Desliza a la derecha';
  String get gestureRightHint => 'para editarla.';
  String get gestureLeft => 'Desliza a la izquierda';
  String get gestureLeftHint => 'para eliminarla (puedes deshacerlo).';
  String get gestureMenu => 'El menú ⋮';
  String get gestureMenuHint => 'tiene lo mismo y más, como duplicar.';
  String get gestureOrder => 'Arriba queda la que sueles hacer este día de la semana.';
  String lastTime(String when) => 'Última vez $when';
  String get neverDone => 'Aún no la haces';
  String startRoutine(String name) => 'Empezar $name';
  String routineLine(String detail, int exercises, int sets) => '$detail · $exercises ejerc. · $sets series';
  String get duplicate => 'Duplicar';
  String get workingSet => 'Serie efectiva';
  String get warmup => 'Calentamiento';

  /// Marca de la serie de calentamiento en la columna de series.
  String get warmupLetter => 'C';

  /// Ejercicio creado por la persona, junto a sus músculos.
  String get own => 'propio';
  String get toFailure => 'Al fallo';
  String get workingSetHint => 'Cuenta para el volumen y las series de la semana.';
  String get warmupHint => 'No cuenta como serie efectiva ni suma volumen.';
  String get failureHint => 'Hasta no poder hacer otra repetición con buena técnica.';
  String get dropSetHint => 'Bajas el peso y sigues sin descansar. Es parte de la serie anterior.';
  String setN(String label) => 'Serie $label';
  String get addDropSet => 'Agregar drop set';
  String get addDropSetHint => 'Una bajada de peso (~20 %) justo después, sin descanso.';
  String get removeSet => 'Quitar serie';
  String get restBetweenSets => 'Descanso entre series';
  String get restHint => 'Al marcar una serie empieza la cuenta regresiva y te avisamos al terminar. Entre una serie y su drop set no hay descanso.';
  String get noRestTap => 'Sin descanso entre series. Toca para cambiarlo';
  String restTap(String rest) => 'Descanso entre series: $rest. Toca para cambiarlo';
  String restValue(String rest) => 'Descanso $rest';
  String restLeft(String left) => 'Descanso: quedan $left';
  String get restPaused => 'Descanso en pausa';
  String get rest => 'Descanso';
  String get resumeRest => 'Seguir el descanso';
  String get pauseRest => 'Pausar el descanso';
  String get skipRest => 'Saltar';
  String get replaceWorkout => 'Ya tienes un entrenamiento en curso. ¿Descartarlo y empezar otro?';
  String get startAnother => 'Empezar otro';
  String leavePlanConfirm({required bool withProgram}) => 'Se quita el plan semanal sugerido${withProgram ? ' y su programa de fuerza' : ''}. Tus rutinas y entrenamientos se conservan.';
  String get leavePlan => 'Dejar el plan';
  String get planRemoved => 'Plan sugerido quitado';
  String get routineFromScratch => 'Rutina desde cero';
  String get routineFromScratchHint => 'Eliges los ejercicios y sus series';
  String get describeSession => 'Contar mi sesión';
  String get describeSessionHint => 'Escríbela o díctala con tus palabras y el asistente la ordena';
  String get fromProgram => 'Desde un programa';
  String get fromProgramHint => 'Rutinas armadas para 2 a 6 días por semana';
  String get weekReady => 'Tu semana sugerida de fuerza y cardio está lista.';
  String get weekOffer => 'Responde 10 preguntas y te armamos una semana de fuerza y cardio.';
  String get dontShowAgain => 'No mostrar más';
  String get haveMyRoutines => 'Ya tengo mis rutinas';
  String get weeksHint => 'Semanas seguidas con al menos un entrenamiento';
  String weeksInARowChip(int weeks) => ' $weeks ${weeks == 1 ? 'semana seguida' : 'semanas seguidas'}';
  String get trainedDay => 'Entrenaste';
  String get yourProgram => 'Tu programa';
  String get noDaysChosen => 'Sin días elegidos';
  String daysList(String days) => 'Días: $days';
  String get programOptions => 'Opciones del programa';
  String leaveProgramConfirm(String program) => '¿Dejar de seguir $program? Sus rutinas se conservan.';
  String get leaveProgram => 'Dejar programa';
  String get daysAndReminders => 'Días y recordatorios';
  String get changeProgram => 'Cambiar de programa';
  String get leaveTheProgram => 'Dejar el programa';
  String upNext(String routine) => 'Toca: $routine';
  String get remindTrainingDays => 'Avisarme los días de entrenamiento';
  String get routines => 'Rutinas';
  String get emptyWorkout => 'Libre';
  String get newRoutine => 'Nueva rutina';
  String get firstRoutine => 'Crea tu primera rutina';
  String get firstRoutineHint => 'Por ejemplo "Rutina de pecho": eliges los ejercicios y sus series una vez y después solo la empiezas y la rellenas.';
  String get latestWorkouts => 'Últimos entrenamientos';
  String workoutLine(String date, int sets, String volume) => '$date · $sets series · $volume';
  String get todayInPlan => 'Hoy en tu plan';
  String restTodayThen(String day) => 'Hoy descansas · $day';
  String planSessionLine(String title, int minutes, {required bool isStrength}) => '${isStrength ? 'Fuerza: ' : ''}$title · $minutes min';
  String get planOptions => 'Opciones del plan';
  String get planHidden => 'Listo. El plan sigue activo: lo ves en Ajustes › Mi plan semanal.';
  String get seePlan => 'Ver el plan';
  String get hideFromHere => 'Ocultar de esta pantalla';
  String get leaveSuggestedPlan => 'Dejar el plan sugerido';
  String get progressEmpty => 'Tu progreso aparecerá aquí';
  String get progressEmptyHint => 'Termina tu primer entrenamiento para ver el calendario, el volumen por sesión y la curva de cada ejercicio.';
  String get thisMonth => 'Este mes';
  String get daysTrainedMonth => 'Días con entrenamiento este mes';
  String get streak => 'Racha';
  String weeksShort(int weeks) => '$weeks sem.';
  String get workoutsLogged => 'Entrenamientos registrados';
  String get consistency => 'Constancia';
  String get weightPerSession => 'Peso total por sesión';
  String weightPerSessionHint(String unit) => 'Peso × repeticiones de las series efectivas, en $unit. Compara sesiones de la misma rutina.';
  String allCount(int count) => 'Todas $count';
  String get weightPerSessionChart => 'peso total por sesión';
  String get repeatRoutine => 'Repite esta rutina para ver la curva.';
  String get progressByExercise => 'Progreso por ejercicio';
  String exerciseLine(int sessions, String set) => '$sessions ${sessions == 1 ? 'sesión' : 'sesiones'} · mejor $set';
  String get e1rmChange => 'Cambio del 1RM estimado desde la primera vez';
  String calendarLabel(int weeks, int days) => 'Calendario de las últimas $weeks semanas: $days días con entrenamiento.';
  String get noTraining => 'Sin entrenar';
  String get twoOrMore => '2 o más';
  String get unitIssue => 'Un registro parece anotado en la otra unidad';
  String unitIssues(int count) => '$count registros parecen anotados en la otra unidad';
  String unitIssueExample(String exercise, String date, String weight, String near) => 'Por ejemplo, $exercise el $date: $weight cuando las sesiones cercanas rondan $near. Mientras no se corrijan, el progreso muestra subidas y caídas que no existieron.';
  String get review => 'Revisar';
  String get reviewUnits => 'Revisar unidades';
  String get recordFixed => 'Registro corregido';
  String recordsFixed(int count) => '$count registros corregidos';
  String get allReviewed => 'Todo revisado. Tu progreso ya compara pesos en la misma unidad.';
  String get reviewHint => 'Al leerlos en la otra unidad calzan con las sesiones cercanas: lo más probable es que hayas anotado el número de la máquina con la unidad equivocada. Al corregir, los números anotados se mantienen y cambia la unidad.';
  String fixAll(int count) => 'Corregir los $count';
  String unitIssueDetail(String logged, String unit, String loggedKg, String near, String nearKg, String otherUnits, String number, String otherSymbol, String fixedKg) => 'Anotaste $logged $unit ($loggedKg). Las sesiones cercanas rondan $near ($nearKg). Si la máquina estaba en $otherUnits: $number $otherSymbol = $fixedKg.';
  String get itsFine => 'Está bien';
  String wasIn(String units) => 'Era en $units';
  String loggedIn(String units) => '¿Se anotó en $units?';
  String yesItWas(String units) => 'Sí, estaba en $units';
  String get unitFixed => 'Unidad corregida';
  String logInUnits(String units) => 'Anotar en $units';
  String get alreadyTyped => 'Ya escribiste pesos en este ejercicio. ¿Qué hacemos con ellos?';
  String get keepNumbers => 'Mantener los números';
  String keepNumbersHint(String units) => 'Los anotaste mirando la máquina, que está en $units.';
  String get convertThem => 'Convertirlos';
  String get convertHint => 'El peso es el mismo, solo cambia cómo se muestra (100 kg → 220,5 lb).';
  String get checkUnits => '¿Revisamos las unidades?';
  String get checkUnitsOne => 'Este peso es muy distinto al de la última vez y calza con la otra unidad. ¿La máquina estaba en la otra unidad?';
  String get checkUnitsMany => 'Estos pesos son muy distintos a los de la última vez y calzan con la otra unidad. Marca los que estaban en la otra unidad.';
  String checkUnitDetail(String logged, String unit, String last, String otherUnits, String other, String converted) => 'Anotaste $logged $unit; la última vez, $last. Si eran $otherUnits: $other = $converted.';
  String get fineAsIs => 'Están bien así';
  String get fixAndContinue => 'Corregir y seguir';
  String get noFineAsIs => 'No, están bien así';
  String get platesPerSide => 'Discos por lado';
  String totalWeight(String unit) => 'Peso total ($unit)';
  String get bar => 'Barra';
  String get enterTotal => 'Escribe el peso total para ver los discos.';
  String belowBar(String bar, String unit) => 'El peso es menor que la barra ($bar $unit).';
  String eachSide(String total, String unit, String other) => 'A cada lado de la barra. Total: $total $unit ($other).';
  String notExact(String total, String unit, String missing, String unit2) => 'No se arma exacto con discos estándar: quedan $total $unit (faltan $missing $unit2).';
  String get workoutNotFound => 'Entrenamiento no encontrado.';
  String get deleteWorkout => 'Eliminar entrenamiento';
  String get workoutDeleted => 'Entrenamiento eliminado';
  String get workoutDone => '¡Entrenamiento terminado!';
  String get totalLifted => 'Peso total levantado';
  String vsPrevious(String sign, int pct, String volume, String date) => '$sign$pct % vs. $volume la vez anterior ($date)';
  String get volumeHint => 'Suma de peso × repeticiones de las series efectivas (sin calentamiento).';
  String get tapToSet => 'Toca para indicarlo';
  String get howHardWorkout => '¿Qué tan duro fue el entrenamiento?';
  String get load => 'Carga';
  String get loadEstimated => 'Estimada (sin esfuerzo)';
  String get loadFormula => 'Esfuerzo × minutos';
  String get loadHint => 'Carga de la sesión: esfuerzo percibido (1–10) × minutos. Sirve para comparar fuerza y cardio.';
  String get yourProgress => 'Tus avances';
  String updateRoutineAsk(String routine) => '¿Usar lo de hoy como plantilla de «$routine»?';
  String get routineUpdated => 'Rutina actualizada con esta sesión';
  String get update => 'Actualizar';
  String e1rmLine(String weight) => '1RM est. $weight';
  String loggedUnitLine(String unit) => 'Unidad anotada: $unit. Cambiar';
  String get aboutAnHour => 'Duró cerca de una hora';
  String atLastSet(String time, String took) => 'Con la última serie, a las $time ($took)';
  String get pickTime => 'Elegir la hora';
  String atNow(String time, String took) => 'Ahora, a las $time ($took)';
  String get thisExercise => 'este ejercicio';
  String weightRecordToast(String exercise, String weight, String before) => '¡Nuevo récord de peso en $exercise! $weight (antes $before)';
  String e1rmRecordToast(String exercise, String weight, String before) => '¡Nuevo récord en $exercise! 1RM estimado $weight (antes $before)';
  String get markOneSet => 'Marca al menos una serie como hecha (✓)';
  String finishAnyway(int pending) => 'Hay $pending ${pending == 1 ? 'serie sin marcar: no se guardará' : 'series sin marcar: no se guardarán'}. ¿Terminar igual?';
  String get workoutDiscarded => 'Entrenamiento descartado';
  String get noWorkoutOpen => 'No hay un entrenamiento en curso';
  String get minimize => 'Minimizar (la sesión sigue)';
  String get volumeDoneHint => 'Volumen de las series hechas (sin calentamiento)';
  String setsDone(int done) => '$done ${done == 1 ? 'serie' : 'series'}';
  String get addFirstExercise => 'Agrega tu primer ejercicio';
  String get addFirstExerciseHint => 'Busca en el catálogo de más de 800 ejercicios o crea uno propio.';
  String targetReps(String reps) => 'Objetivo: $reps reps por serie';
  String progressTip(String weight, String reps) => 'La última vez llegaste al tope en todas las series: sube a $weight y vuelve a $reps reps.';
  String get setRemoved => 'Serie quitada';
  String get enterReps => 'Escribe las repeticiones de la serie';
  String get enterFirstWeight => 'Escribe el peso de la primera serie para calcular el calentamiento';
  String noWarmupNeeded(String weight, String unit) => 'Con $weight $unit no hace falta calentamiento aparte';
  String warmupAdded(int sets, String weight, String unit) => '$sets ${sets == 1 ? 'serie' : 'series'} de calentamiento hacia $weight $unit';
  String exerciseRemoved(String exercise) => '$exercise quitado';
  String get addExercise => 'Agregar ejercicio';
  String get finishWorkout => 'Terminar entrenamiento';
  String get instructions => 'Instrucciones';
  String get instructionsInEnglish => 'Instrucciones (en inglés)';
  String get dropSet => 'Drop set';
  String get notSureWhatToTrain => '¿No sabes qué entrenar?';
  String get discardWorkout => 'Descartar entrenamiento';
  String get csvFile => 'entrenamientos';
  String days(int n) => n == 1 ? '1 día' : '$n días';
  String startedAt(String day, String time) => 'Empezaste $day a las $time.';
  String lastSetAgo(String ago) => 'Marcaste la última serie hace $ago.';
  String get durationMatters => 'La duración cuenta para tu carga de entrenamiento.';
}

class StrengthTextsEn implements StrengthTexts {
  const StrengthTextsEn();

  // --- Avances al terminar ---
  @override
  String get earlierToday => 'earlier today';
  @override
  String get lastWeek => 'last week';
  @override
  String moreSets(int sets, String exercise, String when) => 'Today you did $sets more ${sets == 1 ? 'set' : 'sets'} of $exercise than last time ($when).';

  // --- Orden de las rutinas ---
  @override
  String usualWeekday(int weekday, int weeks) => '${_weekdays[weekday - 1]}: the last $weeks weeks';
  @override
  String usuallyOn(int weekday) => 'You usually do it on ${_weekdays[weekday - 1]}';
  static const _weekdays = ['Mondays', 'Tuesdays', 'Wednesdays', 'Thursdays', 'Fridays', 'Saturdays', 'Sundays'];

  // --- Exportar ---
  @override
  String setType(SetType t) => switch (t) {
        SetType.normal => 'Normal',
        SetType.warmup => 'Warm-up',
        SetType.failure => 'To failure',
        SetType.drop => 'Drop',
      };
  @override
  List<String> get csvHeader => const [
        'Date',
        'Time',
        'Workout',
        'Duration (min)',
        'Effort (1-10)',
        'Exercise',
        'Superset',
        'Set',
        'Type',
        'Weight',
        'Unit',
        'Weight (kg)',
        'Reps',
        'Volume (kg)',
      ];

  // --- Nombres de las sesiones sin rutina ---
  @override
  String get freeWorkout => 'Empty workout';
  @override
  String get describedSession => 'Described session';

  // --- Series, curvas y unidades ---
  @override
  String setsOf(int done, int total) => '$done/$total sets';
  @override
  String setCount(int n) => n == 1 ? '1 set' : '$n sets';
  @override
  String andMore(String names, int more) => '$names and $more more';
  @override
  (String, String) metric(String name) => switch (name) {
        'e1rm' => ('Est. 1RM', 'Maximum strength estimated from your sets of up to 10 reps (Epley formula)'),
        'maxKg' => ('Max weight', 'Heaviest weight of the session'),
        'volume' => ('Volume', 'Weight × reps of your working sets'),
        _ => ('Max reps', 'Most reps in one set'),
      };
  @override
  String wrongUnitHint(String to, String from) => 'Use it if the machine was in $to and it was logged in $from. The numbers stay the same and the unit changes';
  @override
  String becomes(String before, String after, String kg) => ': $before becomes $after ($kg)';
  @override
  String get curvesRecalculated => 'Progress curves are worked out again.';

  @override
  String get yes => 'Yes';
  @override
  String newRecord(String exercise, String weight, String reps) => 'New record in $exercise: $weight × $reps.';
  @override
  String moreWeight(String exercise, String weight, String before) => 'You went up in weight on $exercise: $weight (from $before).';
  @override
  String moreRepsAt(String exercise, String weight, String reps, String before) => 'More reps on $exercise with $weight: $reps (from $before).';
  @override
  String moreReps(String exercise, String reps, String before) => 'More reps on $exercise: $reps (from $before).';
  @override
  String bestOneRepMax(String exercise, String weight) => 'Best estimated 1RM on $exercise: $weight.';
  @override
  String moreVolume(int pct, String exercise) => 'You moved $pct% more volume on $exercise than last time.';
  @override
  String get firstWorkout => "First workout logged! From now on you'll see your progress here.";
  @override
  String firstTimeLogging(String exercise) => 'First time logging $exercise.';
  @override
  String newExercises(int count, String names) => 'You added $count new exercises: $names.';
  @override
  String totalVolumeUp(int pct, String workout, String when) => 'Total volume $pct% higher than the last time you did $workout ($when).';
  @override
  String weeksInARow(int weeks) => "You've trained $weeks weeks in a row.";
  @override
  String moreThanLastWeek(int now, int before) => "You're at $now workouts this week, more than in all of last week ($before).";
  @override
  String workoutNumber(int n) => 'You completed workout number $n!';
  @override
  String get doneToday => 'Done today';
  @override
  String get nextInProgram => 'Next in your program';
  @override
  String get usuallyFollows => 'Usually comes after your last one';
  @override
  String get workout => 'Workout';
  @override
  String get barOnly => 'Bar only';
  @override
  String get restReady => 'Rest is over';
  @override
  String restPill(String left, {required bool paused}) => '${paused ? 'Paused' : 'Rest'} $left';
  @override
  String get supersetHint => 'Superset: done back to back with the other exercises in the group; rest comes at the end of the round';
  @override
  String optionsOf(String name) => 'Options for $name';
  @override
  String get addNote => 'Add note';
  @override
  String get editNote => 'Edit note';
  @override
  String get addWarmup => 'Add warm-up';
  @override
  String get leaveSuperset => 'Take out of the superset';
  @override
  String get supersetWithNext => 'Superset with the next one';
  @override
  String logIn(String units, String symbol) => 'Log in $units ($symbol)';
  @override
  String get plateCalculator => 'Calculate plates';
  @override
  String get moveUp => 'Move up';
  @override
  String get moveDown => 'Move down';
  @override
  String get remove => 'Remove';
  @override
  String get addSet => 'Add set';
  @override
  String weightsIn(String units) => 'Weights in $units. Tap to change';
  @override
  String inUnit(String symbol) => 'In $symbol';
  @override
  String get colSet => 'SET';
  @override
  String get colPrevious => 'LAST TIME';
  @override
  String setTypeHint(String type) => '$type. Tap to see the options';
  @override
  String unmarkSet(String set) => 'Unmark set $set';
  @override
  String markSet(String set) => 'Mark set $set as done';
  @override
  String setOptions(String set) => 'Options for set $set';
  @override
  String get exerciseNotFound => 'Exercise not found.';
  @override
  String get addNoteLong => 'Add a note (machine setting, grip…)';
  @override
  String get noExerciseHistory => "You haven't logged this exercise yet. Add it to a routine or a workout to see your progress.";
  @override
  String get bestSet => 'Best set';
  @override
  String get estimatedOneRm => 'Estimated 1RM';
  @override
  String get mostReps => 'Most reps';
  @override
  String get mostVolume => 'Highest volume';
  @override
  String metricOf(String metric, String exercise) => '$metric for $exercise';
  @override
  String bestSetLine(String set, int sets) => 'Best set $set · $sets sets';
  @override
  String get needSecondSession => "After a second session you'll see the curve.";
  @override
  String nSets(int sets) => '$sets sets';
  @override
  String get instructionsFailed => "Couldn't load them. Check your connection.";
  @override
  String get noInstructions => 'No instructions.';
  @override
  String get translating => 'Translating…';
  @override
  String translationFailed(String reason) => "Couldn't translate them. $reason";
  @override
  String get seeTranslated => 'See the translation';
  @override
  String get translatedByAssistant => 'Translated by the assistant';
  @override
  String get seeOriginal => 'See the original';
  @override
  String noteOf(String exercise) => 'Note for $exercise';
  @override
  String get noteDeleted => 'Note deleted';
  @override
  String get noteSaved => 'Note saved';
  @override
  String get noteHint => 'It shows up every time you do this exercise. Use it for the machine setting, your grip or anything you want to remember.';
  @override
  String get noteExample => 'E.g.: seat at 4, close grip';
  @override
  String get deleteNote => 'Delete note';
  @override
  String exercisePose(String exercise, {required bool first}) => '$exercise: ${first ? 'start' : 'end'} position';
  @override
  String get pauseAnimation => 'Pause animation';
  @override
  String get playAnimation => 'Play animation';
  @override
  String get searchExercise => 'Search exercises…';
  @override
  String get alreadyAdded => 'Already added';
  @override
  String get createExerciseTitle => 'Create exercise';
  @override
  String get exerciseCreated => 'Exercise created';
  @override
  String get exerciseNameExample => 'E.g.: Row machine at my gym';
  @override
  String get mainMuscle => 'Main muscle';
  @override
  String get equipment => 'Equipment';
  @override
  String get ownExerciseHint => 'Your own exercises are private and have no picture.';
  @override
  String get catalog => 'Catalog';
  @override
  String get newExercise => 'New exercise';
  @override
  String get loadingCatalog => 'Loading catalog…';
  @override
  String get createExercise => 'Create your own exercise';
  @override
  String get timesDone => 'Sessions where you did it';
  @override
  String get showMore => 'Show more';
  @override
  String catalogCredit(int count) => '$count exercises. Catalog and pictures from ';
  @override
  String get catalogNames => ' (public domain).';
  @override
  String get exportOnIphone => 'Exporting works on the iPhone.';
  @override
  String get export => 'Export';
  @override
  String get noWorkoutsYet => "You haven't finished a workout yet";
  @override
  String get noWorkoutsHint => 'When you finish one it will show up here, with its total volume and your progress.';
  @override
  String monthWorkouts(String month, int count) => '$month · $count ${count == 1 ? 'workout' : 'workouts'}';
  @override
  String workoutSummary(int exercises, int sets, String duration) => '$exercises exercises · $sets sets · $duration';
  @override
  String get routineNotFound => 'Routine not found.';
  @override
  String get routineSaved => 'Routine saved';
  @override
  String get replaceWorkoutWithRoutine => 'You already have a workout in progress. Discard it and start this routine?';
  @override
  String get editRoutine => 'Edit routine';
  @override
  String get deleteRoutine => 'Delete routine';
  @override
  String get saveAndStart => 'Save and start';
  @override
  String get routineName => 'Routine name';
  @override
  String get routineNameExample => 'Chest day, Legs A, Upper…';
  @override
  String get addExercisesToRoutine => 'Add exercises to the routine';
  @override
  String get routineHint => 'Set up the sets for each one: warm-up (W), working sets, drop sets (D) and, if you like, the weight, reps and rest.';
  @override
  String routineDeleted(String name) => 'Routine “$name” deleted';
  @override
  String copyOf(String name) => '$name (copy)';
  @override
  String get routineDuplicated => 'Routine duplicated';
  @override
  String get gesturesTitle => 'Your routines, like a playlist';
  @override
  String get gestureTap => 'Tap';
  @override
  String get gestureTapHint => 'a routine to start it.';
  @override
  String get gestureRight => 'Swipe right';
  @override
  String get gestureRightHint => 'to edit it.';
  @override
  String get gestureLeft => 'Swipe left';
  @override
  String get gestureLeftHint => 'to delete it (you can undo it).';
  @override
  String get gestureMenu => 'The ⋮ menu';
  @override
  String get gestureMenuHint => 'has the same and more, like duplicating.';
  @override
  String get gestureOrder => 'The one you usually do on this day of the week goes first.';
  @override
  String lastTime(String when) => 'Last time $when';
  @override
  String get neverDone => "You haven't done it yet";
  @override
  String startRoutine(String name) => 'Start $name';
  @override
  String routineLine(String detail, int exercises, int sets) => '$detail · $exercises exercises · $sets sets';
  @override
  String get duplicate => 'Duplicate';
  @override
  String get workingSet => 'Working set';
  @override
  String get warmup => 'Warm-up';
  @override
  String get warmupLetter => 'W';
  @override
  String get own => 'yours';
  @override
  String get toFailure => 'To failure';
  @override
  String get workingSetHint => 'Counts toward volume and your weekly sets.';
  @override
  String get warmupHint => "Doesn't count as a working set or add volume.";
  @override
  String get failureHint => "Until you can't do another rep with good form.";
  @override
  String get dropSetHint => "You lower the weight and keep going without rest. It's part of the previous set.";
  @override
  String setN(String label) => 'Set $label';
  @override
  String get addDropSet => 'Add drop set';
  @override
  String get addDropSetHint => 'A weight drop (~20%) right after, with no rest.';
  @override
  String get removeSet => 'Remove set';
  @override
  String get restBetweenSets => 'Rest between sets';
  @override
  String get restHint => "When you mark a set the countdown starts, and we let you know when it ends. There's no rest between a set and its drop set.";
  @override
  String get noRestTap => 'No rest between sets. Tap to change it';
  @override
  String restTap(String rest) => 'Rest between sets: $rest. Tap to change it';
  @override
  String restValue(String rest) => 'Rest $rest';
  @override
  String restLeft(String left) => 'Rest: $left left';
  @override
  String get restPaused => 'Rest paused';
  @override
  String get rest => 'Rest';
  @override
  String get resumeRest => 'Resume rest';
  @override
  String get pauseRest => 'Pause rest';
  @override
  String get skipRest => 'Skip';
  @override
  String get replaceWorkout => 'You already have a workout in progress. Discard it and start another one?';
  @override
  String get startAnother => 'Start another';
  @override
  String leavePlanConfirm({required bool withProgram}) => 'The suggested weekly plan${withProgram ? ' and its strength program' : ''} will be removed. Your routines and workouts are kept.';
  @override
  String get leavePlan => 'Leave plan';
  @override
  String get planRemoved => 'Suggested plan removed';
  @override
  String get routineFromScratch => 'Routine from scratch';
  @override
  String get routineFromScratchHint => 'You pick the exercises and their sets';
  @override
  String get describeSession => 'Describe my session';
  @override
  String get describeSessionHint => 'Write or dictate it in your own words and the assistant sorts it out';
  @override
  String get fromProgram => 'From a program';
  @override
  String get fromProgramHint => 'Ready-made routines for 2 to 6 days a week';
  @override
  String get weekReady => 'Your suggested week of strength and cardio is ready.';
  @override
  String get weekOffer => "Answer 10 questions and we'll put together a week of strength and cardio for you.";
  @override
  String get dontShowAgain => "Don't show again";
  @override
  String get haveMyRoutines => 'I already have my routines';
  @override
  String get weeksHint => 'Weeks in a row with at least one workout';
  @override
  String weeksInARowChip(int weeks) => ' $weeks ${weeks == 1 ? 'week in a row' : 'weeks in a row'}';
  @override
  String get trainedDay => 'You trained';
  @override
  String get yourProgram => 'Your program';
  @override
  String get noDaysChosen => 'No days chosen';
  @override
  String daysList(String days) => 'Days: $days';
  @override
  String get programOptions => 'Program options';
  @override
  String leaveProgramConfirm(String program) => 'Stop following $program? Its routines are kept.';
  @override
  String get leaveProgram => 'Leave program';
  @override
  String get daysAndReminders => 'Days and reminders';
  @override
  String get changeProgram => 'Change program';
  @override
  String get leaveTheProgram => 'Leave the program';
  @override
  String upNext(String routine) => 'Next: $routine';
  @override
  String get remindTrainingDays => 'Remind me on training days';
  @override
  String get routines => 'Routines';
  @override
  String get emptyWorkout => 'Empty';
  @override
  String get newRoutine => 'New routine';
  @override
  String get firstRoutine => 'Create your first routine';
  @override
  String get firstRoutineHint => 'For example "Chest day": you choose the exercises and their sets once, and from then on you just start it and fill it in.';
  @override
  String get latestWorkouts => 'Latest workouts';
  @override
  String workoutLine(String date, int sets, String volume) => '$date · $sets sets · $volume';
  @override
  String get todayInPlan => 'Today in your plan';
  @override
  String restTodayThen(String day) => 'Rest today · $day';
  @override
  String planSessionLine(String title, int minutes, {required bool isStrength}) => '${isStrength ? 'Strength: ' : ''}$title · $minutes min';
  @override
  String get planOptions => 'Plan options';
  @override
  String get planHidden => "Done. The plan is still active: you'll find it in Settings › My weekly plan.";
  @override
  String get seePlan => 'See the plan';
  @override
  String get hideFromHere => 'Hide from this screen';
  @override
  String get leaveSuggestedPlan => 'Leave the suggested plan';
  @override
  String get progressEmpty => 'Your progress will show up here';
  @override
  String get progressEmptyHint => 'Finish your first workout to see the calendar, the volume of each session and the curve of each exercise.';
  @override
  String get thisMonth => 'This month';
  @override
  String get daysTrainedMonth => 'Days you trained this month';
  @override
  String get streak => 'Streak';
  @override
  String weeksShort(int weeks) => '$weeks wk';
  @override
  String get workoutsLogged => 'Workouts logged';
  @override
  String get consistency => 'Consistency';
  @override
  String get weightPerSession => 'Total weight per session';
  @override
  String weightPerSessionHint(String unit) => 'Weight × reps of your working sets, in $unit. Compares sessions of the same routine.';
  @override
  String allCount(int count) => 'All $count';
  @override
  String get weightPerSessionChart => 'total weight per session';
  @override
  String get repeatRoutine => 'Repeat this routine to see the curve.';
  @override
  String get progressByExercise => 'Progress by exercise';
  @override
  String exerciseLine(int sessions, String set) => '$sessions ${sessions == 1 ? 'session' : 'sessions'} · best $set';
  @override
  String get e1rmChange => 'Change in estimated 1RM since the first time';
  @override
  String calendarLabel(int weeks, int days) => 'Calendar of the last $weeks weeks: $days days with a workout.';
  @override
  String get noTraining => 'No training';
  @override
  String get twoOrMore => '2 or more';
  @override
  String get unitIssue => 'One record looks like it was logged in the other unit';
  @override
  String unitIssues(int count) => '$count records look like they were logged in the other unit';
  @override
  String unitIssueExample(String exercise, String date, String weight, String near) => "For example, $exercise on $date: $weight, when nearby sessions are around $near. Until they're fixed, your progress shows ups and downs that never happened.";
  @override
  String get review => 'Review';
  @override
  String get reviewUnits => 'Review units';
  @override
  String get recordFixed => 'Record fixed';
  @override
  String recordsFixed(int count) => '$count records fixed';
  @override
  String get allReviewed => 'All reviewed. Your progress now compares weights in the same unit.';
  @override
  String get reviewHint => "Read in the other unit, they match nearby sessions: most likely you wrote down the machine's number with the wrong unit. When you fix them, the numbers stay the same and the unit changes.";
  @override
  String fixAll(int count) => 'Fix all $count';
  @override
  String unitIssueDetail(String logged, String unit, String loggedKg, String near, String nearKg, String otherUnits, String number, String otherSymbol, String fixedKg) => 'You logged $logged $unit ($loggedKg). Nearby sessions are around $near ($nearKg). If the machine was in $otherUnits: $number $otherSymbol = $fixedKg.';
  @override
  String get itsFine => "It's fine";
  @override
  String wasIn(String units) => 'It was in $units';
  @override
  String loggedIn(String units) => 'Was it logged in $units?';
  @override
  String yesItWas(String units) => 'Yes, it was in $units';
  @override
  String get unitFixed => 'Unit fixed';
  @override
  String logInUnits(String units) => 'Log in $units';
  @override
  String get alreadyTyped => "You've already entered weights in this exercise. What should we do with them?";
  @override
  String get keepNumbers => 'Keep the numbers';
  @override
  String keepNumbersHint(String units) => 'You read them off the machine, which is in $units.';
  @override
  String get convertThem => 'Convert them';
  @override
  String get convertHint => "The weight is the same, only the way it's shown changes (100 kg → 220.5 lb).";
  @override
  String get checkUnits => 'Shall we check the units?';
  @override
  String get checkUnitsOne => 'This weight is very different from last time and matches the other unit. Was the machine in the other unit?';
  @override
  String get checkUnitsMany => 'These weights are very different from last time and match the other unit. Select the ones that were in the other unit.';
  @override
  String checkUnitDetail(String logged, String unit, String last, String otherUnits, String other, String converted) => 'You logged $logged $unit; last time, $last. If they were $otherUnits: $other = $converted.';
  @override
  String get fineAsIs => "They're fine";
  @override
  String get fixAndContinue => 'Fix and continue';
  @override
  String get noFineAsIs => "No, they're fine";
  @override
  String get platesPerSide => 'Plates per side';
  @override
  String totalWeight(String unit) => 'Total weight ($unit)';
  @override
  String get bar => 'Bar';
  @override
  String get enterTotal => 'Enter the total weight to see the plates.';
  @override
  String belowBar(String bar, String unit) => 'The weight is less than the bar ($bar $unit).';
  @override
  String eachSide(String total, String unit, String other) => 'On each side of the bar. Total: $total $unit ($other).';
  @override
  String notExact(String total, String unit, String missing, String unit2) => "It can't be loaded exactly with standard plates: you get $total $unit ($missing $unit2 short).";
  @override
  String get workoutNotFound => 'Workout not found.';
  @override
  String get deleteWorkout => 'Delete workout';
  @override
  String get workoutDeleted => 'Workout deleted';
  @override
  String get workoutDone => 'Workout done!';
  @override
  String get totalLifted => 'Total weight lifted';
  @override
  String vsPrevious(String sign, int pct, String volume, String date) => '$sign$pct% vs. $volume last time ($date)';
  @override
  String get volumeHint => 'Sum of weight × reps of your working sets (without warm-up).';
  @override
  String get tapToSet => 'Tap to set it';
  @override
  String get howHardWorkout => 'How hard was the workout?';
  @override
  String get load => 'Load';
  @override
  String get loadEstimated => 'Estimated (no effort set)';
  @override
  String get loadFormula => 'Effort × minutes';
  @override
  String get loadHint => 'Session load: perceived effort (1–10) × minutes. It lets you compare strength and cardio.';
  @override
  String get yourProgress => 'Your progress';
  @override
  String updateRoutineAsk(String routine) => "Use today's session as the template for “$routine”?";
  @override
  String get routineUpdated => 'Routine updated with this session';
  @override
  String get update => 'Update';
  @override
  String e1rmLine(String weight) => 'Est. 1RM $weight';
  @override
  String loggedUnitLine(String unit) => 'Logged in: $unit. Change';
  @override
  String get aboutAnHour => 'It lasted about an hour';
  @override
  String atLastSet(String time, String took) => 'At the last set, $time ($took)';
  @override
  String get pickTime => 'Choose the time';
  @override
  String atNow(String time, String took) => 'Now, $time ($took)';
  @override
  String get thisExercise => 'this exercise';
  @override
  String weightRecordToast(String exercise, String weight, String before) => 'New weight record on $exercise! $weight (from $before)';
  @override
  String e1rmRecordToast(String exercise, String weight, String before) => 'New record on $exercise! Estimated 1RM $weight (from $before)';
  @override
  String get markOneSet => 'Mark at least one set as done (✓)';
  @override
  String finishAnyway(int pending) => '$pending ${pending == 1 ? "set isn't marked and won't be saved" : "sets aren't marked and won't be saved"}. Finish anyway?';
  @override
  String get workoutDiscarded => 'Workout discarded';
  @override
  String get noWorkoutOpen => "There's no workout in progress";
  @override
  String get minimize => 'Minimize (the workout keeps going)';
  @override
  String get volumeDoneHint => "Volume of the sets you've done (without warm-up)";
  @override
  String setsDone(int done) => '$done ${done == 1 ? 'set' : 'sets'}';
  @override
  String get addFirstExercise => 'Add your first exercise';
  @override
  String get addFirstExerciseHint => 'Search the catalog of more than 800 exercises or create your own.';
  @override
  String targetReps(String reps) => 'Target: $reps reps per set';
  @override
  String progressTip(String weight, String reps) => 'Last time you hit the top of the range in every set: go up to $weight and start again at $reps reps.';
  @override
  String get setRemoved => 'Set removed';
  @override
  String get enterReps => 'Enter the reps of this set';
  @override
  String get enterFirstWeight => 'Enter the weight of the first set to work out the warm-up';
  @override
  String noWarmupNeeded(String weight, String unit) => "With $weight $unit you don't need a separate warm-up";
  @override
  String warmupAdded(int sets, String weight, String unit) => '$sets warm-up ${sets == 1 ? 'set' : 'sets'} up to $weight $unit';
  @override
  String exerciseRemoved(String exercise) => '$exercise removed';
  @override
  String get addExercise => 'Add exercise';
  @override
  String get finishWorkout => 'Finish workout';

  @override
  String get instructions => 'Instructions';
  @override
  String get instructionsInEnglish => 'Instructions';
  @override
  String get dropSet => 'Drop set';
  @override
  String get notSureWhatToTrain => 'Not sure what to train?';
  @override
  String get discardWorkout => 'Discard workout';

  @override
  String get csvFile => 'workouts';
  @override
  String days(int n) => n == 1 ? '1 day' : '$n days';
  @override
  String startedAt(String day, String time) => 'You started $day at $time.';
  @override
  String lastSetAgo(String ago) => 'You marked the last set $ago ago.';
  @override
  String get durationMatters => 'The duration counts toward your training load.';
}
