/// Contratos de la capa de datos.
///
/// Las pantallas y la lógica dependen solo de estas interfaces. Hay dos
/// implementaciones: Firestore (`firebase/`, mismos documentos que la versión web)
/// y memoria (`memory/`, para el modo demostración y las pruebas). Cambiar de
/// backend (por ejemplo, a una API propia o a una base local con sincronización)
/// solo exige otra implementación de estas interfaces.
library;

import '../core/account/consent.dart';
import '../core/activity/calendar.dart';
import '../core/activity/streak.dart';
import '../core/body/energy.dart';
import '../core/cardio/activity.dart';
import '../core/body/measurements.dart';
import '../core/body/progress.dart';
import '../core/groups/group_challenge.dart';
import '../core/nutrition/models.dart';
import '../core/nutrition/open_food_facts.dart';
import '../core/strength/models.dart';
import '../core/strength/plan.dart';
import '../core/suggestions/profile.dart';
import '../core/suggestions/reason.dart';
import '../core/suggestions/weekly_plan.dart';
import '../l10n/l10n.dart';

class AppUser {
  const AppUser({required this.uid, this.displayName, this.email, this.photoUrl, this.isAnonymous = false});

  final String uid;
  final String? displayName;
  final String? email;
  final String? photoUrl;
  final bool isAnonymous;

  String get label => displayName ?? email ?? (isAnonymous ? l10n.common.testAccount : l10n.common.user);

  String get initial => label.isEmpty ? '?' : String.fromCharCode(label.runes.first).toUpperCase();
}

/// Cómo inicia sesión cada backend, para mostrarlo en la pantalla de ingreso.
enum SignInMethod {
  /// Google (Firebase real).
  google,

  /// Cuenta anónima en el emulador de Firebase.
  anonymous,

  /// Usuario local de demostración (sin red).
  demo,
}

abstract interface class AuthRepository {
  SignInMethod get method;
  AppUser? get currentUser;
  Stream<AppUser?> watchUser();
  Future<void> signIn();
  Future<void> signOut();
}

abstract interface class FoodRepository {
  /// Catálogo público.
  Stream<List<Food>> watchFoods();
  Future<String> createFood(FoodInput input, String uid, FoodSource source);
  Future<void> updateFood(String id, FoodInput input);

  /// Agrega los alimentos que faltan y completa la fibra de los propios.
  Future<void> importSeed({required List<Food> missing, required List<Food> fiberPatches});
}

abstract interface class RecipeRepository {
  /// Recetas privadas del usuario, ordenadas por nombre.
  Stream<List<Recipe>> watchRecipes(String uid);

  /// Crea (sin `id`) o reemplaza una receta. Devuelve su id.
  Future<String> saveRecipe(Recipe recipe, {String? id});
  Future<void> deleteRecipe(String id);
}

abstract interface class DiaryRepository {
  Stream<List<DiaryEntry>> watchDay(String uid, String date);

  /// Agrega los registros y actualiza el resumen del día en la misma escritura. Devuelve
  /// sus ids, en el mismo orden.
  Future<List<String>> addEntries(String uid, String date, List<NewDiaryEntry> entries);
  Future<void> deleteEntry(String uid, String date, DiaryEntry entry);

  /// Reemplaza un registro por `after` (con el mismo id). Si `to` es otro día, lo mueve y
  /// corrige el resumen de los dos días en la misma escritura.
  Future<void> updateEntry(String uid, String date, DiaryEntry before, DiaryEntry after, {required String to});

  /// Agua tomada en el día (ml).
  Stream<double> watchWater(String uid, String date);

  /// Suma (o resta, con ml negativos) agua al día. Nunca queda bajo cero.
  Future<void> addWater(String uid, String date, double ml);

  /// Vuelve a poner un registro borrado, con su id y su hora (para "Deshacer").
  Future<void> restoreEntry(String uid, String date, DiaryEntry entry);

  /// Días con al menos un registro (para el calendario, la racha y el gasto real).
  Stream<List<LoggedDay>> watchLoggedDays(String uid);

  /// Crea el resumen de los días registrados antes de que existiera (una vez por cuenta).
  Future<void> ensureDayIndex(String uid);
}

/// Perfil del usuario: objetivos diarios, meta corporal, datos corporales, registro de peso y racha.
abstract interface class ProfileRepository {
  Stream<Goals> watchGoals(String uid);
  Future<void> saveGoals(String uid, Goals goals);
  Stream<BodyGoal?> watchBodyGoal(String uid);
  Future<void> saveBodyGoal(String uid, BodyGoal goal);

  /// Medidas corporales, un registro por día.
  Stream<List<MeasurementEntry>> watchMeasurements(String uid);

