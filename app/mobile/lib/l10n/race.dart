import '../core/common/numbers.dart';
import '../core/suggestions/race.dart';
import '../core/suggestions/reason.dart';

/// Plan hacia una carrera (R34).
class RaceTexts {
  const RaceTexts();

  static String _day(int weekday) => const ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'][weekday - 1];

  // --- Sesiones ---
  String km(double km) => '${formatNumber(km, maxFractionDigits: 1)} km';
  String event(double km) => 'Carrera de ${km.floor()} km';
  String get runWalk => 'Trote y caminata';
  String get runWalkHint => 'camina cuando toque: es parte del plan';

  // --- Inicio ---
  String get title => 'Tu carrera';
  String get prepare => 'Preparar una carrera';
  String get prepareHint => 'De 5 a 42 km, junto con tu fuerza';
  String get intro => 'Elige una distancia y una fecha. La app arma las semanas desde lo que ya corres, con tu fuerza en el mismo plan.';
  String get point1 => 'Sube a lo más 10 % por semana, con un respiro cada cuatro.';
  String get point2 => 'Separa la pierna pesada de tus salidas exigentes.';
  String get point3 => 'Se ajusta cada lunes con lo que corriste y te dice por qué.';
  String get choose => 'Elegir mi carrera';
  String get past => 'Carreras que corriste';

  // --- Elegir la meta ---
  String distance(RaceDistance d) => switch (d) { RaceDistance.k5 => '5 km', RaceDistance.k10 => '10 km', RaceDistance.half => '21 km', RaceDistance.marathon => '42 km' };
  String distanceName(RaceDistance d) => switch (d) { RaceDistance.half => 'Media maratón', RaceDistance.marathon => 'Maratón', _ => distance(d) };
  String get distanceLabel => 'Distancia';
  String get date => 'Fecha';
  String get startTime => 'Hora de salida';
  String get noTime => 'Sin hora';
  String get name => 'Nombre';
  String get nameHint => 'El de la carrera, si quieres';
  String get daysLabel => 'Días por semana para correr';
  String get youRun => 'Lo que corres hoy';
  String base(double week, double long) => 'Unos ${km(week)} por semana, y ${km(long)} en tu salida más larga del último mes.';
  String get noRuns => 'No hay salidas corriendo del último mes. Si corres y no las grabas aquí, escríbelo.';
  String get fix => 'Corregir';
  String get perWeek => 'Km por semana';
  String get longest => 'Salida más larga';
  String get fieldsHint => 'Se usa lo mayor entre esto y tus salidas grabadas.';
  String get enoughTitle => 'Alcanza el tiempo';
  String enoughText(int weeks, double week, double long) => 'Son $weeks semanas. La más alta suma ${km(week)}, con una salida de ${km(long)}.';
  String onlyStartText(int weeks) => 'En $weeks semanas pasas de caminar a trotar 30 minutos seguidos.';
  String shortTitle(RaceDistance d) => 'Falta tiempo para preparar ${distance(d)}';
  String shortText({required bool walking, required double long, required double leastLong, required double week, required double leastWeek}) => walking
      ? 'Todavía no corres 4 km seguidos, y primero hay que llegar ahí.'
      : (long < leastLong ? 'Llegarías con una salida larga de ${km(long)}, y conviene pasar de ${km(leastLong)}.' : 'Llegarías con semanas de ${km(week)}, y conviene pasar de ${km(leastWeek)}.');
  String moveTo(String date) => 'Cambiar al $date';
  String prepareInstead(RaceDistance d) => 'Preparar ${distance(d)}';
  String get anyway => 'También puedes seguir así: el plan sube solo lo prudente.';
  String get walkNote => 'Partes alternando trote y caminata, hasta correr 30 minutos seguidos.';
  String get returningNote => 'Vienes de correr menos que hace unos meses: partes con la mitad de lo que hacías.';
  String get replacesNote => 'Estas salidas toman el lugar del cardio de tu semana. La fuerza sigue igual.';
  String moved(String session, int from, int to) => '«$session» pasa del ${_day(from)} al ${_day(to)}, para no topar con tu salida exigente.';
  String get health => 'Si tienes una lesión o una enfermedad, o hace mucho que no te mueves, consulta antes de empezar.';
  String get start => 'Empezar este plan';
  String get save => 'Guardar los cambios';
  String started(String date) => 'Listo: parte el $date';
  String get tooSoon => 'La fecha tiene que ser desde mañana.';

