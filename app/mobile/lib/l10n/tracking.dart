/// Seguimiento corporal: tendencia del peso, revisión semanal, medidas por lado, fotos con
/// guía y lo que se decide no mostrar.
library;

import '../core/body/measurements.dart';
import '../core/body/photos.dart';

class TrackingTexts {
  const TrackingTexts();

  // --- Tendencia ---
  String get trend => 'Tendencia';
  String trendOf(String kg) => 'tendencia $kg';
  String get trendInfo => 'Qué es la tendencia';
  String get trendWhy => 'Tu peso sube y baja de un día a otro por el agua, la sal o la comida. La tendencia es un promedio que da más valor a los últimos días, y muestra hacia dónde vas de verdad. Cada registro la mueve un 10 % de la diferencia.';

  // --- Revisión semanal ---
  String get review => 'Revisión de la semana';
  String reviewReady(String from, String to) => 'Semana del $from al $to';
  String get seeReview => 'Ver revisión';
  String reviewed(bool changed) => changed ? 'Revisada: usas las metas nuevas' : 'Revisada: sigues con tus metas';
  String get food => 'Comida';
  String loggedDays(int n) => '$n de 7 días anotados';
  String average(String kcal) => 'Promedio de $kcal kcal en esos días';
  String get weight => 'Peso';
  String weightChange(String change, String kg) => '$change kg en la semana, con la tendencia en $kg kg';
  String weightSteady(String kg) => 'Estable, con la tendencia en $kg kg';
  String get noWeight => 'Sin pesajes suficientes para ver el cambio de la semana.';
  String get expenditure => 'Gasto diario';
  String expenditureOf(String kcal) => 'Cerca de $kcal kcal';
  String expenditureWhy(int days) => 'Medido con tus registros de las últimas 4 semanas: lo que comiste en $days días y cómo se movió tu peso.';
  String get missing => 'Todavía no se puede medir';
  String missingFood(int n) => n == 1 ? 'Falta 1 día con comida anotada' : 'Faltan $n días con comida anotada';
  String missingWeights(int n) => n == 1 ? 'Falta 1 pesaje' : 'Faltan $n pesajes';
  String missingSpan(int days) => 'Los pesajes deben abarcar al menos 14 días: llevas $days';
  String get missingWhole => 'Lo anotado no calza con cómo se movió tu peso: puede que falten comidas en varios días';
  String get missingWhy => 'Mientras tanto tus metas no cambian: con pocos datos, un ajuste sería una adivinanza.';
  String get goals => 'Metas';
  String get goalsFine => 'Tus metas siguen bien. No hay nada que cambiar.';
  String get goalsRaise => 'Te conviene comer un poco más.';
  String get goalsLower => 'Te conviene comer un poco menos.';
  String proposal(String from, String to) => 'De $from a $to kcal al día';
  String proposalWhy(String goal) => 'Es lo que corresponde a tu gasto y a tu objetivo de $goal.';
  String limited(int kcal) => 'El cambio se hace de a poco: a lo más $kcal kcal por semana.';
  String get floored => 'No bajamos de lo que tu cuerpo gasta en reposo.';
  String get tooFast => 'Bajas más de 1 % de tu peso por semana. Más lento conservas mejor el músculo.';
  String get useNew => 'Usar las metas nuevas';
  String get keepMine => 'Seguir con las mías';
  String get understood => 'Entendido';
  String get goalsKept => 'Tus metas no cambian';
  String get goalsChanged => 'Metas actualizadas';

  // --- Medidas ---
  String side(Side s) => s == Side.left ? 'Izquierda' : 'Derecha';
  String sideShort(Side s) => s == Side.left ? 'izq.' : 'der.';
  String get bothSides => 'Promedio';
  String bySide(String left, String right) => 'izq. $left · der. $right';
  String get measuredOn => 'Fecha';

