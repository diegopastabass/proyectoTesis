/// Rangos, medallas, marcas y desafío del mes.
library;

import '../core/awards/medals.dart';
import '../core/awards/monthly.dart';
import '../core/awards/ranks.dart';
import '../core/common/numbers.dart';
import 'terms.dart';

class AwardsTexts {
  const AwardsTexts();

  TermsTexts get _terms => const TermsTexts();

  // --- Rangos ---
  String rank(Rank r) => switch (r) {
        Rank.none => 'Sin rango',
        Rank.bronze => 'Bronce',
        Rank.silver => 'Plata',
        Rank.gold => 'Oro',
        Rank.platinum => 'Platino',
        Rank.diamond => 'Diamante',
        Rank.elite => 'Élite',
      };

  /// Nombre de la nutria según el rango general.
  String otter(Rank r) => switch (r) {
        Rank.none => 'Nutria dormilona',
        Rank.bronze => 'Cría',
        Rank.silver => 'Nadadora',
        Rank.gold => 'Buceadora',
        Rank.platinum => 'Exploradora',
        Rank.diamond => 'Guardiana',
        Rank.elite => 'Leyenda',
      };

  String get title => 'Rangos y medallas';
  String get general => 'Rango general';
  String get generalHint => 'Es el promedio de las siete partes del cuerpo.';
  String points(String n) => n == '1' ? '1 punto' : '$n puntos';
  String pointsOf(String n, String max) => '$n de $max';
  String missing(String n, Rank next) => n == '1' ? 'Falta 1 punto para ${rank(next)}' : 'Faltan $n puntos para ${rank(next)}';
  String get top => 'Llegaste al rango más alto';
  String get byPart => 'Por parte del cuerpo';
  String get constancy => 'Constancia';
  String get strength => 'Fuerza';
  String get noRanksTitle => 'Tus rangos parten con tu primera sesión';
  String get noRanksText => 'Cada semana que entrenas una parte del cuerpo suma puntos.';

  String get howItRises => 'Qué lo sube';
  String get constancyRule => 'Cada semana con 10 series o más suma 1 punto; con 5 a 9, medio. Hacer más de 10 no suma extra.';
  String get constancyRuleCore => 'Cada semana con 10 series o más suma 2 puntos; con 5 a 9, uno. El core no tiene un ejercicio de referencia, así que su constancia vale el doble.';
  String weekSoFar(String sets) => 'Esta semana llevas $sets.';
  String strengthRule(String exercise) => 'Se mide con $exercise: tu mejor 1RM estimado del último año, comparado con tu peso corporal.';
  String liftLine(String weight, String reps, String ratio) => '$weight × $reps, $ratio veces tu peso';
  String get noLift => 'Aún no lo has hecho con peso en el último año.';
  String get noBodyWeight => 'Anota tu peso corporal para sumar esta mitad.';
  String ceiling(String times) => 'Los 50 puntos llegan con $times veces tu peso.';
  String get ceilingSource => 'Ese tope es el percentil 90 de quienes compiten en powerlifting (van den Hoek et al., 2024).';
  String get ceilingEstimated => 'Es un tope estimado: este ejercicio no se compite.';
  String get sexHint => 'Con tu sexo en el perfil, la comparación es más justa.';
  String weeksToNext(int n, Rank next) => n == 1 ? 'Con una semana más de 10 series llegas a ${rank(next)}.' : 'Con $n semanas de 10 series llegas a ${rank(next)}, aunque la fuerza siga igual.';
  String needsStrength(Rank next) => 'La constancia ya está al tope: para llegar a ${rank(next)} hace falta subir la fuerza.';
  String get sustainedBy => 'Qué lo sostiene';
  String sessionLine(String date, String sets) => '$date · $sets';
  String get allRanks => 'Todos los rangos';
  String fromPoints(int n) => n == 1 ? 'Desde 1 punto' : 'Desde $n puntos';
  String reachedOn(String date) => 'Lo alcanzaste el $date';
  String idle(int weeks) => 'Llevas $weeks semanas sin entrenarla. Desde la quinta baja 1 punto por semana, y al volver se recuperan 2 por semana.';
  String recovering(String n) => 'Estás recuperando $n: vuelven 2 por cada semana que entrenas.';
  String get howFirst => 'Cómo los calculamos';
  String howFirstText(int sessions) => sessions == 1
      ? 'Usamos la sesión que ya tenías guardada. Con el mismo historial, el rango siempre es el mismo.'
      : 'Usamos las $sessions sesiones que ya tenías guardadas. Con el mismo historial, el rango siempre es el mismo.';
  String get gotIt => 'Entendido';

