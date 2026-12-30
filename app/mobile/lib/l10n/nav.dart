/// Barra flotante, encabezado y botón «+».
library;

class NavTexts {
  const NavTexts();

  String get today => 'Hoy';
  String get nutrition => 'Nutrición';
  String get strength => 'Fuerza';
  String get cardio => 'Cardio';
  String get progress => 'Progreso';
  String get community => 'Comunidad';

  String get diary => 'Diario';
  String get log => 'Registrar';
  String get foods => 'Alimentos';
  String get recipes => 'Recetas';
  String get goals => 'Objetivos';
  String get train => 'Entrenar';
  String get history => 'Historial';
  String get exercises => 'Ejercicios';
  String get record => 'Grabar';
  String get body => 'Cuerpo';
  String get muscles => 'Músculos';
  String get awards => 'Logros';
  String get load => 'Carga';
  String get calendar => 'Calendario';
  String get wall => 'Muro';
  String get search => 'Buscar';
  String get myProfile => 'Mi perfil';

  String get settings => 'Ajustes';

  /// La barra está recogida en el botón redondo.
  String showBar(String module) => 'Mostrar la barra. Estás en $module';
  String get pendingAlert => 'con una alerta por ver';
  String streak(int days, {required bool active}) =>
      'Racha: $days ${days == 1 ? 'día' : 'días'}${days > 0 && !active ? ', registra algo hoy para mantenerla' : ''}';
  String get demoBadge => 'Modo demostración: datos en memoria, se borran al cerrar la app';
  String get emulatorBadge => 'Conectado al emulador de Firebase';

  // --- Cápsula de lo que está en curso ---
  String workoutInProgress(String name) => 'Entrenamiento en curso: $name. Volver a él';
  String recordingInProgress(String discipline, String status, String km) => 'Grabación de $discipline en curso: $status, $km. Abrir';
  String get unsaved => 'Sin guardar';
  String get paused => 'En pausa';
  String openSinceTime(String clock) => 'Abierta desde las $clock';
  String get openSinceYesterday => 'Abierta desde ayer';
  String openDaysAgo(String when) => 'Abierta $when';

  String get close => 'Cerrar';
  String get add => 'Registrar algo';
}

class NavTextsEn implements NavTexts {
  const NavTextsEn();

  @override
  String get today => 'Today';
  @override
  String get nutrition => 'Nutrition';
  @override
  String get strength => 'Strength';
  @override
  String get cardio => 'Cardio';
  @override
  String get progress => 'Progress';
  @override
  String get community => 'Community';

  @override
  String get diary => 'Diary';
  @override
  String get log => 'Log';
  @override
  String get foods => 'Foods';
  @override
  String get recipes => 'Recipes';
  @override
  String get goals => 'Goals';
  @override
  String get train => 'Train';
  @override
  String get history => 'History';
  @override
  String get exercises => 'Exercises';
  @override
  String get record => 'Record';
  @override
  String get body => 'Body';
  @override
  String get muscles => 'Muscles';
  @override
  String get awards => 'Awards';
  @override
  String get load => 'Load';
  @override
  String get calendar => 'Calendar';
  @override
  String get wall => 'Feed';
  @override
  String get search => 'Search';
  @override
  String get myProfile => 'My profile';

  @override
  String get settings => 'Settings';

  @override
  String showBar(String module) => "Show the bar. You're in $module";
  @override
  String get pendingAlert => 'with an alert to check';
  @override
  String streak(int days, {required bool active}) =>
      'Streak: $days ${days == 1 ? 'day' : 'days'}${days > 0 && !active ? ', log something today to keep it' : ''}';
  @override
  String get demoBadge => 'Demo mode: data stays in memory and is erased when you close the app';
  @override
  String get emulatorBadge => 'Connected to the Firebase emulator';

  @override
  String workoutInProgress(String name) => 'Workout in progress: $name. Go back to it';
  @override
  String recordingInProgress(String discipline, String status, String km) => '$discipline recording in progress: $status, $km. Open';
  @override
  String get unsaved => 'Not saved';
  @override
  String get paused => 'Paused';
  @override
  String openSinceTime(String clock) => 'Open since $clock';
  @override
  String get openSinceYesterday => 'Open since yesterday';
  @override
  String openDaysAgo(String when) => 'Opened $when';

  @override
  String get close => 'Close';
  @override
  String get add => 'Log something';
}
