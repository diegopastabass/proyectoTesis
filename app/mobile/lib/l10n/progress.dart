import '../core/common/date.dart';
import '../core/progress/period.dart';
import '../core/progress/relations.dart';
import '../core/progress/summary.dart';
import 'format.dart';

/// Resumen de Progreso, resúmenes por período, comparación e imágenes para compartir (R27, R28).
class ProgressTexts {
  const ProgressTexts();

  FormatTexts get _format => const FormatTexts();

  // --- Resumen ---
  String get summary => 'Resumen';
  String get emptyTitle => 'Aquí verás todo junto';
  String get emptyHint => 'Registra una comida, un entrenamiento o tu peso, y esta pantalla los reúne.';
  String get last4 => 'Últimas 4 semanas';
  String get vsPrevious4 => 'Cambio contra las 4 semanas anteriores';
  String sessions(int n) => n == 1 ? '1 sesión' : '$n sesiones';
  String sets(int n) => n == 1 ? '1 serie' : '$n series';
  String outings(int n) => n == 1 ? '1 salida' : '$n salidas';
  String daysLogged(int n) => n == 1 ? '1 día anotado' : '$n días anotados';
  String perDay(String kcal) => '$kcal kcal por día';
  String get noData => 'Sin registros';
  String get noChange => 'Igual que antes';
  String get noBefore => 'Sin datos anteriores';
  String change(int pct) => '${pct > 0 ? '+' : '−'}${pct.abs()} %';
  String get weightTrend => 'Tendencia del peso';
  String get hiddenWeight => 'Peso oculto';
  String get weeklyLoad => 'Carga por semana';
  String get byWeek => 'por semana';
  String weekBars(String what, String values) => '$what, por semana: $values';
  String get food => 'Comida';

  // --- Relaciones ---
  String get relations => 'Cómo se mueve todo junto';
  String get relationsHint => 'Tus últimas semanas completas, una bajo la otra.';
  String relationsLater(int weeks) => 'Con $weeks semanas de registros podrás ver si tu comida y tu peso acompañan a tu entrenamiento.';
  String get kcalPerDay => 'Calorías por día';
  String relation(Relation r) => switch (r.kind) {
        RelationKind.loadFood => r.positive ? 'En las semanas en que entrenaste más, comiste más.' : 'En las semanas en que entrenaste más, comiste menos: puede costarte recuperarte.',
        RelationKind.foodWeight => r.positive ? 'En las semanas en que comiste más, tu peso subió más.' : 'En las semanas en que comiste más, tu peso subió menos. Puede que falten comidas por anotar.',
      };
  String get noRelation => 'Todavía no se ve una relación clara entre lo que entrenas, lo que comes y tu peso.';
  String get relationNote => 'Es una coincidencia en tus datos, no una causa. Solo se muestra cuando es difícil que sea azar.';

  // --- Resúmenes por período ---
  String get recaps => 'Tus resúmenes';
  String get allRecaps => 'Todos';
  String get moreMonths => 'Ver meses anteriores';
  String get fresh => 'Nuevo';
  String get soFar => 'hasta hoy';
  String get recapReady => 'Ya puedes ver cómo te fue';
  String kind(PeriodKind k) => switch (k) { PeriodKind.week => 'Semanas', PeriodKind.month => 'Meses', PeriodKind.year => 'Años' };
  String kindOne(PeriodKind k) => switch (k) { PeriodKind.week => 'Semana', PeriodKind.month => 'Mes', PeriodKind.year => 'Año' };

  /// "Tu semana", "Tu noviembre", "Tu 2026".
  String yours(Period p) => switch (p.kind) {
        PeriodKind.week => 'Tu semana',
        PeriodKind.month => 'Tu ${_format.months[fromDateKey(p.from).month - 1]}',
        PeriodKind.year => 'Tu ${p.from.substring(0, 4)}',
      };