  // --- Celebración ---
  String newRank(String part, Rank r) => '$part en ${rank(r)}';
  String get newRankTitle => '¡Rango nuevo!';
  String newRanksTitle(int n) => '¡$n rangos nuevos!';
  String newGeneral(Rank r) => 'Tu nutria ahora es ${otter(r).toLowerCase()}';
  String get great => '¡Vamos!';
  String get newInSession => 'Rangos que alcanzaste hoy';
  String get earnedPoints => 'Puntos de rango';
  String earnedLine(String part, String n) => '$part +$n';
  String get noPointsYet => 'Esta sesión no movió tus puntos todavía: una parte suma desde 5 series en la semana.';
  String get seeRanks => 'Ver mis rangos';

  // --- Opciones ---
  String get options => 'Opciones de rangos y medallas';
  String get showRanks => 'Mostrar rangos y medallas';
  String get showRanksHint => 'Si los ocultas, tampoco se celebran.';
  String get showStreak => 'Mostrar la racha';
  String get pause => 'Pausar la baja de puntos';
  String get pauseHint => 'Para una lesión o vacaciones: mientras dure, no se descuentan puntos.';
  String pausedSince(String date) => 'En pausa desde el $date';
  String get hiddenTitle => 'Ocultaste los rangos y las medallas';
  String get hiddenText => 'Tu historial sigue guardado. Puedes volver a mostrarlos cuando quieras.';
  String get show => 'Mostrar';

  // --- Medallas ---
  String get medals => 'Medallas';
  String get showcase => 'Vitrina';
  String earnedOf(int n, int total) => '$n de $total';
  String get seeShowcase => 'Ver la vitrina';
  String get earned => 'Obtenidas';
  String get inProgress => 'En curso';
  String get toDiscover => 'Por descubrir';
  String get allGroups => 'Todas';
  String get noMedals => 'Aún no hay medallas aquí';
  String group(MedalGroup g) => switch (g) {
        MedalGroup.body => 'Cuerpo',
        MedalGroup.strength => 'Fuerza',
        MedalGroup.cardio => 'Cardio',
        MedalGroup.nutrition => 'Nutrición',
        MedalGroup.constancy => 'Constancia',
      };
  String earnedOn(String date) => 'La ganaste el $date';
  String get seeSource => 'Ver la sesión';
  String progress(String value, String target) => 'Llevas $value de $target';

  /// Medida de una medalla, para decir cuánto se lleva.
  String amount(MedalKind k, double v) => switch (k) {
        MedalKind.rank => points(formatNumber(v, maxFractionDigits: 1)),
        MedalKind.fullWeek || MedalKind.hybridWeek || MedalKind.activeWeeks => v == 1 ? '1 semana' : '${formatNumber(v)} semanas',
        MedalKind.lift => '${formatNumber(v, maxFractionDigits: 2)} veces tu peso',
        MedalKind.records => v == 1 ? '1 marca' : '${formatNumber(v)} marcas',
        MedalKind.sessions => v == 1 ? '1 sesión' : '${formatNumber(v)} sesiones',
        MedalKind.tonnage => '${formatNumber(v)} t',
        MedalKind.distance || MedalKind.cardioKm => '${formatNumber(v)} km',
        MedalKind.climb => '${formatNumber(v, maxFractionDigits: 0)} m',
        MedalKind.loggedDays => v == 1 ? '1 día' : '${formatNumber(v)} días',
      };

