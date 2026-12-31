/// Estado de la app (Riverpod). Las pantallas leen estos proveedores y llaman a
/// las "acciones"; ninguna habla directo con Firebase.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/account/consent.dart';
import '../core/activity/calendar.dart';
import '../core/activity/reminders.dart';
import '../core/activity/steps.dart';
import '../core/activity/streak.dart';
import '../core/awards/options.dart';
import '../core/body/energy.dart';
import '../core/body/measurements.dart';
import '../core/body/photos.dart';
import '../core/body/progress.dart';
import '../core/cardio/activity.dart';
import '../core/common/date.dart';
import '../core/common/units.dart';
import '../core/nutrition/copy.dart';
import '../core/nutrition/macros.dart';
import '../core/nutrition/matcher.dart';
import '../core/nutrition/models.dart';
import '../core/nutrition/quick_foods.dart';
import '../core/nutrition/recipe.dart';
import '../core/nutrition/resolve.dart';
import '../core/nutrition/seed.dart';
import '../core/strength/catalog.dart';
import '../core/strength/models.dart';
import '../core/strength/plan.dart';
import '../core/strength/programs.dart';
import '../core/strength/rest_sync.dart';
import '../core/strength/session.dart';
import '../core/strength/unit_history.dart';
import '../core/suggestions/alerts.dart';
import '../core/suggestions/profile.dart';
import '../core/suggestions/race.dart';
import '../core/suggestions/reason.dart';
import '../core/training/load.dart';
import '../core/suggestions/week_plan.dart';
import '../core/suggestions/weekly_plan.dart';
import '../data/assets/catalog_assets.dart';
import '../data/ai/ai_service.dart';
import '../data/ai/demo_ai_service.dart';
import '../data/ai/gemini_ai_service.dart';
import '../data/local/local_store.dart';
import '../data/local/photo_store.dart';
import '../data/repositories.dart';
import '../l10n/l10n.dart';
import '../platform/home_widget/home_widget_service.dart';
import '../platform/platform_providers.dart';
import 'day_goal_providers.dart';
import 'language.dart';
import 'plan_providers.dart';
import 'group_providers.dart';
import 'progress_providers.dart';
import 'cardio_providers.dart';
import 'config.dart';

// ---------------------------------------------------------------------------
// Infraestructura (se sobrescriben en main.dart y en las pruebas)
// ---------------------------------------------------------------------------

final appConfigProvider = Provider<AppConfig>((ref) => AppConfig.fromEnvironment());

/// Pantalla pedida por el modo de capturas (null en el uso normal).
final captureProvider = Provider<CaptureRequest?>((ref) => null);

final backendProvider = Provider<Backend>((ref) => throw UnimplementedError('backendProvider se define en main.dart'));

final localStoreProvider = Provider<LocalStore>((ref) => throw UnimplementedError('localStoreProvider se define en main.dart'));

final catalogAssetsProvider = Provider<CatalogAssets>((ref) => CatalogAssets());

/// Identificador de la app de iOS (para restringir la clave de Gemini a esta app).
const iosBundleId = 'cl.asistentedeportivo.asistenteDeportivo';

/// Asistente de IA: Gemini si hay clave; ejemplos en el modo demostración; si no, apagado.
final aiServiceProvider = Provider<AiService>((ref) {
  final config = ref.watch(appConfigProvider);
  if (config.geminiApiKey.isNotEmpty) {
    return GeminiAiService(apiKey: config.geminiApiKey, model: config.geminiModel.isEmpty ? defaultGeminiModel : config.geminiModel, bundleId: iosBundleId);
  }
  return ref.watch(backendProvider).kind == BackendKind.memory ? const DemoAiService() : const OffAiService();
});

/// La hora, para poder fijarla en las pruebas.
final clockProvider = Provider<DateTime Function()>((_) => DateTime.now);

/// Fecha de hoy. Cambia sola a la medianoche y al volver a abrir la app (ver
/// `NotificationHost`): lo que se calcula con ella se rehace ese mismo momento.
final todayProvider = Provider<String>((ref) {
  ref.watch(reminderClockProvider);
  return todayKey();
});

// ---------------------------------------------------------------------------
// Sesión
// ---------------------------------------------------------------------------

final authStateProvider = StreamProvider<AppUser?>((ref) => ref.watch(backendProvider).auth.watchUser());

/// Usuario con sesión, o null mientras carga o tras cerrar sesión.
final sessionUserProvider = Provider<AppUser?>((ref) => ref.watch(authStateProvider).value);

String _requireUid(Ref ref) => ref.read(sessionUserProvider)?.uid ?? (throw StateError(l10n.common.signInFirst));

/// Stream que solo se abre con sesión (sin sesión queda cargando).
Stream<T> _forUser<T>(Ref ref, Stream<T> Function(String uid) open) {
  final user = ref.watch(sessionUserProvider);
  return user == null ? const Stream.empty() : open(user.uid);
}

final consentProvider = StreamProvider<Consent?>((ref) => _forUser(ref, ref.watch(backendProvider).profile.watchConsent));

/// Documentos chicos de la persona: opciones, respuestas y listas cortas.
final settingsDocProvider =
    StreamProvider.family<Map<String, dynamic>, SettingsDoc>((ref, doc) => _forUser(ref, (uid) => ref.watch(backendProvider).settings.watch(uid, doc)));

/// Reemplaza uno de esos documentos.
Future<void> saveSettingsDoc(Ref ref, SettingsDoc doc, Map<String, dynamic> data) => ref.read(backendProvider).settings.save(_requireUid(ref), doc, data);

/// Lee uno de esos documentos para cambiarlo. Del repositorio y no del proveedor: si ninguna
/// pantalla lo escucha está en pausa, y su `future` no terminaría nunca.
Future<Map<String, dynamic>> readSettingsDoc(Ref ref, SettingsDoc doc) => ref.read(backendProvider).settings.watch(_requireUid(ref), doc).first;

/// Qué quiso ver de rangos, medallas y racha.
final awardOptionsProvider = Provider<AsyncValue<AwardOptions>>((ref) => ref.watch(settingsDocProvider(SettingsDoc.awards)).whenData(AwardOptions.fromMap));

/// Los rangos y las medallas están a la vista.
final ranksVisibleProvider = Provider<bool>((ref) => ref.watch(awardOptionsProvider).value?.showRanks ?? true);

final streakVisibleProvider = Provider<bool>((ref) => ref.watch(awardOptionsProvider).value?.showStreak ?? true);

/// Falta aceptar los términos vigentes: la app los muestra antes que nada. null mientras no
/// se sabe. Si no se pueden leer no se bloquea a nadie: se pedirán la próxima vez.
final consentPendingProvider = Provider<bool?>((ref) => switch (ref.watch(consentProvider)) {
      AsyncData(:final value) => !(value?.current ?? false),
      AsyncError() => false,
      _ => null,
    });

// ---------------------------------------------------------------------------
// Nutrición
// ---------------------------------------------------------------------------

/// Catálogo público tal como está guardado; las reglas de Firestore igual exigen sesión
/// para leerlo.
final storedFoodsProvider = StreamProvider<List<Food>>((ref) => _forUser(ref, (_) => ref.watch(backendProvider).foods.watchFoods()));

/// El catálogo como se muestra: los alimentos base con la fibra que les faltaba y con su
/// nombre en el idioma de la app.
final foodsProvider = Provider<AsyncValue<List<Food>>>((ref) {
  ref.watch(languageProvider);
  final seed = ref.watch(seedByIdProvider);
  return ref.watch(storedFoodsProvider).whenData((foods) => withSeedNames(withSeedFiber(foods, seed.values.toList()), seed));
});

final recipesProvider = StreamProvider<List<Recipe>>((ref) => _forUser(ref, ref.watch(backendProvider).recipes.watchRecipes));

final goalsProvider = StreamProvider<Goals>((ref) => _forUser(ref, ref.watch(backendProvider).profile.watchGoals));

