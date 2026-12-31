/// Comunidad (pantallas de demostración).
library;

class CommunityTexts {
  const CommunityTexts();

  // --- Publicar y reportar ---
  String visibility(String name) => switch (name) { 'everyone' => 'Todos', 'followers' => 'Seguidores', _ => 'Solo yo' };
  String get postExample => 'Buena sesión antes del fin de semana. ¡Se sintió liviano!';
  List<(String, String)> get motives => const [
        ('Contenido inapropiado', 'Ofensivo, violento o de contenido sexual.'),
        ('Peligroso para la salud', 'Dietas extremas, sustancias o ejercicios riesgosos.'),
        ('Foto sin permiso', 'Aparece alguien que no autorizó su publicación.'),
        ('Publicidad o spam', 'Promociona productos o se repite sin aportar.'),
        ('Otro motivo', 'No calza con los anteriores.'),
      ];
  String get you => 'Tú';
  String get added => 'Agregada';
  String get report => 'Reportar';
  String get followingShort => 'Siguiendo';
  String get follow => 'Seguir';
  String upToPhotos(int max) => 'Puedes agregar hasta $max fotos.';
  String nowVisibility(String visibility) => 'Ahora · $visibility';
  String get food => 'Alimento';
  String get postShared => 'Publicación compartida';
  String get noRecipes => 'Aún no tienes recetas';
  String get createRecipe => 'Crea una en Nutrición › Recetas';
  String recipeSummary(String servings, int ingredients, double one) => '$servings ${one == 1 ? 'porción' : 'porciones'} · $ingredients ingredientes';
  String get noRoutes => 'Sin rutas registradas';
  String get todaysLunch => 'Almuerzo de hoy';
  String get chickenAndRice => 'Pechuga de pollo y arroz';
  String get noSessions => 'Sin sesiones registradas';
  String get newPost => 'Nueva publicación';
  String get post => 'Publicar';
  String get session => 'Sesión';
  String get route => 'Ruta';
  String get meal => 'Comida';
  String get recipe => 'Receta';
  String get routeEndsHidden => 'Ocultamos el inicio y el final del recorrido para que nadie sepa dónde vives.';
  String get tellThem => 'Cuéntales cómo te fue…';
  String get photos => 'Fotos';
  String nOfMax(int count, int max) => '$count de $max';
  String get addPhoto => 'Agregar una foto';
  String removePhoto(int n) => 'Quitar la foto $n';
  String get photosAreMine => 'Son mías o tengo permiso para publicarlas.';
  String get photosHint => 'Las comprimimos y les borramos la ubicación antes de subirlas.';
  String get whoCanSee => '¿Quién la puede ver?';
  String get ingredients => 'Ingredientes';
  String get postNotFound => 'Publicación no encontrada';
  String get postTitle => 'Publicación';
  String alreadyIn(String place) => 'Ya está en $place';
  String goTo(String place) => 'Ir a $place';
  String get itWasAdded => 'Quedó agregada';
  String addedHint(String place) => 'La encuentras en $place. Es una copia tuya: puedes cambiarla sin afectar la original.';
  String get alreadyAdded => 'Ya la habías agregado';
  String alreadyAddedHint(String place) => 'Está en $place, así que no creamos una copia nueva.';
  String createdBy(String author) => 'Creada por $author';
  String get recipeNotFound => 'Receta no encontrada';
  String get addRecipe => 'Agregar receta';
  String get seeMyRecipes => 'Ver mis recetas';
  String get addToNutrition => 'Agregar a mi nutrición';
  String get recipeAdded => 'Receta agregada';
  String recipeAddedHint(String author) => 'Quedó en tu módulo de nutrición, indicando que la creó $author. Agregarla no la registra como comida.';
  String recipeBy(String author) => 'Receta de $author';
  String get goalsMet => 'Ya cumpliste tus metas de hoy';
  String get goalsMetHint => 'Puedes guardarla con sus porciones originales y usarla otro día.';
  String get leftToday => 'Lo que te falta comer hoy';
  String splitAcross(int meals) => 'Lo repartimos entre las $meals comidas que te quedan hoy.';
  String get adjustedServing => 'Porción ajustada';
  String get adjustedIngredients => 'Ingredientes ajustados';
  String originalGrams(int grams) => 'Original: $grams g';
  String get reportPost => 'Reportar publicación';
  String get backToFeed => 'Volver al muro';
  String get sendReport => 'Enviar reporte';
  String get thanks => 'Gracias por avisar';
  String get thanksHint => 'El equipo revisará la publicación. Mientras tanto dejará de aparecer en tu muro.';
  String get alreadyReported => 'Ya la reportaste';
  String get alreadyReportedHint => 'Tu reporte está en revisión. No es necesario enviarlo de nuevo.';
  String by(String author) => 'De $author';
  String get whatReason => '¿Cuál es el motivo?';
  String get anonymous => 'Quien publicó no sabrá que fuiste tú.';
  String get yourFeed => 'Tu muro';
  String get emptyFeed => 'Tu muro está vacío';
  String get emptyFeedHint => 'Sigue a otras personas para ver sus sesiones, rutas y comidas.';
  String get findPeople => 'Buscar personas';
  String get searchPeople => 'Buscar por nombre o deporte';
  String get nobodyFound => 'No encontramos a nadie';
  String nobodyFoundHint(String sport) => 'Prueba con otro nombre o con un deporte, por ejemplo "$sport".';
  String get suggestedPeople => 'Personas sugeridas';
  String get results => 'Resultados';
  String userLine(String sport, int followers) => '$sport · $followers seguidores';
  String get posts => 'Publicaciones';
  String get followToSee => 'Sigue a esta persona para ver sus publicaciones en tu muro.';
  String get noPosts => 'Aún no has publicado';
  String get noPostsHint => 'Comparte una sesión, una ruta o una comida desde el muro.';
  String get followers => 'Seguidores';
  String get following => 'Siguiendo';
  String postKind(String kind) => switch (kind) { 'workout' => 'Sesión de fuerza', 'route' => 'Ruta', 'meal' => 'Comida', _ => 'Receta' };
  String addTo(String kind) => switch (kind) { 'workout' => 'Agregar a mis rutinas', 'route' => 'Agregar a mi cardio', 'meal' => 'Agregar a mis recetas', _ => addToNutrition };
  String destination(String kind) => switch (kind) { 'workout' => 'tus rutinas', 'route' => 'tu módulo de cardio', _ => 'tu módulo de nutrición' };
  String hoursAgo(int hours) => 'Hace $hours h';
  String get time => 'Tiempo';
  String get serving => 'Porción';
}

