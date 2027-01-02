/// Textos que comparten varias pantallas: botones, avisos de error y piezas comunes.
library;

class CommonTexts {
  const CommonTexts();

  // --- Piezas comunes ---
  String get loading => 'Cargando…';
  String get accept => 'Aceptar';
  String get date => 'Fecha';
  String get time => 'Hora';
  String get vsPrevious => 'vs. registro anterior';
  String get feelingExample => 'Por ejemplo: me molestó un poco la rodilla al final.';
  String get offline => 'No hay conexión. Revisa tu internet y prueba otra vez.';
  String get signInFirst => 'Inicia sesión para continuar.';
  String get noAccess => 'Tu sesión ya no tiene acceso a estos datos. Cierra sesión en Ajustes y vuelve a entrar.';
  String get usageLimit => 'Hoy se alcanzó el límite de uso. Prueba más tarde.';
  String somethingFailed(String code) => 'Algo falló ($code). Prueba otra vez.';
  String milestoneText(int days, int next) => 'Llevas $days días seguidos registrando comidas o entrenamientos. La constancia es lo que más rinde: tu próximo hito es a los $next días.';
  String get seeCalendar => 'Ver calendario';
  String get letsGo => '¡Vamos!';
  String get unsavedChanges => 'Tienes cambios sin guardar. Si sales, se pierden.';
  String get leaveUnsaved => 'Salir sin guardar';
  String get deletedExercise => 'Ejercicio eliminado';
  String get restNoticeOnly => 'No se pudo mostrar el descanso en la isla dinámica. Te avisaremos con una notificación al terminar.';
  String get offUnreachable => 'No se pudo contactar a Open Food Facts. Revisa tu conexión.';
  String get offBusy => 'Open Food Facts no está disponible ahora. Intenta en un minuto.';
  String serverError(int code) => 'Error $code';
  String get testAccount => 'Cuenta de prueba';
  String get user => 'Usuario';
  String get name => 'Nombre';
  String get weight => 'Peso';
  String get notifications => 'Notificaciones';
  String get cancel => 'Cancelar';
  String get save => 'Guardar';
  String get everything => 'Todo';
  String get change => 'Cambiar';
  String get steps => 'Pasos';
  String get total => 'Total';
  String get calories => 'Calorías';
  String get protein => 'Proteína';
  String get fat => 'Grasa';
  String get whenDidYouFinish => '¿A qué hora terminaste?';
  String get title => 'Título';
  String get description => 'Descripción';
  String get delete => 'Eliminar';
  String get effort => 'Esfuerzo';
  String get set => 'Indicar';
  String get thisWeek => 'Esta semana';
  String get distance => 'Distancia';
  String get elevation => 'Desnivel';
  String get seeAll => 'Ver todo';
  String get notNow => 'Ahora no';
  String get duration => 'Duración';
  String get use => 'Usar';
  String get less => 'Menos';
  String get more => 'Más';
  String get finish => 'Terminar';
  String get discard => 'Descartar';
  String get servings => 'Porciones';
  String get carbs => 'Carbohidratos';
  String get retry => 'Reintentar';
  String get gotIt => 'Entendido';
  String get done => 'Listo';

  /// Pasar al próximo campo, sobre el teclado numérico.
  String get nextField => 'Siguiente';

  /// Nombres de campos para VoiceOver, donde el rótulo no está junto al número.
  String gramsOf(String name) => 'Gramos de $name';
  String lowest(String name) => '$name, mínimo';
  String highest(String name) => '$name, máximo';
  String get undo => 'Deshacer';
  String get otherNames => 'Otros nombres';
  String get commaSeparated => 'Separados por coma';
  String get vsLast => 'vs. sesión anterior';
  String get all => 'Todos';
  String get start => 'Empezar';
  String get edit => 'Editar';
  String get add => 'Agregar';
  String get sets => 'Series';
  String get repsLong => 'Repeticiones';
  String get back => 'Volver';
  String reps(String reps) => '$reps reps';
  String get noRest => 'Sin descanso';
  String get noFiberData => 'fibra sin dato';
  String macroStatus(String macro, String value, String min, String max, String unit) => '$macro: $value de $min a $max $unit';
  String get previousDay => 'Día anterior';
  String get nextDay => 'Día siguiente';
  String get goToToday => 'Ir a hoy';
  String effortLevel(int value, String label) => 'Esfuerzo $value: $label';
  String get veryEasy => 'Muy suave';
  String get maximum => 'Máximo';
  String get effortHelp => 'Piensa en la sesión completa: 1 es casi sin esfuerzo y 10 es lo más duro que puedes hacer. Con esto se calcula tu carga de entrenamiento.';
  String get saveWithoutEffort => 'Guardar sin indicar';
  String points(int load) => '$load pts';
  String get hiddenEnds => 'Inicio y final ocultos';
  String get noteSaved => 'Nota guardada';
  String get howDidYouFeel => '¿Cómo te sentiste?';
  String get saveNote => 'Guardar nota';
  String get updateNote => 'Actualizar nota';
  String trend(String sign, String value, String unit, {required bool monthly}) => 'Tendencia: $sign$value $unit por ${monthly ? 'mes' : 'semana'}';
  String get tapToOpen => 'Toca de nuevo para abrir';
  String get appleHealth => 'Apple Salud';
  String get demoUser => 'Usuario de prueba';
  String chart(String what, int records, String from, String to) => 'Gráfica de $what: $records registros, de $from a $to.';
}