  // --- Fotos ---
  String pose(PhotoPose p) => switch (p) { PhotoPose.front => 'Frente', PhotoPose.side => 'Lado', PhotoPose.back => 'Espalda' };
  String get noPose => 'Sin pose';
  String get photoTips => 'Apoya el teléfono a la altura del ombligo y ponte dentro de la silueta. Usa siempre la misma luz, distancia y hora.';
  String get takePhoto => 'Sacar foto';
  String get fromLibrary => 'Elegir de la galería';
  String get retake => 'Repetir';
  String get savePhoto => 'Guardar foto';
  String get lastPose => 'Se muestra tu última foto de esta pose para repetir el encuadre.';
  String get cancel => 'Cancelar';
  String get timer => 'Temporizador';
  String get flipCamera => 'Cambiar de cámara';
  String get previousPhoto => 'Foto anterior';
  String get compareHint => 'Desliza para comparar';
  String get compareSlider => 'Divisor entre antes y ahora';
  String percentNow(int n) => '$n % ahora';
  String get choosePose => 'Pose';
  String get needTwo => 'Con dos fotos de la misma pose podrás compararlas.';

  // --- Lo que se ve ---
  String get whatYouSee => 'Lo que se ve';
  String get showKcal => 'Calorías';
  String get showKcalHint => 'Si las apagas, sigues anotando y ves solo los nutrientes.';
  String get showWeight => 'Mi peso';
  String get showWeightHint => 'Si lo apagas, sigues anotándolo sin ver el número.';
  String get lockBody => 'Proteger fotos y medidas';
  String get lockBodyHint => 'Pide Face ID, Touch ID o el código para verlas.';
  String get unlockReason => 'Para ver tus fotos y medidas';
  String get locked => 'Fotos y medidas protegidas';
  String get unlock => 'Desbloquear';
  String get lockUnavailable => 'Este dispositivo no tiene un código configurado.';
  String proteinFigure(String grams) => '$grams g de proteína';
  String nutrientFigure(String grams, String nutrient) => '$grams g de $nutrient';
  String forGoal(String goal) => 'Para $goal';
  String lastLogged(String when) => 'Último registro: $when';
  String get lastEntry => 'Último registro';
  String get weightSaved => 'Peso de hoy guardado';
  String bodyShare(int percent) => 'De tu peso cuenta el $percent %.';
  String get weightHidden => 'Tu peso está oculto';
  String get weightHiddenHint => 'Lo que anotes se guarda igual, y sirve para medir tu gasto.';
  String get show => 'Mostrar';
  String get logIt => 'Anotar';
}

class TrackingTextsEn implements TrackingTexts {
  const TrackingTextsEn();

  @override
  String get trend => 'Trend';
  @override
  String trendOf(String kg) => 'trend $kg';
  @override
  String get trendInfo => 'What the trend is';
  @override
  String get trendWhy => 'Your weight goes up and down from one day to the next because of water, salt or food. The trend is an average that gives more value to recent days, and shows where you are really heading. Each entry moves it by 10% of the difference.';

  @override
  String get review => 'Week in review';
  @override
  String reviewReady(String from, String to) => 'Week of $from to $to';
  @override
  String get seeReview => 'See review';
  @override
  String reviewed(bool changed) => changed ? "Reviewed: you're using the new goals" : 'Reviewed: you kept your goals';
  @override
  String get food => 'Food';
  @override
  String loggedDays(int n) => '$n of 7 days logged';
  @override
  String average(String kcal) => 'Average of $kcal kcal on those days';
  @override
  String get weight => 'Weight';
  @override
  String weightChange(String change, String kg) => '$change kg this week, with the trend at $kg kg';
  @override
  String weightSteady(String kg) => 'Steady, with the trend at $kg kg';
  @override
  String get noWeight => "Not enough weigh-ins to see this week's change.";
  @override
  String get expenditure => 'Daily expenditure';
  @override
  String expenditureOf(String kcal) => 'About $kcal kcal';
  @override
  String expenditureWhy(int days) => 'Measured with your last 4 weeks of logs: what you ate on $days days and how your weight moved.';
  @override
  String get missing => "It can't be measured yet";
  @override
  String missingFood(int n) => n == 1 ? '1 more day of logged food needed' : '$n more days of logged food needed';
  @override
  String missingWeights(int n) => n == 1 ? '1 more weigh-in needed' : '$n more weigh-ins needed';
  @override
  String missingSpan(int days) => 'Weigh-ins must cover at least 14 days: you have $days';
  @override
  String get missingWhole => "What you logged doesn't match how your weight moved: some days may be missing meals";
  @override
  String get missingWhy => "Your goals won't change in the meantime: with little data, an adjustment would be a guess.";
  @override
  String get goals => 'Goals';
  @override
  String get goalsFine => 'Your goals are still right. Nothing to change.';
  @override
  String get goalsRaise => 'You should eat a bit more.';
  @override
  String get goalsLower => 'You should eat a bit less.';
  @override
  String proposal(String from, String to) => 'From $from to $to kcal a day';
  @override
  String proposalWhy(String goal) => 'It matches your expenditure and your goal to $goal.';
  @override
  String limited(int kcal) => 'Changes are gradual: $kcal kcal a week at most.';
  @override
  String get floored => "We don't go below what your body uses at rest.";
  @override
  String get tooFast => "You're losing more than 1% of your weight per week. Going slower helps you keep muscle.";
  @override
  String get useNew => 'Use the new goals';
  @override
  String get keepMine => 'Keep mine';
  @override
  String get understood => 'Got it';
  @override
  String get goalsKept => 'Your goals stay the same';
  @override
  String get goalsChanged => 'Goals updated';