/// Recientes y favoritos para registrar de un toque (se guardan en el teléfono).
class QuickFoodsState {
  const QuickFoodsState({this.recent = const [], this.favorites = const []});

  final List<QuickFood> recent;
  final List<QuickFood> favorites;

  bool isFavorite(String key) => favorites.any((f) => f.key == key);
}

class QuickFoodsController extends Notifier<QuickFoodsState> {
  @override
  QuickFoodsState build() {
    final uid = ref.watch(sessionUserProvider)?.uid;
    if (uid == null) return const QuickFoodsState();
    ref.watch(languageProvider);
    final seed = ref.watch(seedByIdProvider);
    final store = ref.read(localStoreProvider);
    List<QuickFood> named(List<QuickFood> list) => [for (final q in list) q.kind == EntryKind.food ? q.named(seedName(q.refId, q.name, seed)) : q];
    return QuickFoodsState(recent: named(store.recentFoods(uid)), favorites: named(store.favoriteFoods(uid)));
  }

  String? get _uid => ref.read(sessionUserProvider)?.uid;

  /// Se corrigió la cantidad de algo ya anotado: queda como la última, sin contar otro uso.
  void correctAmount(NewDiaryEntry e) {
    final uid = _uid;
    final key = '${e.kind.name}:${e.refId}';
    final old = state.recent.where((q) => q.key == key).firstOrNull;
    if (uid == null || e.refId.isEmpty) return;
    if (old == null) return recordUse([e]);
    final fixed = QuickFood(kind: old.kind, refId: old.refId, name: old.name, grams: e.grams, uses: old.uses, lastAt: old.lastAt);
    final recent = [for (final q in state.recent) q.key == key ? fixed : q];
    state = QuickFoodsState(recent: recent, favorites: state.favorites);
    ref.read(localStoreProvider).setRecentFoods(uid, recent);
  }

  void recordUse(List<NewDiaryEntry> entries) {
    final uid = _uid;
    if (uid == null) return;
    final recent = recordRecentFoods(state.recent, entries, DateTime.now().millisecondsSinceEpoch);
    state = QuickFoodsState(recent: recent, favorites: state.favorites);
    ref.read(localStoreProvider).setRecentFoods(uid, recent);
  }

  /// Marca o desmarca un favorito. Devuelve true si quedó como favorito.
  bool toggleFavorite(QuickFood food) {
    final uid = _uid;
    if (uid == null) return false;
    final favorites = toggleFavoriteFood(state.favorites, food);
    state = QuickFoodsState(recent: state.recent, favorites: favorites);
    ref.read(localStoreProvider).setFavoriteFoods(uid, favorites);
    return favorites.any((f) => f.key == food.key);
  }
}

final quickFoodsProvider = NotifierProvider<QuickFoodsController, QuickFoodsState>(QuickFoodsController.new);

class NutritionData {
  NutritionData({required this.foods, required this.recipes, required this.goals})
      : ctx = ResolveContext.build(foods, recipes),
        foodMatcher = Matcher(buildCatalog(foods, const []));

  final List<Food> foods;
  final List<Recipe> recipes;
  final Goals goals;

  /// Catálogo completo (alimentos + recetas) para la lista en lenguaje natural.
  final ResolveContext ctx;

  /// Solo alimentos, para buscadores donde no corresponde elegir recetas.
  final Matcher foodMatcher;
}

/// Combina varios AsyncValue: error si alguno falla, cargando si falta alguno.
///
/// Un valor que se recalcula porque cambió algo de lo que depende (`isReloading`:
/// por ejemplo, se cambió de cuenta) cuenta como cargando: Riverpod conserva el
/// valor anterior mientras tanto, y eran los datos de la otra cuenta.
AsyncValue<T> combineAsync<T>(List<AsyncValue<Object?>> parts, T Function() build) {
  for (final p in parts) {
    if (p case AsyncError(:final error, :final stackTrace)) return AsyncError(error, stackTrace);
  }
  if (parts.any((p) => !p.hasValue || p.isReloading)) return const AsyncLoading();
  return AsyncData(build());
}

final nutritionDataProvider = Provider<AsyncValue<NutritionData>>((ref) {
  final foods = ref.watch(foodsProvider);
  final recipes = ref.watch(recipesProvider);
  final goals = ref.watch(goalsProvider);
  return combineAsync([foods, recipes, goals], () {
    final f = foods.requireValue;
    final byId = {for (final x in f) x.id: x};
    // Con el catálogo cargado, los macros de las recetas se recalculan desde sus ingredientes.
    final r = [for (final rec in recipes.requireValue) refreshRecipe(rec, byId)];
    return NutritionData(foods: f, recipes: r, goals: goals.requireValue);
  });
});

/// Sumar el gasto de las rutas a la meta del día (en el teléfono; activado por defecto).
class RouteBonusController extends Notifier<bool> {
  @override
  bool build() => ref.read(localStoreProvider).routeBonus ?? true;

  void set(bool on) {
    state = on;
    ref.read(localStoreProvider).setRouteBonus(on);
  }
}

final routeBonusEnabledProvider = NotifierProvider<RouteBonusController, bool>(RouteBonusController.new);

/// Una actividad de cardio que suma a la meta del día.
typedef RouteBonus = ({CardioActivity activity, int kcal});

/// Gasto neto de las rutas de cada día (con el último peso), para sumar a la meta.
final routeBonusesProvider = Provider<Map<String, List<RouteBonus>>>((ref) {
  final activities = ref.watch(cardioActivitiesProvider).value ?? const [];
  final kg = ref.watch(weightsProvider).value?.lastOrNull?.kg;
  final out = <String, List<RouteBonus>>{};
  for (final a in activities) {
    final kcal = activityNetKcal(a, kg);
    if (kcal != null && kcal > 0) out.putIfAbsent(a.date, () => []).add((activity: a, kcal: kcal));
  }
  return out;
});

/// Gasto de las rutas que se suma a la meta de `date` (0 si está desactivado).
final routeBonusKcalProvider = Provider.family<int, String>((ref, date) {
  if (!ref.watch(routeBonusEnabledProvider)) return 0;
  return (ref.watch(routeBonusesProvider)[date] ?? const []).fold(0, (s, b) => s + b.kcal);
});

/// Gasto de las rutas de las últimas 4 semanas, que se descuenta del gasto medido
/// con los registros (ver [observedEnergy]).
final routeWindowKcalProvider = Provider<double>((ref) {
  if (!ref.watch(routeBonusEnabledProvider)) return 0;
  final today = ref.watch(todayProvider);
  final from = addDays(today, -observedWindowDays);
  return ref.watch(routeBonusesProvider).entries.where((e) => e.key.compareTo(from) >= 0 && e.key.compareTo(today) < 0).fold(0.0, (s, e) => s + e.value.fold(0, (t, b) => t + b.kcal));
});

/// Objetivos de un día: los propios más el gasto de las rutas de ese día o, si la persona lo
/// activó, los que siguen a su entrenamiento.
final dayGoalsProvider = Provider.family<Goals?, String>((ref, date) {
  final base = ref.watch(goalsProvider).value;
  if (base == null) return null;
  final since = ref.watch(trainingGoalsProvider);
  if (since != null && date.compareTo(since) >= 0) {
    if (ref.watch(dayTargetProvider(date)) case final target?) return target.goals;
  }
  return addRouteBonus(base, ref.watch(routeBonusKcalProvider(date)));
});

final dayEntriesProvider = StreamProvider.autoDispose.family<List<DiaryEntry>, String>(
  (ref, date) {
    ref.watch(languageProvider);
    final seed = ref.watch(seedByIdProvider);
    return _forUser(ref, (uid) => ref.watch(backendProvider).diary.watchDay(uid, date).map((list) => [
          for (final e in list) e.kind == EntryKind.food ? e.named(seedName(e.refId, e.name, seed)) : e,
        ]));
  },
);

