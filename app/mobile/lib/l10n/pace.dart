/// Ritmo del día: si lo comido va acorde a lo que se busca, sin nota (R24.7).
library;

class PaceTexts {
  const PaceTexts();

  // --- Estado ---
  String get empty => 'Sin registros';
  String get behind => 'Vas un poco atrás';
  String get onPace => 'Vas al ritmo';
  String get ahead => 'Vas por delante';
  String get inRangeToday => 'Llegaste a tu rango';
  String get inRange => 'Día en rango';
  String get over => 'Pasaste tu rango';
  String get under => 'Quedaste bajo tu rango';
  String get incomplete => 'Día incompleto';

  // --- Detalle ---
  String get firstMeal => 'Anota tu primera comida del día.';
  String left(String min, String max) => 'Te quedan entre $min y $max kcal.';
  String canAdd(String max) => 'Puedes sumar hasta $max kcal.';
  String excess(String n) => '$n kcal sobre tu rango. Un día no cambia tu avance.';
  String short(String n) => 'Faltaron $n kcal para tu rango.';
  String get notJudged => 'Hay muy poco anotado, así que no se evalúa.';
  String usualNow(String low, String high) => 'A esta hora sueles llevar entre $low y $high kcal.';
  String commonNow(String low, String high) => 'A esta hora se suele llevar entre $low y $high kcal.';

  /// Lo que falta: "Te faltan 45 g de proteína.".
  String missing(String amount, String nutrient) => 'Te faltan $amount de $nutrient.';
  String missingOnDay(String amount, String nutrient) => 'Faltaron $amount de $nutrient.';

  /// "160 g de Atún en agua aportan 31 g.".
  String foodAdds(String grams, String food, String amount) => '$grams de $food aportan $amount.';
  String recipeAdds(String recipe, String amount) => 'Una porción como la última de $recipe aporta $amount.';

  // --- Barra ---
  String range(String min, String max) => 'Tu rango: $min a $max kcal';
  String barLabel(String eaten, String min, String max) => 'Llevas $eaten kcal. Tu rango va de $min a $max kcal.';

  // --- Semana ---
  String daysInRange(int n) => switch (n) {
        0 => 'Aún no hay días en rango esta semana',
        1 => '1 día en rango esta semana',
        _ => '$n días en rango esta semana',
      };

  // --- Ocultar ---
  String get options => 'Opciones del ritmo';
  String get hide => 'Ocultar el ritmo';
  String get hidden => 'Listo. Puedes volver a verlo en Ajustes.';
  String get setting => 'Ritmo del día';
  String get settingHint => 'Dice cómo vas con tu comida y qué te falta. Apagado, solo ves lo que anotaste.';
  String logMeal(String meal) => 'Registrar ${meal.toLowerCase()}';
}

class PaceTextsEn implements PaceTexts {
  const PaceTextsEn();

  @override
  String get empty => 'Nothing logged';
  @override
  String get behind => "You're a little behind";
  @override
  String get onPace => "You're on pace";
  @override
  String get ahead => "You're ahead";
  @override
  String get inRangeToday => 'You reached your range';
  @override
  String get inRange => 'Day in range';
  @override
  String get over => 'You went over your range';
  @override
  String get under => 'You ended below your range';
  @override
  String get incomplete => 'Incomplete day';

  @override
  String get firstMeal => 'Log your first meal of the day.';
  @override
  String left(String min, String max) => 'You have $min to $max kcal left.';
  @override
  String canAdd(String max) => 'You can add up to $max kcal.';
  @override
  String excess(String n) => "$n kcal over your range. One day doesn't change your progress.";
  @override
  String short(String n) => 'You were $n kcal short of your range.';
  @override
  String get notJudged => "Very little was logged, so it isn't rated.";
  @override
  String usualNow(String low, String high) => 'By this time you usually have $low to $high kcal.';
  @override
  String commonNow(String low, String high) => 'By this time people usually have $low to $high kcal.';

  @override
  String missing(String amount, String nutrient) => 'You still need $amount of $nutrient.';
  @override
  String missingOnDay(String amount, String nutrient) => 'You were $amount of $nutrient short.';
  @override
  String foodAdds(String grams, String food, String amount) => '$grams of $food adds $amount.';
  @override
  String recipeAdds(String recipe, String amount) => 'A serving of $recipe like your last one adds $amount.';

  @override
  String range(String min, String max) => 'Your range: $min to $max kcal';
  @override
  String barLabel(String eaten, String min, String max) => "You've had $eaten kcal. Your range goes from $min to $max kcal.";

  @override
  String daysInRange(int n) => switch (n) {
        0 => 'No days in range this week yet',
        1 => '1 day in range this week',
        _ => '$n days in range this week',
      };

  @override
  String get options => 'Pace options';
  @override
  String get hide => 'Hide the pace';
  @override
  String get hidden => 'Done. You can bring it back in Settings.';
  @override
  String get setting => 'Daily pace';
  @override
  String get settingHint => "Tells you how your eating is going and what's missing. When off, you only see what you logged.";
  @override
  String logMeal(String meal) => 'Log ${meal.toLowerCase()}';
}
