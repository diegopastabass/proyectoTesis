/// Diario, registro de comidas, alimentos, recetas y objetivos.
library;

import 'format.dart';

class NutritionTexts {
  const NutritionTexts();

  // --- Listas, copias y medidas ---
  String andMore(String names, int more) => '$names y $more más';
  String copyCount(int n, String? date) => 'Copiar $n a ${date ?? 'hoy'}';
  String servingsShort(String n) => '$n porc.';
  String get pickFood => 'Elegir alimento';
  String get perServing => 'porción';
  String get listExample => 'Arroz 100g\n1 Tomate mediano\nHuevos x3\nAtún 150g';
  String get recipeExample => 'Avena con plátano y leche';
  String toSave(List<String> missing) => 'Para guardar, ${const FormatTexts().list(missing)}.';
  String measureHint(String stored) => switch (stored) {
        'unidad' => '1 pieza: un huevo, una manzana…',
        'pequeño' => '"1 tomate pequeño"',
        'mediano' => '"1 tomate mediano"',
        'grande' => '"1 tomate grande"',
        'taza' => '"2 tazas de arroz"',
        'vaso' => '"1 vaso de leche"',
        'cda' => 'cucharada',
        'cdta' => 'cucharadita',
        'rebanada' => 'rebanada o lámina',
        'lata' => '"1 lata de atún"',
        'scoop' => 'medida de proteína en polvo',
        'porción' => '"2 porciones"',
        _ => 'solo líquidos: cuánto pesa 1 ml (agua = 1)',
      };
  String removePortion(String name) => 'Quitar $name';
  String assumed(String grams) => '$grams g (supuesto)';
  String get scanCode => 'Escanear código';
  String get flashlight => 'Linterna';
  String get noCamera => 'Sin permiso para usar la cámara. Actívalo en Ajustes › NutriApp, o escribe el código abajo.';
  String get cameraFailed => 'No se pudo abrir la cámara (el simulador no tiene). Escribe el código abajo.';
  String get orTypeCode => 'O escribe el código';
  String get dayTargets => 'Metas del día';
  String get followTraining => 'Seguir mi entrenamiento';
  String get followTrainingHint => 'Más comida los días que entrenas y menos los de descanso. La semana suma lo mismo.';
  String get targetPreview => 'Así quedaría';
  String get carbsUnit => 'g de carbohidratos';
  String get yourUsualTarget => 'Tu meta de siempre';
  String get weekBalance => 'Reparto de la semana';
  String get outingDone => 'Cardio de este día';
  String get outingPlanned => 'Cardio planificado';
  String get othersSame => 'Proteína, grasa y fibra no cambian.';
  String get noTraining => 'Día de descanso';
  String get noTrainingHint => 'Baja solo lo que otros días subió, y nunca queda por debajo de lo que tu cuerpo gasta en reposo.';
  String get noWeight => 'Falta tu peso';
  String get noWeightHint => 'Con él se estima el gasto de cada entrenamiento.';
  String get beforeTraining => 'Antes de entrenar';
  String get beforeNormal => 'Basta con tus comidas de siempre. Si llevas más de 3 horas sin comer, un plátano o un pan.';
  String beforeLong(String min, String max) => 'De $min a $max g de carbohidratos entre 1 y 4 horas antes, con poca grasa y fibra. Mientras más cerca, menos.';
  String get duringTraining => 'Durante';
  String duringLong(String min, String max) => 'De $min a $max g de carbohidratos por hora, y agua según la sed.';
  String get afterTraining => 'Después';
  String afterProtein(String min, String max) => 'De $min a $max g de proteína en las 2 horas siguientes, con carbohidratos.';
  String get carbGuide => 'Guía para deportistas';
  String carbGuideHint(int min, int max, String grams) => 'Para un día así se recomiendan de $min a $max g de carbohidratos por kilo, unos $grams g para ti. Es una referencia general: tu meta depende también de si quieres subir, mantener o bajar.';
  String targetUp(String kcal, String why) => 'Hoy tu meta sube $kcal kcal: $why';
  String targetDown(String kcal) => 'Hoy tu meta baja $kcal kcal: es día de descanso';
  String targetUpCarbs(String grams, String why) => 'Hoy conviene comer $grams g más de carbohidratos: $why';
  String targetDownCarbs(String grams) => 'Hoy conviene comer $grams g menos de carbohidratos: es día de descanso';
  String get targetSame => 'Hoy tu meta es la de siempre';
  String get offerFollow => 'Ajusta tu comida a lo que entrenas';
  String get trainingEnergy => 'El gasto de fuerza ya está en tu meta: solo cambia de día. El del cardio se suma.';
  String get trainingEnergyAll => 'El gasto de tus entrenamientos ya está en tu meta: solo cambia de día.';
  String weekTargetsLabel(String days) => 'Meta de cada día de la semana: $days';
  String get suggestionsNotDiet => 'Son sugerencias y no una dieta. Ante una condición de salud, consulta a un profesional.';
  String get mealNoteExample => 'Por ejemplo: me cayó pesada antes de entrenar.';
  String get mealNoteSample => 'Me cayó un poco pesada. La próxima vez como menos arroz antes de entrenar.';
  String get copyFromDay => 'Copiar de otro día';
  String get copyMeals => 'Copiar comidas';
  String get logMeal => 'Registrar comida';
  String get oneWithoutFiber => 'Un alimento no trae su fibra: puede ser más.';
  String someWithoutFiber(int count) => '$count alimentos no traen su fibra: puede ser más.';
  String dayTotal(String kcal) => 'Total del día: $kcal kcal';
  String entryDeleted(String name) => '«$name» eliminado';
  String entriesCopied(int count) => '$count ${count == 1 ? 'registro copiado' : 'registros copiados'}';
  String get copy => 'Copiar';
  String get from => 'Desde';
  String get noEntriesThatDay => 'Sin registros ese día';
  String get pickAnotherDay => 'Elige otro día con las flechas.';
  String get nothingToCopy => 'Nada que copiar';
  String get onTheGo => 'En ruta';
  String deleteEntry(String name) => 'Eliminar $name';
  String yourOuting(String outing) => 'tu $outing';
  String yourRoutes(int count) => 'tus $count rutas';
  String get targetWithRoute => 'Meta con tu ruta';
  String get routeBonusHelp => 'Lo que gastaste en la ruta se suma a tu meta de hoy, sobre todo en carbohidratos: son el combustible del ejercicio y de la recuperación. Lo que comiste en ruta ya está contado dentro de esa energía, así que no se descuenta de tu día.\n\nSe cuenta el gasto neto (sin el reposo, que ya está en tu gasto diario), estimado con tu peso y la velocidad de la ruta. Puedes desactivarlo en Ajustes › Rutas.';
  String targetGoesUp(String kcal, String what) => 'Tu meta sube +$kcal kcal por $what';
  String get labelPhoto => 'Foto de la tabla nutricional';
  String get labelUnreadable => 'No se pudo leer la tabla. Prueba con una foto más cercana y derecha.';
  String get labelRead => 'Etiqueta leída por el asistente. Compara los valores con el envase antes de guardar.';
  String get labelFailed => 'No se pudo leer la etiqueta.';
  String get badBarcode => 'El código de barras no es válido: revisa los dígitos.';
  String checkValue(String nutrient) => 'Revisa el valor de $nutrient.';
  String get macrosOver100 => 'La suma de proteína, carbohidratos y grasa supera 100 g por 100 g.';
  String get foodUpdated => 'Alimento actualizado';
  String get foodCreated => 'Alimento creado';
  String get editFood => 'Editar alimento';
  String get newFood => 'Nuevo alimento';
  String get barcodeOptional => 'Código de barras (opcional)';
  String get scanOrType => 'Escanéalo o escríbelo';
  String get scanWithCamera => 'Escanear con la cámara';
  String get readLabelPhoto => 'Leer la tabla nutricional con una foto';
  String get searchOff => 'Buscar datos en Open Food Facts';
  String get searchingOff => 'Buscando en Open Food Facts…';
  String get offLoaded => 'Datos de Open Food Facts cargados. Compáralos con la etiqueta antes de guardar. ';
  String get seePage => 'Ver ficha';
  String get notInOff => 'No está en Open Food Facts: complétalo con la etiqueta.';
  String duplicateBarcode(String name) => 'Ya existe «$name» con este código.';
  String get brandOptional => 'Marca (opcional)';
  String get aliasExample => 'palta, aguacate';
  String get per100 => 'Valores por 100 g';
  String get kcalFromMacros => 'kcal desde macros';
  String get readingLabel => 'El asistente está leyendo la etiqueta…';
  String kcalMismatch(int kcal) => 'Las kcal no calzan con los macros (≈ $kcal kcal según 4/4/9). Revisa la etiqueta; puede ser un error de digitación.';
  String get fiberHint => 'Si la etiqueta no trae la fibra, déjala vacía: quedará sin dato, no en 0. Copia los carbohidratos tal como vienen en la etiqueta (según el país o la fuente, pueden incluir o no la fibra).';
  String get portionsOptional => 'Equivalencias en gramos (opcional)';
  String get portionsHint => 'Sirven para que la lista entienda medidas como "Huevos x3" o "2 tazas de arroz". Toca una medida y escribe cuánto pesa. Ej.: 1 unidad = 50 g. Si no pones nada, solo se entenderán gramos ("150g").';
  String get addPortion => 'Agregar:';
  String get saveFood => 'Guardar alimento';
  String get searchCatalog => 'Buscar en el catálogo…';
  String get noMatches => 'Sin coincidencias en el catálogo.';
  String createNamed(String name) => 'Crear "$name"';
  String imported(int count) => '$count importados';
  String fiberFilled(int count) => '$count con fibra completada';
  String get catalogUpToDate => 'Catálogo base al día';
  String importCatalog(int count) => 'Importar catálogo base ($count alimentos)';
  String fillFiber(int count) => 'Completar fibra del catálogo base ($count alimentos)';
  String searchFoods(int count) => 'Buscar en $count alimentos';
  String get emptyCatalog => 'El catálogo está vacío';
  String get emptyCatalogHint => 'Importa el catálogo base con el botón de descarga o crea tu primer alimento.';
  String noResultsFor(String query) => 'Sin resultados para "$query".';
  String get goalsSaved => 'Objetivos guardados';
  String get dailyGoals => 'Objetivos diarios';
  String get fromProfile => 'Calcular desde mi perfil';
  String get restoreDefaults => 'Restaurar valores por defecto';
  String get goalsHint => 'El ritmo del día compara lo que comes con estos rangos. Déjalos con holgura: basta con quedar dentro, no hace falta llegar a un número exacto.';
  String favoriteWithAmount(String name, String grams) => '$name en favoritos ($grams g)';
  String unfavorited(String name) => '$name quitado de favoritos';
  String code(String code) => 'Código $code';
  String get pickFoodOrRecipe => 'Elegir alimento o receta';
  String foodsLogged(int count) => '$count ${count == 1 ? 'alimento registrado' : 'alimentos registrados'}';
  String get oneFoodPerLine => 'Una línea por alimento';
  String get scanBarcode => 'Escanear código de barras';
  String get analyze => 'Analizar';
  String get nothingRecognized => 'No se reconocieron ítems en el texto.';
  String get addedWhatYouTyped => 'Sumamos lo que escribiste. Revísalo y guarda.';
  String reviewCounts(int? ok, int? review, int? missing, {required bool anyMissing}) => '$ok ok · $review revisar · $missing faltan${anyMissing ? ' — crea o busca los faltantes para guardar' : ''}';
  String get favorites => 'Favoritos';
  String get recent => 'Recientes';
  String get recognized => 'Reconocido';
  String get checkMatch => 'Revisar coincidencia o cantidad';
  String get notInCatalog => 'No está en el catálogo';
  String queryNotInCatalog(String query) => '"$query" no está en el catálogo';
  String get search => 'Buscar';
  String get create => 'Crear';
  String get removeFavorite => 'Quitar de favoritos';
  String get addFavorite => 'Agregar a favoritos';
  String get removeFromList => 'Quitar de la lista';
  String get recipeNotFound => 'Receta no encontrada.';
  String get addIngredient => 'Agregar ingrediente';
  String get recipeSaved => 'Receta guardada';
  String recipeDeleted(String name) => 'Receta «$name» eliminada';
  String get needName => 'escribe un nombre';
  String get needServings => 'indica cuántas porciones rinde';
  String get needIngredient => 'agrega al menos un ingrediente';
  String get needGrams => 'indica los gramos de cada ingrediente';
  String get needRemoveMissing => 'quita el ingrediente que ya no está en el catálogo';
  String get editRecipe => 'Editar receta';
  String get newRecipe => 'Nueva receta';
  String get deleteRecipe => 'Eliminar receta';
  String get recipeNameHint => 'Con este nombre la reconoce la lista';
  String get recipeNameExample => 'Pollo al limón con arroz';
  String get recipeAliasExample => 'pollo al limon';
  String get ingredients => 'Ingredientes';
  String get addFromCatalog => 'Agrega ingredientes desde el catálogo.';
  String get deletedFood => 'Alimento eliminado';
  String get removeIngredient => 'Quitar ingrediente';
  String totalGrams(String grams) => 'Total · $grams g';
  String perServingGrams(int grams) => 'Por porción · $grams g';
  String get myRecipes => 'Mis recetas';
  String get noRecipes => 'Aún no tienes recetas';
  String get noRecipesHint => 'Crea una y luego escribe su nombre en la lista, por ejemplo "Pollo al limón 2 porciones".';
  String recipeLine(String servings, int ingredients) => '$servings porc. · $ingredients ingr. · por porción';
  String get waterGoal => 'Meta diaria de agua';
  String get waterGoalHint => 'Una referencia general es 2 litros al día; con calor o al entrenar se necesita más.';
  String get water => 'Agua';
  String amountOf(String amount, String goal) => '$amount de $goal';
  String copySlot(String meal) => 'Copiar $meal';
}