  /// "21 al 27 dic", "noviembre de 2026", "2026".
  String periodName(Period p) => switch (p.kind) {
        PeriodKind.week => _week(p),
        PeriodKind.month => _format.monthYear(fromDateKey(p.from)),
        PeriodKind.year => p.from.substring(0, 4),
      };
  String _week(Period p) {
    final a = fromDateKey(p.from), b = fromDateKey(p.to);
    return a.month == b.month ? '${a.day} al ${_format.shortDate(b)}' : '${_format.shortDate(a)} al ${_format.shortDate(b)}';
  }

  String card(int n, int total) => 'Tarjeta $n de $total';
  String get nextCard => 'Siguiente';
  String get done => 'Listo';
  String get trained => 'Entrenaste';
  String trainedDays(int n) => n == 1 ? 'en 1 día' : 'en $n días';
  String get muscles => 'Lo que más trabajaste';
  String get records => 'Marcas que superaste';
  String get record => 'Marca superada';
  String before(String mark) => 'Antes: $mark';
  String get longestOuting => 'Tu salida más larga';
  String get routes => 'Tus rutas';
  String get cardioTitle => 'Tu cardio';
  String get climb => 'de subida';
  String get foodTitle => 'Tu comida';
  String loggedOf(int total) => total == 1 ? 'día anotado' : 'de $total días anotados';
  String get averageKcal => 'Promedio de los días anotados';
  String get bodyTitle => 'Tu peso';
  String get bodyUp => 'La tendencia subió';
  String get bodyDown => 'La tendencia bajó';
  String get bodySame => 'La tendencia se mantuvo';
  String get medals => 'Medallas que ganaste';
  String more(int n) => 'y $n más';
  String get constancy => 'Tu constancia';
  String activeWeeks(int n) => n == 1 ? '1 semana con dos sesiones o más' : '$n semanas con dos sesiones o más';
  String get versus => 'Comparado con antes';
  String versusWith(String period) => 'Contra $period';
  String get versusPartial => 'Contra los mismos días del período anterior';
  String get nextTitle => 'Lo que sigue';
  String goal(NextGoal g, String part) => switch (g.kind) {
        NextGoalKind.sessions => g.target == 1 ? 'Una sesión en la semana' : '${g.target} sesiones por semana',
        NextGoalKind.part => '${g.target} series de $part por semana',
        NextGoalKind.loggedDays => 'Anotar tu comida ${g.target} días por semana',
        NextGoalKind.keep => 'Seguir igual: ${g.target} sesiones por semana',
      };
  String goalWhy(NextGoal g) => switch (g.kind) {
        NextGoalKind.sessions => 'Un paso más que lo que hiciste, sin saltos.',
        NextGoalKind.part => 'Fue la parte que menos trabajaste.',
        NextGoalKind.loggedDays => 'Con cuatro días o más se ve cómo vas de verdad.',
        NextGoalKind.keep => 'Vas parejo: la constancia es lo que más cuenta.',
      };
  String get seeWeek => 'Ver mi semana';
  String get reviewGoals => 'Revisar mis metas de comida';
  String get emptyRecap => 'Sin registros en este período';
  String get emptyRecapHint => 'Cuando registres algo, aquí aparece.';

  // --- Comparar ---
  String get compare => 'Comparar';
  String get compareHint => 'Dos semanas, meses, entrenamientos o rutas';
  String get periods => 'Períodos';
  String get first => 'Primero';
  String get second => 'Segundo';
  String get earlier => 'Anterior';
  String get later => 'Posterior';
  String get needTwo => 'Hacen falta dos sesiones para comparar';
  String get choose => 'Elegir sesión';
  String get exercisesTitle => 'Mejor serie de cada ejercicio';
  String pair(String what, String a, String b) => '$what: $a y $b';
  String metric(ProgressMetric m) => switch (m) {
        ProgressMetric.sessions => 'Sesiones',
        ProgressMetric.trainedDays => 'Días entrenados',
        ProgressMetric.minutes => 'Tiempo',
        ProgressMetric.sets => 'Series',
        ProgressMetric.volume => 'Volumen',
        ProgressMetric.km => 'Distancia',
        ProgressMetric.climb => 'Subida',
        ProgressMetric.load => 'Carga',
        ProgressMetric.loggedDays => 'Días anotados',
        ProgressMetric.kcal => 'Calorías por día',
        ProgressMetric.weight => 'Peso (tendencia)',
      };
  String get reps => 'Repeticiones';
  String get effort => 'Esfuerzo';
  String get pace => 'Ritmo';
  String get speed => 'Velocidad';