final seedFoodsProvider = FutureProvider<List<Food>>((ref) {
  final uid = ref.watch(sessionUserProvider)?.uid ?? '';
  return ref.watch(catalogAssetsProvider).seedFoods(uid);
});

final seedByIdProvider = Provider<Map<String, Food>>((ref) => {for (final f in ref.watch(seedFoodsProvider).value ?? const <Food>[]) f.id: f});

/// Qué falta importar del catálogo base.
final seedPlanProvider = Provider<SeedPlan?>((ref) {
  final foods = ref.watch(storedFoodsProvider).value;
  final seed = ref.watch(seedFoodsProvider).value;
  final uid = ref.watch(sessionUserProvider)?.uid;
  if (foods == null || seed == null || uid == null) return null;
  return seedPlan(foods, seed, uid);
});

// ---------------------------------------------------------------------------
// Progreso corporal
// ---------------------------------------------------------------------------

final weightsProvider = StreamProvider<List<WeightEntry>>((ref) => _forUser(ref, ref.watch(backendProvider).profile.watchWeights));

final bodyGoalProvider = StreamProvider<BodyGoal?>((ref) => _forUser(ref, ref.watch(backendProvider).profile.watchBodyGoal));

final bodyProfileProvider = StreamProvider<BodyProfile>((ref) => _forUser(ref, ref.watch(backendProvider).profile.watchBodyProfile));

/// Medidas corporales (perímetros), de la más antigua a la más reciente.
final measurementsProvider = StreamProvider<List<MeasurementEntry>>((ref) => _forUser(ref, ref.watch(backendProvider).profile.watchMeasurements));

/// Agua tomada en un día (ml).
final waterProvider = StreamProvider.autoDispose.family<double, String>((ref, date) => _forUser(ref, (uid) => ref.watch(backendProvider).diary.watchWater(uid, date)));

/// Meta diaria de agua (ml), en el teléfono.
class WaterGoalController extends Notifier<int> {
  @override
  int build() => ref.read(localStoreProvider).waterGoal ?? defaultWaterGoalMl;

  void set(int ml) {
    state = ml;
    ref.read(localStoreProvider).setWaterGoal(ml);
  }
}

/// 2 litros: la referencia general para adultos (incluye lo que se toma en otras bebidas).
const defaultWaterGoalMl = 2000;

final waterGoalProvider = NotifierProvider<WaterGoalController, int>(WaterGoalController.new);

/// Crea el almacén de fotos de progreso de cada usuario. En main.dart se
/// reemplaza por archivos; por defecto (modo demostración y pruebas) vive en memoria.
final photoStoreFactoryProvider = Provider<ProgressPhotoStore Function(String uid)>((ref) {
  final stores = <String, ProgressPhotoStore>{};
  return (uid) => stores.putIfAbsent(uid, MemoryProgressPhotoStore.new);
});

/// Fotos de progreso del usuario (solo en el teléfono).
class ProgressPhotosController extends AsyncNotifier<List<ProgressPhoto>> {
  ProgressPhotoStore? get _store {
    final uid = ref.read(sessionUserProvider)?.uid;
    return uid == null ? null : ref.read(photoStoreFactoryProvider)(uid);
  }

  @override
  Future<List<ProgressPhoto>> build() async {
    final uid = ref.watch(sessionUserProvider)?.uid;
    if (uid == null) return const [];
    return ref.watch(photoStoreFactoryProvider)(uid).list();
  }

  Future<void> _reload() async {
    final store = _store;
    if (store != null) state = AsyncData(await store.list());
  }

  Future<void> add(String date, Uint8List bytes, {PhotoPose? pose}) async {
    await _store?.add(date, bytes, pose: pose);
    await _reload();
  }

  /// La imagen de una foto guardada.
  Future<Uint8List?> read(String id) async => _store?.read(id);

  /// Corrige la pose de una foto.
  Future<void> setPose(String id, PhotoPose pose) async {
    await _store?.setPose(id, pose);
    await _reload();
  }

  /// Borra la foto y devuelve sus bytes (para "Deshacer").
  Future<Uint8List?> remove(String id) async {
    final store = _store;
    if (store == null) return null;
    final bytes = await store.read(id);
    await store.remove(id);
    await _reload();
    return bytes;
  }
}

final progressPhotosProvider = AsyncNotifierProvider<ProgressPhotosController, List<ProgressPhoto>>(ProgressPhotosController.new);

// ---------------------------------------------------------------------------
// Fuerza
// ---------------------------------------------------------------------------

/// El catálogo pesa ~165 KB: se carga la primera vez que se entra al módulo.
final exerciseCatalogProvider =
    FutureProvider<List<Exercise>>((ref) => ref.watch(catalogAssetsProvider).exercises(english: ref.watch(languageProvider) == AppLanguage.en));

final customExercisesProvider =
    StreamProvider<List<Exercise>>((ref) => _forUser(ref, ref.watch(backendProvider).strength.watchCustomExercises));

final routinesProvider = StreamProvider<List<Routine>>((ref) => _forUser(ref, ref.watch(backendProvider).strength.watchRoutines));

/// Sesiones tal como están guardadas.
final storedWorkoutsProvider = StreamProvider<List<Workout>>((ref) => _forUser(ref, ref.watch(backendProvider).strength.watchWorkouts));

/// Las sesiones como se muestran: los ejercicios del catálogo, en el idioma de la app.
final workoutsProvider = Provider<AsyncValue<List<Workout>>>((ref) {
  final catalog = ref.watch(exerciseCatalogProvider).value;
  final workouts = ref.watch(storedWorkoutsProvider);
  return catalog == null ? workouts : workouts.whenData((list) => withCatalogNames(list, catalog));
});

/// Notas propias de cada ejercicio, por id (se muestran al entrenar).
final exerciseNotesProvider = StreamProvider<Map<String, String>>((ref) => _forUser(ref, ref.watch(backendProvider).strength.watchExerciseNotes));

class ExerciseCatalog {
  ExerciseCatalog(this.exercises)
      : byId = {for (final e in exercises) e.id: e},
        index = ExerciseIndex(exercises);

  final List<Exercise> exercises;
  final Map<String, Exercise> byId;
  final ExerciseIndex index;
}

final exercisesProvider = Provider<AsyncValue<ExerciseCatalog>>((ref) {
  final catalog = ref.watch(exerciseCatalogProvider);
  final custom = ref.watch(customExercisesProvider);
  return combineAsync([catalog, custom], () => ExerciseCatalog([...custom.requireValue, ...catalog.requireValue]));
});

class StrengthData {
  const StrengthData({required this.routines, required this.workouts, required this.catalog});

  final List<Routine> routines;

  /// De la más reciente a la más antigua.
  final List<Workout> workouts;
  final ExerciseCatalog catalog;

  Exercise? exercise(String id) => catalog.byId[id];

  /// Nombre del ejercicio; si se borró, el guardado en la sesión.
  String nameOf(String id, [String? fallback]) => catalog.byId[id]?.name ?? fallback ?? l10n.common.deletedExercise;
}

final strengthDataProvider = Provider<AsyncValue<StrengthData>>((ref) {
  final routines = ref.watch(routinesProvider);
  final workouts = ref.watch(workoutsProvider);
  final catalog = ref.watch(exercisesProvider);
  return combineAsync(
    [routines, workouts, catalog],
    () => StrengthData(routines: routines.requireValue, workouts: workouts.requireValue, catalog: catalog.requireValue),
  );
});

/// Ejercicios de sesiones guardadas que el usuario revisó y dio por bien anotados.
class ReviewedUnitIssues extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    final uid = ref.watch(sessionUserProvider)?.uid;
    return uid == null ? const {} : ref.read(localStoreProvider).reviewedUnitIssues(uid);
  }

  void add(Iterable<String> ids) {
    final uid = ref.read(sessionUserProvider)?.uid;
    if (uid == null) return;
    state = {...state, ...ids};
    ref.read(localStoreProvider).addReviewedUnitIssues(uid, ids);
  }
}