class NutritionTextsEn implements NutritionTexts {
  const NutritionTextsEn();

  // --- Listas, copias y medidas ---
  @override
  String andMore(String names, int more) => '$names and $more more';
  @override
  String copyCount(int n, String? date) => 'Copy $n to ${date ?? 'today'}';
  @override
  String servingsShort(String n) => '$n serv.';
  @override
  String get pickFood => 'Choose a food';
  @override
  String get perServing => 'serving';
  @override
  String get listExample => 'Rice 100g\n1 medium tomato\nEggs x3\nTuna 150g';
  @override
  String get recipeExample => 'Oats with banana and milk';
  @override
  String toSave(List<String> missing) => 'To save, ${const FormatTextsEn().list(missing)}.';
  @override
  String measureHint(String stored) => switch (stored) {
        'unidad' => '1 piece: an egg, an apple…',
        'pequeño' => '"1 small tomato"',
        'mediano' => '"1 medium tomato"',
        'grande' => '"1 large tomato"',
        'taza' => '"2 cups of rice"',
        'vaso' => '"1 glass of milk"',
        'cda' => 'tablespoon',
        'cdta' => 'teaspoon',
        'rebanada' => 'slice',
        'lata' => '"1 can of tuna"',
        'scoop' => 'scoop of protein powder',
        'porción' => '"2 servings"',
        _ => 'liquids only: how much 1 ml weighs (water = 1)',
      };