  // --- Línea de tiempo ---
  String get dayTimeline => 'Tu día';
  String get monthTimeline => 'Día por día';
  String get showMore => 'Ver más días';
  String get emptyDay => 'No registraste nada este día';
  String get weighed => 'Peso';
  String get wokeUp => 'Cómo amaneciste';
  String medal(String title) => 'Medalla: $title';
  String get seeDiary => 'Abrir el diario';

  // --- Compartir ---
  String get share => 'Compartir';
  String get shareImage => 'Compartir imagen';
  String get shareRecord => 'Compartir mi marca';
  String get story => 'Historia';
  String get square => 'Cuadrada';
  String get styleDark => 'Oscuro';
  String get stylePaper => 'Claro';
  String get styleClear => 'Transparente';
  String get stylePhoto => 'Tu foto';
  String get changePhoto => 'Cambiar foto';
  String get show => 'Qué se ve';
  String get privateHint => 'Tus calorías, tu peso y el inicio y el final de tus rutas parten ocultos.';
  String get optionDuration => 'Duración';
  String get optionVolume => 'Volumen';
  String get optionExercises => 'Ejercicios';
  String get optionMuscles => 'Músculos';
  String get optionDate => 'Fecha';
  String get optionBefore => 'Marca anterior';
  String get optionKcal => 'Calorías';
  String get optionWeight => 'Mi peso';
  String get optionEnds => 'Inicio y final';
  String get optionRoute => 'Dibujo de la ruta';
  String get notFound => 'Ya no existe lo que querías compartir';
}

class ProgressTextsEn implements ProgressTexts {
  const ProgressTextsEn();

  @override
  FormatTexts get _format => const FormatTextsEn();

  @override
  String get summary => 'Overview';
  @override
  String get emptyTitle => 'Everything in one place';
  @override
  String get emptyHint => 'Log a meal, a workout or your weight, and this screen brings them together.';
  @override
  String get last4 => 'Last 4 weeks';
  @override
  String get vsPrevious4 => 'Change from the previous 4 weeks';
  @override
  String sessions(int n) => n == 1 ? '1 session' : '$n sessions';
  @override
  String sets(int n) => n == 1 ? '1 set' : '$n sets';
  @override
  String outings(int n) => n == 1 ? '1 outing' : '$n outings';
  @override
  String daysLogged(int n) => n == 1 ? '1 day logged' : '$n days logged';
  @override
  String perDay(String kcal) => '$kcal kcal per day';
  @override
  String get noData => 'Nothing logged';
  @override
  String get noChange => 'Same as before';
  @override
  String get noBefore => 'No earlier data';
  @override
  String change(int pct) => '${pct > 0 ? '+' : '−'}${pct.abs()}%';
  @override
  String get weightTrend => 'Weight trend';
  @override
  String get hiddenWeight => 'Weight hidden';
  @override
  String get weeklyLoad => 'Load per week';
  @override
  String get byWeek => 'per week';
  @override
  String weekBars(String what, String values) => '$what, per week: $values';
  @override
  String get food => 'Food';