  // --- En marcha ---
  String weekOf(int n, int total) => 'Semana $n de $total';
  String phase(RacePhase p) => switch (p) {
        RacePhase.start => 'trote y caminata',
        RacePhase.build => 'subida',
        RacePhase.breather => 'respiro',
        RacePhase.peak => 'la más alta',
        RacePhase.taper => 'bajada',
        RacePhase.race => 'la carrera',
      };
  String get breatherWeek => 'Semana de respiro';
  String get taperWeek => 'Bajada antes de la carrera';
  String get raceWeek => 'Semana de la carrera';
  String get lightHint => 'Salidas más cortas y un tercio menos de series de fuerza.';
  String daysLeft(int n) => n == 1 ? 'día' : 'días';
  String left(int days) => switch (days) { 0 => 'Hoy es tu carrera', 1 => 'Tu carrera es mañana', _ => 'Faltan $days días para tu carrera' };
  String get thisWeek => 'Esta semana';
  String startsOn(String date) => 'Parte el $date';
  String done(double done, double asked) => '${formatNumber(done, maxFractionDigits: 1)} de ${km(asked)}';
  String longRun(double long) => 'salida larga de ${km(long)}';
  String get runMore => '¿Ya corres más que esto?';

  /// Por qué esta semana es como es, con lo que pasó en la anterior.
  String change(RaceChange c, RacePhase phase) {
    if (c.inRuns) {
      final did = 'Hiciste ${c.done.round()} de ${c.asked.round()} salidas la semana pasada';
      return c.note == RaceNote.onTrack ? '$did: pasas al bloque siguiente.' : '$did: repites el mismo bloque.';
    }
    final ran = 'La semana pasada corriste ${done(c.done, c.asked.roundToDouble())}';
    return switch (phase) {
      RacePhase.breather => '$ran. Esta es de respiro.',
      RacePhase.taper || RacePhase.race => '$ran. Ahora baja la cantidad, no el ritmo.',
      _ => switch (c.note) {
          RaceNote.onTrack => '$ran: sigue subiendo de a poco.',
          RaceNote.repeat => '$ran: esta repite el nivel en vez de subir.',
          RaceNote.back => '$ran: esta baja un poco, para retomar con calma.',
          RaceNote.afterDeload => 'Vienes de una semana suave: vuelves a tu nivel.',
          RaceNote.running => 'La semana pasada corriste ${km(c.done)} de una vez: ya no necesitas alternar con caminata.',
        },
    };
  }

  String get chart => 'Kilómetros por semana';
  String get planned => 'Planificado';
  String get ran => 'Corrido';
  String chartLabel(int weeks, double peak) => 'Kilómetros de las $weeks semanas del plan. La más alta es de ${km(peak)}.';
  String week(String date) => 'Semana del $date';
  String get finish => 'Tiempo de llegada';
  String range(String low, String high) => '$low a $high';
  String pace(String low, String high) => 'Entre $low y $high por kilómetro';
  String marks(List<String> marks) => marks.length == 1 ? 'Sale de tu marca de ${marks.first}.' : 'Sale de tus marcas de ${marks.sublist(0, marks.length - 1).join(', ')} y ${marks.last}.';
  String mark(String distance, String time) => '$distance ($time)';
  String get finishNote => 'Es una referencia, no una promesa: cuentan el calor, los cerros y el día. Si esas marcas salieron de trotes suaves, puedes ir más rápido.';
  String get finishAssumes => 'Supone que llegas con la preparación completa.';
  String get finishMissing => 'Aparecerá cuando grabes una salida de 5 km o más.';
  String get how => 'Cómo se arma';