  @override
  String side(Side s) => s == Side.left ? 'Left' : 'Right';
  @override
  String sideShort(Side s) => s == Side.left ? 'left' : 'right';
  @override
  String get bothSides => 'Average';
  @override
  String bySide(String left, String right) => 'left $left · right $right';
  @override
  String get measuredOn => 'Date';

  @override
  String pose(PhotoPose p) => switch (p) { PhotoPose.front => 'Front', PhotoPose.side => 'Side', PhotoPose.back => 'Back' };
  @override
  String get noPose => 'No pose';
  @override
  String get photoTips => 'Prop your phone at belly button height and stand inside the outline. Always use the same light, distance and time of day.';
  @override
  String get takePhoto => 'Take photo';
  @override
  String get fromLibrary => 'Choose from library';
  @override
  String get retake => 'Retake';
  @override
  String get savePhoto => 'Save photo';
  @override
  String get lastPose => 'Your last photo in this pose is shown so you can match the framing.';
  @override
  String get cancel => 'Cancel';
  @override
  String get timer => 'Timer';
  @override
  String get flipCamera => 'Switch camera';
  @override
  String get previousPhoto => 'Previous photo';
  @override
  String get compareHint => 'Slide to compare';
  @override
  String get compareSlider => 'Divider between before and now';
  @override
  String percentNow(int n) => '$n% now';
  @override
  String get choosePose => 'Pose';
  @override
  String get needTwo => 'With two photos in the same pose you can compare them.';

  @override
  String get whatYouSee => 'What you see';
  @override
  String get showKcal => 'Calories';
  @override
  String get showKcalHint => 'When off, you keep logging and see only the nutrients.';
  @override
  String get showWeight => 'My weight';
  @override
  String get showWeightHint => 'When off, you keep logging it without seeing the number.';
  @override
  String get lockBody => 'Protect photos and measurements';
  @override
  String get lockBodyHint => 'Asks for Face ID, Touch ID or your passcode to see them.';
  @override
  String get unlockReason => 'To see your photos and measurements';
  @override
  String get locked => 'Photos and measurements are protected';
  @override
  String get unlock => 'Unlock';
  @override
  String get lockUnavailable => "This device doesn't have a passcode set.";
  @override
  String proteinFigure(String grams) => '$grams g of protein';
  @override
  String nutrientFigure(String grams, String nutrient) => '$grams g of $nutrient';
  @override
  String forGoal(String goal) => 'To $goal';
  @override
  String lastLogged(String when) => 'Last entry: $when';
  @override
  String get lastEntry => 'Last entry';
  @override
  String get weightSaved => "Today's weight saved";
  @override
  String bodyShare(int percent) => '$percent% of your body weight counts.';
  @override
  String get weightHidden => 'Your weight is hidden';
  @override
  String get weightHiddenHint => 'What you log is still saved, and it helps measure your expenditure.';
  @override
  String get show => 'Show';
  @override
  String get logIt => 'Log it';
}
