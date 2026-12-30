/// Registrar comida: búsqueda, cantidades, comidas guardadas, ideas y agua propia.
library;

import '../core/nutrition/amounts.dart';
import '../core/nutrition/food_search.dart';

String _n(int n, String one, String many) => '$n ${n == 1 ? one : many}';

class MealTexts {
  const MealTexts();

  // --- Buscar mientras se escribe ---
  String get searchHint => 'Busca o escribe: arroz 150g';
  String get clear => 'Borrar lo escrito';
  String get barcode => 'Código';
  String get photo => 'Foto';
  String get words => 'Palabras';
  String get list => 'Lista';
  String get onlyCalories => 'Solo calorías';
  String get otherWays => 'Otras formas de registrar';
  String filter(FoodFilter f) => switch (f) {
        FoodFilter.all => 'Todo',
        FoodFilter.favorites => 'Favoritos',
        FoodFilter.meals => 'Comidas',
        FoodFilter.recipes => 'Recetas',
        FoodFilter.own => 'Propios',
      };
  String get filterLabel => 'Qué buscar';
  String emptyFilter(FoodFilter f) => switch (f) {
        FoodFilter.all => 'Lo que registres quedará aquí para anotarlo con un toque.',
        FoodFilter.favorites => 'Marca con una estrella lo que comes seguido.',
        FoodFilter.meals => 'Guarda una comida completa desde el diario, con el menú ⋮ de esa comida.',
        FoodFilter.recipes => 'Tus recetas aparecen aquí para registrarlas por porciones.',
        FoodFilter.own => 'Los alimentos que crees aparecen aquí.',
      };
  String get startTitle => 'Escribe lo primero que comiste';
  String get usual => 'Lo que sueles registrar';
  String get results => 'Resultados';
  String add(String name, String amount) => 'Agregar $name, $amount';
  String readAsList(int n) => 'Leer como lista: $n alimentos';
  String searchOnline(String query) => 'Buscar «$query» en Open Food Facts';
  String get searchOnlineHint => 'Productos envasados. Se envía solo lo que escribiste.';
  String get onlineResults => 'De Open Food Facts';
  String get onlineReview => 'Compara los valores con el envase antes de guardar.';
  String nothingOnline(String query) => 'No hay productos para «$query».';
  String added(String name) => '$name agregado';
  String addedMany(int n) => _n(n, 'alimento agregado', 'alimentos agregados');
  String get done => 'Listo';
  String target(String meal) => 'Se anota en $meal. Cambiar';
  String loggedHere(int n) => _n(n, 'alimento', 'alimentos');
  String get writeList => 'Escribir una lista';
  String get backToSearch => 'Volver a buscar';

  // --- Cantidad, comida y día ---
  String measure(Measure m, String Function(String stored) portion) => switch (m.kind) {
        MeasureKind.grams => 'g',
        MeasureKind.ml => 'ml',
        MeasureKind.portion => portion(m.name!),
        MeasureKind.serving => 'porción',
      };
  String weighs(String measure, String grams) => '1 $measure = $grams g';
  String get amount => 'Cantidad';
  String get less => 'Menos';
  String get more => 'Más';
  String get when => 'Cuándo';
  String get editEntry => 'Corregir registro';
  String get changeFood => 'Cambiar alimento';
  String get addEntry => 'Agregar';
  String get saveChanges => 'Guardar cambios';
  String get changesSaved => 'Registro corregido';
  String movedTo(String date) => 'Registro movido al $date';
  String edit(String name) => 'Corregir $name';
  String get notInCatalog => 'No está en el catálogo: se ajusta según lo que tenía anotado.';

  // --- Solo calorías ---
  String get freeTitle => 'Anotar calorías';
  String get freeHint => 'Para cuando sabes las calorías, pero no el alimento. Lo que dejes vacío queda en 0.';
  String get freeName => 'Nombre (opcional)';
  String get freeNameExample => 'Ej.: almuerzo en el casino';
  String get freeDefault => 'Comida';
  String fromMacros(int kcal) => 'Según los macros: $kcal kcal';
  String get needCalories => 'Escribe las calorías o los macros.';

  // --- Comidas del diario ---
  String addTo(String meal) => 'Agregar a $meal';
  String mealOptions(String meal) => 'Opciones de $meal';
  String get saveAsMeal => 'Guardar como comida';
  String get copyToToday => 'Copiar a hoy';
  String get deleteMeal => 'Borrar esta comida';
  String mealDeleted(String meal) => '$meal: registros borrados';
  String get usualHere => 'Lo de siempre';
  String get yesterday => 'Ayer';
  String get repeat => 'Repetir';
  String repeatIn(String meal) => 'Repetir en $meal';