  /// Las reglas del plan, con su fuente.
  List<Reason> get rules => const [
        Reason('Parte de lo que ya corres: el promedio de tus últimas cuatro semanas y tu salida más larga del mes.'),
        Reason('La semana sube a lo más 10 %, como en los planes de menor volumen.', source: Sources.runningPlans),
        Reason('Tu salida larga crece a lo más 10 % sobre la mayor del último mes: pasarse de eso en una sola salida se asoció con más lesiones.', source: Sources.runSpikes),
        Reason('Una de cada cuatro semanas es de respiro, con 25 % menos.', source: Sources.deload),
        Reason('Casi todo es suave. A lo más una sesión exigente por semana, y solo desde 15 km semanales.', source: Sources.easyRunning),
        Reason('Sin pierna pesada el día antes de lo exigente, ni en los cuatro días previos a la carrera.', source: Sources.concurrent),
        Reason('Antes de la carrera baja la cantidad y se mantiene el ritmo.', source: Sources.taper),
        Reason('Si cumples el 80 % de la semana, sigue subiendo. Entre 50 y 80 % repite. Con menos, baja un poco.', source: Sources.design),
      ];
  String get rulesNotice => 'Es una guía, no un entrenador ni un médico. Si algo duele, para.';
  String get edit => 'Cambiar la meta';
  String get pause => 'Detener el plan';
  String get resume => 'Retomar';
  String get leave => 'Dejar esta carrera';
  String get options => 'Opciones de la carrera';
  String get pauseConfirm => 'Deja de pedirte salidas hasta que lo retomes. Al volver se rehace desde lo que corras entonces.';
  String get pausedDone => 'Plan detenido';
  String paused(String date) => 'Detenido desde el $date';
  String get pausedText => 'Tu fuerza sigue igual. Al retomarlo, la app revisa si la fecha todavía alcanza.';
  String get leaveConfirm => '¿Dejar esta carrera? Tu semana vuelve a ser la de antes. Lo que corriste se conserva.';
  String get leaveDone => 'Tu semana volvió a ser la de antes';
  String get stalledTitle => 'Llevas dos semanas sin correr';
  String get stalledText => 'Puedes rehacer el plan desde hoy, o detenerlo mientras te recuperas.';
  String get rebuild => 'Rehacerlo';
  String get seeRace => 'Ver mi carrera';

  // --- Después ---
  String get overTitle => '¿Cómo te fue?';
  String overText(RaceDistance d) => 'No hay una salida de ${distance(d)} ese día. Si la grabaste en otro lado, anótala a mano.';
  String get addByHand => 'Anotarla';
  String get finished => '¡La terminaste!';
  String rangeWas(String range) => 'El rango estimado era de $range.';
  String get seeRun => 'Ver la salida';
  String get close => 'Cerrar esta carrera';
  String get closeHint => 'Queda en tu lista y tu semana vuelve a ser la de antes.';
  String get closed => 'Carrera cerrada';
  String get forget => 'Quitar de la lista';
  String get forgotten => 'Carrera quitada de la lista';

