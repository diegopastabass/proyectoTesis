/// Registro experto de fuerza: cómo se anota, gimnasios, cierre, correcciones, importación y
/// ejercicios propios.
library;

import '../core/strength/catalog.dart' show ExerciseSource;
import '../core/strength/history.dart' show LostRecord;
import '../core/strength/import_csv.dart' show ImportSource;
import '../core/strength/models.dart' show LogMode;
import '../core/strength/session_tools.dart' show RecordKind;

String _s(int n, String one, String many) => n == 1 ? '1 $one' : '$n $many';

class GymTexts {
  const GymTexts();

  // --- Cómo se anota ---
  String get howToLog => 'Cómo se anota';
  String mode(LogMode m) => switch (m) {
        LogMode.weight => 'Peso y repeticiones',
        LogMode.bodyweight => 'Peso corporal',
        LogMode.assisted => 'Con ayuda',
        LogMode.time => 'Tiempo',
        LogMode.distance => 'Distancia',
        LogMode.plates => 'Número de placa',
      };
  String modeHint(LogMode m) => switch (m) {
        LogMode.weight => 'Barra, mancuernas, poleas y máquinas.',
        LogMode.bodyweight => 'Dominadas, fondos o flexiones. Si te cuelgas peso, anótalo aparte.',
        LogMode.assisted => 'Máquina o banda que te quita peso: anotas cuánta ayuda usaste.',
        LogMode.time => 'Planchas y ejercicios que se sostienen.',
        LogMode.distance => 'Caminatas con peso, trineo.',
        LogMode.plates => 'Máquinas que no dicen si son kilos o libras. No se convierte a kilos ni suma volumen.',
      };
  String firstColumn(LogMode m, String unit, {required bool pair, required bool sum}) => switch (m) {
        LogMode.weight => pair ? (sum ? '$unit LAS DOS' : '$unit C/U') : unit,
        LogMode.bodyweight || LogMode.time || LogMode.distance => '+$unit',
        LogMode.assisted => '−$unit',
        LogMode.plates => 'PLACA',
      };
  String secondColumn(LogMode m) => switch (m) { LogMode.time => 'TIEMPO', LogMode.distance => 'METROS', _ => 'REPS' };

