/// Mapa corporal, detalle de un músculo, recuperación y equilibrio.
library;

import '../core/strength/muscles.dart';
import '../core/training/recovery.dart';

class MusclesTexts {
  const MusclesTexts();

  // --- Mapa ---
  String period(MusclePeriod p) => switch (p) {
        MusclePeriod.week => '7 días',
        MusclePeriod.month => '30 días',
        MusclePeriod.quarter => '3 meses',
        MusclePeriod.year => '1 año',
        MusclePeriod.all => 'Todo',
      };

  /// Dentro de una frase: "en los últimos 30 días".
  String inPeriod(MusclePeriod p) => switch (p) {
        MusclePeriod.week => 'en los últimos 7 días',
        MusclePeriod.month => 'en los últimos 30 días',
        MusclePeriod.quarter => 'en los últimos 3 meses',
        MusclePeriod.year => 'en el último año',
        MusclePeriod.all => 'en todo tu historial',
      };

  String get layerSets => 'Series';
  String get layerRecovery => 'Recuperación';
  String get layerRanks => 'Rangos';
  String get tapHint => 'Toca un músculo para ver su detalle.';
  String get setsCaption => 'Series por semana.';
  String get bandHigh => '10 o más';
  String get perWeek => 'por semana';
  String setsPerWeek(String n) => '$n por semana';
  String get setsHint => 'Cada serie suma 1 en el músculo principal y media en los que ayudan. Los tramos son una referencia, no una obligación.';
  String get recoveryHint => 'Es una estimación: usa tus series, el esfuerzo, el cardio y las horas que han pasado. Si no calza con lo que sientes, corrígela.';
  String get ranksHint => 'El color muestra el rango de cada parte del cuerpo.';
  String emptyTitle(MusclePeriod p) => 'Sin series ${inPeriod(p)}';
  String get emptyText => 'Aquí verás qué músculos trabajaste.';
  String widerPeriod(MusclePeriod p) => 'Ver ${period(p).toLowerCase()}';
  String get startRoutine => 'Empezar una rutina';
  String get byMuscle => 'Por músculo';
  String get byPart => 'Por parte del cuerpo';
  String mapLabel(MusclePeriod p) => 'Mapa del cuerpo con las series ${inPeriod(p)}. La lista de abajo tiene los mismos datos.';
  String get recoveryMapLabel => 'Mapa del cuerpo con la recuperación de cada músculo. La lista de abajo tiene los mismos datos.';
  String get ranksMapLabel => 'Mapa del cuerpo con el rango de cada parte. La lista de abajo tiene los mismos datos.';
  String get front => 'Frente';
  String get back => 'Espalda';

  String shoulder(ShoulderHead h) => switch (h) {
        ShoulderHead.front => 'Hombro anterior',
        ShoulderHead.side => 'Hombro lateral',
        ShoulderHead.rear => 'Hombro posterior',
      };

  // --- Recuperación ---
  String recovery(RecoveryState s) => switch (s) {
        RecoveryState.ready => 'Listo',
        RecoveryState.half => 'A media recuperación',
        RecoveryState.tired => 'Con carga',
      };
  String percent(int n) => '$n %';
  String readyIn(int hours) => hours < 24 ? 'Listo en unas $hours h' : 'Listo en ${(hours / 24).ceil() == 1 ? '1 día' : '${(hours / 24).ceil()} días'}';
  String get feelLoaded => 'Lo siento cargado';
  String get feelFine => 'Lo siento bien';
  String get undoFeel => 'Volver a la estimación';
  String get youSaid => 'Corregido por ti';
  String get feltSaved => 'Listo: lo usamos en lo que te sugerimos';