  String _lift(String key) => switch (key) { 'pecho' => 'press de banca', 'piernas' => 'sentadilla', _ => 'peso muerto' };

  String medalTitle(Medal m) {
    final n = formatNumber(m.target, maxFractionDigits: 2);
    return switch (m.kind) {
      MedalKind.rank => m.key == generalKey ? 'Nutria ${otter(m.rank).toLowerCase()}' : '${_terms.parts[m.key]} en ${rank(m.rank)}',
      MedalKind.fullWeek => m.level == 1 ? 'Semana completa' : '$n semanas completas',
      MedalKind.lift => m.target == 1 ? 'Tu peso en ${_lift(m.key)}' : '$n veces tu peso en ${_lift(m.key)}',
      MedalKind.records => m.level == 1 ? 'Primera marca superada' : '$n marcas superadas',
      MedalKind.sessions => m.level == 1 ? 'Primera sesión de fuerza' : '$n sesiones de fuerza',
      MedalKind.tonnage => '$n toneladas levantadas',
      MedalKind.distance => switch (m.level) { 1 => 'Primeros 5 km', 2 => 'Primeros 10 km', 3 => 'Primera media maratón', _ => 'Primera maratón' },
      MedalKind.cardioKm => '$n km sumados',
      MedalKind.climb => m.target == 8849 ? 'La altura del Everest' : '$n m de subida',
      MedalKind.loggedDays => '$n días registrados',
      MedalKind.hybridWeek => m.level == 1 ? 'Semana híbrida' : '$n semanas híbridas',
      MedalKind.activeWeeks => '$n semanas activas',
    };
  }

  String medalText(Medal m) => switch (m.kind) {
        MedalKind.rank => m.key == generalKey
            ? 'Se gana cuando el promedio de las siete partes del cuerpo llega a ${points(formatNumber(m.target))}.'
            : 'Se gana cuando ${_terms.parts[m.key]!.toLowerCase()} llega a ${points(formatNumber(m.target))} de rango.',
        MedalKind.fullWeek => 'Las siete partes del cuerpo con 5 series o más en la misma semana.',
        MedalKind.lift => 'Levantar al menos una vez ${m.target == 1 ? 'tu peso corporal' : '${formatNumber(m.target, maxFractionDigits: 2)} veces tu peso corporal'} en ${_lift(m.key)}. Cuenta tu peso más alto del último año.',
        MedalKind.records => 'Levantar más peso que nunca en un ejercicio que ya habías hecho.',
        MedalKind.sessions => 'Sesiones de fuerza guardadas.',
        MedalKind.tonnage => 'La suma del peso por las repeticiones de todas tus series, en toneladas.',
        MedalKind.distance => 'Correr ${formatNumber(m.target, maxFractionDigits: 1)} km en una sola salida.',
        MedalKind.cardioKm => 'Kilómetros sumados corriendo, en bicicleta o en trekking.',
        MedalKind.climb => 'Metros de subida sumados en tus rutas.',
        MedalKind.loggedDays => 'Días con comida anotada, sin importar cuánto comiste.',
        MedalKind.hybridWeek => 'Dos sesiones de fuerza y dos de cardio en la misma semana.',
        MedalKind.activeWeeks => 'Semanas con al menos dos sesiones, de fuerza o de cardio.',
      };

  /// Para VoiceOver: qué es, y si ya se tiene.
  String medalLabel(Medal m, String? date) => '${medalTitle(m)}. ${date == null ? 'Por ganar' : earnedOn(date)}';