final reviewedUnitIssuesProvider = NotifierProvider<ReviewedUnitIssues, Set<String>>(ReviewedUnitIssues.new);

/// Ejercicios del historial que parecen anotados en la otra unidad (100 "kg" en
/// una máquina en libras) y que el usuario aún no revisa. Arruinan las curvas de
/// progreso hasta corregirlos, por eso se muestran donde están esas curvas.
final unitIssuesProvider = Provider<List<HistoricUnitIssue>>((ref) {
  final workouts = ref.watch(workoutsProvider).value;
  if (workouts == null) return const [];
  final reviewed = ref.watch(reviewedUnitIssuesProvider);
  return [for (final i in findHistoricUnitIssues(workouts)) if (!reviewed.contains(i.id)) i];
});

/// Sesión en curso: vive en el dispositivo y sobrevive a cerrar la app.
///
/// El descanso se refleja en el temporizador del sistema (isla dinámica y
/// pantalla bloqueada en iOS 26+): cada cambio en la app se le comunica, y lo que
/// se hace desde la pantalla bloqueada (pausar, seguir, cancelar) vuelve a la app.
class ActiveWorkoutController extends Notifier<ActiveWorkout?> {
  /// Hora del último cambio enviado al sistema: los avisos que llegan justo
  /// después son el eco de ese cambio (por ejemplo, la cuenta vieja que se
  /// reemplaza) y no se aplican.
  int _lastCommand = 0;

  /// Órdenes al sistema en fila: si se envían a la vez (empezar y saltar en un
  /// segundo) pueden llegar en desorden y dejar una alarma suelta.
  Future<void> _queue = Future.value();

  /// La última cuenta no se pudo crear en el sistema (el fin del descanso se
  /// avisa con una notificación): lo que informe el sistema no es este descanso.
  bool _systemFailed = false;

  @override
  ActiveWorkout? build() {
    final user = ref.watch(sessionUserProvider);
    final timer = ref.watch(restTimerServiceProvider);
    final sub = timer.changes.listen(_fromSystem);
    final lifecycle = AppLifecycleListener(onResume: () => unawaited(_reconcile()));
    ref.onDispose(() {
      sub.cancel();
      lifecycle.dispose();
    });
    final saved = user == null ? null : ref.read(localStoreProvider).readActiveWorkout(user.uid);
    if (saved?.rest != null) Future.microtask(_reconcile);
    return saved;
  }

  void set(ActiveWorkout? w) {
    final before = state?.rest;
    _store(w);
    final command = restCommand(before, w?.rest, DateTime.now().millisecondsSinceEpoch);
    if (command != null) unawaited(_send(command));
  }

  void _store(ActiveWorkout? w) {
    state = w;
    final uid = ref.read(sessionUserProvider)?.uid;
    if (uid != null) ref.read(localStoreProvider).writeActiveWorkout(uid, w);
  }

  /// Subtítulo del temporizador en la pantalla bloqueada: el nombre del entrenamiento.
  String? get _exercise => state?.name;

  /// Vuelve a enviar el descanso al sistema (por ejemplo, recién dado el permiso).
  Future<void> resyncRest() async {
    final rest = state?.rest;
    if (rest == null) return;
    final seconds = rest.remaining(DateTime.now().millisecondsSinceEpoch);
    if (seconds > 0) await _send(StartRest(seconds, paused: rest.paused));
  }

  Future<void> _send(RestCommand command) => _queue = _queue.then((_) => _run(command));

  Future<void> _run(RestCommand command) async {
    if (!ref.mounted) return;
    _lastCommand = DateTime.now().millisecondsSinceEpoch;
    final timer = ref.read(restTimerServiceProvider);
    try {
      switch (command) {
        case StartRest(:final seconds, :final paused):
          await timer.start(seconds: seconds, exercise: _exercise);
          if (paused) await timer.pause();
        case PauseRest():
          await timer.pause();
        case ResumeRest(:final seconds):
          await timer.resume(seconds: seconds, exercise: _exercise);
        case CancelRest():
          await timer.cancel();
      }
      if (command is StartRest || command is ResumeRest) _systemFailed = false;
    } on Object catch (e) {
      // El descanso sigue en la pantalla del entrenamiento y el fin se avisa con
      // una notificación; se informa para que no pase inadvertido.
      debugPrint('No se pudo actualizar el temporizador del sistema: $e');
      if (command is StartRest || command is ResumeRest) {
        _systemFailed = true;
        if (ref.mounted) ref.read(restTimerIssueProvider.notifier).report(e);
      }
    }
    _lastCommand = DateTime.now().millisecondsSinceEpoch;
  }

  /// Lo que pasó en la pantalla bloqueada o en la isla dinámica.
  void _fromSystem(RestAlarmSnapshot? snapshot) {
    final w = state;
    final rest = w?.rest;
    if (w == null || rest == null || _systemFailed) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastCommand < 1500) return;
    final next = applyRestSnapshot(rest, snapshot, now);
    if (!identical(next, rest)) _store(w.withRest(next));
  }

  /// Al volver a la app (o al abrirla), se lee el estado del sistema: pudo
  /// cambiar desde la pantalla bloqueada mientras la app no corría.
  Future<void> _reconcile() async {
    final timer = ref.read(restTimerServiceProvider);
    // Sin permiso de alarmas el descanso no está en el sistema: su "no hay
    // temporizador" no significa que se haya cancelado.
    if (state?.rest == null || _systemFailed || !await timer.systemActive) return;
    final snapshot = await timer.current();
    if (ref.mounted) _fromSystem(snapshot);
  }

  void update(ActiveWorkout Function(ActiveWorkout w) fn) {
    final current = state;
    if (current != null) set(fn(current));
  }
}

final activeWorkoutProvider = NotifierProvider<ActiveWorkoutController, ActiveWorkout?>(ActiveWorkoutController.new);

/// Último problema del temporizador del sistema (null = ninguno). La pantalla del
/// entrenamiento lo muestra una vez.
class RestTimerIssue extends Notifier<String?> {
  @override
  String? build() => null;

  void report(Object error) =>
      state = l10n.common.restNoticeOnly;

  void clear() => state = null;
}

final restTimerIssueProvider = NotifierProvider<RestTimerIssue, String?>(RestTimerIssue.new);

// ---------------------------------------------------------------------------
// Actividad: calendario y racha
// ---------------------------------------------------------------------------

/// Días con registros en el diario. La primera vez crea el resumen de los días
/// registrados antes de que existiera.
final loggedDaysProvider = StreamProvider<List<LoggedDay>>((ref) {
  final diary = ref.watch(backendProvider).diary;
  return _forUser(ref, (uid) async* {
    try {
      await diary.ensureDayIndex(uid);
    } on Object catch (e) {
      // Sin red se reintenta en la próxima apertura; mientras, se ven los días ya resumidos.
      debugPrint('No se pudo crear el resumen de días: $e');
    }
    yield* diary.watchLoggedDays(uid);
  });
});

/// Fecha → actividad de cada módulo (nutrición, fuerza y cardio).
final activityProvider = Provider<AsyncValue<Map<String, DayActivity>>>((ref) {
  final days = ref.watch(loggedDaysProvider);
  final workouts = ref.watch(workoutsProvider);
  final cardio = ref.watch(cardioActivitiesProvider);
  return combineAsync(
    [days, workouts, cardio],
    () => buildActivity(days: days.requireValue, workouts: workouts.requireValue, cardio: cardio.requireValue),
  );
});

/// Días de descanso de la racha (1 = lunes … 7 = domingo), guardados en el perfil.
final streakRestDaysProvider = StreamProvider<Set<int>>((ref) => _forUser(ref, ref.watch(backendProvider).profile.watchStreakRestDays));

final streakProvider = Provider<AsyncValue<StreakInfo>>((ref) {
  final today = ref.watch(todayProvider);
  final activity = ref.watch(activityProvider);
  final rest = ref.watch(streakRestDaysProvider);
  return combineAsync(
    [activity, rest],
    () => computeStreak([for (final d in activity.requireValue.values) if (d.counts) d.date], today, restWeekdays: rest.requireValue),
  );
});