  @override
  String get relations => 'How it all moves together';
  @override
  String get relationsHint => 'Your last full weeks, one below the other.';
  @override
  String relationsLater(int weeks) => 'With $weeks weeks of logs you can see whether your food and weight follow your training.';
  @override
  String get kcalPerDay => 'Calories per day';
  @override
  String relation(Relation r) => switch (r.kind) {
        RelationKind.loadFood => r.positive ? 'In the weeks you trained more, you ate more.' : 'In the weeks you trained more, you ate less: that can make recovery harder.',
        RelationKind.foodWeight => r.positive ? 'In the weeks you ate more, your weight went up more.' : 'In the weeks you ate more, your weight went up less. Some meals may be missing.',
      };
  @override
  String get noRelation => "There's no clear link yet between what you train, what you eat and your weight.";
  @override
  String get relationNote => "It's a coincidence in your data, not a cause. It only shows when chance is an unlikely explanation.";

  @override
  String get recaps => 'Your recaps';
  @override
  String get allRecaps => 'All';
  @override
  String get moreMonths => 'Show earlier months';
  @override
  String get fresh => 'New';
  @override
  String get soFar => 'so far';
  @override
  String get recapReady => 'See how it went';
  @override
  String kind(PeriodKind k) => switch (k) { PeriodKind.week => 'Weeks', PeriodKind.month => 'Months', PeriodKind.year => 'Years' };
  @override
  String kindOne(PeriodKind k) => switch (k) { PeriodKind.week => 'Week', PeriodKind.month => 'Month', PeriodKind.year => 'Year' };
  @override
  String yours(Period p) => switch (p.kind) {
        PeriodKind.week => 'Your week',
        PeriodKind.month => 'Your ${_format.months[fromDateKey(p.from).month - 1]}',
        PeriodKind.year => 'Your ${p.from.substring(0, 4)}',
      };
  @override
  String periodName(Period p) => switch (p.kind) {
        PeriodKind.week => _week(p),
        PeriodKind.month => _format.monthYear(fromDateKey(p.from)),
        PeriodKind.year => p.from.substring(0, 4),
      };
  @override
  String _week(Period p) => '${_format.shortDate(fromDateKey(p.from))} – ${_format.shortDate(fromDateKey(p.to))}';

  @override
  String card(int n, int total) => 'Card $n of $total';
  @override
  String get nextCard => 'Next';
  @override
  String get done => 'Done';
  @override
  String get trained => 'You trained';
  @override
  String trainedDays(int n) => n == 1 ? 'on 1 day' : 'on $n days';
  @override
  String get muscles => 'What you worked the most';
  @override
  String get records => 'Records you beat';
  @override
  String get record => 'New record';
  @override
  String before(String mark) => 'Before: $mark';
  @override
  String get longestOuting => 'Your longest outing';
  @override
  String get routes => 'Your routes';
  @override
  String get cardioTitle => 'Your cardio';
  @override
  String get climb => 'of climb';
  @override
  String get foodTitle => 'Your food';
  @override
  String loggedOf(int total) => total == 1 ? 'day logged' : 'of $total days logged';
  @override
  String get averageKcal => 'Average of the logged days';
  @override
  String get bodyTitle => 'Your weight';
  @override
  String get bodyUp => 'The trend went up';
  @override
  String get bodyDown => 'The trend went down';
  @override
  String get bodySame => 'The trend stayed the same';
  @override
  String get medals => 'Medals you earned';
  @override
  String more(int n) => 'and $n more';
  @override
  String get constancy => 'Your consistency';
  @override
  String activeWeeks(int n) => n == 1 ? '1 week with two sessions or more' : '$n weeks with two sessions or more';
  @override
  String get versus => 'Compared with before';
  @override
  String versusWith(String period) => 'Against $period';
  @override
  String get versusPartial => 'Against the same days of the previous period';
  @override
  String get nextTitle => "What's next";
  @override
  String goal(NextGoal g, String part) => switch (g.kind) {
        NextGoalKind.sessions => g.target == 1 ? 'One session a week' : '${g.target} sessions a week',
        NextGoalKind.part => '${g.target} sets of $part a week',
        NextGoalKind.loggedDays => 'Log your food ${g.target} days a week',
        NextGoalKind.keep => 'Keep it up: ${g.target} sessions a week',
      };
  @override
  String goalWhy(NextGoal g) => switch (g.kind) {
        NextGoalKind.sessions => 'One step more than what you did, no big jumps.',
        NextGoalKind.part => 'It was the part you worked the least.',
        NextGoalKind.loggedDays => 'With four days or more you can see how you are really doing.',
        NextGoalKind.keep => "You're steady: consistency is what counts most.",
      };
  @override
  String get seeWeek => 'See my week';
  @override
  String get reviewGoals => 'Review my food targets';
  @override
  String get emptyRecap => 'Nothing logged in this period';
  @override
  String get emptyRecapHint => 'When you log something, it shows up here.';