  /// Guarda las medidas del día (reemplaza las de esa fecha).
  Future<void> saveMeasurement(String uid, MeasurementEntry entry);
  Future<void> deleteMeasurement(String uid, String date);

  /// Un registro por día, ordenados por fecha.
  Stream<List<WeightEntry>> watchWeights(String uid);

  /// Guardar dos veces el mismo día reemplaza el registro.
  Future<void> saveWeight(String uid, WeightEntry entry);
  Future<void> deleteWeight(String uid, String date);

  /// Estatura, fecha de nacimiento, sexo y actividad.
  Stream<BodyProfile> watchBodyProfile(String uid);
  Future<void> saveBodyProfile(String uid, BodyProfile profile);

  /// Términos aceptados; null si aún no los acepta.
  Stream<Consent?> watchConsent(String uid);
  Future<void> saveConsent(String uid, Consent consent);

  /// Días de descanso de la racha (1 = lunes … 7 = domingo).
  Stream<Set<int>> watchStreakRestDays(String uid);
  Future<void> saveStreakRestDays(String uid, Set<int> weekdays);

  /// Último hito de racha celebrado.
  Stream<StreakCelebration?> watchStreakCelebration(String uid);
  Future<void> saveStreakCelebration(String uid, StreakCelebration celebration);

  /// Días de entrenamiento y programa que se sigue.
  Stream<TrainingPlan> watchTrainingPlan(String uid);
  Future<void> saveTrainingPlan(String uid, TrainingPlan plan);

  /// Respuestas del cuestionario inicial (null si no lo ha respondido).
  Stream<AthleteProfile?> watchAthleteProfile(String uid);
  Future<void> saveAthleteProfile(String uid, AthleteProfile profile);

  /// Plan semanal aceptado (fuerza y cardio); null si no hay.
  Stream<WeeklyPlan?> watchWeeklyPlan(String uid);
  Future<void> saveWeeklyPlan(String uid, WeeklyPlan? plan);

  /// Respuestas a las sugerencias y alertas del motor, por id.
  Stream<Map<String, SuggestionResponse>> watchSuggestionResponses(String uid);
  Future<void> saveSuggestionResponse(String uid, SuggestionResponse response);
}

abstract interface class StrengthRepository {
  /// Rutinas ordenadas por nombre.
  Stream<List<Routine>> watchRoutines(String uid);


  /// `note` y `folder` en null dejan lo que había; vacíos lo borran.
  Future<String> saveRoutine(String uid, {required String name, required List<RoutineExercise> exercises, String? id, String? note, String? folder});
  Future<void> deleteRoutine(String uid, String id);

  /// De la más reciente a la más antigua.
  Stream<List<Workout>> watchWorkouts(String uid);
  Future<String> saveWorkout(String uid, NewWorkout workout);
  Future<void> deleteWorkout(String uid, String id);

  /// Guarda la sesión completa con su mismo id: para "Deshacer" al borrarla y para
  /// corregir una ya guardada.
  Future<void> restoreWorkout(String uid, Workout workout);

  /// Cambia el esfuerzo percibido de una sesión ya guardada.
  Future<void> setWorkoutRpe(String uid, String id, int rpe);

  /// Reemplaza los ejercicios de una sesión ya guardada (por ejemplo, para
  /// corregir la unidad con que se anotó uno).
  Future<void> setWorkoutExercises(String uid, String id, List<WorkoutExercise> exercises);

  /// Notas propias de cada ejercicio ("asiento en 4", "agarre cerrado"), por id.
  Stream<Map<String, String>> watchExerciseNotes(String uid);

  /// Guarda la nota del ejercicio; vacía la borra.
  Future<void> saveExerciseNote(String uid, String exerciseId, String note);

  Stream<List<Exercise>> watchCustomExercises(String uid);
  Future<Exercise> createCustomExercise(String uid, {required String name, String? equipment, required List<String> primary, List<String> secondary = const []});

  /// Corrige un ejercicio propio (o lo vuelve a crear con su mismo id, para "Deshacer").
  Future<void> saveCustomExercise(String uid, Exercise exercise);
  Future<void> deleteCustomExercise(String uid, String id);
}

/// Respaldo en la nube de las actividades de cardio. La fuente de verdad está en
/// el teléfono (`CardioLocalStore`): esto solo sube, baja y borra copias.
abstract interface class CardioRepository {
  /// Sube el resumen y, si se entrega, la ruta. Repetirlo con el mismo id no duplica.
  Future<void> saveActivity(String uid, CardioActivity activity, [CardioTrack? track]);

  /// id → última modificación de cada actividad respaldada.
  Future<Map<String, int>> index(String uid);