  @override
  String removePortion(String name) => 'Remove $name';

  @override
  String assumed(String grams) => '$grams g (assumed)';
  @override
  String get scanCode => 'Scan barcode';
  @override
  String get flashlight => 'Flashlight';
  @override
  String get noCamera => 'No camera access. Turn it on in Settings › NutriApp, or type the code below.';
  @override
  String get cameraFailed => "Couldn't open the camera (the simulator doesn't have one). Type the code below.";
  @override
  String get orTypeCode => 'Or type the code';
  @override
  String get dayTargets => 'Targets for the day';
  @override
  String get followTraining => 'Follow my training';
  @override
  String get followTrainingHint => 'More food on training days and less on rest days. The week adds up to the same.';
  @override
  String get targetPreview => 'How it would look';
  @override
  String get carbsUnit => 'g of carbs';
  @override
  String get yourUsualTarget => 'Your usual target';
  @override
  String get weekBalance => 'Spread over the week';
  @override
  String get outingDone => "This day's cardio";
  @override
  String get outingPlanned => 'Planned cardio';
  @override
  String get othersSame => "Protein, fat and fiber don't change.";
  @override
  String get noTraining => 'Rest day';
  @override
  String get noTrainingHint => 'It only goes down by what other days went up, and never below what your body burns at rest.';
  @override
  String get noWeight => 'Your weight is missing';
  @override
  String get noWeightHint => 'It is used to estimate what each session burns.';
  @override
  String get beforeTraining => 'Before training';
  @override
  String get beforeNormal => "Your usual meals are enough. If it's been over 3 hours since you ate, a banana or some bread.";
  @override
  String beforeLong(String min, String max) => '$min to $max g of carbs 1 to 4 hours before, low in fat and fiber. The closer to it, the less.';
  @override
  String get duringTraining => 'During';
  @override
  String duringLong(String min, String max) => '$min to $max g of carbs per hour, and water as you get thirsty.';
  @override
  String get afterTraining => 'After';
  @override
  String afterProtein(String min, String max) => '$min to $max g of protein within the next 2 hours, with carbs.';
  @override
  String get carbGuide => 'Guide for athletes';
  @override
  String carbGuideHint(int min, int max, String grams) => 'For a day like this, $min to $max g of carbs per kilo are recommended, about $grams g for you. It is a general reference: your target also depends on whether you want to gain, maintain or lose.';
  @override
  String targetUp(String kcal, String why) => 'Your target goes up $kcal kcal today: $why';
  @override
  String targetDown(String kcal) => 'Your target goes down $kcal kcal today: rest day';
  @override
  String targetUpCarbs(String grams, String why) => 'Have $grams g more carbs today: $why';
  @override
  String targetDownCarbs(String grams) => 'Have $grams g fewer carbs today: rest day';
  @override
  String get targetSame => 'Your target today is the usual one';
  @override
  String get offerFollow => 'Match your food to your training';
  @override
  String get trainingEnergy => 'What strength burns is already in your target: it only changes days. Cardio is added on top.';
  @override
  String get trainingEnergyAll => 'What your training burns is already in your target: it only changes days.';
  @override
  String weekTargetsLabel(String days) => 'Target for each day of the week: $days';
  @override
  String get suggestionsNotDiet => 'These are suggestions, not a diet. If you have a health condition, talk to a professional.';
  @override
  String get mealNoteExample => 'For example: it felt heavy before training.';
  @override
  String get mealNoteSample => "It felt a little heavy. Next time I'll eat less rice before training.";
  @override
  String get copyFromDay => 'Copy from another day';
  @override
  String get copyMeals => 'Copy meals';
  @override
  String get logMeal => 'Log a meal';
  @override
  String get oneWithoutFiber => 'One food has no fiber data: it could be more.';
  @override
  String someWithoutFiber(int count) => '$count foods have no fiber data: it could be more.';
  @override
  String dayTotal(String kcal) => 'Day total: $kcal kcal';
  @override
  String entryDeleted(String name) => '“$name” deleted';
  @override
  String entriesCopied(int count) => '$count ${count == 1 ? 'entry copied' : 'entries copied'}';
  @override
  String get copy => 'Copy';
  @override
  String get from => 'From';
  @override
  String get noEntriesThatDay => 'Nothing logged that day';
  @override
  String get pickAnotherDay => 'Pick another day with the arrows.';
  @override
  String get nothingToCopy => 'Nothing to copy';
  @override
  String get onTheGo => 'On the go';
  @override
  String deleteEntry(String name) => 'Delete $name';
  @override
  String yourOuting(String outing) => 'your $outing';
  @override
  String yourRoutes(int count) => 'your $count routes';
  @override
  String get targetWithRoute => 'Target with your route';
  @override
  String get routeBonusHelp => "What you burned on the route is added to today's target, mostly as carbs: they're the fuel for exercise and recovery. What you ate on the go is already counted within that energy, so it isn't taken away from your day.\n\nOnly the net expenditure counts (without rest, which is already in your daily expenditure), estimated from your weight and the speed of the route. You can turn it off in Settings › Routes.";
  @override
  String targetGoesUp(String kcal, String what) => 'Your target goes up by +$kcal kcal thanks to $what';
  @override
  String get labelPhoto => 'Photo of the nutrition label';
  @override
  String get labelUnreadable => "Couldn't read the label. Try a closer, straighter photo.";
  @override
  String get labelRead => 'Label read by the assistant. Compare the values with the package before saving.';
  @override
  String get labelFailed => "Couldn't read the label.";
  @override
  String get badBarcode => "The barcode isn't valid: check the digits.";
  @override
  String checkValue(String nutrient) => 'Check the value for $nutrient.';
  @override
  String get macrosOver100 => 'Protein, carbs and fat add up to more than 100 g per 100 g.';
  @override
  String get foodUpdated => 'Food updated';
  @override
  String get foodCreated => 'Food created';
  @override
  String get editFood => 'Edit food';
  @override
  String get newFood => 'New food';
  @override
  String get barcodeOptional => 'Barcode (optional)';
  @override
  String get scanOrType => 'Scan it or type it';
  @override
  String get scanWithCamera => 'Scan with the camera';
  @override
  String get readLabelPhoto => 'Read the nutrition label from a photo';
  @override
  String get searchOff => 'Look it up in Open Food Facts';
  @override
  String get searchingOff => 'Searching Open Food Facts…';
  @override
  String get offLoaded => 'Loaded from Open Food Facts. Compare it with the label before saving. ';
  @override
  String get seePage => 'See page';
  @override
  String get notInOff => "It isn't in Open Food Facts: fill it in from the label.";
  @override
  String duplicateBarcode(String name) => '“$name” already has this code.';
  @override
  String get brandOptional => 'Brand (optional)';
  @override
  String get aliasExample => 'avocado, avo';
  @override
  String get per100 => 'Values per 100 g';
  @override
  String get kcalFromMacros => 'kcal from macros';
  @override
  String get readingLabel => 'The assistant is reading the label…';
  @override
  String kcalMismatch(int kcal) => "The kcal don't match the macros (≈ $kcal kcal with 4/4/9). Check the label; it could be a typo.";
  @override
  String get fiberHint => "If the label doesn't show fiber, leave it empty: it stays without data, not 0. Copy the carbs exactly as they are on the label (depending on the country or the source, they may or may not include fiber).";
  @override
  String get portionsOptional => 'Measures in grams (optional)';
  @override
  String get portionsHint => 'They help the list understand measures like "Eggs x3" or "2 cups of rice". Tap a measure and enter how much it weighs. E.g.: 1 unit = 50 g. If you don\'t add any, only grams are understood ("150g").';
  @override
  String get addPortion => 'Add:';
  @override
  String get saveFood => 'Save food';
  @override
  String get searchCatalog => 'Search the catalog…';
  @override
  String get noMatches => 'No matches in the catalog.';
  @override
  String createNamed(String name) => 'Create "$name"';
  @override
  String imported(int count) => '$count imported';
  @override
  String fiberFilled(int count) => '$count with fiber filled in';
  @override
  String get catalogUpToDate => 'Base catalog up to date';
  @override
  String importCatalog(int count) => 'Import base catalog ($count foods)';
  @override
  String fillFiber(int count) => 'Fill in fiber for the base catalog ($count foods)';
  @override
  String searchFoods(int count) => 'Search $count foods';
  @override
  String get emptyCatalog => 'The catalog is empty';
  @override
  String get emptyCatalogHint => 'Import the base catalog with the download button or create your first food.';
  @override
  String noResultsFor(String query) => 'No results for "$query".';
  @override
  String get goalsSaved => 'Goals saved';
  @override
  String get dailyGoals => 'Daily goals';
  @override
  String get fromProfile => 'Work them out from my profile';
  @override
  String get restoreDefaults => 'Restore defaults';
  @override
  String get goalsHint => "Your day's pace compares what you eat with these ranges. Give them some room: staying inside is enough, there's no need to hit an exact number.";
  @override
  String favoriteWithAmount(String name, String grams) => '$name added to favorites ($grams g)';
  @override
  String unfavorited(String name) => '$name removed from favorites';
  @override
  String code(String code) => 'Code $code';
  @override
  String get pickFoodOrRecipe => 'Choose a food or recipe';
  @override
  String foodsLogged(int count) => '$count ${count == 1 ? 'food logged' : 'foods logged'}';
  @override
  String get oneFoodPerLine => 'One food per line';
  @override
  String get scanBarcode => 'Scan barcode';
  @override
  String get analyze => 'Analyze';
  @override
  String get nothingRecognized => "We didn't recognize any items in the text.";
  @override
  String get addedWhatYouTyped => 'We added what you typed. Check it and save.';
  @override
  String reviewCounts(int? ok, int? review, int? missing, {required bool anyMissing}) => '$ok ok · $review to check · $missing missing${anyMissing ? ' — create or search for the missing ones to save' : ''}';
  @override
  String get favorites => 'Favorites';
  @override
  String get recent => 'Recent';
  @override
  String get recognized => 'Recognized';
  @override
  String get checkMatch => 'Check the match or the amount';
  @override
  String get notInCatalog => 'Not in the catalog';
  @override
  String queryNotInCatalog(String query) => '"$query" isn\'t in the catalog';
  @override
  String get search => 'Search';
  @override
  String get create => 'Create';
  @override
  String get removeFavorite => 'Remove from favorites';
  @override
  String get addFavorite => 'Add to favorites';
  @override
  String get removeFromList => 'Remove from the list';
  @override
  String get recipeNotFound => 'Recipe not found.';
  @override
  String get addIngredient => 'Add ingredient';
  @override
  String get recipeSaved => 'Recipe saved';
  @override
  String recipeDeleted(String name) => 'Recipe “$name” deleted';
  @override
  String get needName => 'enter a name';
  @override
  String get needServings => 'enter how many servings it makes';
  @override
  String get needIngredient => 'add at least one ingredient';
  @override
  String get needGrams => 'enter the grams of each ingredient';
  @override
  String get needRemoveMissing => "remove the ingredient that's no longer in the catalog";
  @override
  String get editRecipe => 'Edit recipe';
  @override
  String get newRecipe => 'New recipe';
  @override
  String get deleteRecipe => 'Delete recipe';
  @override
  String get recipeNameHint => 'The list recognizes it by this name';
  @override
  String get recipeNameExample => 'Lemon chicken with rice';
  @override
  String get recipeAliasExample => 'lemon chicken';
  @override
  String get ingredients => 'Ingredients';
  @override
  String get addFromCatalog => 'Add ingredients from the catalog.';
  @override
  String get deletedFood => 'Deleted food';
  @override
  String get removeIngredient => 'Remove ingredient';
  @override
  String totalGrams(String grams) => 'Total · $grams g';
  @override
  String perServingGrams(int grams) => 'Per serving · $grams g';
  @override
  String get myRecipes => 'My recipes';
  @override
  String get noRecipes => "You don't have any recipes yet";
  @override
  String get noRecipesHint => 'Create one and then type its name in the list, for example "Lemon chicken 2 servings".';
  @override
  String recipeLine(String servings, int ingredients) => '$servings serv. · $ingredients ingr. · per serving';
  @override
  String get waterGoal => 'Daily water goal';
  @override
  String get waterGoalHint => 'A general reference is 2 liters a day; in hot weather or when you train you need more.';
  @override
  String get water => 'Water';
  @override
  String amountOf(String amount, String goal) => '$amount of $goal';

  @override
  String copySlot(String meal) => 'Copy $meal';
}
