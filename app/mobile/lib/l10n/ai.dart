/// Asistente de IA.
library;

class AiTexts {
  const AiTexts();

  // --- Ejemplos y revisión ---
  String get strengthExample => 'Sentadilla, 4 series de 8 con 80 kilos. Después peso muerto rumano 3 de 10 con 60. Terminé con wall balls, 3 series de 20 con un balón de 6 kilos.';
  String get mealExample => '1 taza de arroz\nUn plato de porotos con riendas y una ensalada';
  String foodsToReview(int n) => n == 1 ? 'Revisa 1 alimento para guardar' : 'Revisa $n alimentos para guardar';
  String exercisesToPick(int n) => n == 1 ? 'Elige el ejercicio que falta' : 'Elige los $n ejercicios que faltan';
  /// Sin `kcal` cuando la persona las ocultó.
  String estimate(int? kcal, int protein, int carbs, int fat, String origin) => '${kcal == null ? '' : '$kcal kcal · '}P $protein · C $carbs · G $fat · $origin';
  String confidence(int percent) => ' · confianza $percent %';
  String reps(String reps) => '$reps reps';
  String get aiOff => 'El asistente no está disponible en esta versión de la app. Puedes registrar a mano.';
  String get aiQuota => 'Se acabaron las consultas gratuitas al asistente por ahora (se renuevan cada día). Puedes registrar a mano.';
  String get aiOffline => 'No hay conexión con el asistente. Revisa tu internet o registra a mano.';
  String get aiRejected => 'El asistente no pudo procesar esta foto o texto. Prueba con otra o registra a mano.';
  String get aiUnreadable => 'El asistente respondió algo que no pudimos leer. Prueba otra vez.';
  String get aiBusy => 'El asistente no está disponible en este momento. Prueba en unos minutos.';
  String get demoRice => 'arroz blanco cocido';
  String get demoChicken => 'pechuga de pollo a la plancha';
  String get demoOil => 'aceite de oliva';
  String get demoBeans => 'porotos con riendas';
  String get demoSalad => 'ensalada surtida';
  String get demoYogurt => 'Yogur proteico natural';
  String get demoBrand => 'Ejemplo';
  String get demoSquatWritten => 'Sentadilla';
  String get demoDeadliftWritten => 'peso muerto rumano';
  String demoLoadTitle({required bool rising}) => 'Tu carga está ${rising ? 'subiendo rápido' : 'dentro de lo habitual'}';
  String get demoLearning => 'Todavía estamos conociendo tu carga';
  String demoLoadText(String ratio, int cardio) => 'Esta semana tu carga es $ratio veces la de las últimas seis semanas. El $cardio % vino del cardio.';
  String demoFewDays(Object? days) => 'Llevas $days días registrados: con menos de 4 semanas la comparación todavía no es confiable, así que miramos tu carga de la semana.';
  String get demoNote => 'Ejemplo del modo demostración: con Gemini, este resumen se escribe con tus datos.';
  String get demoAdvice => 'Mantén las sesiones suaves suaves y anota el esfuerzo al terminar cada entrenamiento.';
  String demoStep(int n, String step) => 'Paso $n (ejemplo traducido): $step';
  String get failed => 'Algo falló con el asistente. Prueba otra vez o registra a mano.';
  String get canReview => 'Puedes revisar y corregir el resultado antes de guardar.';
  String whatIsSent(String what) => '$what se envía a Gemini (Google) solo para esta estimación, sin tu nombre ni tus datos. En el nivel gratuito, Google puede usar lo enviado para mejorar sus productos.';
  String get demoFixed => 'Modo demostración: el asistente responde un ejemplo fijo, sin enviar nada.';
  String get unavailable => 'El asistente no está disponible';
  String unavailableHint(String manual) => 'Esta versión de la app no lo incluye. Puedes $manual.';
  String get dictateHint => 'También puedes dictar con el micrófono del teclado.';
  String get mealSaved => 'Comida guardada en tu diario';
  String get checkMeal => 'Revisa tu comida';
  String get saveToDiary => 'Guardar en mi diario';
  String get mealEstimate => 'Estimación de la comida';
  String get checkMarked => 'Revisa lo marcado';
  String notSure(int pending) => 'El asistente no está seguro de ${pending == 1 ? 'un alimento' : 'algunos alimentos'}. Corrige los gramos o confírmalo para guardar.';
  String get noFoods => 'No hay alimentos';
  String get noFoodsHint => 'Vuelve atrás para intentarlo de nuevo o regístralos a mano.';
  String get detectedFoods => 'Alimentos detectados';
  String get whenEaten => '¿Cuándo lo comiste?';
  String get macrosSource => 'Los macros de los alimentos del catálogo salen del catálogo; los demás son estimaciones del asistente.';
  String get fromCatalog => 'del catálogo';
  String get fromList => 'de tu lista';
  String get estimatedByAi => 'estimado por el asistente';
  String confirm(String name) => 'Confirmar $name';
  String remove(String name) => 'Quitar $name';
  String get platePhoto => 'Foto de tu plato';
  String get mealWithPhoto => 'Comida con foto';
  String get logWithList => 'registrar la comida con tu lista';
  String get sourcePhoto => 'IA: foto';
  String get noFoodsInPhoto => 'El asistente no encontró alimentos en la foto.';
  String get analyzingPhoto => 'Analizando la foto';
  String get takeOrChoose => 'Sacar o elegir una foto';
  String get lookingAtPlate => 'El asistente está mirando tu plato…';
  String get couldntUse => 'No se pudo usar el asistente';
  String get framePlate => 'Encuadra tu plato completo';
  String get framePlateHint => 'Desde arriba, con buena luz y todo a la vista. El asistente estima los alimentos y los gramos; tú los revisas antes de guardar.';
  String get thePhoto => 'La foto';
  String get logWithMyList => 'Registrar con mi lista';
  String get loadingFoods => 'Cargando el catálogo de alimentos… prueba en un momento';
  String get describeMeal => 'Contar mi comida';
  String get sourceText => 'IA: texto';
  String get estimateWithAssistant => 'Estimar con el asistente';
  String get estimatingMeal => 'El asistente está estimando tu comida…';
  String get describeMealHint => 'Describe lo que comiste con tus palabras. Lo que la app entiende sola se toma del catálogo; el asistente solo estima el resto.';
  String get describeMealExample => 'Un plato de porotos con riendas y una ensalada…';
  String get theRest => 'El texto que la app no entienda sola';
  String get replaceWorkout => 'Ya tienes un entrenamiento en curso. ¿Reemplazarlo por la sesión contada?';
  String get replace => 'Reemplazar';
  String get reviewAndFinish => 'Revisa las series y toca Terminar para guardar';
  String get describeSession => 'Contar mi sesión';
  String get logWithForm => 'anotar la sesión con el formulario';
  String get checkSession => 'Revisa tu sesión';
  String get sortOut => 'Ordenar con el asistente';
  String get useForm => 'Usar el formulario';
  String get reviewAndSave => 'Revisar y guardar';
  String get describeSessionHint => 'Cuéntalo como se lo dirías a alguien: qué ejercicios hiciste, cuántas series y con cuánto peso (en kilos o libras). Si quieres, di cuándo fue y cuánto duró: «ayer, 50 minutos».';
  String get describeSessionExample => 'Sentadilla, 4 series de 8 con 80 kilos…';
  String get seeExample => 'Ver un ejemplo';
  String get theText => 'El texto';
  String get sortingSession => 'El asistente está ordenando tu sesión…';
  String get noExercises => 'No encontramos ejercicios';
  String get noExercisesHint => 'Vuelve atrás y cuéntalo con más detalle, o usa el formulario.';
  String get oneToConfirm => 'Falta confirmar un ejercicio';
  String someToConfirm(int count) => 'Faltan confirmar $count ejercicios';
  String get oneUnknown => 'No reconocimos un ejercicio en la lista. Elígelo para poder guardar.';
  String get someUnknown => 'No reconocimos algunos ejercicios en la lista. Elígelos para poder guardar.';
  String get whenTrained => '¿Cuándo entrenaste?';
  String get whenFromText => 'Salió de tu texto. Cámbialo si no fue así.';
  String lasted(String time) => 'Duró $time';
  String lastedAbout(String time) => 'Duró cerca de $time';
  String get howLong => '¿Cuánto duró?';
  String finishedAt(String time) => 'Terminé a las $time';
  String get justFinished => 'Terminé recién';
  String get opensAsWorkout => 'Al continuar se abre como un entrenamiento con todo marcado: revisa las series y toca Terminar para guardarlo.';
  String youWrote(String text) => 'Escribiste: «$text»';
  String get choose => 'Elegir';
  String get takePhoto => 'Sacar una foto';
  String get chooseFromLibrary => 'Elegir de la galería';
  String get demoTomato => 'tomate';
}