  // --- Marcas ---
  String get records => 'Mis marcas';
  String get recordsHint => 'Lo mejor de cada ejercicio y disciplina';
  String get searchExercise => 'Buscar un ejercicio';
  String get allRecords => 'Todas';
  String get maxWeight => 'Más peso';
  String get oneRepMax => '1RM estimado';
  String get sessionVolume => 'Volumen de una sesión';
  String get mostReps => 'Más repeticiones';
  String get byReps => 'Mejor peso por repeticiones';
  String reps(int n) => n == 1 ? '1 repetición' : '$n repeticiones';
  String get longestDistance => 'Más distancia';
  String get longestTime => 'Más tiempo';
  String get mostClimb => 'Más subida';
  String bestSpeed({required bool pace, required String from}) => '${pace ? 'Mejor ritmo medio' : 'Mejor velocidad media'} (desde $from km)';
  String get noRecords => 'Aún no hay marcas';
  String get noRecordsText => 'Aparecen con tu primera sesión guardada.';
  String get noMatches => 'Nada con ese filtro';
  String get clearSearch => 'Borrar la búsqueda';
  String activities(int n) => n == 1 ? '1 actividad' : '$n actividades';

  // --- Desafío del mes ---
  String get challenge => 'Desafío del mes';
  String challengeTitle(ChallengeKind k, int n) => switch (k) {
        ChallengeKind.sessions => 'Entrenar $n veces',
        ChallengeKind.km => 'Sumar $n km',
        ChallengeKind.activeDays => 'Moverte $n días',
        ChallengeKind.loggedDays => 'Anotar tus comidas $n días',
      };
  String challengeText(ChallengeKind k) => switch (k) {
        ChallengeKind.sessions => 'Sesiones de fuerza o de cardio, las que quieras.',
        ChallengeKind.km => 'Corriendo, en bicicleta o en trekking.',
        ChallengeKind.activeDays => 'Cuenta cada día con algo entrenado.',
        ChallengeKind.loggedDays => 'Basta un registro al día, sin importar cuánto comiste.',
      };
  String get challengeWhy => 'Es un poco más que un mes normal tuyo.';
  String get accept => 'Acepto';
  String get another => 'Otro';
  String get notThisMonth => 'Este mes no';
  String challengeProgress(String value, int target) => '$value de $target';
  String daysLeft(int n) => n == 1 ? 'Queda 1 día' : 'Quedan $n días';
  String get challengeDone => '¡Desafío cumplido!';
  String get challengeDeclined => 'Listo, este mes sin desafío';
  String get leaveChallenge => 'Dejar el desafío';
}

class AwardsTextsEn implements AwardsTexts {
  const AwardsTextsEn();

  @override
  TermsTexts get _terms => const TermsTextsEn();

  @override
  String rank(Rank r) => switch (r) {
        Rank.none => 'Unranked',
        Rank.bronze => 'Bronze',
        Rank.silver => 'Silver',
        Rank.gold => 'Gold',
        Rank.platinum => 'Platinum',
        Rank.diamond => 'Diamond',
        Rank.elite => 'Elite',
      };
  @override
  String otter(Rank r) => switch (r) {
        Rank.none => 'Sleepy otter',
        Rank.bronze => 'Pup',
        Rank.silver => 'Swimmer',
        Rank.gold => 'Diver',
        Rank.platinum => 'Explorer',
        Rank.diamond => 'Guardian',
        Rank.elite => 'Legend',
      };

  @override
  String get title => 'Ranks and medals';
  @override
  String get general => 'Overall rank';
  @override
  String get generalHint => "It's the average of the seven body parts.";
  @override
  String points(String n) => n == '1' ? '1 point' : '$n points';
  @override
  String pointsOf(String n, String max) => '$n of $max';
  @override
  String missing(String n, Rank next) => n == '1' ? '1 point to ${rank(next)}' : '$n points to ${rank(next)}';
  @override
  String get top => 'You reached the highest rank';
  @override
  String get byPart => 'By body part';
  @override
  String get constancy => 'Consistency';
  @override
  String get strength => 'Strength';
  @override
  String get noRanksTitle => 'Your ranks start with your first workout';
  @override
  String get noRanksText => 'Every week you train a body part adds points.';