  // --- Comida y agua ---
  String get dayTitle => 'Comida y agua';
  String get dayHint => 'Qué comer y beber antes, durante y después';
  String forMinutes(String duration) => 'Calculado para unas $duration de carrera.';
  String get twoDays => 'Los dos días antes';
  String loadText((int, int)? grams) =>
      '${grams == null ? 'Come entre 10 y 12 g de carbohidratos por kilo al día' : 'Come entre ${grams.$1} y ${grams.$2} g de carbohidratos al día'}: arroz, pasta, pan, papas, fruta. Es más que lo habitual y solo por estos dos días.';
  String get dayBefore => 'El día anterior';
  String get noLoadText => 'Come como siempre, con carbohidratos en cada comida. Para esta duración no hace falta cargar.';
  String get breakfast => 'Desayuno';
  String breakfastText(int? grams, int perKg) =>
      '${grams == null ? '$perKg g de carbohidratos por kilo' : 'Unos $grams g de carbohidratos'}, con poca grasa y poca fibra: pan con mermelada, avena o plátano. Que sea algo que ya hayas comido antes de correr.';
  String get waterBefore => 'Agua antes de salir';
  String waterText((int, int)? ml) => ml == null ? 'Entre 5 y 10 ml por kilo, de a poco, en las 2 a 4 horas previas.' : 'Entre ${ml.$1} y ${ml.$2} ml, de a poco, en las 2 a 4 horas previas.';
  String get during => 'En la carrera';
  String get nothingText => 'Dura menos de 45 minutos: no hace falta comer.';
  String get sipsText => 'Bastan unos sorbos de bebida deportiva. No hace falta comer.';
  String fuelText(String dose, int every) => '$dose cada $every minutos.';
  String get fuelAt => 'Come a los minutos';
  String get drinkText => 'Agua según tu sed, entre 0,4 y 0,8 litros por hora. No te obligues a beber de más: también es peligroso.';
  String get after => 'Al llegar';
  String afterText((int, int)? grams) => '${grams == null ? 'Entre 0,25 y 0,3 g de proteína por kilo' : 'Entre ${grams.$1} y ${grams.$2} g de proteína'} en las dos horas siguientes, con carbohidratos y agua.';
  String get nothingNew => 'No estrenes nada ese día';
  String tryOn(String date) => 'Pruébalo antes en tu salida larga del $date.';
  String get tryText => 'Pruébalo antes en una salida larga. Con las zapatillas, lo mismo.';
  String get noWeight => 'Anota tu peso para ver las cantidades en gramos.';
  String get addWeight => 'Anotar mi peso';
  String hoursBefore(int minutes) => '${minutes ~/ 60} horas antes';
  String get useWhenRecording => 'Usarlo al grabar';
  String get usedWhenRecording => 'La app te avisará cuándo comer';

  // --- Razones del plan semanal ---
  String get whyOnlyRace => 'Lo creó tu carrera: trae sus salidas y los días de tu programa de fuerza, si tienes uno.';
  String get whyNoRaise => 'Tu plan de carrera ya sube los kilómetros: lo demás se mantiene.';

  // --- Fuentes ---
  String get sourceKnopp => 'Knopp et al., 2024 (92 planes de maratón)';
  String get sourceFrandsen => 'Frandsen et al., 2025 (aumentos en una sola salida)';
  String get sourceBosquet => 'Bosquet et al., 2007 (bajar la carga antes de competir)';
  String get sourceMunoz => 'Muñoz et al., 2014 (cuánto correr suave)';
  String get sourceVickers => 'Vickers y Vertosick, 2016 (predicción de tiempos)';
}

class RaceTextsEn implements RaceTexts {
  const RaceTextsEn();