  // --- Comidas guardadas ---
  String get saveMealTitle => 'Guardar comida';
  String get saveMealHint => 'Queda en Registrar para anotarla completa con un toque.';
  String get mealName => 'Nombre';
  String get mealNameExample => 'Ej.: Desayuno de siempre';
  String mealSaved(String name) => '«$name» guardada';
  String mealRemoved(String name) => '«$name» borrada';
  String mealItems(int n) => _n(n, 'alimento', 'alimentos');
  String get wholeMeal => 'Comida completa';
  String get howMuch => 'Cuánto comiste';
  String factor(double f) => switch (f) { 0.5 => 'La mitad', 1 => 'Completa', 1.5 => 'Una y media', _ => 'Doble' };
  String get removeMeal => 'Borrar comida guardada';
  String get editMeal => 'Editar';
  String logMeal(int n) => 'Registrar ${_n(n, 'alimento', 'alimentos')}';

  // --- Ideas que calzan ---
  String get ideas => 'Calza con lo que te falta';
  String ideasFor(String meal) => 'Para $meal';
  String get ideasInfo => 'Cómo se eligen';
  String ideaLine(String kcal, String grams, String nutrient) => '$kcal kcal · $grams g de $nutrient';
  String get ideasWhy => 'Se comparan tus recetas, tus comidas guardadas y las que repites con las calorías que quedan para esta comida y el nutriente que va más atrás.';
  String get oneServing => '1 porción';

  // --- Recetas ---
  String get logRecipe => 'Registrar receta';
  String logNamed(String name) => 'Registrar $name';

  // --- Revisión del asistente ---
  String get addFood => 'Agregar alimento';
  String replace(String name) => 'Cambiar $name por otro';

  // --- Metas ---
  String get suggested => 'Sugeridas para ti';
  String suggestedWhy(String tdee, String goal) => 'Con tu gasto estimado de $tdee kcal y tu objetivo de $goal.';
  String get useSuggested => 'Usar estas metas';
  String get usingSuggested => 'Son las que usas';
  String get needProfile => 'Con tu estatura, edad, sexo y peso podemos sugerirte metas.';
  String get completeProfile => 'Completar mis datos';
  String get yourGoals => 'Tus metas';
  String get fineTune => 'Ajustar a mano';
  String get fineTuneHint => 'Mínimo y máximo de cada nutriente.';

  // --- Agua ---
  String get otherAmount => 'Otra cantidad';
  String get waterAmount => 'Cuánta agua (ml)';
  String get keepAsButton => 'Dejarla como botón';
  String get waterButtons => 'Tus vasos y botellas';
  String get waterButtonsHint => 'Hasta cuatro, para anotarlos con un toque.';
  String removeWater(int ml) => 'Quitar $ml ml';
  String get waterOptions => 'Opciones del agua';
  String get fixWater => 'Corregir el total';
  String fixWaterHint(String total) => 'Este día llevas $total anotados.';
  String get waterTotal => 'Total del día (ml)';
}

class MealTextsEn implements MealTexts {
  const MealTextsEn();

  @override
  String get searchHint => 'Search or type: rice 150g';
  @override
  String get clear => 'Clear';
  @override
  String get barcode => 'Barcode';
  @override
  String get photo => 'Photo';
  @override
  String get words => 'Words';
  @override
  String get list => 'List';
  @override
  String get onlyCalories => 'Just calories';
  @override
  String get otherWays => 'Other ways to log';
  @override
  String filter(FoodFilter f) => switch (f) {
        FoodFilter.all => 'All',
        FoodFilter.favorites => 'Favorites',
        FoodFilter.meals => 'Meals',
        FoodFilter.recipes => 'Recipes',
        FoodFilter.own => 'Mine',
      };
  @override
  String get filterLabel => 'What to search';
  @override
  String emptyFilter(FoodFilter f) => switch (f) {
        FoodFilter.all => 'What you log stays here, so you can add it with one tap.',
        FoodFilter.favorites => 'Star the things you eat often.',
        FoodFilter.meals => 'Save a whole meal from the diary, using the ⋮ menu of that meal.',
        FoodFilter.recipes => 'Your recipes show up here so you can log them by the serving.',
        FoodFilter.own => 'Foods you create show up here.',
      };
  @override
  String get startTitle => 'Type the first thing you ate';
  @override
  String get usual => 'What you usually log';
  @override
  String get results => 'Results';
  @override
  String add(String name, String amount) => 'Add $name, $amount';
  @override
  String readAsList(int n) => 'Read as a list: $n foods';
  @override
  String searchOnline(String query) => 'Search “$query” on Open Food Facts';
  @override
  String get searchOnlineHint => 'Packaged products. Only what you typed is sent.';
  @override
  String get onlineResults => 'From Open Food Facts';
  @override
  String get onlineReview => 'Check the values against the package before saving.';
  @override
  String nothingOnline(String query) => 'No products for “$query”.';
  @override
  String added(String name) => '$name added';
  @override
  String addedMany(int n) => _n(n, 'food added', 'foods added');
  @override
  String get done => 'Done';
  @override
  String target(String meal) => 'Logged under $meal. Change';
  @override
  String loggedHere(int n) => _n(n, 'food', 'foods');
  @override
  String get writeList => 'Type a list';
  @override
  String get backToSearch => 'Back to search';