  /// Lo mismo para VoiceOver, que lee cada campo suelto.
  String firstField(String set, LogMode m, String units, {required bool pair, required bool sum}) =>
      'Serie $set, ${switch (m) {
        LogMode.weight => pair ? (sum ? '$units de las dos' : '$units de cada una') : units,
        LogMode.bodyweight || LogMode.time || LogMode.distance => '$units extra',
        LogMode.assisted => '$units de ayuda',
        LogMode.plates => 'placa',
      }}';
  String secondField(String set, LogMode m) => 'Serie $set, ${switch (m) { LogMode.time => 'tiempo', LogMode.distance => 'metros', _ => 'repeticiones' }}';
  String plateN(String n) => 'Placa $n';
  String get plateNumber => 'Placa n.º';
  String bodyCounted(int percent, String weight) => 'De tu peso cuenta el $percent %: $weight por repetición. Con eso se calcula el volumen.';
  String get bodyUnknown => 'Anota tu peso corporal en Progreso para que cuente en el volumen.';
  String get bodyNotCounted => 'Cuenta sus series. No suma kilos, porque no hay una medida confiable de cuánto peso mueve.';
  String get twoDumbbells => 'Se hace con dos mancuernas';
  String get twoDumbbellsHint => 'El volumen cuenta las dos.';
  String get dumbbellWeight => 'Peso de las mancuernas';
  String get dumbbellEach => 'El de una';
  String get dumbbellSum => 'El de las dos';
  String get dumbbellSumHint => 'Vale para todos tus ejercicios con dos mancuernas. Lo guardado no cambia: solo cómo lo escribes y lo ves.';
  String get startClock => 'Empezar a contar';
  String get stopClock => 'Terminar y anotar el tiempo';
  String copyPrevious(String set) => 'La vez anterior: $set. Toca para copiarla';

  // --- Repeticiones en reserva ---
  String get reserveAsk => '¿Cuántas más podías hacer?';
  String get reserveHint => 'Con buena técnica. Ayuda a ajustar el peso de la próxima vez.';
  String reserveDone(int reserve, int rpe) => '${reserve >= 4 ? 'Podías hacer 4 o más' : (reserve == 0 ? 'No podías hacer ninguna más' : 'Podías hacer $reserve más')} (RPE $rpe)';
  String reserveShort(int reserve, int rpe) => 'RPE $rpe';
  String get reserveOptions => 'Opciones de la pregunta';
  String get reserveStop => 'No volver a preguntar';
  String get reserveStopped => 'Listo. Se activa otra vez en Ajustes › Gimnasios y anotación.';
  String get reserveSetting => 'Preguntar cuántas más podías hacer';
  String get reserveSettingHint => 'Solo en la última serie de cada ejercicio. Responder es opcional.';

  // --- Peso de la serie que sigue ---
  String adviceLower(String reps, String goal, String weight) => 'Hiciste $reps y buscabas $goal: prueba con $weight.';
  String adviceRaise(String reps, String goal, String weight) => 'Hiciste $reps, sobre las $goal que buscabas: prueba con $weight.';
  String adviceSpare(String weight) => 'Te quedaban 4 o más: prueba con $weight.';
  String adviceFollow(String weight) => 'Sigue con $weight, como en la serie anterior.';

  // --- Récords al marcar ---
  String recordToast(RecordKind kind, String exercise, String now, String before) => switch (kind) {
        RecordKind.weight => '¡Récord de peso en $exercise! $now (antes $before)',
        RecordKind.oneRepMax => '¡Mejor 1RM estimado en $exercise! $now (antes $before)',
        RecordKind.reps => '¡Más repeticiones que nunca en $exercise! $now (antes $before)',
        RecordKind.assist => '¡Menos ayuda que nunca en $exercise! $now (antes $before)',
        RecordKind.time => '¡Tu mejor tiempo en $exercise! $now (antes $before)',
        RecordKind.distance => '¡Tu mayor distancia en $exercise! $now (antes $before)',
        RecordKind.plates => '¡Tu placa más alta en $exercise! $now (antes $before)',
      };

  // --- Sesión ---
  String get sessionOptions => 'Opciones de la sesión';
  String get reorder => 'Ordenar ejercicios';
  String get reorderHint => 'Mantén presionado un ejercicio y arrástralo.';
  String get replaceExercise => 'Cambiar por otro';
  String get replaceTitle => 'Cambiar ejercicio';
  String replaceHint(String name, String muscles) => muscles.isEmpty ? 'En lugar de $name.' : 'En lugar de $name. Primero van los que trabajan lo mismo: $muscles.';
  String replaced(String from, String to) => '$to en lugar de $from';
  String replacedKeeping(String from, String to, int done) => 'Sigues con $to. ${done == 1 ? 'La serie que hiciste queda' : 'Las $done series que hiciste quedan'} en $from.';
  String get noAlternatives => 'No hay otros ejercicios parecidos con tu equipo.';
  String get searchCatalog => 'Buscar en todo el catálogo';
  String discardAsk(int done) => done == 0 ? '¿Descartar este entrenamiento?' : '¿Descartar este entrenamiento? Se borran las ${_s(done, 'serie que marcaste', 'series que marcaste')}.';
  String get discard => 'Descartar';

  // --- Elegir ejercicios ---
  String get chooseExercise => 'Elegir ejercicio';
  String get addExercises => 'Agregar ejercicios';
  String addN(int n) => n == 1 ? 'Agregar 1 ejercicio' : 'Agregar $n ejercicios';
  String get chosen => 'Elegido';
  String source(ExerciseSource s) => switch (s) {
        ExerciseSource.all => 'Todos',
        ExerciseSource.recent => 'Recientes',
        ExerciseSource.favorites => 'Favoritos',
        ExerciseSource.own => 'Propios',
      };
  String emptySource(ExerciseSource s) => switch (s) {
        ExerciseSource.all => 'No encontramos ejercicios así. Prueba con otra palabra o crea el tuyo.',
        ExerciseSource.recent => 'Aquí aparecen los ejercicios que vas haciendo.',
        ExerciseSource.favorites => 'Toca la estrella de un ejercicio para tenerlo aquí.',
        ExerciseSource.own => 'Aquí aparecen los ejercicios que creas.',
      };
  String get filterEquipment => 'Filtrar por equipo';
  String get anyEquipment => 'Cualquier equipo';
  String get anyMuscle => 'Todo el cuerpo';
  String onlyWith(String equipment) => 'Solo con: $equipment';
  String favorite(String name) => 'Agregar $name a favoritos';
  String unfavorite(String name) => 'Quitar $name de favoritos';

  // --- Ejercicios propios ---
  String get editExercise => 'Editar ejercicio';
  String get exerciseSaved => 'Ejercicio guardado';
  String get musclesOfExercise => 'Músculos que trabaja';
  String get musclesOfExerciseHint => 'Un toque lo marca como principal; otro, como secundario, que cuenta la mitad.';
  String get primaryMuscle => 'Principal';
  String get secondaryMuscle => 'Secundario';
  String get notWorked => 'No lo trabaja';
  String get mergeExercise => 'Unir con otro';
  String get mergeTitle => '¿Con cuál es el mismo?';
  String mergeAsk(String from, String to, int sessions) =>
      '«$from» se borra y ${sessions == 0 ? 'queda «$to»' : 'su historial (${_s(sessions, 'sesión', 'sesiones')}) pasa a «$to»'}.';
  String get merge => 'Unir';
  String merged(String to) => 'Ahora todo está en $to';
  String get deleteExercise => 'Borrar ejercicio';
  String exerciseDeleted(String name) => '$name borrado. Las sesiones en que lo hiciste se conservan.';
  String usedInRoutines(int n) => 'Está en ${_s(n, 'rutina', 'rutinas')}. Quítalo de ahí o únelo con otro antes de borrarlo.';
  String get exerciseOptions => 'Opciones del ejercicio';

  // --- Ficha de un ejercicio ---
  String get records => 'Tus marcas';
  String get recordsHint => 'El mayor peso que has levantado al menos esa cantidad de veces.';
  String atLeast(int reps) => reps == 1 ? '1 repetición' : '$reps repeticiones';
  String get longest => 'Mejor tiempo';
  String get alternatives => 'Alternativas';

  // --- Vista previa ---
  String get preview => 'Antes de empezar';
  String get duration => 'Duración';
  String get durationFromHistory => 'Lo que has tardado en tus últimas sesiones con esta rutina.';
  String get durationFromSets => 'Estimada con sus series y descansos: 40 segundos por serie y 90 para cambiar de ejercicio.';
  String get lastTime => 'Última vez';
  String get never => 'Aún no';
  String get onlyToday => 'Solo por hoy';
  String lastSet(String set) => 'la vez anterior $set';

  /// Las de calentamiento no entran en la cuenta de series, así que se nombran aparte.
  String plusWarmups(int n) => 'más $n de calentamiento';
  String get skippedToday => 'Hoy no';
  String lessSets(String name) => 'Una serie menos de $name';
  String moreSets(String name) => 'Una serie más de $name';
  String bringBack(String name) => 'Volver a incluir $name';
  String skipToday(String name) => 'Dejar fuera $name por hoy';

  // --- Otra sesión abierta ---
  String get openTitle => 'Tienes un entrenamiento abierto';
  String get openResume => 'Seguir con ese';
  String get openSave => 'Guardarlo y empezar el nuevo';
  String openDiscard(int sets) => 'Descartarlo (${_s(sets, 'serie', 'series')}) y empezar el nuevo';
  String get openDiscardEmpty => 'Descartarlo y empezar el nuevo';
  String openSaved(String name) => '«$name» quedó en tu historial';

  // --- Gimnasios ---
  String get gyms => 'Gimnasios y anotación';
  String get gymsHint => 'Discos, barras y unidad de cada máquina; mancuernas y reserva';
  String get noGymChosen => 'Elegir gimnasio';
  String get whereToday => '¿Dónde entrenas hoy?';
  String get manageGyms => 'Administrar gimnasios';
  String gymLine(String units, int machines) => machines == 0 ? 'Discos en $units' : 'Discos en $units · ${_s(machines, 'máquina', 'máquinas')}';
  String get trainingHere => 'Entrenas aquí';
  String get noGyms => 'Guarda los gimnasios donde entrenas';
  String get noGymsHint => 'Así la app sabe qué discos hay y en qué unidad está cada máquina, y no hay que cambiarla cada vez.';
  String get addGym => 'Agregar gimnasio';
  String get editGym => 'Editar gimnasio';
  String get deleteGym => 'Borrar gimnasio';
  String gymDeleted(String name) => '$name borrado';
  String get gymSaved => 'Gimnasio guardado';
  String get gymNotFound => 'Ese gimnasio ya no está';
  String get gymName => 'Nombre';
  String get gymNameExample => 'Ej.: El de la universidad';
  String get gymUnit => 'Discos y mancuernas en';
  String get bars => 'Barras';
  String get barsHint => 'Desmarca las que no hay.';
  String get plates => 'Discos';
  String get platesHint => 'La calculadora usa solo los que estén marcados.';
  String get another => 'Otro';
  String get addBar => 'Peso de la barra';
  String get addPlate => 'Peso del disco';
  String get machines => 'Máquinas y poleas';
  String get machinesHint => 'Muchas marcan libras o solo un número. Si cambias la unidad de una mientras entrenas, queda guardada aquí.';
  String get addMachine => 'Agregar máquina';
  String get removeMachine => 'Quitar de la lista';
  String platesOf(String gym) => 'Con los discos y barras de $gym.';
  String platesOtherUnit(String gym) => 'Con discos estándar: los de $gym están en la otra unidad.';
  String get platesStandard => 'Con discos estándar. En Ajustes › Gimnasios puedes indicar los del tuyo.';
  String gymChosen(String name) => 'Entrenas en $name';

  // --- Cierre ---
  String finishLine(int sets, String volume) => '${_s(sets, 'serie hecha', 'series hechas')} · $volume';
  String pendingTitle(int n) => n == 1 ? 'Quedó 1 serie sin marcar' : 'Quedaron $n series sin marcar';
  String pendingLine(String name, int n) => '$name ($n)';
  String get pendingNo => 'No las hice';
  String get pendingYes => 'Sí las hice';
  String get pendingAnswer => 'Responde para poder guardar.';
  String get pendingNoHint => 'No se guardan.';
  String get pendingYesHint => 'Se guardan con lo que escribiste o, si está vacío, con el peso y las repeticiones sugeridas.';
  String get changeTime => 'Cambiar';
  String get sessionNote => 'Nota de la sesión';
  String get sessionNoteExample => 'Ej.: dormí poco, el hombro molestó en el press';
  String get saveSession => 'Guardar entrenamiento';
  String get saveAsRoutine => 'Guardar como rutina';
  String get saveAsRoutineHint => 'Queda en Fuerza con estos ejercicios y series.';
  String updateRoutine(String name) => 'Actualizar «$name»';
  String get updateRoutineHint => 'La próxima vez empieza con lo de hoy.';
  String diffAdded(String name) => 'Se agrega $name';
  String diffMissing(String name) => 'Se quita $name';
  String diffSets(String name, int before, int after) => '$name: de $before a ${_s(after, 'serie', 'series')}';
  String get diffOrder => 'Cambia el orden';
  String get savedButRoutine => 'El entrenamiento quedó guardado, pero la rutina no. Puedes actualizarla desde el historial.';

  // --- Una sesión guardada ---
  String get workoutOptions => 'Opciones del entrenamiento';
  String get editWorkout => 'Editar';
  String get editWorkoutTitle => 'Editar entrenamiento';
  String get repeatWorkout => 'Repetir hoy';
  String routineCreated(String name) => 'Rutina «$name» creada';
  String get workoutSaved => 'Cambios guardados';
  String get workoutName => 'Nombre';
  String get startTime => 'Hora de inicio';
  String get endTime => 'Hora de término';
  String get noSets => 'Deja al menos una serie con repeticiones.';
  String get lostTitle => 'Con este cambio se pierde:';
  String lostRecord(LostRecord kind, String exercise, String before, String? after) {
    final what = switch (kind) {
      LostRecord.weight => 'el récord de peso',
      LostRecord.oneRepMax => 'el mejor 1RM estimado',
      LostRecord.reps => 'el récord de repeticiones',
      LostRecord.time => 'el mejor tiempo',
      LostRecord.distance => 'la mayor distancia',
      LostRecord.plates => 'la placa más alta',
    };
    return '• $exercise: $what baja de $before ${after == null ? 'a nada' : 'a $after'}';
  }

  String lostRank(String part, String before, String after) => '• $part: de $before a $after';
  String andOthers(int n) => '• y ${_s(n, 'marca más', 'marcas más')}';
  String get saveAnyway => 'Guardar igual';
  String get deleteAnyway => 'Eliminar igual';

  // --- Historial ---
  String get searchHistory => 'Ejercicio, sesión o nota';
  String get anyRoutine => 'Cualquier rutina';
  String get anyDate => 'Cualquier fecha';
  String get anyPart => 'Cualquier músculo';
  String found(int n) => n == 1 ? '1 entrenamiento' : '$n entrenamientos';
  String get nothingFound => 'Ningún entrenamiento cumple con eso.';
  String get clearFilters => 'Quitar filtros';
  String get historyOptions => 'Opciones del historial';
  String get importHistory => 'Traer de otra app';
  String get exportHistory => 'Exportar a CSV';

  // --- Importar ---
  String get importTitle => 'Traer tu historial';
  String get importIntro => 'Desde Hevy o Strong: exporta tus entrenamientos a un archivo CSV y elígelo aquí. También sirve el que exporta esta app.';
  String get importWhereHevy => 'En Hevy: Perfil › Ajustes › Exportar e importar datos.';
  String get importWhereStrong => 'En Strong: Ajustes › Exportar datos.';
  String get importPick => 'Elegir archivo';
  String get importPaste => 'Pegar el contenido';
  String get importPasteHint => 'Pega aquí el texto del archivo CSV.';
  String get importRead => 'Leer';
  String sourceName(ImportSource s) => switch (s) { ImportSource.hevy => 'Hevy', ImportSource.strong => 'Strong', ImportSource.own => 'NutriApp', ImportSource.other => 'otra app' };
  String importFound(String app, int workouts) => '${_s(workouts, 'entrenamiento', 'entrenamientos')} de $app';
  String importRange(String from, String to) => 'Del $from al $to';
  String importRepeated(int n) => n == 1 ? '1 ya estaba en tu historial y no se repite.' : '$n ya estaban en tu historial y no se repiten.';
  String importSkipped(int n) => n == 1 ? '1 fila no se pudo leer.' : '$n filas no se pudieron leer.';
  String get importNothing => 'Todo lo del archivo ya está en tu historial.';
  String get importUnit => '¿En qué unidad están los pesos?';
  String get importUnitHint => 'El archivo no lo dice.';
  String get importMatches => 'Revisa los ejercicios';
  String importMatchesHint(int n) => n == 0 ? 'Reconocimos todos los ejercicios.' : 'Estos ${n == 1 ? 'no lo reconocimos' : '$n no los reconocimos'} con seguridad. Elige a cuál corresponde o crea uno propio.';
  String importUnmatched(int n) => '${_s(n, 'ejercicio sin elegir', 'ejercicios sin elegir')}: sus series no se traen.';
  String importKnown(int n) => _s(n, 'ejercicio reconocido', 'ejercicios reconocidos');
  String get importCreate => 'Crear como propio';
  String get importNoMatch => 'Sin elegir';
  String importDo(int n) => n == 1 ? 'Traer 1 entrenamiento' : 'Traer $n entrenamientos';
  String importing(int done, int total) => 'Guardando $done de $total…';
  String imported(int n) => n == 1 ? '1 entrenamiento agregado a tu historial' : '$n entrenamientos agregados a tu historial';
  String get undoImport => 'Deshacer la última importación';
  String undoImportHint(int n, String date) => '${_s(n, 'entrenamiento traído', 'entrenamientos traídos')} el $date';
  String undoImportAsk(int n) => n == 1 ? 'Se quita del historial el entrenamiento que trajiste.' : 'Se quitan del historial los $n entrenamientos que trajiste.';
  String importUndone(int n) => n == 1 ? '1 entrenamiento quitado' : '$n entrenamientos quitados';
  String get importUnreadable => 'No reconocimos el archivo. Tiene que ser un CSV con fecha, ejercicio, peso y repeticiones.';
  String get importEmpty => 'El archivo no trae entrenamientos.';
  String get importNotHere => 'Elegir archivos funciona en el iPhone. Aquí puedes pegar el contenido.';

  // --- Rutinas ---
  String get folder => 'Carpeta';
  String get noFolder => 'Sin carpeta';
  String get allFolders => 'Todas';
  String get newFolder => 'Carpeta nueva';
  String get folderExample => 'Ej.: Bloque de fuerza';
  String get moveToFolder => 'Mover a una carpeta';
  String movedTo(String folder) => folder.isEmpty ? 'Quedó sin carpeta' : 'Quedó en «$folder»';
  String get routineNote => 'Nota de la rutina';
  String get routineNoteExample => 'Ej.: semana 1 de 4, dejar 2 en reserva';
  String about(String duration) => '~$duration';
  String get startNow => 'Empezar ahora';
  String openRoutine(String name) => 'Ver $name antes de empezar';

  // --- Programas ---
  String get fromProfile => 'Con lo que respondiste en tu perfil. Cámbialo si quieres comparar.';
}