final streakCelebrationProvider =
    StreamProvider<StreakCelebration?>((ref) => _forUser(ref, ref.watch(backendProvider).profile.watchStreakCelebration));

/// Hito de racha recién alcanzado que aún no se celebra (null si no hay).
final pendingMilestoneProvider = Provider<int?>((ref) {
  final streak = ref.watch(streakProvider).value;
  final last = ref.watch(streakCelebrationProvider);
  if (streak == null || !last.hasValue || !ref.watch(streakVisibleProvider)) return null;
  return milestoneToCelebrate(streak, last.value, ref.watch(todayProvider));
});

// ---------------------------------------------------------------------------
// Plan de entrenamiento y recordatorios
// ---------------------------------------------------------------------------

final trainingPlanProvider = StreamProvider<TrainingPlan>((ref) => _forUser(ref, ref.watch(backendProvider).profile.watchTrainingPlan));

/// Rutina que toca: la de la próxima sesión de la semana o, sin plan semanal, la que sigue en
/// el programa (null sin programa).
final nextRoutineProvider = Provider<Routine?>((ref) {
  final plan = ref.watch(trainingPlanProvider).value;
  final data = ref.watch(strengthDataProvider).value;
  if (plan == null || data == null) return null;
  // Vienen en el orden en que se harán.
  final id = ref.watch(upcomingRoutinesProvider).values.firstOrNull ?? nextRoutineId(plan, data.workouts);
  return data.routines.where((r) => r.id == id).firstOrNull;
});

// ---------------------------------------------------------------------------
// Perfil del deportista y plan semanal (motor de sugerencias, fase 1)
// ---------------------------------------------------------------------------

/// Respuestas del cuestionario inicial (null si no lo ha respondido).
final athleteProfileProvider = StreamProvider<AthleteProfile?>((ref) => _forUser(ref, ref.watch(backendProvider).profile.watchAthleteProfile));

/// Plan semanal aceptado (null si no hay).
final weeklyPlanProvider = StreamProvider<WeeklyPlan?>((ref) => _forUser(ref, ref.watch(backendProvider).profile.watchWeeklyPlan));

/// Plan que sugiere el motor para el perfil guardado (null sin cuestionario).
/// Se calcula una vez por perfil: revisa todas las semanas posibles (decenas de ms).
final suggestedPlanProvider = Provider<WeeklyPlan?>((ref) {
  ref.watch(languageProvider);
  final profile = ref.watch(athleteProfileProvider).value;
  return profile == null ? null : buildWeeklyPlan(profile);
});

// ---------------------------------------------------------------------------
// Alertas de fatiga (motor de sugerencias, fase 2)
// ---------------------------------------------------------------------------

/// Razón ATL/CTL desde la que se avisa (configurable; 1,3 por defecto).
class FatigueThresholdController extends Notifier<double> {
  @override
  double build() => ref.read(localStoreProvider).fatigueThreshold ?? defaultRatioThreshold;

  void set(double value) {
    state = value;
    ref.read(localStoreProvider).setFatigueThreshold(value);
  }
}

final fatigueThresholdProvider = NotifierProvider<FatigueThresholdController, double>(FatigueThresholdController.new);

/// Respuestas a las alertas (las respondidas no vuelven a aparecer).
final suggestionResponsesProvider =
    StreamProvider<Map<String, SuggestionResponse>>((ref) => _forUser(ref, ref.watch(backendProvider).profile.watchSuggestionResponses));

/// Gasto por fórmula, con el perfil y el último peso; null si faltan datos.
final formulaEnergyProvider = Provider<FormulaEnergy?>((ref) {
  final body = ref.watch(bodyProfileProvider).value ?? const BodyProfile();
  return formulaEnergy(body, ref.watch(weightsProvider).value?.lastOrNull?.kg, ref.watch(todayProvider));
});

/// Gasto diario estimado: con los registros de comida y peso o, si aún no
/// alcanzan, con la fórmula (null si faltan datos del perfil).
final dailyExpenditureProvider = Provider<int?>((ref) {
  final today = ref.watch(todayProvider);
  final days = ref.watch(loggedDaysProvider).value ?? const [];
  final weights = ref.watch(weightsProvider).value ?? const [];
  final formula = ref.watch(formulaEnergyProvider);
  final observed = observedEnergy(days, weights, today, routeKcal: ref.watch(routeWindowKcalProvider), restingKcal: formula?.bmr);
  return observed?.tdee ?? formula?.tdee;
});

/// Alertas vigentes sin responder, de la más importante a la menos. Se recalculan
/// al registrar algo y al volver a abrir la app.
final fatigueAlertsProvider = Provider<AsyncValue<List<FatigueAlert>>>((ref) {
  ref.watch(languageProvider);
  ref.watch(reminderClockProvider);
  final workouts = ref.watch(workoutsProvider);
  final cardio = ref.watch(cardioActivitiesProvider);
  final responses = ref.watch(suggestionResponsesProvider);
  return combineAsync([workouts, cardio, responses], () {
    final answered = responses.requireValue.values;
    return [
      for (final a in fatigueAlerts(AlertContext(
        now: ref.watch(clockProvider)(),
        workouts: workouts.requireValue,
        cardio: cardio.requireValue,
        plan: ref.watch(upcomingPlanProvider),
        days: ref.watch(loggedDaysProvider).value ?? const [],
        dailyExpenditure: ref.watch(dailyExpenditureProvider),
        ratioThreshold: ref.watch(fatigueThresholdProvider),
      )))
        if (!isAnswered(a, answered)) a,
    ];
  });
});

class ReminderSettingsController extends Notifier<ReminderSettings> {
  @override
  ReminderSettings build() => ref.read(localStoreProvider).reminders;

  void set(ReminderSettings r) {
    state = r;
    ref.read(localStoreProvider).setReminders(r);
  }
}

final reminderSettingsProvider = NotifierProvider<ReminderSettingsController, ReminderSettings>(ReminderSettingsController.new);

/// Cambia al volver a abrir la app y a la medianoche, para recalcular con la hora actual.
class ReminderClock extends Notifier<int> {
  @override
  int build() => 0;

  void tick() => state++;
}

final reminderClockProvider = NotifierProvider<ReminderClock, int>(ReminderClock.new);

/// Avisos que deberían estar programados ahora; null mientras cargan los datos.
final reminderPlanProvider = Provider<List<PlannedReminder>?>((ref) {
  ref.watch(languageProvider);
  ref.watch(reminderClockProvider);
  final settings = ref.watch(reminderSettingsProvider);
  if (ref.watch(sessionUserProvider) == null || !settings.any) return const [];
  final now = ref.watch(clockProvider)();
  final today = toDateKey(now);
  final entries = ref.watch(dayEntriesProvider(today));
  final workouts = ref.watch(workoutsProvider);
  final plan = ref.watch(trainingPlanProvider);
  final streak = ref.watch(streakProvider);
  if (!entries.hasValue || !workouts.hasValue || !plan.hasValue || !streak.hasValue) return null;
  final alerts = settings.fatigue ? ref.watch(fatigueAlertsProvider).value ?? const <FatigueAlert>[] : const <FatigueAlert>[];
  final week = settings.training || settings.cardio ? ref.watch(upcomingPlanProvider) : null;
  final names = week == null ? const <String, String>{} : ref.watch(upcomingNamesProvider);
  final reminders = planReminders(
    settings,
    ReminderContext(
      now: now,
      mealsLoggedToday: entries.requireValue.map((e) => e.meal).toSet(),
      trainedToday: workouts.requireValue.any((w) => w.date == today),
      cardioToday: settings.cardio && (ref.watch(cardioActivitiesProvider).value?.any((a) => a.date == today) ?? false),
      trainingWeekdays: plan.requireValue.weekdays,
      nextRoutine: ref.watch(nextRoutineProvider)?.name,
      sessions: week == null
          ? null
          : {
              for (var d = 1; d <= 7; d++) d: [for (final s in week.on(d)) (name: names[s.id] ?? s.title, cardio: s.kind == SessionKind.cardio, minutes: s.minutes)],
            },
      waterMl: settings.water ? ref.watch(waterProvider(today)).value ?? 0 : 0,
      waterGoalMl: ref.watch(waterGoalProvider),
      weighedToday: settings.weigh && (ref.watch(weightsProvider).value?.any((w) => w.date == today) ?? false),
      // Con la racha oculta, ningún aviso la nombra.
      streak: ref.watch(streakVisibleProvider) ? streak.requireValue.current : 0,
      activeToday: streak.requireValue.activeToday,
      restWeekdays: ref.watch(streakRestDaysProvider).value ?? const {},
      recaps: settings.recap ? ref.watch(comingRecapsProvider) : const {},
      groupEnds: settings.groups ? ref.watch(groupEndsProvider) : const [],
    ),
  );
  final all = [...reminders, ...fatigueReminders(alerts, now: now, trainingAt: settings.trainingAt)]..sort((a, b) => a.at.compareTo(b.at));
  return all.take(maxReminders).toList();
});