  @override
  String get compare => 'Compare';
  @override
  String get compareHint => 'Two weeks, months, workouts or routes';
  @override
  String get periods => 'Periods';
  @override
  String get first => 'First';
  @override
  String get second => 'Second';
  @override
  String get earlier => 'Earlier';
  @override
  String get later => 'Later';
  @override
  String get needTwo => 'You need two sessions to compare';
  @override
  String get choose => 'Choose session';
  @override
  String get exercisesTitle => 'Best set of each exercise';
  @override
  String pair(String what, String a, String b) => '$what: $a and $b';
  @override
  String metric(ProgressMetric m) => switch (m) {
        ProgressMetric.sessions => 'Sessions',
        ProgressMetric.trainedDays => 'Days trained',
        ProgressMetric.minutes => 'Time',
        ProgressMetric.sets => 'Sets',
        ProgressMetric.volume => 'Volume',
        ProgressMetric.km => 'Distance',
        ProgressMetric.climb => 'Climb',
        ProgressMetric.load => 'Load',
        ProgressMetric.loggedDays => 'Days logged',
        ProgressMetric.kcal => 'Calories per day',
        ProgressMetric.weight => 'Weight (trend)',
      };
  @override
  String get reps => 'Reps';
  @override
  String get effort => 'Effort';
  @override
  String get pace => 'Pace';
  @override
  String get speed => 'Speed';

  @override
  String get dayTimeline => 'Your day';
  @override
  String get monthTimeline => 'Day by day';
  @override
  String get showMore => 'Show more days';
  @override
  String get emptyDay => 'You logged nothing on this day';
  @override
  String get weighed => 'Weight';
  @override
  String get wokeUp => 'How you woke up';
  @override
  String medal(String title) => 'Medal: $title';
  @override
  String get seeDiary => 'Open the diary';

  @override
  String get share => 'Share';
  @override
  String get shareImage => 'Share image';
  @override
  String get shareRecord => 'Share my best';
  @override
  String get story => 'Story';
  @override
  String get square => 'Square';
  @override
  String get styleDark => 'Dark';
  @override
  String get stylePaper => 'Light';
  @override
  String get styleClear => 'Transparent';
  @override
  String get stylePhoto => 'Your photo';
  @override
  String get changePhoto => 'Change photo';
  @override
  String get show => 'What shows';
  @override
  String get privateHint => 'Your calories, your weight and the start and end of your routes begin hidden.';
  @override
  String get optionDuration => 'Duration';
  @override
  String get optionVolume => 'Volume';
  @override
  String get optionExercises => 'Exercises';
  @override
  String get optionMuscles => 'Muscles';
  @override
  String get optionDate => 'Date';
  @override
  String get optionBefore => 'Previous record';
  @override
  String get optionKcal => 'Calories';
  @override
  String get optionWeight => 'My weight';
  @override
  String get optionEnds => 'Start and end';
  @override
  String get optionRoute => 'Route drawing';
  @override
  String get notFound => 'What you wanted to share no longer exists';
}