  static String _day(int weekday) => const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][weekday - 1];

  // --- Sesiones ---
  @override
  String km(double km) => '${formatNumber(km, maxFractionDigits: 1)} km';
  @override
  String event(double km) => '${km.floor()} km race';
  @override
  String get runWalk => 'Run and walk';
  @override
  String get runWalkHint => 'walk when it says so: it is part of the plan';

  // --- Inicio ---
  @override
  String get title => 'Your race';
  @override
  String get prepare => 'Train for a race';
  @override
  String get prepareHint => 'From 5 to 42 km, along with your strength';
  @override
  String get intro => 'Pick a distance and a date. The app builds the weeks from what you already run, with your strength in the same plan.';
  @override
  String get point1 => 'It goes up at most 10% a week, with an easier one every four.';
  @override
  String get point2 => 'It keeps heavy legs away from your hard runs.';
  @override
  String get point3 => 'It adjusts every Monday to what you ran, and tells you why.';
  @override
  String get choose => 'Choose my race';
  @override
  String get past => 'Races you ran';

  // --- Elegir la meta ---
  @override
  String distance(RaceDistance d) => switch (d) { RaceDistance.k5 => '5 km', RaceDistance.k10 => '10 km', RaceDistance.half => '21 km', RaceDistance.marathon => '42 km' };
  @override
  String distanceName(RaceDistance d) => switch (d) { RaceDistance.half => 'Half marathon', RaceDistance.marathon => 'Marathon', _ => distance(d) };
  @override
  String get distanceLabel => 'Distance';
  @override
  String get date => 'Date';
  @override
  String get startTime => 'Start time';
  @override
  String get noTime => 'Not set';
  @override
  String get name => 'Name';
  @override
  String get nameHint => "The race's name, if you like";
  @override
  String get daysLabel => 'Days a week to run';
  @override
  String get youRun => 'What you run today';
  @override
  String base(double week, double long) => 'About ${km(week)} a week, and ${km(long)} on your longest run of the last month.';
  @override
  String get noRuns => "There are no runs from the last month. If you run and don't record it here, type it in.";
  @override
  String get fix => 'Correct it';
  @override
  String get perWeek => 'Km a week';
  @override
  String get longest => 'Longest run';
  @override
  String get fieldsHint => 'The app uses the higher of this and your recorded runs.';
  @override
  String get enoughTitle => 'There is enough time';
  @override
  String enoughText(int weeks, double week, double long) => "It's $weeks weeks. The highest adds up to ${km(week)}, with a run of ${km(long)}.";
  @override
  String onlyStartText(int weeks) => 'In $weeks weeks you go from walking to jogging 30 minutes in a row.';
  @override
  String shortTitle(RaceDistance d) => 'Not enough time to train for ${distance(d)}';
  @override
  String shortText({required bool walking, required double long, required double leastLong, required double week, required double leastWeek}) => walking
      ? "You don't run 4 km in a row yet, and that comes first."
      : (long < leastLong ? "You'd get there with a long run of ${km(long)}, and it's best to go past ${km(leastLong)}." : "You'd get there with weeks of ${km(week)}, and it's best to go past ${km(leastWeek)}.");
  @override
  String moveTo(String date) => 'Move it to $date';
  @override
  String prepareInstead(RaceDistance d) => 'Train for ${distance(d)}';
  @override
  String get anyway => 'You can also go on: the plan only goes up as much as is sensible.';
  @override
  String get walkNote => 'You start by alternating jogging and walking, until you can run 30 minutes in a row.';
  @override
  String get returningNote => 'You have been running less than a few months ago: you start with half of what you did.';
  @override
  String get replacesNote => 'These runs take the place of the cardio in your week. Your strength stays the same.';
  @override
  String moved(String session, int from, int to) => '“$session” moves from ${_day(from)} to ${_day(to)}, so it does not clash with your hard run.';
  @override
  String get health => "If you have an injury or an illness, or you haven't been active for a long time, ask a doctor before you start.";
  @override
  String get start => 'Start this plan';
  @override
  String get save => 'Save changes';
  @override
  String started(String date) => 'Done: it starts on $date';
  @override
  String get tooSoon => 'The date must be tomorrow or later.';

  // --- En marcha ---
  @override
  String weekOf(int n, int total) => 'Week $n of $total';
  @override
  String phase(RacePhase p) => switch (p) {
        RacePhase.start => 'run and walk',
        RacePhase.build => 'build-up',
        RacePhase.breather => 'easier week',
        RacePhase.peak => 'the highest',
        RacePhase.taper => 'taper',
        RacePhase.race => 'the race',
      };
  @override
  String get breatherWeek => 'Easier week';
  @override
  String get taperWeek => 'Taper before the race';
  @override
  String get raceWeek => 'Race week';
  @override
  String get lightHint => 'Shorter runs and a third fewer strength sets.';
  @override
  String daysLeft(int n) => n == 1 ? 'day' : 'days';
  @override
  String left(int days) => switch (days) { 0 => 'Your race is today', 1 => 'Your race is tomorrow', _ => '$days days to your race' };
  @override
  String get thisWeek => 'This week';
  @override
  String startsOn(String date) => 'Starts on $date';
  @override
  String done(double done, double asked) => '${formatNumber(done, maxFractionDigits: 1)} of ${km(asked)}';
  @override
  String longRun(double long) => 'long run of ${km(long)}';
  @override
  String get runMore => 'Do you already run more than this?';

  @override
  String change(RaceChange c, RacePhase phase) {
    if (c.inRuns) {
      final did = 'You did ${c.done.round()} of ${c.asked.round()} runs last week';
      return c.note == RaceNote.onTrack ? '$did: you move on to the next block.' : '$did: you repeat the same block.';
    }
    final ran = 'Last week you ran ${done(c.done, c.asked.roundToDouble())}';
    return switch (phase) {
      RacePhase.breather => '$ran. This one is easier.',
      RacePhase.taper || RacePhase.race => '$ran. Now you run less, at the same effort.',
      _ => switch (c.note) {
          RaceNote.onTrack => '$ran: it keeps going up little by little.',
          RaceNote.repeat => '$ran: this one repeats the level instead of going up.',
          RaceNote.back => '$ran: this one goes down a little, to pick it up calmly.',
          RaceNote.afterDeload => 'You come from an easy week: you go back to your level.',
          RaceNote.running => 'Last week you ran ${km(c.done)} in one go: you no longer need the walking breaks.',
        },
    };
  }

  @override
  String get chart => 'Kilometres per week';
  @override
  String get planned => 'Planned';
  @override
  String get ran => 'Run';
  @override
  String chartLabel(int weeks, double peak) => 'Kilometres of the $weeks weeks of the plan. The highest is ${km(peak)}.';
  @override
  String week(String date) => 'Week of $date';
  @override
  String get finish => 'Finish time';
  @override
  String range(String low, String high) => '$low to $high';
  @override
  String pace(String low, String high) => 'Between $low and $high per kilometre';
  @override
  String marks(List<String> marks) => marks.length == 1 ? 'From your best ${marks.first}.' : 'From your bests over ${marks.sublist(0, marks.length - 1).join(', ')} and ${marks.last}.';
  @override
  String mark(String distance, String time) => '$distance ($time)';
  @override
  String get finishNote => "It's a reference, not a promise: heat, hills and the day all count. If those bests came from easy runs, you can go faster.";
  @override
  String get finishAssumes => 'It assumes you get there fully prepared.';
  @override
  String get finishMissing => 'It will show up once you record a run of 5 km or more.';
  @override
  String get how => "How it's built";

  @override
  List<Reason> get rules => const [
        Reason('It starts from what you already run: the average of your last four weeks and your longest run of the month.'),
        Reason('The week goes up at most 10%, as in lower-volume plans.', source: Sources.runningPlans),
        Reason('Your long run grows at most 10% over the longest of the last month: going past that in a single run was linked to more injuries.', source: Sources.runSpikes),
        Reason('One in every four weeks is easier, with 25% less.', source: Sources.deload),
        Reason('Almost everything is easy. At most one hard session a week, and only from 15 km a week.', source: Sources.easyRunning),
        Reason('No heavy legs the day before a hard run, nor in the four days before the race.', source: Sources.concurrent),
        Reason('Before the race you run less and keep the effort.', source: Sources.taper),
        Reason('If you do 80% of the week, it keeps going up. Between 50 and 80%, it repeats. With less, it goes down a little.', source: Sources.design),
      ];
  @override
  String get rulesNotice => "It's a guide, not a coach or a doctor. If something hurts, stop.";
  @override
  String get edit => 'Change the goal';
  @override
  String get pause => 'Pause the plan';
  @override
  String get resume => 'Resume';
  @override
  String get leave => 'Leave this race';
  @override
  String get options => 'Race options';
  @override
  String get pauseConfirm => "It stops asking for runs until you resume it. When you're back, it's rebuilt from what you run then.";
  @override
  String get pausedDone => 'Plan paused';
  @override
  String paused(String date) => 'Paused since $date';
  @override
  String get pausedText => 'Your strength stays the same. When you resume, the app checks whether there is still enough time.';
  @override
  String get leaveConfirm => 'Leave this race? Your week goes back to what it was. What you ran is kept.';
  @override
  String get leaveDone => 'Your week is back to what it was';
  @override
  String get stalledTitle => 'Two weeks without running';
  @override
  String get stalledText => 'You can rebuild the plan from today, or pause it while you recover.';
  @override
  String get rebuild => 'Rebuild it';
  @override
  String get seeRace => 'See my race';

  // --- Después ---
  @override
  String get overTitle => 'How did it go?';
  @override
  String overText(RaceDistance d) => 'There is no run of ${distance(d)} that day. If you recorded it elsewhere, add it by hand.';
  @override
  String get addByHand => 'Add it';
  @override
  String get finished => 'You finished it!';
  @override
  String rangeWas(String range) => 'The estimated range was $range.';
  @override
  String get seeRun => 'See the run';
  @override
  String get close => 'Close this race';
  @override
  String get closeHint => 'It stays on your list and your week goes back to what it was.';
  @override
  String get closed => 'Race closed';
  @override
  String get forget => 'Remove from the list';
  @override
  String get forgotten => 'Race removed from the list';

  // --- Comida y agua ---
  @override
  String get dayTitle => 'Food and water';
  @override
  String get dayHint => 'What to eat and drink before, during and after';
  @override
  String forMinutes(String duration) => 'Worked out for a race of about $duration.';
  @override
  String get twoDays => 'The two days before';
  @override
  String loadText((int, int)? grams) =>
      '${grams == null ? 'Eat 10 to 12 g of carbs per kilo a day' : 'Eat ${grams.$1} to ${grams.$2} g of carbs a day'}: rice, pasta, bread, potatoes, fruit. It is more than usual, and only for these two days.';
  @override
  String get dayBefore => 'The day before';
  @override
  String get noLoadText => 'Eat as usual, with carbs in every meal. For this duration there is no need to load up.';
  @override
  String get breakfast => 'Breakfast';
  @override
  String breakfastText(int? grams, int perKg) =>
      '${grams == null ? '$perKg g of carbs per kilo' : 'About $grams g of carbs'}, with little fat and fibre: bread and jam, oats or a banana. Make it something you have eaten before running.';
  @override
  String get waterBefore => 'Water before the start';
  @override
  String waterText((int, int)? ml) => ml == null ? '5 to 10 ml per kilo, little by little, in the 2 to 4 hours before.' : '${ml.$1} to ${ml.$2} ml, little by little, in the 2 to 4 hours before.';
  @override
  String get during => 'During the race';
  @override
  String get nothingText => 'It takes under 45 minutes: there is no need to eat.';
  @override
  String get sipsText => 'A few sips of a sports drink are enough. There is no need to eat.';
  @override
  String fuelText(String dose, int every) => '$dose every $every minutes.';
  @override
  String get fuelAt => 'Eat at minutes';
  @override
  String get drinkText => "Water to thirst, between 0.4 and 0.8 litres an hour. Don't force yourself to drink more: that is dangerous too.";
  @override
  String get after => 'When you finish';
  @override
  String afterText((int, int)? grams) => '${grams == null ? '0.25 to 0.3 g of protein per kilo' : '${grams.$1} to ${grams.$2} g of protein'} within the next two hours, with carbs and water.';
  @override
  String get nothingNew => 'Try nothing new that day';
  @override
  String tryOn(String date) => 'Test it first on your long run of $date.';
  @override
  String get tryText => 'Test it first on a long run. The same goes for your shoes.';
  @override
  String get noWeight => 'Log your weight to see the amounts in grams.';
  @override
  String get addWeight => 'Log my weight';
  @override
  String hoursBefore(int minutes) => '${minutes ~/ 60} hours before';
  @override
  String get useWhenRecording => 'Use it when recording';
  @override
  String get usedWhenRecording => 'The app will tell you when to eat';

  // --- Razones del plan semanal ---
  @override
  String get whyOnlyRace => 'Your race created it: it brings its runs and the days of your strength program, if you have one.';
  @override
  String get whyNoRaise => 'Your race plan already raises the kilometres: everything else stays.';

  // --- Fuentes ---
  @override
  String get sourceKnopp => 'Knopp et al., 2024 (92 marathon plans)';
  @override
  String get sourceFrandsen => 'Frandsen et al., 2025 (spikes in a single run)';
  @override
  String get sourceBosquet => 'Bosquet et al., 2007 (tapering before a race)';
  @override
  String get sourceMunoz => 'Muñoz et al., 2014 (how much easy running)';
  @override
  String get sourceVickers => 'Vickers and Vertosick, 2016 (race time prediction)';
}