  /// Día de una sesión dentro de una frase: "de ayer", "del lunes".
  String ofDay(int daysAgo, int weekday) => switch (daysAgo) {
        <= 0 => 'de hoy',
        1 => 'de ayer',
        _ => 'del ${const ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'][weekday - 1]}',
      };
  String causeSets(String n, String when) => n == '1' ? 'la serie $when' : 'las $n series $when';
  String causeKm(String km, String when) => 'los $km km $when';
  String causeMinutes(int min, String when) => 'los $min min de cardio $when';
  String because(String cause) => 'Por $cause';
  String recoveringBecause(String part, {required bool tired, String? cause}) =>
      '$part ${tired ? 'con carga' : 'a media recuperación'}${cause == null ? '' : ' por $cause'}';
  String feltLoaded(String part) => 'Nos dijiste que sientes carga en ${part.toLowerCase()}';
  String betterRested(String reason) => '$reason: esta rutina trabaja lo que ya descansó';

  // --- Detalle de un músculo ---
  String get thisWeek => 'Esta semana';
  String get average => 'Promedio';
  String get lastTime => 'Última vez';
  String get never => 'Nunca';
  String sets(String n) => n == '1' ? '1 serie' : '$n series';
  String get lastWeeks => 'Series por semana';
  String get reference => 'Las líneas marcan 5 y 10 series por semana, solo como referencia.';
  String get bestMark => 'Mejor marca';
  String e1rm(String weight) => '1RM estimado $weight';
  String get recentExercises => 'Últimos ejercicios';
  String get helper => 'De apoyo';
  String get toAdd => 'Para agregar';
  String get toAddHint => 'Lo trabajan como músculo principal y no los has hecho en el último mes.';
  String get addToRoutine => 'Agregar a una rutina';
  String addedTo(String exercise, String routine) => '$exercise quedó en $routine';
  String alreadyIn(String exercise, String routine) => '$exercise ya está en $routine';
  String get newRoutineWith => 'Crear una rutina con él';
  String get noHistory => 'Aún no tienes series de este músculo.';
  String weeksChart(String muscle, String list) => 'Series de $muscle por semana, de la más antigua a la actual: $list';

  // --- Mapa chico de una sesión, una rutina o un ejercicio ---
  String get worked => 'Músculos trabajados';
  String get works => 'Lo que trabaja';

  // --- Equilibrio ---
  String get balance => 'Equilibrio';
  String get push => 'Empuje';
  String get pull => 'Tirón';
  String get upper => 'Tren superior';
  String get lower => 'Tren inferior';
  String perTen(String other, String n, String base) => 'Por cada 10 series de ${base.toLowerCase()} hiciste $n de ${other.toLowerCase()}.';
  String radarLabel(String list) => 'Series por semana de cada parte: $list';
  String get radarHint => 'Series por semana de cada parte. El borde son 10 o más.';

  // --- Parte sin entrenar ---
  String gap(String part, int? days) =>
      days == null ? '$part aún no tiene series. Si te sirve, suma un ejercicio a tu próxima sesión.' : '$part lleva $days días sin series. Si te sirve, suma un ejercicio a tu próxima sesión.';
  String get seeExercises => 'Ver ejercicios';
  String get gapDismiss => 'No mostrar esta semana';
}

class MusclesTextsEn implements MusclesTexts {
  const MusclesTextsEn();

  @override
  String period(MusclePeriod p) => switch (p) {
        MusclePeriod.week => '7 days',
        MusclePeriod.month => '30 days',
        MusclePeriod.quarter => '3 months',
        MusclePeriod.year => '1 year',
        MusclePeriod.all => 'All',
      };
  @override
  String inPeriod(MusclePeriod p) => switch (p) {
        MusclePeriod.week => 'in the last 7 days',
        MusclePeriod.month => 'in the last 30 days',
        MusclePeriod.quarter => 'in the last 3 months',
        MusclePeriod.year => 'in the last year',
        MusclePeriod.all => 'in your whole history',
      };
  @override
  String get layerSets => 'Sets';
  @override
  String get layerRecovery => 'Recovery';
  @override
  String get layerRanks => 'Ranks';
  @override
  String get tapHint => 'Tap a muscle to see its details.';
  @override
  String get setsCaption => 'Sets per week.';
  @override
  String get bandHigh => '10 or more';
  @override
  String get perWeek => 'per week';
  @override
  String setsPerWeek(String n) => '$n per week';
  @override
  String get setsHint => 'Each set adds 1 to the main muscle and half to the ones that help. The ranges are a reference, not a rule.';
  @override
  String get recoveryHint => "It's an estimate based on your sets, effort, cardio and the hours since. If it doesn't match how you feel, correct it.";
  @override
  String get ranksHint => 'The color shows the rank of each body part.';
  @override
  String emptyTitle(MusclePeriod p) => 'No sets ${inPeriod(p)}';
  @override
  String get emptyText => "Here you'll see which muscles you worked.";
  @override
  String widerPeriod(MusclePeriod p) => 'See ${period(p).toLowerCase()}';
  @override
  String get startRoutine => 'Start a routine';
  @override
  String get byMuscle => 'By muscle';
  @override
  String get byPart => 'By body part';
  @override
  String mapLabel(MusclePeriod p) => 'Body map with your sets ${inPeriod(p)}. The list below has the same data.';
  @override
  String get recoveryMapLabel => 'Body map with the recovery of each muscle. The list below has the same data.';
  @override
  String get ranksMapLabel => 'Body map with the rank of each part. The list below has the same data.';
  @override
  String get front => 'Front';
  @override
  String get back => 'Back';

