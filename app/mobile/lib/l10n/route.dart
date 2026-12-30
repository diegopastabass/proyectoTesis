/// Metas, intervalos, voz, vueltas, marcas, tendencias, fotos y equipo del cardio, y las
/// sesiones anotadas a mano.
library;

import '../core/cardio/activity.dart';
import '../core/cardio/coach.dart' show paceTolerance;
import '../core/cardio/route_plan.dart';
import '../core/cardio/trends.dart';
import '../core/common/numbers.dart';

/// "5:30".
String _clock(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

class RouteTexts {
  const RouteTexts();

  // --- Metas e intervalos ---
  String get goal => 'Meta';
  String get noGoal => 'Sin meta';
  String get goalTitle => 'Meta de la salida';
  String goalKind(GoalKind k) => switch (k) {
        GoalKind.distance => 'Distancia',
        GoalKind.time => 'Tiempo',
        GoalKind.pace => 'Ritmo',
        GoalKind.intervals => 'Intervalos',
      };
  String goalHint(GoalKind k) => switch (k) {
        GoalKind.distance => 'Te avisamos al llegar. La grabación sigue hasta que la termines.',
        GoalKind.time => 'Cuenta el tiempo de la salida, sin las pausas.',
        GoalKind.pace => 'Mientras corres verás si vas más rápido o más lento que este ritmo.',
        GoalKind.intervals => 'La app cambia de paso sola, vibra y, con la voz activada, lo dice.',
      };
  String minutes(int m) => m < 60 ? '$m min' : (m % 60 == 0 ? '${m ~/ 60} h' : '${m ~/ 60} h ${m % 60} min');
  String meters(num m) => m >= 1000 ? '${formatNumber(m / 1000, maxFractionDigits: 2)} km' : '${formatNumber(m, maxFractionDigits: 0)} m';
  String seconds(int s) => s < 120 && s % 60 != 0 ? '$s s' : (s % 60 == 0 ? minutes(s ~/ 60) : '${_clock(s)} min');
  String target(StepTarget t) => t.meters != null ? meters(t.meters!) : seconds(t.seconds!);
  String planSummary(RoutePlan p, Discipline d) => switch (p.kind) {
        GoalKind.distance => meters(p.meters!),
        GoalKind.time => minutes(p.seconds! ~/ 60),
        GoalKind.pace => d == Discipline.cycling ? speed(3600 / p.paceS!) : '${_clock(p.paceS!.round())} /km',
        GoalKind.intervals => '${p.reps} × ${target(p.work!)}',
      };
  String planDetail(RoutePlan p, Discipline d) => [
        if (p.warmup case final t?) 'calentar ${target(t)}',
        planSummary(p, d),
        if (p.rest case final t?) 'descanso ${target(t)}',
        if (p.cooldown case final t?) 'calma ${target(t)}',
      ].join(' · ');
  String speed(double kmh) => '${formatNumber(kmh, maxFractionDigits: 1)} km/h';
  String get goalSpeed => 'Velocidad';
  String get lastUsed => 'La última que usaste';
  String get other => 'Otro…';
  String get reps => 'Repeticiones';
  String get work => 'Esfuerzo';
  String get rest => 'Descanso';
  String get warmup => 'Calentar';
  String get cooldown => 'Vuelta a la calma';
  String get none => 'Nada';
  String get customize => 'Ajustar a mi gusto';
  String get useGoal => 'Usar esta meta';
  String get removeGoal => 'Quitar la meta';
  String get enterDistance => 'Escribe una distancia.';
  String get enterTime => 'Escribe los minutos.';
  String get enterPace => 'Escribe un ritmo entre 2:00 y 20:00.';
  String get enterSpeed => 'Escribe una velocidad entre 5 y 80 km/h.';
  String get hoursLabel => 'Horas';
  String get minutesLabel => 'Minutos';
  String get secondsLabel => 'Segundos';
  String get metersLabel => 'Metros';
  String get byTime => 'Por tiempo';
  String get byDistance => 'Por distancia';
  String lapName(LapKind k) => switch (k) {
        LapKind.manual => 'Vuelta',
        LapKind.distance => 'Tramo',
        LapKind.warmup => 'Calentamiento',
        LapKind.work => 'Esfuerzo',
        LapKind.rest => 'Descanso',
        LapKind.cooldown => 'Vuelta a la calma',
      };
  String stepOf(PlanStep s, int reps) => s.kind == LapKind.work ? '${lapName(s.kind)} ${s.rep} de $reps' : lapName(s.kind);
  String left(String amount) => 'Falta $amount';
  String then(String step) => 'Después: $step';
  String get lastStep => 'Es el último paso';
  String get nextStep => 'Siguiente';
  String get nextStepHint => 'Pasar al siguiente paso';
  String get goalDone => '¡Meta cumplida!';
  String get intervalsDone => 'Terminaste los intervalos';
  String goalPace(String pace) => 'Meta: $pace';
  String paceGap(double gap, {bool speed = false}) {
    if (gap.abs() <= paceTolerance(speed: speed)) return speed ? 'Vas a la velocidad de tu meta' : 'Vas al ritmo de tu meta';
    final by = speed ? this.speed(gap.abs()) : '${gap.abs().round()} s por km';
    return gap > 0 ? 'Vas $by más lento' : 'Vas $by más rápido';
  }
  String get paceSoon => 'Lo sabrás después de 200 m';

  // --- Lo que dice la voz ---
  String _n(num v, String one, String many) => '${formatNumber(v, maxFractionDigits: 1)} ${v == 1 ? one : many}';
  String spokenMeters(double m) => m < 950 ? _n((m / 10).round() * 10, 'metro', 'metros') : _n(round1(m / 1000), 'kilómetro', 'kilómetros');
  String spokenTime(int s) {
    final h = s ~/ 3600, m = s % 3600 ~/ 60, sec = s % 60;
    return [
      if (h > 0) _n(h, 'hora', 'horas'),
      if (m > 0) _n(m, 'minuto', 'minutos'),
      if (h == 0 && (sec > 0 || m == 0)) _n(sec, 'segundo', 'segundos'),
    ].join(' ');
  }

  String spokenTarget(StepTarget t) => t.meters != null ? spokenMeters(t.meters!.toDouble()) : spokenTime(t.seconds!);
  String sayStep(PlanStep s, int reps) => '${stepOf(s, reps)}: ${spokenTarget(s.target)}.';
  String get sayPlanDone => 'Terminaste los intervalos.';
  String sayGoalDone(RoutePlan p) => 'Meta cumplida: ${p.meters != null ? spokenMeters(p.meters!.toDouble()) : spokenTime(p.seconds!)}.';
  String sayDistance(double m) => '${spokenMeters(m)}.';
  String sayTime(int s) => 'Tiempo, ${spokenTime(s)}.';
  String saySpeed(double kmh) => 'Velocidad media, ${_n(kmh, 'kilómetro', 'kilómetros')} por hora.';
  String sayLastKm(int s) => 'Último kilómetro, ${spokenTime(s)}.';
  String sayPace(int s) => 'Ritmo medio, ${spokenTime(s)} por kilómetro.';
  String sayClimb(int m) => 'Subida acumulada, ${_n(m, 'metro', 'metros')}.';
  String sayLeft({double? meters, int? seconds}) => 'Te quedan ${meters != null ? spokenMeters(meters) : spokenTime(seconds!)}.';
  String sayPaceGap(double gap, {bool speed = false}) => '${paceGap(gap, speed: speed).replaceAll(' s por km', ' segundos por kilómetro').replaceAll('km/h', 'kilómetros por hora')}.';
  String sayLap(int n, Lap lap) => 'Vuelta $n: ${spokenTime(lap.seconds)}${lap.distanceM >= 50 ? ', ${spokenMeters(lap.distanceM)}' : ''}.';
  String get sayPaused => 'En pausa.';
  String get sayResumed => 'Seguimos.';
  String get voice => 'Voz';
  String get voiceTitle => 'Avisos por voz';
  String get voiceOff => 'Apagada';
  String get voiceOnly => 'Solo pasos y meta';
  String every(String amount) => 'Cada $amount';
  String get voiceSwitch => 'Hablar durante la salida';
  String get voiceHint => 'Dice la distancia, el tiempo y el ritmo. Tu música baja mientras habla y vuelve sola.';
  String get voiceByDistance => 'Por distancia';
  String get voiceByTime => 'Por tiempo';
  String get never => 'No';
  String get tryVoice => 'Escuchar un ejemplo';
  String get autoPause => 'Pausa sola';
  String get autoPauseOn => 'Al detenerte';
  String get autoPauseOff => 'No';
  String autoPauseChanged(bool on) => on ? 'Si te detienes, la grabación se pausa y sigue sola' : 'La grabación solo se pausa si tú la pausas';
  String get eating => 'Comer';
  String get eatingOff => 'Sin avisos';
  String get noFuelNotices => 'No avisarme de comer';

  // --- Durante la grabación ---
  String get autoPaused => 'EN PAUSA · SIGUE SOLA AL MOVERTE';
  String get lap => 'Vuelta';
  String get markLap => 'Marcar una vuelta';
  String lapDone(int n, String time, String distance) => 'Vuelta $n: $time · $distance';
  String get lock => 'Bloquear los toques';
  String get lockShort => 'Bloquear';
  String get locked => 'Pantalla bloqueada';
  String get holdToUnlock => 'Mantén apretado para desbloquear';
  String get takePhoto => 'Sacar una foto';
  String get photoSaved => 'Foto guardada en la ruta';
  String get noCamera => 'No se pudo abrir la cámara.';

  // --- Detalle ---
  String get colorBy => 'Color de la ruta';
  String get plain => 'Ruta';
  String get byPace => 'Ritmo';
  String get bySpeed => 'Velocidad';
  String get byAltitude => 'Altura';
  String get evenRoute => 'Fue tan pareja que no hay diferencias que mostrar.';
  String get bestTimes => 'Mejores tiempos de esta salida';
  String get newBest => 'Tu mejor marca';
  String newBests(int n) => n == 1 ? 'Nueva mejor marca' : '$n mejores marcas nuevas';
  String before(String time) => 'antes $time';
  String effort(int meters) => switch (meters) { 21097 => 'Media maratón', 42195 => 'Maratón', _ => this.meters(meters) };
  String get bestEfforts => 'Mejores tiempos';
  String get laps => 'Vueltas';
  String splitsEvery(String d) => 'Parciales cada $d';
  String get fastest => 'el más rápido';
  String get slowest => 'el más lento';
  String get photos => 'Fotos de la ruta';
  String get addPhoto => 'Agregar';
  String get fromCamera => 'Sacar una foto';
  String get fromGallery => 'Elegir de la galería';
  String get photosPrivate => 'Quedan solo en este teléfono.';
  String get whereOnRoute => '¿En qué parte de la ruta fue?';
  String photoAt(String km) => 'Foto a los $km';
  String get placeHere => 'Dejarla aquí';
  String get deletePhotoAsk => '¿Borrar esta foto? No se puede recuperar.';
  String get photoDeleted => 'Foto borrada';

  // --- A mano ---
  String get byHand => 'Anotar sin GPS';
  String get byHandHint => 'Trotadora, bicicleta fija, elíptica, natación, un partido… cuenta igual para tu carga, tu racha y tu meta del día.';
  String get editByHand => 'Editar la sesión';
  String get sportLabel => 'Deporte';
  String get otherSport => 'Otro';
  String get when => 'Cuándo';
  String get startTime => 'Hora de inicio';
  String get distanceOptional => 'Distancia, km (opcional)';
  String get climbOptional => 'Desnivel, m (opcional)';
  String get titleOptional => 'Título (opcional)';
  String get notesOptional => 'Notas (opcional)';
  String get inTheFuture => 'Esa hora aún no llega: elige una que ya pasó.';
  String tooFast(String speed) => 'Con esos datos irías a $speed. Revisa la distancia o los minutos.';
  String manualSaved(int load) => 'Sesión guardada: suma $load a tu carga';
  String get manual => 'Anotada a mano';
  String loadPreview(int load) => 'Carga: $load';
  String goalBonus(int kcal) => 'Tu meta de ese día sube $kcal kcal.';

  // --- Tendencias ---
  String get trend => 'Tendencia';
  String get weeks => 'Semanas';
  String get months => 'Meses';
  String get allSports => 'Todo';
  String get others => 'Otros';
  String trendMetric(TrendMetric m) => switch (m) { TrendMetric.distance => 'Distancia', TrendMetric.time => 'Tiempo', TrendMetric.climb => 'Desnivel' };
  String weekOf(String day) => 'Semana del $day';
  String get thisWeek => 'Esta semana';
  String sessions(int n) => n == 1 ? '1 actividad' : '$n actividades';
  String trendChange(int percent) => percent.abs() < 5
      ? 'Tus últimas 4 semanas completas van parejas con las 4 anteriores.'
      : (percent > 0 ? 'En tus últimas 4 semanas completas hiciste $percent % más que en las 4 anteriores.' : 'En tus últimas 4 semanas completas hiciste ${-percent} % menos que en las 4 anteriores.');
  String get noneOfThis => 'Nada de esta disciplina en este tiempo.';
  String get bestMarks => 'Mejores marcas';

  // --- Equipo ---
  String get gear => 'Zapatillas y bicicletas';
  String get gearShort => 'Equipo';
  String get gearHint => 'Anota lo que usas y la app suma los kilómetros de cada salida.';
  String get gearEmpty => 'Aún no agregas equipo';
  String get addGear => 'Agregar';
  String gearKind(Discipline d) => switch (d) { Discipline.cycling => 'Bicicleta', Discipline.trekking => 'Zapatos de cerro', _ => 'Zapatillas' };
  String get gearName => 'Nombre';
  String get gearNameHint => 'Las azules, la de ruta…';
  String get startKm => 'Kilómetros que ya tiene';
  String get limitKm => 'Avisar desde (km)';
  String get limitHint => 'Déjalo vacío para no recibir avisos. Cuánto duran depende del modelo, de tu peso y del terreno.';
  String gearKm(String km, String? limit) => limit == null ? '$km km' : '$km de $limit km';
  String gearWorn(String limit) => 'Ya pasó los $limit km que pusiste. Mira si la suela o la amortiguación siguen bien.';
  String gearWornToast(String name) => '$name ya pasó los kilómetros que pusiste';
  String get usual => 'La de siempre';
  String get makeUsual => 'Usar siempre';
  String get retire => 'Dejar de usar';
  String get useAgain => 'Volver a usar';
  String get retired => 'Ya no se usan';
  String deleteGearAsk(String name) => '¿Borrar «$name»? Las salidas quedan, pero sin este equipo.';
  String get gearDeleted => 'Equipo borrado';
  String get noGear => 'Ninguna';
  String get whichGear => '¿Con qué saliste?';
  String get enterName => 'Escribe un nombre.';
}

class RouteTextsEn implements RouteTexts {
  const RouteTextsEn();

  @override
  String get goal => 'Goal';
  @override
  String get noGoal => 'No goal';
  @override
  String get goalTitle => 'Goal for this outing';
  @override
  String goalKind(GoalKind k) => switch (k) {
        GoalKind.distance => 'Distance',
        GoalKind.time => 'Time',
        GoalKind.pace => 'Pace',
        GoalKind.intervals => 'Intervals',
      };
  @override
  String goalHint(GoalKind k) => switch (k) {
        GoalKind.distance => 'We let you know when you get there. Recording goes on until you finish it.',
        GoalKind.time => 'Counts the time of the outing, without pauses.',
        GoalKind.pace => "While you run you'll see if you're faster or slower than this pace.",
        GoalKind.intervals => 'The app moves on to each step by itself, vibrates and, with the voice on, says it.',
      };
  @override
  String minutes(int m) => m < 60 ? '$m min' : (m % 60 == 0 ? '${m ~/ 60} h' : '${m ~/ 60} h ${m % 60} min');
  @override
  String meters(num m) => m >= 1000 ? '${formatNumber(m / 1000, maxFractionDigits: 2)} km' : '${formatNumber(m, maxFractionDigits: 0)} m';
  @override
  String seconds(int s) => s < 120 && s % 60 != 0 ? '$s s' : (s % 60 == 0 ? minutes(s ~/ 60) : '${_clock(s)} min');
  @override
  String target(StepTarget t) => t.meters != null ? meters(t.meters!) : seconds(t.seconds!);
  @override
  String planSummary(RoutePlan p, Discipline d) => switch (p.kind) {
        GoalKind.distance => meters(p.meters!),
        GoalKind.time => minutes(p.seconds! ~/ 60),
        GoalKind.pace => d == Discipline.cycling ? speed(3600 / p.paceS!) : '${_clock(p.paceS!.round())} /km',
        GoalKind.intervals => '${p.reps} × ${target(p.work!)}',
      };
  @override
  String planDetail(RoutePlan p, Discipline d) => [
        if (p.warmup case final t?) 'warm up ${target(t)}',
        planSummary(p, d),
        if (p.rest case final t?) 'rest ${target(t)}',
        if (p.cooldown case final t?) 'cool down ${target(t)}',
      ].join(' · ');
  @override
  String speed(double kmh) => '${formatNumber(kmh, maxFractionDigits: 1)} km/h';
  @override
  String get goalSpeed => 'Speed';
  @override
  String get lastUsed => 'The last one you used';
  @override
  String get other => 'Other…';
  @override
  String get reps => 'Repetitions';
  @override
  String get work => 'Effort';
  @override
  String get rest => 'Rest';
  @override
  String get warmup => 'Warm up';
  @override
  String get cooldown => 'Cool down';
  @override
  String get none => 'None';
  @override
  String get customize => 'Adjust it my way';
  @override
  String get useGoal => 'Use this goal';
  @override
  String get removeGoal => 'Remove the goal';
  @override
  String get enterDistance => 'Enter a distance.';
  @override
  String get enterTime => 'Enter the minutes.';
  @override
  String get enterPace => 'Enter a pace between 2:00 and 20:00.';
  @override
  String get enterSpeed => 'Enter a speed between 5 and 80 km/h.';
  @override
  String get hoursLabel => 'Hours';
  @override
  String get minutesLabel => 'Minutes';
  @override
  String get secondsLabel => 'Seconds';
  @override
  String get metersLabel => 'Meters';
  @override
  String get byTime => 'By time';
  @override
  String get byDistance => 'By distance';
  @override
  String lapName(LapKind k) => switch (k) {
        LapKind.manual => 'Lap',
        LapKind.distance => 'Stretch',
        LapKind.warmup => 'Warm-up',
        LapKind.work => 'Effort',
        LapKind.rest => 'Rest',
        LapKind.cooldown => 'Cool-down',
      };
  @override
  String stepOf(PlanStep s, int reps) => s.kind == LapKind.work ? '${lapName(s.kind)} ${s.rep} of $reps' : lapName(s.kind);
  @override
  String left(String amount) => '$amount to go';
  @override
  String then(String step) => 'Next: $step';
  @override
  String get lastStep => 'This is the last step';
  @override
  String get nextStep => 'Next';
  @override
  String get nextStepHint => 'Skip to the next step';
  @override
  String get goalDone => 'Goal reached!';
  @override
  String get intervalsDone => 'You finished the intervals';
  @override
  String goalPace(String pace) => 'Goal: $pace';
  @override
  String paceGap(double gap, {bool speed = false}) {
    if (gap.abs() <= paceTolerance(speed: speed)) return speed ? "You're at your goal speed" : "You're on your goal pace";
    final by = speed ? this.speed(gap.abs()) : '${gap.abs().round()} s per km';
    return gap > 0 ? "You're $by slower" : "You're $by faster";
  }
  @override
  String get paceSoon => "You'll know after 200 m";

  @override
  String _n(num v, String one, String many) => '${formatNumber(v, maxFractionDigits: 1)} ${v == 1 ? one : many}';
  @override
  String spokenMeters(double m) => m < 950 ? _n((m / 10).round() * 10, 'meter', 'meters') : _n(round1(m / 1000), 'kilometer', 'kilometers');
  @override
  String spokenTime(int s) {
    final h = s ~/ 3600, m = s % 3600 ~/ 60, sec = s % 60;
    return [
      if (h > 0) _n(h, 'hour', 'hours'),
      if (m > 0) _n(m, 'minute', 'minutes'),
      if (h == 0 && (sec > 0 || m == 0)) _n(sec, 'second', 'seconds'),
    ].join(' ');
  }

  @override
  String spokenTarget(StepTarget t) => t.meters != null ? spokenMeters(t.meters!.toDouble()) : spokenTime(t.seconds!);
  @override
  String sayStep(PlanStep s, int reps) => '${stepOf(s, reps)}: ${spokenTarget(s.target)}.';
  @override
  String get sayPlanDone => 'You finished the intervals.';
  @override
  String sayGoalDone(RoutePlan p) => 'Goal reached: ${p.meters != null ? spokenMeters(p.meters!.toDouble()) : spokenTime(p.seconds!)}.';
  @override
  String sayDistance(double m) => '${spokenMeters(m)}.';
  @override
  String sayTime(int s) => 'Time, ${spokenTime(s)}.';
  @override
  String saySpeed(double kmh) => 'Average speed, ${_n(kmh, 'kilometer', 'kilometers')} per hour.';
  @override
  String sayLastKm(int s) => 'Last kilometer, ${spokenTime(s)}.';
  @override
  String sayPace(int s) => 'Average pace, ${spokenTime(s)} per kilometer.';
  @override
  String sayClimb(int m) => 'Total climb, ${_n(m, 'meter', 'meters')}.';
  @override
  String sayLeft({double? meters, int? seconds}) => '${meters != null ? spokenMeters(meters) : spokenTime(seconds!)} to go.';
  @override
  String sayPaceGap(double gap, {bool speed = false}) => '${paceGap(gap, speed: speed).replaceAll(' s per km', ' seconds per kilometer').replaceAll('km/h', 'kilometers per hour')}.';
  @override
  String sayLap(int n, Lap lap) => 'Lap $n: ${spokenTime(lap.seconds)}${lap.distanceM >= 50 ? ', ${spokenMeters(lap.distanceM)}' : ''}.';
  @override
  String get sayPaused => 'Paused.';
  @override
  String get sayResumed => 'Resumed.';
  @override
  String get voice => 'Voice';
  @override
  String get voiceTitle => 'Voice cues';
  @override
  String get voiceOff => 'Off';
  @override
  String get voiceOnly => 'Steps and goal only';
  @override
  String every(String amount) => 'Every $amount';
  @override
  String get voiceSwitch => 'Speak during the outing';
  @override
  String get voiceHint => 'It says your distance, time and pace. Your music gets quieter while it speaks and comes back by itself.';
  @override
  String get voiceByDistance => 'By distance';
  @override
  String get voiceByTime => 'By time';
  @override
  String get never => 'No';
  @override
  String get tryVoice => 'Hear an example';
  @override
  String get autoPause => 'Auto-pause';
  @override
  String get autoPauseOn => 'When you stop';
  @override
  String get autoPauseOff => 'No';
  @override
  String autoPauseChanged(bool on) => on ? 'If you stop, recording pauses and resumes by itself' : 'Recording only pauses when you pause it';
  @override
  String get eating => 'Eat';
  @override
  String get eatingOff => 'No reminders';
  @override
  String get noFuelNotices => "Don't remind me to eat";

  @override
  String get autoPaused => 'PAUSED · RESUMES WHEN YOU MOVE';
  @override
  String get lap => 'Lap';
  @override
  String get markLap => 'Mark a lap';
  @override
  String lapDone(int n, String time, String distance) => 'Lap $n: $time · $distance';
  @override
  String get lock => 'Lock touches';
  @override
  String get lockShort => 'Lock';
  @override
  String get locked => 'Screen locked';
  @override
  String get holdToUnlock => 'Press and hold to unlock';
  @override
  String get takePhoto => 'Take a photo';
  @override
  String get photoSaved => 'Photo saved on the route';
  @override
  String get noCamera => "Couldn't open the camera.";

  @override
  String get colorBy => 'Route color';
  @override
  String get plain => 'Route';
  @override
  String get byPace => 'Pace';
  @override
  String get bySpeed => 'Speed';
  @override
  String get byAltitude => 'Altitude';
  @override
  String get evenRoute => "It was so even there's nothing to show.";
  @override
  String get bestTimes => 'Best times in this outing';
  @override
  String get newBest => 'Your best';
  @override
  String newBests(int n) => n == 1 ? 'New personal best' : '$n new personal bests';
  @override
  String before(String time) => 'was $time';
  @override
  String effort(int meters) => switch (meters) { 21097 => 'Half marathon', 42195 => 'Marathon', _ => this.meters(meters) };
  @override
  String get bestEfforts => 'Best times';
  @override
  String get laps => 'Laps';
  @override
  String splitsEvery(String d) => 'Splits every $d';
  @override
  String get fastest => 'the fastest';
  @override
  String get slowest => 'the slowest';
  @override
  String get photos => 'Route photos';
  @override
  String get addPhoto => 'Add';
  @override
  String get fromCamera => 'Take a photo';
  @override
  String get fromGallery => 'Choose from the gallery';
  @override
  String get photosPrivate => 'They stay on this phone only.';
  @override
  String get whereOnRoute => 'Where on the route was it?';
  @override
  String photoAt(String km) => 'Photo at $km';
  @override
  String get placeHere => 'Place it here';
  @override
  String get deletePhotoAsk => "Delete this photo? It can't be recovered.";
  @override
  String get photoDeleted => 'Photo deleted';

  @override
  String get byHand => 'Log without GPS';
  @override
  String get byHandHint => 'Treadmill, stationary bike, elliptical, swimming, a match… it counts just the same for your load, your streak and your target for the day.';
  @override
  String get editByHand => 'Edit the session';
  @override
  String get sportLabel => 'Sport';
  @override
  String get otherSport => 'Other';
  @override
  String get when => 'When';
  @override
  String get startTime => 'Start time';
  @override
  String get distanceOptional => 'Distance, km (optional)';
  @override
  String get climbOptional => 'Elevation, m (optional)';
  @override
  String get titleOptional => 'Title (optional)';
  @override
  String get notesOptional => 'Notes (optional)';
  @override
  String get inTheFuture => "That time hasn't come yet: pick one in the past.";
  @override
  String tooFast(String speed) => "With those numbers you'd be going $speed. Check the distance or the minutes.";
  @override
  String manualSaved(int load) => 'Session saved: adds $load to your load';
  @override
  String get manual => 'Logged by hand';
  @override
  String loadPreview(int load) => 'Load: $load';
  @override
  String goalBonus(int kcal) => "That day's target goes up by $kcal kcal.";

  @override
  String get trend => 'Trend';
  @override
  String get weeks => 'Weeks';
  @override
  String get months => 'Months';
  @override
  String get allSports => 'All';
  @override
  String get others => 'Other';
  @override
  String trendMetric(TrendMetric m) => switch (m) { TrendMetric.distance => 'Distance', TrendMetric.time => 'Time', TrendMetric.climb => 'Elevation' };
  @override
  String weekOf(String day) => 'Week of $day';
  @override
  String get thisWeek => 'This week';
  @override
  String sessions(int n) => n == 1 ? '1 activity' : '$n activities';
  @override
  String trendChange(int percent) => percent.abs() < 5
      ? 'Your last 4 full weeks are level with the 4 before.'
      : (percent > 0 ? 'In your last 4 full weeks you did $percent% more than in the 4 before.' : 'In your last 4 full weeks you did ${-percent}% less than in the 4 before.');
  @override
  String get noneOfThis => 'Nothing of this sport in this time.';
  @override
  String get bestMarks => 'Personal bests';

  @override
  String get gear => 'Shoes and bikes';
  @override
  String get gearShort => 'Gear';
  @override
  String get gearHint => 'Add what you use and the app adds up the kilometers of every outing.';
  @override
  String get gearEmpty => 'No gear yet';
  @override
  String get addGear => 'Add';
  @override
  String gearKind(Discipline d) => switch (d) { Discipline.cycling => 'Bike', Discipline.trekking => 'Hiking shoes', _ => 'Running shoes' };
  @override
  String get gearName => 'Name';
  @override
  String get gearNameHint => 'The blue ones, the road bike…';
  @override
  String get startKm => 'Kilometers it already has';
  @override
  String get limitKm => 'Warn me from (km)';
  @override
  String get limitHint => 'Leave it empty for no warnings. How long they last depends on the model, your weight and the terrain.';
  @override
  String gearKm(String km, String? limit) => limit == null ? '$km km' : '$km of $limit km';
  @override
  String gearWorn(String limit) => "It's past the $limit km you set. Check if the sole and the cushioning are still fine.";
  @override
  String gearWornToast(String name) => '$name is past the kilometers you set';
  @override
  String get usual => 'My usual';
  @override
  String get makeUsual => 'Always use it';
  @override
  String get retire => 'Stop using it';
  @override
  String get useAgain => 'Use it again';
  @override
  String get retired => 'No longer in use';
  @override
  String deleteGearAsk(String name) => 'Delete "$name"? Your outings stay, but without this gear.';
  @override
  String get gearDeleted => 'Gear deleted';
  @override
  String get noGear => 'None';
  @override
  String get whichGear => 'What did you use?';
  @override
  String get enterName => 'Enter a name.';
}