class CommunityTextsEn implements CommunityTexts {
  const CommunityTextsEn();

  // --- Publicar y reportar ---
  @override
  String visibility(String name) => switch (name) { 'everyone' => 'Everyone', 'followers' => 'Followers', _ => 'Only me' };
  @override
  String get postExample => 'Good session before the weekend. It felt light!';
  @override
  List<(String, String)> get motives => const [
        ('Inappropriate content', 'Offensive, violent or sexual content.'),
        ('Dangerous to health', 'Extreme diets, substances or risky exercises.'),
        ('Photo without permission', "Someone appears who didn't agree to it being posted."),
        ('Advertising or spam', 'Promotes products or repeats without adding anything.'),
        ('Other reason', "Doesn't match the ones above."),
      ];

  @override
  String get you => 'You';
  @override
  String get added => 'Added';
  @override
  String get report => 'Report';
  @override
  String get followingShort => 'Following';
  @override
  String get follow => 'Follow';
  @override
  String upToPhotos(int max) => 'You can add up to $max photos.';
  @override
  String nowVisibility(String visibility) => 'Now · $visibility';
  @override
  String get food => 'Food';
  @override
  String get postShared => 'Post shared';
  @override
  String get noRecipes => "You don't have any recipes yet";
  @override
  String get createRecipe => 'Create one in Nutrition › Recipes';
  @override
  String recipeSummary(String servings, int ingredients, double one) => '$servings ${one == 1 ? 'serving' : 'servings'} · $ingredients ingredients';
  @override
  String get noRoutes => 'No routes logged';
  @override
  String get todaysLunch => "Today's lunch";
  @override
  String get chickenAndRice => 'Chicken breast and rice';
  @override
  String get noSessions => 'No sessions logged';
  @override
  String get newPost => 'New post';
  @override
  String get post => 'Post';
  @override
  String get session => 'Session';
  @override
  String get route => 'Route';
  @override
  String get meal => 'Meal';
  @override
  String get recipe => 'Recipe';
  @override
  String get routeEndsHidden => 'We hide the start and the end of the route so nobody knows where you live.';
  @override
  String get tellThem => 'Tell them how it went…';
  @override
  String get photos => 'Photos';
  @override
  String nOfMax(int count, int max) => '$count of $max';
  @override
  String get addPhoto => 'Add a photo';
  @override
  String removePhoto(int n) => 'Remove photo $n';
  @override
  String get photosAreMine => "They're mine or I have permission to post them.";
  @override
  String get photosHint => 'We compress them and remove their location before uploading.';
  @override
  String get whoCanSee => 'Who can see it?';
  @override
  String get ingredients => 'Ingredients';
  @override
  String get postNotFound => 'Post not found';
  @override
  String get postTitle => 'Post';
  @override
  String alreadyIn(String place) => "It's already in $place";
  @override
  String goTo(String place) => 'Go to $place';
  @override
  String get itWasAdded => 'Added';
  @override
  String addedHint(String place) => "You'll find it in $place. It's your own copy: you can change it without affecting the original.";
  @override
  String get alreadyAdded => 'You had already added it';
  @override
  String alreadyAddedHint(String place) => "It's in $place, so we didn't create a new copy.";
  @override
  String createdBy(String author) => 'Created by $author';
  @override
  String get recipeNotFound => 'Recipe not found';
  @override
  String get addRecipe => 'Add recipe';
  @override
  String get seeMyRecipes => 'See my recipes';
  @override
  String get addToNutrition => 'Add to my nutrition';
  @override
  String get recipeAdded => 'Recipe added';
  @override
  String recipeAddedHint(String author) => "It's in your nutrition module, credited to $author. Adding it doesn't log it as a meal.";
  @override
  String recipeBy(String author) => 'Recipe by $author';
  @override
  String get goalsMet => "You've already met today's targets";
  @override
  String get goalsMetHint => 'You can save it with its original servings and use it another day.';
  @override
  String get leftToday => 'What you still need to eat today';
  @override
  String splitAcross(int meals) => 'We split it across the $meals meals you have left today.';
  @override
  String get adjustedServing => 'Adjusted serving';
  @override
  String get adjustedIngredients => 'Adjusted ingredients';
  @override
  String originalGrams(int grams) => 'Original: $grams g';
  @override
  String get reportPost => 'Report post';
  @override
  String get backToFeed => 'Back to the feed';
  @override
  String get sendReport => 'Send report';
  @override
  String get thanks => 'Thanks for letting us know';
  @override
  String get thanksHint => "The team will review the post. Meanwhile it won't show up in your feed.";
  @override
  String get alreadyReported => "You've already reported it";
  @override
  String get alreadyReportedHint => "Your report is under review. There's no need to send it again.";
  @override
  String by(String author) => 'By $author';
  @override
  String get whatReason => "What's the reason?";
  @override
  String get anonymous => "The person who posted won't know it was you.";
  @override
  String get yourFeed => 'Your feed';
  @override
  String get emptyFeed => 'Your feed is empty';
  @override
  String get emptyFeedHint => 'Follow other people to see their sessions, routes and meals.';
  @override
  String get findPeople => 'Find people';
  @override
  String get searchPeople => 'Search by name or sport';
  @override
  String get nobodyFound => "We didn't find anyone";
  @override
  String nobodyFoundHint(String sport) => 'Try another name or a sport, for example "$sport".';
  @override
  String get suggestedPeople => 'Suggested people';
  @override
  String get results => 'Results';
  @override
  String userLine(String sport, int followers) => '$sport · $followers followers';
  @override
  String get posts => 'Posts';
  @override
  String get followToSee => 'Follow this person to see their posts in your feed.';
  @override
  String get noPosts => "You haven't posted yet";
  @override
  String get noPostsHint => 'Share a session, a route or a meal from your feed.';

  @override
  String get followers => 'Followers';
  @override
  String get following => 'Following';

  @override
  String postKind(String kind) => switch (kind) { 'workout' => 'Strength workout', 'route' => 'Route', 'meal' => 'Meal', _ => 'Recipe' };
  @override
  String addTo(String kind) => switch (kind) { 'workout' => 'Add to my routines', 'route' => 'Add to my cardio', 'meal' => 'Add to my recipes', _ => addToNutrition };
  @override
  String destination(String kind) => switch (kind) { 'workout' => 'your routines', 'route' => 'your cardio section', _ => 'your nutrition section' };
  @override
  String hoursAgo(int hours) => '$hours h ago';
  @override
  String get time => 'Time';

  @override
  String get serving => 'Serving';
}