  /// Resumen y ruta (para restaurar en un teléfono nuevo).
  Future<({CardioActivity activity, CardioTrack track})?> loadActivity(String uid, String id);
  Future<void> deleteActivity(String uid, String id);
}

/// Documentos chicos de cada persona que no merecen una colección propia
/// (`users/{uid}/settings/{nombre}`). El nombre es parte de los datos: no se cambia.
enum SettingsDoc {
  /// Opciones de rangos y medallas, pausas y lo ya celebrado.
  awards,

  /// Lo que dijo de sus músculos ("lo siento cargado").
  recovery,

  /// Desafío del mes.
  challenge,

  /// Ejercicios favoritos y cómo se anota cada uno.
  exercises,

  /// Gimnasios, con sus barras, discos y máquinas.
  gyms,

  /// Zapatillas y bicicletas, y la que se usa siempre.
  gear,

  /// Últimas importaciones, para poder deshacerlas.
  imports,

  /// Comidas guardadas como plantilla y aguas propias.
  meals,

  /// Revisión semanal: lo ya respondido.
  review,

  /// Semanas del plan con cambios propios y la respuesta a su ajuste.
  weeks,

  /// Cómo amaneció cada día y qué decidió hacer.
  checkins,

  /// La carrera que se prepara y las que ya corrió.
  race,

  /// Los retos en grupo en que participa.
  groups,
}

abstract interface class SettingsRepository {
  /// El documento; vacío si aún no existe.
  Stream<Map<String, dynamic>> watch(String uid, SettingsDoc doc);

  /// Lo reemplaza completo.
  Future<void> save(String uid, SettingsDoc doc, Map<String, dynamic> data);
}

/// Por qué no se pudo crear un reto o entrar a él.
enum GroupError implements Exception {
  /// Hace falta conexión.
  offline,

  /// El servidor no lo permitió.
  denied,
}

/// Retos entre personas (R36). Lo único que sale del teléfono es el nombre que la persona eligió y su
/// cifra; las reglas de la base dejan leerla solo a quienes están en el reto.
abstract interface class GroupRepository {
  /// La invitación: lo que se ve con el código antes de entrar. null si no existe. Necesita conexión.
  Future<GroupChallenge?> find(String code);

  /// El reto, mientras exista; null cuando ya no está.
  Stream<GroupChallenge?> watch(String code);

  /// Quienes participan; null si la persona ya no está dentro.
  Stream<List<GroupMember>?> watchMembers(String code);

  /// Lo crea con la primera persona adentro. Necesita conexión.
  Future<void> create(GroupChallenge challenge, GroupMember me);

  /// Entra. Necesita conexión.
  Future<void> join(String code, GroupMember me);

  /// Cambia el nombre o la cifra de quien ya está dentro. Sin señal, se envía después.
  Future<void> update(String code, GroupMember me);

  /// Borra a una persona del grupo. `heir`: quien queda a cargo si se va quien lo estaba.
  Future<void> remove(String code, String memberId, {String? heir});

  /// Lo borra para todas las personas.
  Future<void> close(String code);
}

/// Datos de terceros que no dependen del usuario.
abstract interface class LookupRepository {
  /// Producto de Open Food Facts por código; null si no existe.
  Future<OffDraft?> lookupBarcode(String code);

  /// Productos de Open Food Facts cuyo nombre calza con el texto. Admiten pocas búsquedas
  /// por minuto y piden no usarla a cada letra: solo se llama cuando la persona lo pide.
  Future<List<OffDraft>> searchProducts(String query);

  /// Instrucciones (en inglés) del catálogo de ejercicios.
  Future<List<String>> exerciseInstructions(String exerciseId);
}

/// Prefijo de los ejercicios propios, para no chocar con los ids del catálogo.
const customExercisePrefix = 'u:';

/// Todo lo que necesita la app para leer y guardar datos.
class Backend {
  const Backend({
    required this.kind,
    required this.auth,
    required this.foods,
    required this.recipes,
    required this.diary,
    required this.profile,
    required this.strength,
    required this.cardio,
    required this.settings,
    required this.groups,
    required this.lookup,
  });

  final BackendKind kind;
  final AuthRepository auth;
  final FoodRepository foods;
  final RecipeRepository recipes;
  final DiaryRepository diary;
  final ProfileRepository profile;
  final StrengthRepository strength;
  final CardioRepository cardio;
  final SettingsRepository settings;
  final GroupRepository groups;
  final LookupRepository lookup;
}

enum BackendKind {
  /// Datos en memoria con un usuario de prueba: funciona sin red ni configuración.
  memory,

  /// Emulator Suite de Firebase en este computador.
  emulator,

  /// Proyecto real de Firebase.
  firebase,
}