/// A qué hora conviene avisar según cuándo suele entrenar (null si aún no se sabe).
final usualNoticesProvider = Provider<({int? strength, int? cardio})>((ref) => (
      strength: usualNotice((ref.watch(workoutsProvider).value ?? const []).map((w) => w.startedAt)),
      cardio: usualNotice((ref.watch(cardioActivitiesProvider).value ?? const []).map((a) => a.startedAt)),
    ));

/// Resumen del día para los widgets de la pantalla de inicio (null mientras cargan los datos).
final homeWidgetDataProvider = Provider<HomeWidgetData?>((ref) {
  final language = ref.watch(languageProvider);
  ref.watch(reminderClockProvider);
  if (ref.watch(sessionUserProvider) == null) return null;
  final today = ref.watch(todayProvider);
  final entries = ref.watch(dayEntriesProvider(today)).value;
  final streak = ref.watch(streakProvider).value;
  final goals = ref.watch(dayGoalsProvider(today));
  if (entries == null || streak == null || goals == null) return null;
  final totals = sumMacros(entries.map((e) => e.macros));
  return HomeWidgetData(
    date: today,
    streak: ref.watch(streakVisibleProvider) ? streak.current : HomeWidgetData.hiddenStreak,
    activeToday: streak.activeToday,
    kcal: ref.watch(localFlagProvider(UiFlag.kcalHidden)) ? HomeWidgetData.hiddenKcal : totals.kcal,
    kcalMin: goals.range(MacroKey.kcal).min,
    kcalMax: goals.range(MacroKey.kcal).max,
    protein: totals.protein,
    proteinMin: goals.range(MacroKey.protein).min,
    waterMl: ref.watch(waterProvider(today)).value ?? 0,
    waterGoalMl: ref.watch(waterGoalProvider),
    nextRoutine: ref.watch(nextRoutineProvider)?.name,
    carbs: totals.carbs,
    carbsMin: goals.range(MacroKey.carbs).min,
    fat: totals.fat,
    fatMax: goals.range(MacroKey.fat).max,
    fiber: totals.fiber,
    fiberMin: goals.range(MacroKey.fiber).min,
    steps: ref.watch(weekStepsProvider(today)).value?.where((d) => d.date == today).firstOrNull?.steps,
    stepsGoal: ref.watch(stepsGoalProvider),
    routeBonusKcal: ref.watch(localFlagProvider(UiFlag.kcalHidden)) ? 0 : ref.watch(routeBonusKcalProvider(today)),
    updatedAt: DateTime.now().millisecondsSinceEpoch,
    language: language.name,
  );
});

// ---------------------------------------------------------------------------
// Preferencias
// ---------------------------------------------------------------------------

/// Marca del teléfono que la interfaz escucha (ver [UiFlag]).
class LocalFlagController extends Notifier<bool> {
  LocalFlagController(this.key);

  final UiFlag key;

  @override
  bool build() => ref.read(localStoreProvider).flag(key.name);

  void set(bool value) {
    if (state == value) return;
    state = value;
    ref.read(localStoreProvider).setFlag(key.name, value);
  }
}

/// Avisos vistos y tarjetas ocultadas por el usuario (viven en el teléfono).
enum UiFlag {
  /// Ya vio cómo se usan los gestos de la lista de rutinas.
  routineGesturesSeen,

  /// Cerró "¿No sabes qué entrenar?".
  strengthSuggestionDismissed,

  /// Ocultó "Hoy en tu plan" de la pantalla de Fuerza.
  weeklyPlanCardHidden,

  /// Apagó el ritmo del día: el diario y «Hoy» solo muestran lo anotado.
  paceHidden,

  /// Cerró en «Hoy» el recordatorio de completar el cuestionario.
  setupCardDismissed,

  /// Ya respondió si quiere recordatorios.
  remindersOffered,

  /// Ya leyó cómo se calcularon sus primeros rangos.
  ranksIntroSeen,

  /// No quiere ver las calorías, ni su peso (ver `app/privacy.dart`).
  kcalHidden,
  weightHidden,

  /// Pide Face ID para ver las fotos y las medidas.
  bodyLocked,

  /// Usa el sueño de Apple Salud en la preparación del día.
  sleepConnected,
}