class GymTextsEn implements GymTexts {
  const GymTextsEn();

  @override
  String get howToLog => 'How it is logged';
  @override
  String mode(LogMode m) => switch (m) {
        LogMode.weight => 'Weight and reps',
        LogMode.bodyweight => 'Body weight',
        LogMode.assisted => 'Assisted',
        LogMode.time => 'Time',
        LogMode.distance => 'Distance',
        LogMode.plates => 'Plate number',
      };
  @override
  String modeHint(LogMode m) => switch (m) {
        LogMode.weight => 'Barbell, dumbbells, cables and machines.',
        LogMode.bodyweight => 'Pull-ups, dips or push-ups. If you add weight, log it separately.',
        LogMode.assisted => 'A machine or band that takes weight off: you log how much it helped.',
        LogMode.time => 'Planks and other holds.',
        LogMode.distance => 'Loaded carries, sled.',
        LogMode.plates => 'Machines that do not say kilos or pounds. It is never converted and adds no volume.',
      };
  @override
  String firstColumn(LogMode m, String unit, {required bool pair, required bool sum}) => switch (m) {
        LogMode.weight => pair ? (sum ? '$unit BOTH' : '$unit EACH') : unit,
        LogMode.bodyweight || LogMode.time || LogMode.distance => '+$unit',
        LogMode.assisted => '−$unit',
        LogMode.plates => 'PLATE',
      };
  @override
  String secondColumn(LogMode m) => switch (m) { LogMode.time => 'TIME', LogMode.distance => 'METERS', _ => 'REPS' };
  @override
  String firstField(String set, LogMode m, String units, {required bool pair, required bool sum}) =>
      'Set $set, ${switch (m) {
        LogMode.weight => pair ? (sum ? '$units for both' : '$units each') : units,
        LogMode.bodyweight || LogMode.time || LogMode.distance => 'extra $units',
        LogMode.assisted => '$units of assistance',
        LogMode.plates => 'plate',
      }}';
  @override
  String secondField(String set, LogMode m) => 'Set $set, ${switch (m) { LogMode.time => 'time', LogMode.distance => 'meters', _ => 'reps' }}';
  @override
  String plateN(String n) => 'Plate $n';
  @override
  String get plateNumber => 'Plate no.';
  @override
  String bodyCounted(int percent, String weight) => '$percent% of your body weight counts: $weight per rep. Volume is worked out from that.';
  @override
  String get bodyUnknown => 'Log your body weight in Progress so it counts toward volume.';
  @override
  String get bodyNotCounted => 'Its sets count. It adds no kilos, because there is no reliable figure for how much weight it moves.';
  @override
  String get twoDumbbells => 'Done with two dumbbells';
  @override
  String get twoDumbbellsHint => 'Volume counts both.';
  @override
  String get dumbbellWeight => 'Dumbbell weight';
  @override
  String get dumbbellEach => 'One of them';
  @override
  String get dumbbellSum => 'Both together';
  @override
  String get dumbbellSumHint => 'Applies to all your two-dumbbell exercises. What is saved does not change, only how you type and see it.';
  @override
  String get startClock => 'Start timing';
  @override
  String get stopClock => 'Stop and log the time';
  @override
  String copyPrevious(String set) => 'Last time: $set. Tap to copy it';

  @override
  String get reserveAsk => 'How many more could you do?';
  @override
  String get reserveHint => 'With good form. It helps set the weight for next time.';
  @override
  String reserveDone(int reserve, int rpe) => '${reserve >= 4 ? 'You had 4 or more left' : (reserve == 0 ? 'You had none left' : 'You had $reserve left')} (RPE $rpe)';
  @override
  String reserveShort(int reserve, int rpe) => 'RPE $rpe';
  @override
  String get reserveOptions => 'Question options';
  @override
  String get reserveStop => 'Stop asking';
  @override
  String get reserveStopped => 'Done. Turn it back on in Settings › Gyms and logging.';
  @override
  String get reserveSetting => 'Ask how many more you could do';
  @override
  String get reserveSettingHint => 'Only on the last set of each exercise. Answering is optional.';

  @override
  String adviceLower(String reps, String goal, String weight) => 'You did $reps and were after $goal: try $weight.';
  @override
  String adviceRaise(String reps, String goal, String weight) => 'You did $reps, above the $goal you were after: try $weight.';
  @override
  String adviceSpare(String weight) => 'You had 4 or more left: try $weight.';
  @override
  String adviceFollow(String weight) => 'Stay at $weight, like the previous set.';

  @override
  String recordToast(RecordKind kind, String exercise, String now, String before) => switch (kind) {
        RecordKind.weight => 'Weight record on $exercise! $now (was $before)',
        RecordKind.oneRepMax => 'Best estimated 1RM on $exercise! $now (was $before)',
        RecordKind.reps => 'Most reps ever on $exercise! $now (was $before)',
        RecordKind.assist => 'Least assistance ever on $exercise! $now (was $before)',
        RecordKind.time => 'Your best time on $exercise! $now (was $before)',
        RecordKind.distance => 'Your longest distance on $exercise! $now (was $before)',
        RecordKind.plates => 'Your highest plate on $exercise! $now (was $before)',
      };

  @override
  String get sessionOptions => 'Workout options';
  @override
  String get reorder => 'Reorder exercises';
  @override
  String get reorderHint => 'Press and hold an exercise, then drag it.';
  @override
  String get replaceExercise => 'Swap for another';
  @override
  String get replaceTitle => 'Swap exercise';
  @override
  String replaceHint(String name, String muscles) => muscles.isEmpty ? 'Instead of $name.' : 'Instead of $name. The ones that work the same come first: $muscles.';
  @override
  String replaced(String from, String to) => '$to instead of $from';
  @override
  String replacedKeeping(String from, String to, int done) => 'You carry on with $to. ${done == 1 ? 'The set you did stays' : 'The $done sets you did stay'} in $from.';
  @override
  String get noAlternatives => 'There are no similar exercises for your equipment.';
  @override
  String get searchCatalog => 'Search the whole catalog';
  @override
  String discardAsk(int done) => done == 0 ? 'Discard this workout?' : 'Discard this workout? The ${_s(done, 'set you ticked is', 'sets you ticked are')} deleted.';
  @override
  String get discard => 'Discard';

  @override
  String get chooseExercise => 'Choose exercise';
  @override
  String get addExercises => 'Add exercises';
  @override
  String addN(int n) => n == 1 ? 'Add 1 exercise' : 'Add $n exercises';
  @override
  String get chosen => 'Chosen';
  @override
  String source(ExerciseSource s) => switch (s) {
        ExerciseSource.all => 'All',
        ExerciseSource.recent => 'Recent',
        ExerciseSource.favorites => 'Favorites',
        ExerciseSource.own => 'Yours',
      };
  @override
  String emptySource(ExerciseSource s) => switch (s) {
        ExerciseSource.all => 'No exercises like that. Try another word or create your own.',
        ExerciseSource.recent => 'The exercises you do show up here.',
        ExerciseSource.favorites => 'Tap the star on an exercise to keep it here.',
        ExerciseSource.own => 'The exercises you create show up here.',
      };
  @override
  String get filterEquipment => 'Filter by equipment';
  @override
  String get anyEquipment => 'Any equipment';
  @override
  String get anyMuscle => 'Whole body';
  @override
  String onlyWith(String equipment) => 'Only with: $equipment';
  @override
  String favorite(String name) => 'Add $name to favorites';
  @override
  String unfavorite(String name) => 'Remove $name from favorites';

  @override
  String get editExercise => 'Edit exercise';
  @override
  String get exerciseSaved => 'Exercise saved';
  @override
  String get musclesOfExercise => 'Muscles it works';
  @override
  String get musclesOfExerciseHint => 'One tap marks it as primary; another, as secondary, which counts half.';
  @override
  String get primaryMuscle => 'Primary';
  @override
  String get secondaryMuscle => 'Secondary';
  @override
  String get notWorked => 'Not worked';
  @override
  String get mergeExercise => 'Merge with another';
  @override
  String get mergeTitle => 'Which one is it the same as?';
  @override
  String mergeAsk(String from, String to, int sessions) => '“$from” is deleted and ${sessions == 0 ? '“$to” stays' : 'its history (${_s(sessions, 'session', 'sessions')}) moves to “$to”'}.';
  @override
  String get merge => 'Merge';
  @override
  String merged(String to) => 'Everything is in $to now';
  @override
  String get deleteExercise => 'Delete exercise';
  @override
  String exerciseDeleted(String name) => '$name deleted. The workouts where you did it are kept.';
  @override
  String usedInRoutines(int n) => 'It is in ${_s(n, 'routine', 'routines')}. Remove it there or merge it with another before deleting it.';
  @override
  String get exerciseOptions => 'Exercise options';

  @override
  String get records => 'Your records';
  @override
  String get recordsHint => 'The most weight you have lifted at least that many times.';
  @override
  String atLeast(int reps) => reps == 1 ? '1 rep' : '$reps reps';
  @override
  String get longest => 'Best time';
  @override
  String get alternatives => 'Alternatives';

  @override
  String get preview => 'Before you start';
  @override
  String get duration => 'Duration';
  @override
  String get durationFromHistory => 'How long your last sessions with this routine took.';
  @override
  String get durationFromSets => 'Estimated from its sets and rests: 40 seconds per set and 90 to change exercise.';
  @override
  String get lastTime => 'Last time';
  @override
  String get never => 'Not yet';
  @override
  String get onlyToday => 'Just for today';
  @override
  String lastSet(String set) => 'last time $set';
  @override
  String plusWarmups(int n) => n == 1 ? 'plus 1 warm-up' : 'plus $n warm-ups';
  @override
  String get skippedToday => 'Not today';
  @override
  String lessSets(String name) => 'One set less of $name';
  @override
  String moreSets(String name) => 'One more set of $name';
  @override
  String bringBack(String name) => 'Include $name again';
  @override
  String skipToday(String name) => 'Leave $name out today';

  @override
  String get openTitle => 'You have an open workout';
  @override
  String get openResume => 'Go on with that one';
  @override
  String get openSave => 'Save it and start the new one';
  @override
  String openDiscard(int sets) => 'Discard it (${_s(sets, 'set', 'sets')}) and start the new one';
  @override
  String get openDiscardEmpty => 'Discard it and start the new one';
  @override
  String openSaved(String name) => '“$name” is in your history';

  @override
  String get gyms => 'Gyms and logging';
  @override
  String get gymsHint => 'Plates, bars and the unit of each machine; dumbbells and reps in reserve';
  @override
  String get noGymChosen => 'Choose gym';
  @override
  String get whereToday => 'Where are you training today?';
  @override
  String get manageGyms => 'Manage gyms';
  @override
  String gymLine(String units, int machines) => machines == 0 ? 'Plates in $units' : 'Plates in $units · ${_s(machines, 'machine', 'machines')}';
  @override
  String get trainingHere => 'You train here';
  @override
  String get noGyms => 'Save the gyms where you train';
  @override
  String get noGymsHint => 'The app then knows which plates there are and the unit of each machine, so you do not have to change it every time.';
  @override
  String get addGym => 'Add gym';
  @override
  String get editGym => 'Edit gym';
  @override
  String get deleteGym => 'Delete gym';
  @override
  String gymDeleted(String name) => '$name deleted';
  @override
  String get gymSaved => 'Gym saved';
  @override
  String get gymNotFound => 'That gym is gone';
  @override
  String get gymName => 'Name';
  @override
  String get gymNameExample => 'E.g. The one on campus';
  @override
  String get gymUnit => 'Plates and dumbbells in';
  @override
  String get bars => 'Bars';
  @override
  String get barsHint => 'Untick the ones it does not have.';
  @override
  String get plates => 'Plates';
  @override
  String get platesHint => 'The calculator only uses the ticked ones.';
  @override
  String get another => 'Other';
  @override
  String get addBar => 'Bar weight';
  @override
  String get addPlate => 'Plate weight';
  @override
  String get machines => 'Machines and cables';
  @override
  String get machinesHint => 'Many show pounds or just a number. If you change the unit of one while training, it is saved here.';
  @override
  String get addMachine => 'Add machine';
  @override
  String get removeMachine => 'Remove from the list';
  @override
  String platesOf(String gym) => 'With the plates and bars at $gym.';
  @override
  String platesOtherUnit(String gym) => 'With standard plates: the ones at $gym are in the other unit.';
  @override
  String get platesStandard => 'With standard plates. You can set yours in Settings › Gyms.';
  @override
  String gymChosen(String name) => 'Training at $name';

  @override
  String finishLine(int sets, String volume) => '${_s(sets, 'set done', 'sets done')} · $volume';
  @override
  String pendingTitle(int n) => n == 1 ? '1 set was left unticked' : '$n sets were left unticked';
  @override
  String pendingLine(String name, int n) => '$name ($n)';
  @override
  String get pendingNo => 'I skipped them';
  @override
  String get pendingYes => 'I did them';
  @override
  String get pendingAnswer => 'Answer so you can save.';
  @override
  String get pendingNoHint => 'They are not saved.';
  @override
  String get pendingYesHint => 'They are saved with what you typed or, if empty, with the suggested weight and reps.';
  @override
  String get changeTime => 'Change';
  @override
  String get sessionNote => 'Workout note';
  @override
  String get sessionNoteExample => 'E.g. slept badly, shoulder bothered me on the press';
  @override
  String get saveSession => 'Save workout';
  @override
  String get saveAsRoutine => 'Save as routine';
  @override
  String get saveAsRoutineHint => 'It stays in Strength with these exercises and sets.';
  @override
  String updateRoutine(String name) => 'Update “$name”';
  @override
  String get updateRoutineHint => 'Next time it starts from what you did today.';
  @override
  String diffAdded(String name) => '$name is added';
  @override
  String diffMissing(String name) => '$name is removed';
  @override
  String diffSets(String name, int before, int after) => '$name: from $before to ${_s(after, 'set', 'sets')}';
  @override
  String get diffOrder => 'The order changes';
  @override
  String get savedButRoutine => 'The workout is saved, but the routine is not. You can update it from the history.';

  @override
  String get workoutOptions => 'Workout options';
  @override
  String get editWorkout => 'Edit';
  @override
  String get editWorkoutTitle => 'Edit workout';
  @override
  String get repeatWorkout => 'Repeat today';
  @override
  String routineCreated(String name) => 'Routine “$name” created';
  @override
  String get workoutSaved => 'Changes saved';
  @override
  String get workoutName => 'Name';
  @override
  String get startTime => 'Start time';
  @override
  String get endTime => 'End time';
  @override
  String get noSets => 'Keep at least one set with reps.';
  @override
  String get lostTitle => 'This change loses:';
  @override
  String lostRecord(LostRecord kind, String exercise, String before, String? after) {
    final what = switch (kind) {
      LostRecord.weight => 'the weight record',
      LostRecord.oneRepMax => 'the best estimated 1RM',
      LostRecord.reps => 'the rep record',
      LostRecord.time => 'the best time',
      LostRecord.distance => 'the longest distance',
      LostRecord.plates => 'the highest plate',
    };
    return '• $exercise: $what drops from $before ${after == null ? 'to nothing' : 'to $after'}';
  }

  @override
  String lostRank(String part, String before, String after) => '• $part: from $before to $after';
  @override
  String andOthers(int n) => '• and ${_s(n, 'more record', 'more records')}';
  @override
  String get saveAnyway => 'Save anyway';
  @override
  String get deleteAnyway => 'Delete anyway';

  @override
  String get searchHistory => 'Exercise, workout or note';
  @override
  String get anyRoutine => 'Any routine';
  @override
  String get anyDate => 'Any date';
  @override
  String get anyPart => 'Any muscle';
  @override
  String found(int n) => n == 1 ? '1 workout' : '$n workouts';
  @override
  String get nothingFound => 'No workout matches that.';
  @override
  String get clearFilters => 'Clear filters';
  @override
  String get historyOptions => 'History options';
  @override
  String get importHistory => 'Bring from another app';
  @override
  String get exportHistory => 'Export to CSV';

  @override
  String get importTitle => 'Bring your history';
  @override
  String get importIntro => 'From Hevy or Strong: export your workouts to a CSV file and choose it here. The one this app exports works too.';
  @override
  String get importWhereHevy => 'In Hevy: Profile › Settings › Export & import data.';
  @override
  String get importWhereStrong => 'In Strong: Settings › Export data.';
  @override
  String get importPick => 'Choose file';
  @override
  String get importPaste => 'Paste the content';
  @override
  String get importPasteHint => 'Paste the text of the CSV file here.';
  @override
  String get importRead => 'Read';
  @override
  String sourceName(ImportSource s) => switch (s) { ImportSource.hevy => 'Hevy', ImportSource.strong => 'Strong', ImportSource.own => 'NutriApp', ImportSource.other => 'another app' };
  @override
  String importFound(String app, int workouts) => '${_s(workouts, 'workout', 'workouts')} from $app';
  @override
  String importRange(String from, String to) => 'From $from to $to';
  @override
  String importRepeated(int n) => n == 1 ? '1 was already in your history and is not repeated.' : '$n were already in your history and are not repeated.';
  @override
  String importSkipped(int n) => n == 1 ? '1 row could not be read.' : '$n rows could not be read.';
  @override
  String get importNothing => 'Everything in the file is already in your history.';
  @override
  String get importUnit => 'Which unit are the weights in?';
  @override
  String get importUnitHint => 'The file does not say.';
  @override
  String get importMatches => 'Check the exercises';
  @override
  String importMatchesHint(int n) => n == 0 ? 'We recognised every exercise.' : 'We are not sure about ${n == 1 ? 'this one' : 'these $n'}. Choose the right one or create your own.';
  @override
  String importUnmatched(int n) => '${_s(n, 'exercise not chosen', 'exercises not chosen')}: their sets are left out.';
  @override
  String importKnown(int n) => _s(n, 'exercise recognised', 'exercises recognised');
  @override
  String get importCreate => 'Create as my own';
  @override
  String get importNoMatch => 'Not chosen';
  @override
  String importDo(int n) => n == 1 ? 'Bring 1 workout' : 'Bring $n workouts';
  @override
  String importing(int done, int total) => 'Saving $done of $total…';
  @override
  String imported(int n) => n == 1 ? '1 workout added to your history' : '$n workouts added to your history';
  @override
  String get undoImport => 'Undo the last import';
  @override
  String undoImportHint(int n, String date) => '${_s(n, 'workout', 'workouts')} brought on $date';
  @override
  String undoImportAsk(int n) => n == 1 ? 'The workout you brought is removed from your history.' : 'The $n workouts you brought are removed from your history.';
  @override
  String importUndone(int n) => n == 1 ? '1 workout removed' : '$n workouts removed';
  @override
  String get importUnreadable => 'We did not recognise the file. It has to be a CSV with date, exercise, weight and reps.';
  @override
  String get importEmpty => 'The file has no workouts.';
  @override
  String get importNotHere => 'Choosing files works on the iPhone. Here you can paste the content.';

  @override
  String get folder => 'Folder';
  @override
  String get noFolder => 'No folder';
  @override
  String get allFolders => 'All';
  @override
  String get newFolder => 'New folder';
  @override
  String get folderExample => 'E.g. Strength block';
  @override
  String get moveToFolder => 'Move to a folder';
  @override
  String movedTo(String folder) => folder.isEmpty ? 'It has no folder now' : 'Moved to “$folder”';
  @override
  String get routineNote => 'Routine note';
  @override
  String get routineNoteExample => 'E.g. week 1 of 4, keep 2 in reserve';
  @override
  String about(String duration) => '~$duration';
  @override
  String get startNow => 'Start now';
  @override
  String openRoutine(String name) => 'See $name before starting';

  @override
  String get fromProfile => 'With what you answered in your profile. Change it if you want to compare.';
}