  @override
  String get howItRises => 'What raises it';
  @override
  String get constancyRule => 'Each week with 10 sets or more adds 1 point; with 5 to 9, half. Doing more than 10 adds nothing extra.';
  @override
  String get constancyRuleCore => 'Each week with 10 sets or more adds 2 points; with 5 to 9, one. Core has no reference exercise, so its consistency counts double.';
  @override
  String weekSoFar(String sets) => 'This week so far: $sets.';
  @override
  String strengthRule(String exercise) => 'Measured with $exercise: your best estimated 1RM of the last year, compared with your body weight.';
  @override
  String liftLine(String weight, String reps, String ratio) => '$weight × $reps, $ratio times your weight';
  @override
  String get noLift => "You haven't done it with weight in the last year.";
  @override
  String get noBodyWeight => 'Log your body weight to earn this half.';
  @override
  String ceiling(String times) => 'You get all 50 points at $times times your weight.';
  @override
  String get ceilingSource => 'That ceiling is the 90th percentile of competitive powerlifters (van den Hoek et al., 2024).';
  @override
  String get ceilingEstimated => "It's an estimated ceiling: there are no competitions for this exercise.";
  @override
  String get sexHint => 'With your sex in your profile, the comparison is fairer.';
  @override
  String weeksToNext(int n, Rank next) => n == 1 ? 'One more week with 10 sets gets you to ${rank(next)}.' : '$n weeks with 10 sets get you to ${rank(next)}, even if strength stays the same.';
  @override
  String needsStrength(Rank next) => 'Consistency is already full: getting to ${rank(next)} takes more strength.';
  @override
  String get sustainedBy => 'What keeps it up';
  @override
  String sessionLine(String date, String sets) => '$date · $sets';
  @override
  String get allRanks => 'All ranks';
  @override
  String fromPoints(int n) => n == 1 ? 'From 1 point' : 'From $n points';
  @override
  String reachedOn(String date) => 'You reached it on $date';
  @override
  String idle(int weeks) => "You've gone $weeks weeks without training it. From the fifth, it drops 1 point a week, and you get back 2 a week when you return.";
  @override
  String recovering(String n) => "You're getting $n back: 2 for each week you train.";
  @override
  String get howFirst => 'How we worked them out';
  @override
  String howFirstText(int sessions) => sessions == 1
      ? 'We used the workout you already had saved. The same history always gives the same rank.'
      : 'We used the $sessions workouts you already had saved. The same history always gives the same rank.';
  @override
  String get gotIt => 'Got it';

  @override
  String newRank(String part, Rank r) => '$part reached ${rank(r)}';
  @override
  String get newRankTitle => 'New rank!';
  @override
  String newRanksTitle(int n) => '$n new ranks!';
  @override
  String newGeneral(Rank r) => 'Your otter is now a ${otter(r).toLowerCase()}';
  @override
  String get great => "Let's go!";
  @override
  String get newInSession => 'Ranks you reached today';
  @override
  String get earnedPoints => 'Rank points';
  @override
  String earnedLine(String part, String n) => '$part +$n';
  @override
  String get noPointsYet => "This workout hasn't moved your points yet: a part adds up from 5 sets in the week.";
  @override
  String get seeRanks => 'See my ranks';

  @override
  String get options => 'Rank and medal options';
  @override
  String get showRanks => 'Show ranks and medals';
  @override
  String get showRanksHint => "If you hide them, they aren't celebrated either.";
  @override
  String get showStreak => 'Show the streak';
  @override
  String get pause => 'Pause the point drop';
  @override
  String get pauseHint => 'For an injury or a vacation: no points are taken off while it lasts.';
  @override
  String pausedSince(String date) => 'Paused since $date';
  @override
  String get hiddenTitle => 'You hid ranks and medals';
  @override
  String get hiddenText => 'Your history is still saved. You can show them again whenever you want.';
  @override
  String get show => 'Show';