final localFlagProvider = NotifierProvider.family<LocalFlagController, bool, UiFlag>(LocalFlagController.new);

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.values.where((m) => m.name == ref.read(localStoreProvider).themeMode).firstOrNull ?? ThemeMode.system;

  void set(ThemeMode mode) {
    state = mode;
    ref.read(localStoreProvider).setThemeMode(mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);

/// Meta diaria de pasos (en el teléfono).
class StepsGoalController extends Notifier<int> {
  @override
  int build() => ref.read(localStoreProvider).stepsGoal ?? defaultStepsGoal;

  void set(int goal) {
    state = goal;
    ref.read(localStoreProvider).setStepsGoal(goal);
  }
}

final stepsGoalProvider = NotifierProvider<StepsGoalController, int>(StepsGoalController.new);

/// Unidad de peso preferida: la de los ejercicios que nunca se anotaron y la de los
/// totales (volumen, gráficos). Cada ejercicio recuerda además la suya (una máquina
/// en libras sigue en libras aunque la preferida sea kg).
class WeightUnitController extends Notifier<WeightUnit> {
  @override
  WeightUnit build() => WeightUnit.from(ref.read(localStoreProvider).weightUnit);

  void set(WeightUnit unit) {
    state = unit;
    ref.read(localStoreProvider).setWeightUnit(unit.name);
  }
}

final weightUnitProvider = NotifierProvider<WeightUnitController, WeightUnit>(WeightUnitController.new);

// ---------------------------------------------------------------------------
// Acciones (escrituras). Leen el usuario al momento de llamar.
// ---------------------------------------------------------------------------

class NutritionActions {
  NutritionActions(this._ref);

  final Ref _ref;

  Backend get _b => _ref.read(backendProvider);

  String get uid => _requireUid(_ref);

  Future<Food> createFood(FoodInput input, {FoodSource source = FoodSource.userSource}) async {
    final id = await _b.foods.createFood(input, uid, source);
    return Food(
      id: id,
      name: input.name,
      aliases: input.aliases,
      brand: input.brand,
      barcode: input.barcode,
      per100g: input.per100g,
      portions: input.portions,
      density: input.density,
      source: source,
      createdBy: uid,
      fiberMissing: input.fiberMissing,
    );
  }

  Future<Food> updateFood(Food food, FoodInput input) async {
    // Un alimento base se guarda con su nombre original, aunque se vea en inglés.
    final base = _ref.read(seedByIdProvider)[food.id];
    final stored = base != null && input.name == base.english?.name ? input.named(base.name) : input;
    await _b.foods.updateFood(food.id, stored);
    return food.copyWith(input: input);
  }

  /// Importa la semilla y completa la fibra de los alimentos propios que no la tenían.
  Future<SeedPlan> importSeed() async {
    final plan = _ref.read(seedPlanProvider);
    if (plan == null || plan.pending == 0) return const SeedPlan(missing: [], fiberPatches: []);
    await _b.foods.importSeed(missing: plan.missing, fiberPatches: plan.fiberPatches);
    return plan;
  }

  Future<String> saveRecipe(Recipe recipe, {String? id}) => _b.recipes.saveRecipe(recipe, id: id);

  Future<void> deleteRecipe(String id) => _b.recipes.deleteRecipe(id);

  /// Devuelve los registros creados, por si hay que deshacer.
  Future<List<DiaryEntry>> addEntries(String date, List<NewDiaryEntry> entries) async {
    final ids = await _b.diary.addEntries(uid, date, entries);
    _ref.read(quickFoodsProvider.notifier).recordUse(entries);
    final now = DateTime.now().millisecondsSinceEpoch;
    return [for (final (i, e) in entries.indexed) DiaryEntry.of(e, id: ids[i], createdAt: now)];
  }

  Future<void> deleteEntry(String date, DiaryEntry entry) => _b.diary.deleteEntry(uid, date, entry);

  Future<void> deleteEntries(String date, List<DiaryEntry> entries) => Future.wait([for (final e in entries) _b.diary.deleteEntry(uid, date, e)]);

  /// Corrige un registro y, si `to` es otro día, lo mueve (R24.1).
  Future<void> updateEntry(String date, DiaryEntry before, DiaryEntry after, {String? to}) async {
    await _b.diary.updateEntry(uid, date, before, after, to: to ?? date);
    // La cantidad corregida es la que se propone la próxima vez.
    if (after.refId != before.refId || after.grams != before.grams) _ref.read(quickFoodsProvider.notifier).correctAmount(after);
  }

  Future<void> restoreEntry(String date, DiaryEntry entry) => _b.diary.restoreEntry(uid, date, entry);

  /// Copia registros de otro día a `date`, con los macros del catálogo actual.
  Future<int> repeatEntries(String date, List<DiaryEntry> source) async {
    final data = _ref.read(nutritionDataProvider).value;
    final copies = copyEntries(source, foods: data?.ctx.foods ?? const {}, recipes: data?.ctx.recipes ?? const {});
    if (copies.isNotEmpty) await addEntries(date, copies);
    return copies.length;
  }

  Future<void> saveGoals(Goals goals) => _b.profile.saveGoals(uid, goals);

  Future<void> saveWeight(WeightEntry entry) => _b.profile.saveWeight(uid, entry);

  Future<void> deleteWeight(String date) => _b.profile.deleteWeight(uid, date);

  Future<void> saveMeasurement(MeasurementEntry entry) => _b.profile.saveMeasurement(uid, entry);

  Future<void> deleteMeasurement(String date) => _b.profile.deleteMeasurement(uid, date);

  Future<void> addWater(String date, double ml) => _b.diary.addWater(uid, date, ml);

  Future<void> saveBodyGoal(BodyGoal goal) => _b.profile.saveBodyGoal(uid, goal);

  /// Guarda la meta corporal y reajusta los objetivos diarios a ella (calorías y
  /// macros con el gasto estimado). Devuelve los objetivos anteriores y los nuevos
  /// para poder deshacer; `next` es null si faltan datos para calcular el gasto.
  Future<({Goals? previous, Goals? next})> saveBodyGoalAndRetarget(BodyGoal goal) async {
    await saveBodyGoal(goal);
    final previous = _ref.read(goalsProvider).value;
    final tdee = _ref.read(dailyExpenditureProvider);
    final kg = _ref.read(weightsProvider).value?.lastOrNull?.kg;
    if (previous == null || tdee == null || kg == null) return (previous: previous, next: null);
    final next = suggestGoals(tdee: tdee, kg: kg, goal: goal.type, current: previous, restingKcal: _ref.read(formulaEnergyProvider)?.bmr);
    await saveGoals(next);
    return (previous: previous, next: next);
  }

  Future<void> saveBodyProfile(BodyProfile profile) => _b.profile.saveBodyProfile(uid, profile);

  Future<void> saveTrainingPlan(TrainingPlan plan) => _b.profile.saveTrainingPlan(uid, plan);

  /// Guarda el cuestionario: las respuestas del deportista, sus datos corporales y
  /// su peso de hoy (si cambió), que también usa el gasto calórico.
  Future<void> saveAthleteAnswers(AthleteProfile profile, {BodyProfile? body, double? weightKg}) async {
    await _b.profile.saveAthleteProfile(uid, profile.copyWith(answeredAt: todayKey()));
    if (body != null) await _b.profile.saveBodyProfile(uid, body);
    // Del repositorio y no del proveedor: este puede estar en pausa si ninguna pantalla lo escucha.
    final last = (await _b.profile.watchWeights(uid).first).lastOrNull?.kg;
    if (weightKg != null && weightKg != last) await _b.profile.saveWeight(uid, WeightEntry(date: todayKey(), kg: weightKg));
  }

  /// Guarda que se aceptaron los términos vigentes.
  Future<void> acceptTerms() => _b.profile.saveConsent(uid, Consent(version: termsVersion, date: todayKey()));

  Future<void> saveStreakRestDays(Set<int> weekdays) => _b.profile.saveStreakRestDays(uid, weekdays);

  /// Marca el hito como celebrado en esta racha (no se repite en otro dispositivo).
  Future<void> markStreakCelebrated(StreakCelebration c) => _b.profile.saveStreakCelebration(uid, c);
}

final nutritionActionsProvider = Provider<NutritionActions>(NutritionActions.new);

class StrengthActions {
  StrengthActions(this._ref);

  final Ref _ref;

  StrengthRepository get _repo => _ref.read(backendProvider).strength;

  String get _uid => _requireUid(_ref);

  /// `note` y `folder` en null dejan lo que tenía la rutina.
  Future<String> saveRoutine({required String name, required List<RoutineExercise> exercises, String? id, String? note, String? folder}) =>
      _repo.saveRoutine(_uid, name: name, exercises: exercises, id: id, note: note, folder: folder);

  Future<void> deleteRoutine(String id) => _repo.deleteRoutine(_uid, id);

  Future<String> saveWorkout(NewWorkout w) => _repo.saveWorkout(_uid, w);

  Future<void> deleteWorkout(String id) => _repo.deleteWorkout(_uid, id);

  /// Vuelve a guardar una sesión con su mismo id: al deshacer un borrado o al corregirla.
  Future<void> restoreWorkout(Workout w) => _repo.restoreWorkout(_uid, w);

  Future<void> saveExerciseNote(String exerciseId, String note) => _repo.saveExerciseNote(_uid, exerciseId, note);

  Future<void> setWorkoutRpe(String id, int rpe) => _repo.setWorkoutRpe(_uid, id, rpe);

  /// Corrige la unidad de ejercicios ya guardados: los números anotados se
  /// mantienen y cambian los kg (100 "kg" pasa a 100 lb = 45,4 kg).
  Future<void> fixUnits(Iterable<HistoricUnitIssue> issues) async {
    final workouts = {for (final w in _ref.read(workoutsProvider).value ?? const <Workout>[]) w.id: w};
    final byWorkout = <String, Map<int, WeightUnit>>{};
    for (final i in issues) {
      byWorkout.putIfAbsent(i.workoutId, () => {})[i.exerciseIndex] = i.likely;
    }
    for (final MapEntry(key: id, value: units) in byWorkout.entries) {
      final w = workouts[id];
      if (w != null) await _repo.setWorkoutExercises(_uid, id, fixedExercises(w, units));
    }
  }

  /// Cambia a mano la unidad con que se anotó un ejercicio de una sesión guardada.
  Future<void> setExerciseUnit(Workout w, int index, WeightUnit to) => _repo.setWorkoutExercises(_uid, w.id, fixedExercises(w, {index: to}));

  Future<Exercise> createCustomExercise({required String name, String? equipment, required List<String> primary, List<String> secondary = const []}) =>
      _repo.createCustomExercise(_uid, name: name, equipment: equipment, primary: primary, secondary: secondary);

  Future<void> saveCustomExercise(Exercise e) => _repo.saveCustomExercise(_uid, e);

  /// Borra un ejercicio propio. Lo hecho con él se conserva, con su nombre.
  Future<void> deleteCustomExercise(String id) => _repo.deleteCustomExercise(_uid, id);

  /// Une un ejercicio propio con otro: sus sesiones y rutinas pasan al que queda, y el
  /// propio desaparece. Devuelve cómo estaba todo, para deshacerlo.
  Future<Future<void> Function()> mergeExercise(Exercise from, Exercise to) async {
    final workouts = [for (final w in _ref.read(workoutsProvider).value ?? const <Workout>[]) if (w.exercises.any((e) => e.exerciseId == from.id)) w];
    final routines = [for (final r in _ref.read(routinesProvider).value ?? const <Routine>[]) if (r.exercises.any((e) => e.exerciseId == from.id)) r];
    for (final w in workouts) {
      await _repo.setWorkoutExercises(_uid, w.id, [for (final e in w.exercises) e.exerciseId == from.id ? e.movedTo(to.id, to.name) : e]);
    }
    for (final r in routines) {
      await _repo.saveRoutine(_uid, id: r.id, name: r.name, exercises: [
        for (final e in r.exercises)
          e.exerciseId == from.id ? RoutineExercise(exerciseId: to.id, sets: e.sets, restSec: e.restSec, unit: e.unit, group: e.group, mode: e.mode) : e,
      ]);
    }
    await _repo.deleteCustomExercise(_uid, from.id);
    return () async {
      await _repo.saveCustomExercise(_uid, from);
      for (final w in workouts) {
        await _repo.setWorkoutExercises(_uid, w.id, w.exercises);
      }
      for (final r in routines) {
        await _repo.saveRoutine(_uid, id: r.id, name: r.name, exercises: r.exercises);
      }
    };
  }

  /// Guarda las sesiones traídas de un archivo. `onProgress` va avisando cuántas lleva.
  Future<List<String>> importWorkouts(List<NewWorkout> workouts, {void Function(int done)? onProgress}) async {
    final ids = <String>[];
    // En grupos: de a una sería lento y todas a la vez saturaría la conexión.
    for (var i = 0; i < workouts.length; i += 20) {
      ids.addAll(await Future.wait([for (final w in workouts.skip(i).take(20)) _repo.saveWorkout(_uid, w)]));
      onProgress?.call(ids.length);
    }
    await saveSettingsDoc(_ref, SettingsDoc.imports, {'ids': ids, 'at': DateTime.now().millisecondsSinceEpoch});
    return ids;
  }

  /// Quita las sesiones de la última importación.
  Future<int> undoImport() async {
    final doc = await readSettingsDoc(_ref, SettingsDoc.imports);
    final ids = {for (final id in doc['ids'] as List? ?? const []) '$id'};
    final kept = {for (final w in _ref.read(workoutsProvider).value ?? const <Workout>[]) w.id};
    final gone = ids.where(kept.contains).toList();
    for (var i = 0; i < gone.length; i += 20) {
      await Future.wait([for (final id in gone.skip(i).take(20)) _repo.deleteWorkout(_uid, id)]);
    }
    await saveSettingsDoc(_ref, SettingsDoc.imports, const {});
    return gone.length;
  }

  /// Crea las rutinas del programa y lo deja como plan: los recordatorios y la
  /// pantalla de Fuerza sabrán qué rutina toca. Devuelve cuántas rutinas creó.
  /// Si ya se sigue ese programa y sus rutinas existen, no las duplica.
  /// `offset`: con qué rutina parte la rotación (la que calza con la semana sugerida).
  Future<int> adoptProgram(Program program, {Set<int>? weekdays, int offset = 0}) async {
    // Del repositorio y no de los proveedores: pueden estar en pausa si ninguna pantalla los escucha.
    final current = await _ref.read(backendProvider).profile.watchTrainingPlan(_uid).first;
    final routines = await _repo.watchRoutines(_uid).first;
    final existing = {for (final r in routines) r.id};
    final reuse = current.programId == program.id && current.routineIds.length == program.routines.length && current.routineIds.every(existing.contains);
    // routineIds del plan guardado pueden venir rotados: se reordenan según el programa.
    final ids = reuse
        ? _programOrder(current, program, routines)
        : [for (final r in routinesFromProgram(program)) await _repo.saveRoutine(_uid, name: r.name, exercises: r.exercises)];
    final n = ids.length;
    final rotated = n == 0 ? ids : [for (var i = 0; i < n; i++) ids[(offset + i) % n]];
    await _ref.read(backendProvider).profile.saveTrainingPlan(
          _uid,
          TrainingPlan(weekdays: weekdays ?? defaultWeekdays(program.days), programId: program.id, routineIds: rotated, startDate: todayKey()),
        );
    return reuse ? 0 : n;
  }

  /// Ids del plan en el orden de las rutinas del programa (por nombre).
  List<String> _programOrder(TrainingPlan plan, Program program, List<Routine> routines) {
    final byName = {for (final r in routines) if (plan.routineIds.contains(r.id)) r.name: r.id};
    final ordered = [for (final day in program.routines) ?byName[day.name]];
    return ordered.length == plan.routineIds.length ? ordered : plan.routineIds;
  }

  /// Acepta el plan semanal: deja su programa de fuerza con los días de fuerza
  /// del plan y lo guarda para los recordatorios y las alertas. Devuelve las rutinas creadas.
  Future<int> acceptWeeklyPlan(WeeklyPlan plan) async {
    final program = programById(plan.programId);
    var created = 0;
    if (program != null) created = await adoptProgram(program, weekdays: plan.strengthWeekdays, offset: plan.routineOffset);
    await saveSettingsDoc(_ref, SettingsDoc.weeks, forgetWeeks(await readSettingsDoc(_ref, SettingsDoc.weeks), todayKey()));
    await _ref.read(backendProvider).profile.saveWeeklyPlan(_uid, plan.accepted(todayKey()));
    return created;
  }

  /// Guarda qué hizo el usuario con una alerta: no vuelve a aparecer y queda registrado.
  Future<void> respondToAlert(FatigueAlert alert, ResponseKind response) => _ref.read(backendProvider).profile.saveSuggestionResponse(
        _uid,
        SuggestionResponse(id: alert.id, kind: alert.kind.name, response: response, date: todayKey(), title: alert.title),
      );

  /// Deja el plan semanal sugerido. Si se había sumado su programa de fuerza,
  /// también se deja (las rutinas creadas y los entrenamientos se conservan).
  Future<void> declineWeeklyPlan() async {
    final weekly = _ref.read(weeklyPlanProvider).value;
    final training = _ref.read(trainingPlanProvider).value;
    // Una carrera en preparación sigue sin él.
    final racing = weekly != null && RaceGoal.fromMap(await readSettingsDoc(_ref, SettingsDoc.race)) != null;
    await _ref.read(backendProvider).profile.saveWeeklyPlan(_uid, racing ? weekly.onlyRace(Reason(l10n.race.whyOnlyRace)) : null);
    if (weekly?.programId != null && training?.programId == weekly!.programId) await leaveProgram();
  }

  /// Deja de seguir el programa; las rutinas y los días de entrenamiento se conservan.
  Future<void> leaveProgram() async {
    final plan = _ref.read(trainingPlanProvider).value ?? const TrainingPlan();
    await _ref.read(backendProvider).profile.saveTrainingPlan(_uid, plan.withoutProgram());
  }
}

final strengthActionsProvider = Provider<StrengthActions>(StrengthActions.new);

final lookupProvider = Provider<LookupRepository>((ref) => ref.watch(backendProvider).lookup);