  @override
  String measure(Measure m, String Function(String stored) portion) => switch (m.kind) {
        MeasureKind.grams => 'g',
        MeasureKind.ml => 'ml',
        MeasureKind.portion => portion(m.name!),
        MeasureKind.serving => 'serving',
      };
  @override
  String weighs(String measure, String grams) => '1 $measure = $grams g';
  @override
  String get amount => 'Amount';
  @override
  String get less => 'Less';
  @override
  String get more => 'More';
  @override
  String get when => 'When';
  @override
  String get editEntry => 'Edit entry';
  @override
  String get changeFood => 'Change food';
  @override
  String get addEntry => 'Add';
  @override
  String get saveChanges => 'Save changes';
  @override
  String get changesSaved => 'Entry updated';
  @override
  String movedTo(String date) => 'Entry moved to $date';
  @override
  String edit(String name) => 'Edit $name';
  @override
  String get notInCatalog => "It isn't in the catalog: it scales from what was logged.";

  @override
  String get freeTitle => 'Log calories';
  @override
  String get freeHint => 'For when you know the calories but not the food. Anything you leave empty counts as 0.';
  @override
  String get freeName => 'Name (optional)';
  @override
  String get freeNameExample => 'E.g. lunch at the cafeteria';
  @override
  String get freeDefault => 'Meal';
  @override
  String fromMacros(int kcal) => 'From the macros: $kcal kcal';
  @override
  String get needCalories => 'Type the calories or the macros.';

  @override
  String addTo(String meal) => 'Add to $meal';
  @override
  String mealOptions(String meal) => 'Options for $meal';
  @override
  String get saveAsMeal => 'Save as a meal';
  @override
  String get copyToToday => 'Copy to today';
  @override
  String get deleteMeal => 'Delete this meal';
  @override
  String mealDeleted(String meal) => '$meal: entries deleted';
  @override
  String get usualHere => 'Your usual';
  @override
  String get yesterday => 'Yesterday';
  @override
  String get repeat => 'Repeat';
  @override
  String repeatIn(String meal) => 'Repeat for $meal';

  @override
  String get saveMealTitle => 'Save meal';
  @override
  String get saveMealHint => 'It stays in Log so you can add all of it with one tap.';
  @override
  String get mealName => 'Name';
  @override
  String get mealNameExample => 'E.g. My usual breakfast';
  @override
  String mealSaved(String name) => '“$name” saved';
  @override
  String mealRemoved(String name) => '“$name” deleted';
  @override
  String mealItems(int n) => _n(n, 'food', 'foods');
  @override
  String get wholeMeal => 'Whole meal';
  @override
  String get howMuch => 'How much you had';
  @override
  String factor(double f) => switch (f) { 0.5 => 'Half', 1 => 'All of it', 1.5 => 'One and a half', _ => 'Double' };
  @override
  String get removeMeal => 'Delete saved meal';
  @override
  String get editMeal => 'Edit';
  @override
  String logMeal(int n) => 'Log ${_n(n, 'food', 'foods')}';

  @override
  String get ideas => "Fits what's left";
  @override
  String ideasFor(String meal) => 'For $meal';
  @override
  String get ideasInfo => 'How they are picked';
  @override
  String ideaLine(String kcal, String grams, String nutrient) => '$kcal kcal · $grams g of $nutrient';
  @override
  String get ideasWhy => 'Your recipes, your saved meals and the ones you repeat are compared with the calories left for this meal and the nutrient that is furthest behind.';
  @override
  String get oneServing => '1 serving';

  @override
  String get logRecipe => 'Log recipe';
  @override
  String logNamed(String name) => 'Log $name';

  @override
  String get addFood => 'Add food';
  @override
  String replace(String name) => 'Change $name';

  @override
  String get suggested => 'Suggested for you';
  @override
  String suggestedWhy(String tdee, String goal) => 'From your estimated expenditure of $tdee kcal and your goal to $goal.';
  @override
  String get useSuggested => 'Use these goals';
  @override
  String get usingSuggested => "You're using them";
  @override
  String get needProfile => 'With your height, age, sex and weight we can suggest goals.';
  @override
  String get completeProfile => 'Complete my details';
  @override
  String get yourGoals => 'Your goals';
  @override
  String get fineTune => 'Adjust by hand';
  @override
  String get fineTuneHint => 'Minimum and maximum for each nutrient.';

  @override
  String get otherAmount => 'Other amount';
  @override
  String get waterAmount => 'How much water (ml)';
  @override
  String get keepAsButton => 'Keep it as a button';
  @override
  String get waterButtons => 'Your glasses and bottles';
  @override
  String get waterButtonsHint => 'Up to four, to log them with one tap.';
  @override
  String removeWater(int ml) => 'Remove $ml ml';
  @override
  String get waterOptions => 'Water options';
  @override
  String get fixWater => 'Fix the total';
  @override
  String fixWaterHint(String total) => 'You have logged $total on this day.';
  @override
  String get waterTotal => 'Total for the day (ml)';
}