  @override
  String get medals => 'Medals';
  @override
  String get showcase => 'Showcase';
  @override
  String earnedOf(int n, int total) => '$n of $total';
  @override
  String get seeShowcase => 'See the showcase';
  @override
  String get earned => 'Earned';
  @override
  String get inProgress => 'In progress';
  @override
  String get toDiscover => 'To discover';
  @override
  String get allGroups => 'All';
  @override
  String get noMedals => 'No medals here yet';
  @override
  String group(MedalGroup g) => switch (g) {
        MedalGroup.body => 'Body',
        MedalGroup.strength => 'Strength',
        MedalGroup.cardio => 'Cardio',
        MedalGroup.nutrition => 'Nutrition',
        MedalGroup.constancy => 'Consistency',
      };
  @override
  String earnedOn(String date) => 'You earned it on $date';
  @override
  String get seeSource => 'See the workout';
  @override
  String progress(String value, String target) => '$value of $target so far';

  @override
  String amount(MedalKind k, double v) => switch (k) {
        MedalKind.rank => points(formatNumber(v, maxFractionDigits: 1)),
        MedalKind.fullWeek || MedalKind.hybridWeek || MedalKind.activeWeeks => v == 1 ? '1 week' : '${formatNumber(v)} weeks',
        MedalKind.lift => '${formatNumber(v, maxFractionDigits: 2)} times your weight',
        MedalKind.records => v == 1 ? '1 record' : '${formatNumber(v)} records',
        MedalKind.sessions => v == 1 ? '1 workout' : '${formatNumber(v)} workouts',
        MedalKind.tonnage => '${formatNumber(v)} t',
        MedalKind.distance || MedalKind.cardioKm => '${formatNumber(v)} km',
        MedalKind.climb => '${formatNumber(v, maxFractionDigits: 0)} m',
        MedalKind.loggedDays => v == 1 ? '1 day' : '${formatNumber(v)} days',
      };

  @override
  String _lift(String key) => switch (key) { 'pecho' => 'bench press', 'piernas' => 'squat', _ => 'deadlift' };

  @override
  String medalTitle(Medal m) {
    final n = formatNumber(m.target, maxFractionDigits: 2);
    return switch (m.kind) {
      MedalKind.rank => m.key == generalKey ? '${otter(m.rank)} otter' : '${rank(m.rank)} ${_terms.parts[m.key]!.toLowerCase()}',
      MedalKind.fullWeek => m.level == 1 ? 'Full week' : '$n full weeks',
      MedalKind.lift => m.target == 1 ? 'Your weight on the ${_lift(m.key)}' : '$n times your weight on the ${_lift(m.key)}',
      MedalKind.records => m.level == 1 ? 'First record broken' : '$n records broken',
      MedalKind.sessions => m.level == 1 ? 'First strength workout' : '$n strength workouts',
      MedalKind.tonnage => '$n tonnes lifted',
      MedalKind.distance => switch (m.level) { 1 => 'First 5 km', 2 => 'First 10 km', 3 => 'First half marathon', _ => 'First marathon' },
      MedalKind.cardioKm => '$n km in total',
      MedalKind.climb => m.target == 8849 ? 'The height of Everest' : '$n m of climbing',
      MedalKind.loggedDays => '$n days logged',
      MedalKind.hybridWeek => m.level == 1 ? 'Hybrid week' : '$n hybrid weeks',
      MedalKind.activeWeeks => '$n active weeks',
    };
  }