  @override
  String shoulder(ShoulderHead h) => switch (h) {
        ShoulderHead.front => 'Front shoulder',
        ShoulderHead.side => 'Side shoulder',
        ShoulderHead.rear => 'Rear shoulder',
      };

  @override
  String recovery(RecoveryState s) => switch (s) {
        RecoveryState.ready => 'Ready',
        RecoveryState.half => 'Half recovered',
        RecoveryState.tired => 'Loaded',
      };
  @override
  String percent(int n) => '$n%';
  @override
  String readyIn(int hours) => hours < 24 ? 'Ready in about $hours h' : 'Ready in ${(hours / 24).ceil() == 1 ? '1 day' : '${(hours / 24).ceil()} days'}';
  @override
  String get feelLoaded => 'It feels loaded';
  @override
  String get feelFine => 'It feels fine';
  @override
  String get undoFeel => 'Go back to the estimate';
  @override
  String get youSaid => 'Corrected by you';
  @override
  String get feltSaved => "Done: we'll use it in our suggestions";

  @override
  String ofDay(int daysAgo, int weekday) => switch (daysAgo) {
        <= 0 => 'today',
        1 => 'yesterday',
        _ => 'on ${const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][weekday - 1]}',
      };
  @override
  String causeSets(String n, String when) => n == '1' ? 'the set $when' : 'the $n sets $when';
  @override
  String causeKm(String km, String when) => 'the $km km $when';
  @override
  String causeMinutes(int min, String when) => 'the $min min of cardio $when';
  @override
  String because(String cause) => 'From $cause';
  @override
  String recoveringBecause(String part, {required bool tired, String? cause}) =>
      '$part ${tired ? 'still loaded' : 'half recovered'}${cause == null ? '' : ' after $cause'}';
  @override
  String feltLoaded(String part) => 'You told us this feels loaded: ${part.toLowerCase()}';
  @override
  String betterRested(String reason) => '$reason: this routine works what has already rested';

  @override
  String get thisWeek => 'This week';
  @override
  String get average => 'Average';
  @override
  String get lastTime => 'Last time';
  @override
  String get never => 'Never';
  @override
  String sets(String n) => n == '1' ? '1 set' : '$n sets';
  @override
  String get lastWeeks => 'Sets per week';
  @override
  String get reference => 'The lines mark 5 and 10 sets per week, just as a reference.';
  @override
  String get bestMark => 'Best mark';
  @override
  String e1rm(String weight) => 'Estimated 1RM $weight';
  @override
  String get recentExercises => 'Latest exercises';
  @override
  String get helper => 'Helps';
  @override
  String get toAdd => 'To add';
  @override
  String get toAddHint => "They work it as the main muscle and you haven't done them in the last month.";
  @override
  String get addToRoutine => 'Add to a routine';
  @override
  String addedTo(String exercise, String routine) => '$exercise is now in $routine';
  @override
  String alreadyIn(String exercise, String routine) => '$exercise is already in $routine';
  @override
  String get newRoutineWith => 'Create a routine with it';
  @override
  String get noHistory => 'You have no sets for this muscle yet.';
  @override
  String weeksChart(String muscle, String list) => 'Sets for $muscle per week, from the oldest to the current one: $list';

  @override
  String get worked => 'Muscles worked';
  @override
  String get works => 'What it works';

  @override
  String get balance => 'Balance';
  @override
  String get push => 'Push';
  @override
  String get pull => 'Pull';
  @override
  String get upper => 'Upper body';
  @override
  String get lower => 'Lower body';
  @override
  String perTen(String other, String n, String base) => 'For every 10 ${base.toLowerCase()} sets you did $n ${other.toLowerCase()} sets.';
  @override
  String radarLabel(String list) => 'Sets per week for each part: $list';
  @override
  String get radarHint => 'Sets per week for each part. The edge is 10 or more.';

  @override
  String gap(String part, int? days) =>
      days == null ? '$part has no sets yet. If it helps, add an exercise to your next workout.' : '$part has gone $days days without sets. If it helps, add an exercise to your next workout.';
  @override
  String get seeExercises => 'See exercises';
  @override
  String get gapDismiss => "Don't show this week";
}