class CommonTextsEn implements CommonTexts {
  const CommonTextsEn();

  // --- Piezas comunes ---
  @override
  String get loading => 'Loading…';
  @override
  String get accept => 'OK';
  @override
  String get date => 'Date';
  @override
  String get time => 'Time';
  @override
  String get vsPrevious => 'vs. previous entry';
  @override
  String get feelingExample => 'For example: my knee bothered me a little at the end.';

  @override
  String get offline => 'No connection. Check your internet and try again.';
  @override
  String get signInFirst => 'Sign in to continue.';
  @override
  String get noAccess => 'Your session no longer has access to this data. Sign out in Settings and sign in again.';
  @override
  String get usageLimit => "Today's usage limit was reached. Try again later.";
  @override
  String somethingFailed(String code) => 'Something went wrong ($code). Try again.';
  @override
  String milestoneText(int days, int next) => "You've logged meals or workouts $days days in a row. Consistency is what pays off most: your next milestone is at $next days.";
  @override
  String get seeCalendar => 'See calendar';
  @override
  String get letsGo => "Let's go!";
  @override
  String get unsavedChanges => "You have unsaved changes. If you leave, they're lost.";
  @override
  String get leaveUnsaved => 'Leave without saving';
  @override
  String get deletedExercise => 'Deleted exercise';
  @override
  String get restNoticeOnly => "Couldn't show the rest on the Dynamic Island. We'll let you know with a notification when it ends.";
  @override
  String get offUnreachable => "Couldn't reach Open Food Facts. Check your connection.";
  @override
  String get offBusy => "Open Food Facts isn't available right now. Try again in a minute.";
  @override
  String serverError(int code) => 'Error $code';
  @override
  String get testAccount => 'Test account';
  @override
  String get user => 'User';
  @override
  String get name => 'Name';
  @override
  String get weight => 'Weight';
  @override
  String get notifications => 'Notifications';
  @override
  String get cancel => 'Cancel';
  @override
  String get save => 'Save';
  @override
  String get everything => 'All';
  @override
  String get change => 'Change';
  @override
  String get steps => 'Steps';
  @override
  String get total => 'Total';
  @override
  String get calories => 'Calories';
  @override
  String get protein => 'Protein';
  @override
  String get fat => 'Fat';
  @override
  String get whenDidYouFinish => 'What time did you finish?';
  @override
  String get title => 'Title';
  @override
  String get description => 'Description';
  @override
  String get delete => 'Delete';
  @override
  String get effort => 'Effort';
  @override
  String get set => 'Set';
  @override
  String get thisWeek => 'This week';
  @override
  String get distance => 'Distance';
  @override
  String get elevation => 'Elevation';
  @override
  String get seeAll => 'See all';
  @override
  String get notNow => 'Not now';
  @override
  String get duration => 'Duration';
  @override
  String get use => 'Use';
  @override
  String get less => 'Less';
  @override
  String get more => 'More';
  @override
  String get finish => 'Finish';
  @override
  String get discard => 'Discard';
  @override
  String get servings => 'Servings';
  @override
  String get carbs => 'Carbs';
  @override
  String get retry => 'Try again';
  @override
  String get gotIt => 'Got it';
  @override
  String get done => 'Done';
  @override
  String get nextField => 'Next';
  @override
  String gramsOf(String name) => 'Grams of $name';
  @override
  String lowest(String name) => '$name, minimum';
  @override
  String highest(String name) => '$name, maximum';
  @override
  String get undo => 'Undo';
  @override
  String get otherNames => 'Other names';
  @override
  String get commaSeparated => 'Separated by commas';
  @override
  String get vsLast => 'vs. last session';
  @override
  String get all => 'All';
  @override
  String get start => 'Start';
  @override
  String get edit => 'Edit';
  @override
  String get add => 'Add';
  @override
  String get sets => 'Sets';
  @override
  String get repsLong => 'Reps';
  @override
  String get back => 'Back';
  @override
  String reps(String reps) => '$reps reps';
  @override
  String get noRest => 'No rest';
  @override
  String get noFiberData => 'no fiber data';
  @override
  String macroStatus(String macro, String value, String min, String max, String unit) => '$macro: $value of $min to $max $unit';
  @override
  String get previousDay => 'Previous day';
  @override
  String get nextDay => 'Next day';
  @override
  String get goToToday => 'Go to today';
  @override
  String effortLevel(int value, String label) => 'Effort $value: $label';
  @override
  String get veryEasy => 'Very easy';
  @override
  String get maximum => 'Maximum';
  @override
  String get effortHelp => 'Think about the whole session: 1 is almost no effort and 10 is the hardest you can go. This is used to work out your training load.';
  @override
  String get saveWithoutEffort => 'Save without it';
  @override
  String points(int load) => '$load pts';
  @override
  String get hiddenEnds => 'Start and end hidden';
  @override
  String get noteSaved => 'Note saved';
  @override
  String get howDidYouFeel => 'How did you feel?';
  @override
  String get saveNote => 'Save note';
  @override
  String get updateNote => 'Update note';
  @override
  String trend(String sign, String value, String unit, {required bool monthly}) => 'Trend: $sign$value $unit per ${monthly ? 'month' : 'week'}';
  @override
  String get tapToOpen => 'Tap again to open';

  @override
  String get appleHealth => 'Apple Health';

  @override
  String get demoUser => 'Test user';
  @override
  String chart(String what, int records, String from, String to) => 'Chart of $what: $records entries, from $from to $to.';
}