  @override
  String medalText(Medal m) => switch (m.kind) {
        MedalKind.rank => m.key == generalKey
            ? 'You earn it when the average of the seven body parts reaches ${points(formatNumber(m.target))}.'
            : 'You earn it when ${_terms.parts[m.key]!.toLowerCase()} reaches ${points(formatNumber(m.target))}.',
        MedalKind.fullWeek => 'All seven body parts with 5 sets or more in the same week.',
        MedalKind.lift => 'Lift ${m.target == 1 ? 'your body weight' : '${formatNumber(m.target, maxFractionDigits: 2)} times your body weight'} at least once on the ${_lift(m.key)}. Your highest weight of the last year counts.',
        MedalKind.records => "Lift more than ever on an exercise you'd done before.",
        MedalKind.sessions => 'Strength workouts saved.',
        MedalKind.tonnage => 'Weight times reps of all your sets, in tonnes.',
        MedalKind.distance => 'Run ${formatNumber(m.target, maxFractionDigits: 1)} km in a single outing.',
        MedalKind.cardioKm => 'Kilometers added up running, cycling or trekking.',
        MedalKind.climb => 'Meters of climbing added up on your routes.',
        MedalKind.loggedDays => 'Days with food logged, no matter how much you ate.',
        MedalKind.hybridWeek => 'Two strength and two cardio workouts in the same week.',
        MedalKind.activeWeeks => 'Weeks with at least two workouts, strength or cardio.',
      };

  @override
  String medalLabel(Medal m, String? date) => '${medalTitle(m)}. ${date == null ? 'Not earned yet' : earnedOn(date)}';

  @override
  String get records => 'My records';
  @override
  String get recordsHint => 'Your best on every exercise and discipline';
  @override
  String get searchExercise => 'Search for an exercise';
  @override
  String get allRecords => 'All';
  @override
  String get maxWeight => 'Heaviest';
  @override
  String get oneRepMax => 'Estimated 1RM';
  @override
  String get sessionVolume => 'Volume in one workout';
  @override
  String get mostReps => 'Most reps';
  @override
  String get byReps => 'Best weight by reps';
  @override
  String reps(int n) => n == 1 ? '1 rep' : '$n reps';
  @override
  String get longestDistance => 'Longest distance';
  @override
  String get longestTime => 'Longest time';
  @override
  String get mostClimb => 'Most climbing';
  @override
  String bestSpeed({required bool pace, required String from}) => '${pace ? 'Best average pace' : 'Best average speed'} (from $from km)';
  @override
  String get noRecords => 'No records yet';
  @override
  String get noRecordsText => 'They show up with your first saved workout.';
  @override
  String get noMatches => 'Nothing with that filter';
  @override
  String get clearSearch => 'Clear the search';
  @override
  String activities(int n) => n == 1 ? '1 activity' : '$n activities';

  @override
  String get challenge => 'Challenge of the month';
  @override
  String challengeTitle(ChallengeKind k, int n) => switch (k) {
        ChallengeKind.sessions => 'Train $n times',
        ChallengeKind.km => 'Add up $n km',
        ChallengeKind.activeDays => 'Move on $n days',
        ChallengeKind.loggedDays => 'Log your meals on $n days',
      };
  @override
  String challengeText(ChallengeKind k) => switch (k) {
        ChallengeKind.sessions => 'Strength or cardio workouts, whichever you like.',
        ChallengeKind.km => 'Running, cycling or trekking.',
        ChallengeKind.activeDays => 'Every day with some training counts.',
        ChallengeKind.loggedDays => 'One entry a day is enough, no matter how much you ate.',
      };
  @override
  String get challengeWhy => "It's a bit more than a normal month for you.";
  @override
  String get accept => "I'm in";
  @override
  String get another => 'Another';
  @override
  String get notThisMonth => 'Not this month';
  @override
  String challengeProgress(String value, int target) => '$value of $target';
  @override
  String daysLeft(int n) => n == 1 ? '1 day left' : '$n days left';
  @override
  String get challengeDone => 'Challenge complete!';
  @override
  String get challengeDeclined => 'Done, no challenge this month';
  @override
  String get leaveChallenge => 'Leave the challenge';
}