class AiTextsEn implements AiTexts {
  const AiTextsEn();

  // --- Ejemplos y revisión ---
  @override
  String get strengthExample => 'Squat, 4 sets of 8 with 80 kilos. Then romanian deadlift 3 of 10 with 60. I finished with wall balls, 3 sets of 20 with a 6 kilo ball.';
  @override
  String get mealExample => '1 cup of rice\nA plate of beans with spaghetti and a salad';
  @override
  String foodsToReview(int n) => n == 1 ? 'Check 1 food to save' : 'Check $n foods to save';
  @override
  String exercisesToPick(int n) => n == 1 ? 'Choose the missing exercise' : 'Choose the $n missing exercises';
  @override
  String estimate(int? kcal, int protein, int carbs, int fat, String origin) => '${kcal == null ? '' : '$kcal kcal · '}P $protein · C $carbs · F $fat · $origin';
  @override
  String confidence(int percent) => ' · $percent% confidence';

  @override
  String reps(String reps) => '$reps reps';
  @override
  String get aiOff => "The assistant isn't available in this version of the app. You can log by hand.";
  @override
  String get aiQuota => "The assistant's free requests have run out for now (they renew every day). You can log by hand.";
  @override
  String get aiOffline => "Can't reach the assistant. Check your internet or log by hand.";
  @override
  String get aiRejected => "The assistant couldn't process this photo or text. Try another one or log by hand.";
  @override
  String get aiUnreadable => "The assistant answered something we couldn't read. Try again.";
  @override
  String get aiBusy => "The assistant isn't available right now. Try again in a few minutes.";
  @override
  String get demoRice => 'cooked white rice';
  @override
  String get demoChicken => 'grilled chicken breast';
  @override
  String get demoOil => 'olive oil';
  @override
  String get demoBeans => 'beans with spaghetti';
  @override
  String get demoSalad => 'mixed salad';
  @override
  String get demoYogurt => 'Plain protein yogurt';
  @override
  String get demoBrand => 'Sample';
  @override
  String get demoSquatWritten => 'Squat';
  @override
  String get demoDeadliftWritten => 'romanian deadlift';
  @override
  String demoLoadTitle({required bool rising}) => 'Your load is ${rising ? 'going up fast' : 'within your usual range'}';
  @override
  String get demoLearning => "We're still getting to know your load";
  @override
  String demoLoadText(String ratio, int cardio) => 'This week your load is $ratio times that of the last six weeks. $cardio% came from cardio.';
  @override
  String demoFewDays(Object? days) => "You have $days days logged: with less than 4 weeks the comparison isn't reliable yet, so we look at this week's load.";
  @override
  String get demoNote => 'Demo mode example: with Gemini, this summary is written with your data.';
  @override
  String get demoAdvice => 'Keep your easy sessions easy and log your effort at the end of each workout.';
  @override
  String demoStep(int n, String step) => '$n. (sample translation) $step';
  @override
  String get failed => 'Something went wrong with the assistant. Try again or log it by hand.';
  @override
  String get canReview => 'You can check and correct the result before saving.';
  @override
  String whatIsSent(String what) => "$what is sent to Gemini (Google) only for this estimate, without your name or your details. On the free tier, Google may use what's sent to improve its products.";
  @override
  String get demoFixed => 'Demo mode: the assistant answers with a fixed example and sends nothing.';
  @override
  String get unavailable => "The assistant isn't available";
  @override
  String unavailableHint(String manual) => "This version of the app doesn't include it. You can $manual.";
  @override
  String get dictateHint => "You can also dictate with the keyboard's microphone.";
  @override
  String get mealSaved => 'Meal saved to your diary';
  @override
  String get checkMeal => 'Check your meal';
  @override
  String get saveToDiary => 'Save to my diary';
  @override
  String get mealEstimate => 'Meal estimate';
  @override
  String get checkMarked => "Check what's marked";
  @override
  String notSure(int pending) => "The assistant isn't sure about ${pending == 1 ? 'one food' : 'some foods'}. Correct the grams or confirm to save.";
  @override
  String get noFoods => 'No foods';
  @override
  String get noFoodsHint => 'Go back to try again or log them by hand.';
  @override
  String get detectedFoods => 'Detected foods';
  @override
  String get whenEaten => 'When did you eat it?';
  @override
  String get macrosSource => "Macros for foods in the catalog come from the catalog; the rest are the assistant's estimates.";
  @override
  String get fromCatalog => 'from the catalog';
  @override
  String get fromList => 'from your list';
  @override
  String get estimatedByAi => 'estimated by the assistant';
  @override
  String confirm(String name) => 'Confirm $name';
  @override
  String remove(String name) => 'Remove $name';
  @override
  String get platePhoto => 'Photo of your plate';
  @override
  String get mealWithPhoto => 'Meal from a photo';
  @override
  String get logWithList => 'log the meal with your list';
  @override
  String get sourcePhoto => 'AI: photo';
  @override
  String get noFoodsInPhoto => "The assistant didn't find any food in the photo.";
  @override
  String get analyzingPhoto => 'Analyzing the photo';
  @override
  String get takeOrChoose => 'Take or choose a photo';
  @override
  String get lookingAtPlate => 'The assistant is looking at your plate…';
  @override
  String get couldntUse => "The assistant couldn't be used";
  @override
  String get framePlate => 'Get your whole plate in the frame';
  @override
  String get framePlateHint => 'From above, with good light and everything in view. The assistant estimates the foods and the grams; you check them before saving.';
  @override
  String get thePhoto => 'The photo';
  @override
  String get logWithMyList => 'Log with my list';
  @override
  String get loadingFoods => 'Loading the food catalog… try again in a moment';
  @override
  String get describeMeal => 'Describe my meal';
  @override
  String get sourceText => 'AI: text';
  @override
  String get estimateWithAssistant => 'Estimate with the assistant';
  @override
  String get estimatingMeal => 'The assistant is estimating your meal…';
  @override
  String get describeMealHint => 'Describe what you ate in your own words. What the app understands on its own comes from the catalog; the assistant only estimates the rest.';
  @override
  String get describeMealExample => 'A plate of beans with rice and a salad…';
  @override
  String get theRest => "The text the app doesn't understand on its own";
  @override
  String get replaceWorkout => 'You already have a workout in progress. Replace it with the session you described?';
  @override
  String get replace => 'Replace';
  @override
  String get reviewAndFinish => 'Check the sets and tap Finish to save';
  @override
  String get describeSession => 'Describe my session';
  @override
  String get logWithForm => 'log the session with the form';
  @override
  String get checkSession => 'Check your session';
  @override
  String get sortOut => 'Sort it out with the assistant';
  @override
  String get useForm => 'Use the form';
  @override
  String get reviewAndSave => 'Review and save';
  @override
  String get describeSessionHint => "Tell it like you'd tell someone: which exercises you did, how many sets and with how much weight (in kilos or pounds). You can also say when it was and how long it took: “yesterday, 50 minutes”.";
  @override
  String get describeSessionExample => 'Squat, 4 sets of 8 with 80 kilos…';
  @override
  String get seeExample => 'See an example';
  @override
  String get theText => 'The text';
  @override
  String get sortingSession => 'The assistant is sorting out your session…';
  @override
  String get noExercises => "We didn't find any exercises";
  @override
  String get noExercisesHint => 'Go back and describe it in more detail, or use the form.';
  @override
  String get oneToConfirm => 'One exercise to confirm';
  @override
  String someToConfirm(int count) => '$count exercises to confirm';
  @override
  String get oneUnknown => "We didn't recognize one exercise in the list. Choose it so you can save.";
  @override
  String get someUnknown => "We didn't recognize some exercises in the list. Choose them so you can save.";
  @override
  String get whenTrained => 'When did you train?';
  @override
  String get whenFromText => "This came from your text. Change it if it's not right.";
  @override
  String lasted(String time) => 'It lasted $time';
  @override
  String lastedAbout(String time) => 'It lasted about $time';
  @override
  String get howLong => 'How long was it?';
  @override
  String finishedAt(String time) => 'I finished at $time';
  @override
  String get justFinished => 'I just finished';
  @override
  String get opensAsWorkout => 'When you continue it opens as a workout with everything marked: check the sets and tap Finish to save it.';
  @override
  String youWrote(String text) => 'You wrote: “$text”';
  @override
  String get choose => 'Choose';
  @override
  String get takePhoto => 'Take a photo';
  @override
  String get chooseFromLibrary => 'Choose from your library';

  @override
  String get demoTomato => 'tomato';
}
