/// Backend en memoria: modo demostración (sin red ni Firebase) y pruebas.
///
/// Se comporta como Firestore en lo que importa a la app: cada lectura es un
/// stream que emite el valor actual y luego cada cambio.
library;

import 'dart:async';
import 'dart:math' as math;

import '../../core/account/consent.dart';
import '../../core/activity/calendar.dart';
import '../../core/activity/streak.dart';
import '../../core/body/energy.dart';
import '../../core/body/measurements.dart';
import '../../core/body/progress.dart';
import '../../core/cardio/activity.dart';
import '../../core/cardio/track.dart';
import '../../core/common/date.dart';
import '../../core/groups/group_challenge.dart';
import '../../core/nutrition/macros.dart';
import '../../core/nutrition/models.dart';
import '../../core/nutrition/open_food_facts.dart';
import '../../core/nutrition/recipe.dart';
import '../../core/nutrition/goals.dart';
import '../../core/strength/models.dart';
import '../../core/strength/plan.dart';
import '../../core/suggestions/profile.dart';
import '../../core/suggestions/reason.dart';
import '../../core/suggestions/weekly_plan.dart';
import '../repositories.dart';
import 'demo_history.dart';

/// Valor observable: emite el valor actual al suscribirse y luego cada cambio.
class _Live<T> {
  _Live(this._value);

  T _value;
  final _changes = StreamController<T>.broadcast();

  T get value => _value;

  set value(T v) {
    _value = v;
    _changes.add(v);
  }

  /// Cada suscriptor tiene su propio buffer: si Riverpod pausa la suscripción
  /// (nadie escucha el proveedor), los cambios llegan al reanudarla.
  Stream<T> get stream => Stream.multi((c) {
        c.add(_value);
        final sub = _changes.stream.listen(c.add);
        // Sin devolver el Future de cancelar: `stream.first` lo esperaría y, en las
        // pruebas con reloj simulado, no terminaría nunca.
        c.onCancel = () {
          sub.cancel();
        };
      });
}

var _ids = 0;
String _newId(String prefix) => '$prefix-${DateTime.now().microsecondsSinceEpoch}-${_ids++}';

const demoUser = AppUser(uid: 'demo', displayName: 'Usuario de prueba', email: 'demo@local');

class MemoryAuthRepository implements AuthRepository {
  MemoryAuthRepository({bool signedIn = false}) : _user = _Live(signedIn ? demoUser : null);

  final _Live<AppUser?> _user;

  @override
  SignInMethod get method => SignInMethod.demo;

  @override
  AppUser? get currentUser => _user.value;

  @override
  Stream<AppUser?> watchUser() => _user.stream;

  @override
  Future<void> signIn() async => _user.value = demoUser;

  @override
  Future<void> signOut() async => _user.value = null;
}

class MemoryFoodRepository implements FoodRepository {
  MemoryFoodRepository([List<Food> initial = const []]) : _foods = _Live(List.of(initial));

  final _Live<List<Food>> _foods;

  @override
  Stream<List<Food>> watchFoods() => _foods.stream;

  @override
  Future<String> createFood(FoodInput input, String uid, FoodSource source) async {
    final id = _newId('food');
    _foods.value = [
      ..._foods.value,
      Food(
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
      ),
    ];
    return id;
  }

  @override
  Future<void> updateFood(String id, FoodInput input) async {
    _foods.value = [for (final f in _foods.value) f.id == id ? f.copyWith(input: input) : f];
  }

  @override
  Future<void> importSeed({required List<Food> missing, required List<Food> fiberPatches}) async {
    final patched = {for (final f in fiberPatches) f.id: f};
    _foods.value = [
      for (final f in _foods.value)
        if (patched[f.id] case final p?) f.withFiber(p.per100g.fiber) else f,
      ...missing,
    ];
  }
}

class MemoryRecipeRepository implements RecipeRepository {
  MemoryRecipeRepository({List<Recipe> initial = const []}) : _recipes = _Live<List<Recipe>>([...initial]);

  final _Live<List<Recipe>> _recipes;

  @override
  Stream<List<Recipe>> watchRecipes(String uid) =>
      _recipes.stream.map((list) => list.where((r) => r.ownerId == uid).toList()..sort((a, b) => a.name.compareTo(b.name)));

  @override
  Future<String> saveRecipe(Recipe recipe, {String? id}) async {
    final key = id ?? _newId('recipe');
    _recipes.value = [..._recipes.value.where((r) => r.id != key), recipe.copyWith(id: key)];
    return key;
  }

  @override
  Future<void> deleteRecipe(String id) async => _recipes.value = _recipes.value.where((r) => r.id != id).toList();
}

class MemoryDiaryRepository implements DiaryRepository {
  MemoryDiaryRepository({Map<String, List<NewDiaryEntry>> initial = const {}, String uid = 'demo'}) {
    for (final MapEntry(key: date, value: entries) in initial.entries) {
      _store(uid, date, entries, onTime: true);
    }
  }

  final _days = <String, _Live<List<DiaryEntry>>>{};

  /// Resumen por día de cada usuario (como `users/{uid}/days` en Firestore).
  final _index = <String, _Live<Map<String, LoggedDay>>>{};

  _Live<List<DiaryEntry>> _day(String uid, String date) => _days.putIfAbsent('$uid/$date', () => _Live([]));

  _Live<Map<String, LoggedDay>> _summary(String uid) => _index.putIfAbsent(uid, () => _Live({}));

  List<String> _store(String uid, String date, List<NewDiaryEntry> entries, {required bool onTime}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final day = _day(uid, date);
    final added = [for (final e in entries) DiaryEntry.of(e, id: _newId('entry'), createdAt: now)];
    day.value = [...day.value, ...added];
    _summarize(uid, date, onTime: onTime);
    return [for (final e in added) e.id];
  }

  /// Rehace el resumen de un día con sus registros.
  void _summarize(String uid, String date, {bool onTime = false}) {
    final entries = _day(uid, date).value;
    final index = _summary(uid);
    final previous = index.value[date];
    if (previous == null && entries.isEmpty) return;
    index.value = {
      ...index.value,
      date: LoggedDay(date: date, entries: entries.length, kcal: sumMacros(entries.map((e) => e.macros)).kcal, onTime: (previous?.onTime ?? false) || onTime),
    };
  }

  @override
  Stream<List<DiaryEntry>> watchDay(String uid, String date) => _day(uid, date).stream;

  @override
  Future<List<String>> addEntries(String uid, String date, List<NewDiaryEntry> entries) async =>
      _store(uid, date, entries, onTime: loggedOnTime(date, todayKey()));

  @override
  Future<void> updateEntry(String uid, String date, DiaryEntry before, DiaryEntry after, {required String to}) async {
    final fixed = DiaryEntry.of(after, id: before.id, createdAt: before.createdAt);
    final day = _day(uid, date);
    if (to == date) {
      day.value = [for (final e in day.value) e.id == before.id ? fixed : e];
    } else {
      day.value = [for (final e in day.value) if (e.id != before.id) e];
      _day(uid, to).value = [..._day(uid, to).value, fixed];
      _summarize(uid, to, onTime: loggedOnTime(to, todayKey()));
    }
    _summarize(uid, date);
  }

  @override
  Future<void> deleteEntry(String uid, String date, DiaryEntry entry) async {
    final day = _day(uid, date);
    day.value = day.value.where((e) => e.id != entry.id).toList();
    _summarize(uid, date);
  }

  final _water = <String, _Live<double>>{};

  _Live<double> _waterOf(String uid, String date) => _water.putIfAbsent('$uid/$date', () => _Live(0));

  @override
  Stream<double> watchWater(String uid, String date) => _waterOf(uid, date).stream;

  @override
  Future<void> addWater(String uid, String date, double ml) async {
    final w = _waterOf(uid, date);
    w.value = (w.value + ml).clamp(0, double.infinity).toDouble();
  }

  @override
  Future<void> restoreEntry(String uid, String date, DiaryEntry entry) async {
    final day = _day(uid, date);
    day.value = [...day.value, entry]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    _summarize(uid, date);
  }

  @override
  Stream<List<LoggedDay>> watchLoggedDays(String uid) =>
      _summary(uid).stream.map((m) => m.values.where((d) => d.entries > 0).toList()..sort((a, b) => a.date.compareTo(b.date)));

  @override
  Future<void> ensureDayIndex(String uid) async {}
}

class MemoryProfileRepository implements ProfileRepository {
  MemoryProfileRepository({List<WeightEntry> weights = const [], BodyGoal? bodyGoal, BodyProfile body = const BodyProfile(), AthleteProfile? athlete, Consent? consent})
      : _weights = _Live(sortByDate(weights)),
        _bodyGoal = _Live(bodyGoal),
        _body = _Live(body),
        _athlete = _Live(athlete),
        _consent = _Live(consent);

  final _Live<Consent?> _consent;

  @override
  Stream<Consent?> watchConsent(String uid) => _consent.stream;

  @override
  Future<void> saveConsent(String uid, Consent consent) async => _consent.value = consent;

  final _Live<AthleteProfile?> _athlete;
  final _weekly = _Live<WeeklyPlan?>(null);
  final _measurements = _Live<List<MeasurementEntry>>([]);

  @override
  Stream<List<MeasurementEntry>> watchMeasurements(String uid) => _measurements.stream;

  @override
  Future<void> saveMeasurement(String uid, MeasurementEntry entry) async =>
      _measurements.value = [..._measurements.value.where((e) => e.date != entry.date), entry]..sort((a, b) => a.date.compareTo(b.date));

  @override
  Future<void> deleteMeasurement(String uid, String date) async => _measurements.value = _measurements.value.where((e) => e.date != date).toList();
  final _responses = _Live<Map<String, SuggestionResponse>>(const {});

  @override
  Stream<Map<String, SuggestionResponse>> watchSuggestionResponses(String uid) => _responses.stream;

  @override
  Future<void> saveSuggestionResponse(String uid, SuggestionResponse response) async =>
      _responses.value = {..._responses.value, response.id: response};

  final _goals = _Live<Goals>(defaultGoals);
  final _Live<BodyProfile> _body;
  final _celebration = _Live<StreakCelebration?>(null);
  final _restDays = _Live<Set<int>>(const {});
  final _plan = _Live<TrainingPlan>(const TrainingPlan());
  final _Live<BodyGoal?> _bodyGoal;
  final _Live<List<WeightEntry>> _weights;

  @override
  Stream<Goals> watchGoals(String uid) => _goals.stream;

  @override
  Future<void> saveGoals(String uid, Goals goals) async => _goals.value = goals;

  @override
  Stream<BodyGoal?> watchBodyGoal(String uid) => _bodyGoal.stream;

  @override
  Future<void> saveBodyGoal(String uid, BodyGoal goal) async => _bodyGoal.value = goal;

  @override
  Stream<List<WeightEntry>> watchWeights(String uid) => _weights.stream;

  @override
  Future<void> saveWeight(String uid, WeightEntry entry) async =>
      _weights.value = sortByDate([..._weights.value.where((e) => e.date != entry.date), entry]);

  @override
  Future<void> deleteWeight(String uid, String date) async => _weights.value = _weights.value.where((e) => e.date != date).toList();

  @override
  Stream<BodyProfile> watchBodyProfile(String uid) => _body.stream;

  @override
  Future<void> saveBodyProfile(String uid, BodyProfile profile) async => _body.value = profile;

  @override
  Stream<Set<int>> watchStreakRestDays(String uid) => _restDays.stream;

  @override
  Future<void> saveStreakRestDays(String uid, Set<int> weekdays) async => _restDays.value = {...weekdays};

  @override
  Stream<StreakCelebration?> watchStreakCelebration(String uid) => _celebration.stream;

  @override
  Future<void> saveStreakCelebration(String uid, StreakCelebration celebration) async => _celebration.value = celebration;

  @override
  Stream<TrainingPlan> watchTrainingPlan(String uid) => _plan.stream;

  @override
  Future<void> saveTrainingPlan(String uid, TrainingPlan plan) async => _plan.value = plan;

  @override
  Stream<AthleteProfile?> watchAthleteProfile(String uid) => _athlete.stream;

  @override
  Future<void> saveAthleteProfile(String uid, AthleteProfile profile) async => _athlete.value = profile;

  @override
  Stream<WeeklyPlan?> watchWeeklyPlan(String uid) => _weekly.stream;

  @override
  Future<void> saveWeeklyPlan(String uid, WeeklyPlan? plan) async => _weekly.value = plan;
}

class MemoryStrengthRepository implements StrengthRepository {
  MemoryStrengthRepository({List<Routine> routines = const [], List<Workout> workouts = const []})
      : _routines = _Live(List.of(routines)),
        _workouts = _Live(List.of(workouts));

  final _Live<List<Routine>> _routines;
  final _Live<List<Workout>> _workouts;
  final _custom = _Live<List<Exercise>>([]);

  @override
  Stream<List<Routine>> watchRoutines(String uid) => _routines.stream.map((l) => [...l]..sort((a, b) => a.name.compareTo(b.name)));

  @override
  Future<String> saveRoutine(String uid, {required String name, required List<RoutineExercise> exercises, String? id, String? note, String? folder}) async {
    final key = id ?? _newId('routine');
    final old = _routines.value.where((r) => r.id == key).firstOrNull;
    _routines.value = [
      ..._routines.value.where((r) => r.id != key),
      Routine(
        id: key,
        name: name,
        exercises: exercises,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
        note: note ?? old?.note ?? '',
        folder: folder ?? old?.folder ?? '',
      ),
    ];
    return key;
  }

  @override
  Future<void> deleteRoutine(String uid, String id) async => _routines.value = _routines.value.where((r) => r.id != id).toList();

  @override
  Stream<List<Workout>> watchWorkouts(String uid) => _workouts.stream.map((l) => [...l]..sort((a, b) => b.startedAt.compareTo(a.startedAt)));

  @override
  Future<String> saveWorkout(String uid, NewWorkout workout) async {
    final id = _newId('workout');
    _workouts.value = [..._workouts.value, Workout.fromNew(id, workout)];
    return id;
  }

  @override
  Future<void> deleteWorkout(String uid, String id) async => _workouts.value = _workouts.value.where((w) => w.id != id).toList();

  final _notes = _Live<Map<String, String>>({});

  @override
  Stream<Map<String, String>> watchExerciseNotes(String uid) => _notes.stream;

  @override
  Future<void> saveExerciseNote(String uid, String exerciseId, String note) async {
    final next = {..._notes.value};
    note.trim().isEmpty ? next.remove(exerciseId) : next[exerciseId] = note.trim();
    _notes.value = next;
  }

  @override
  Future<void> restoreWorkout(String uid, Workout workout) async =>
      _workouts.value = [..._workouts.value.where((w) => w.id != workout.id), workout];

  @override
  Future<void> setWorkoutRpe(String uid, String id, int rpe) async =>
      _workouts.value = [for (final w in _workouts.value) w.id == id ? w.withRpe(rpe) : w];

  @override
  Future<void> setWorkoutExercises(String uid, String id, List<WorkoutExercise> exercises) async =>
      _workouts.value = [for (final w in _workouts.value) w.id == id ? w.withExercises(exercises) : w];

  @override
  Stream<List<Exercise>> watchCustomExercises(String uid) => _custom.stream;

  @override
  Future<Exercise> createCustomExercise(String uid, {required String name, String? equipment, required List<String> primary, List<String> secondary = const []}) async {
    final e = Exercise(id: '$customExercisePrefix${_newId('ex')}', name: name, equipment: equipment, primary: primary, secondary: secondary, custom: true);
    _custom.value = [..._custom.value, e];
    return e;
  }

  @override
  Future<void> saveCustomExercise(String uid, Exercise exercise) async => _custom.value = [..._custom.value.where((e) => e.id != exercise.id), exercise];

  @override
  Future<void> deleteCustomExercise(String uid, String id) async => _custom.value = _custom.value.where((e) => e.id != id).toList();
}

class MemorySettingsRepository implements SettingsRepository {
  final _docs = <String, _Live<Map<String, dynamic>>>{};

  _Live<Map<String, dynamic>> _doc(String uid, SettingsDoc doc) => _docs.putIfAbsent('$uid/${doc.name}', () => _Live(const {}));

  @override
  Stream<Map<String, dynamic>> watch(String uid, SettingsDoc doc) => _doc(uid, doc).stream;

  @override
  Future<void> save(String uid, SettingsDoc doc, Map<String, dynamic> data) async => _doc(uid, doc).value = data;
}

/// Un reto de ejemplo para entrar con su código en la demostración.
const demoGroupCode = 'PRUEBA22';

/// Retos en memoria. Aplica las mismas reglas que la base: quien no está dentro no ve al grupo, y
/// cada persona cambia solo lo suyo (salvo quien está a cargo).
class MemoryGroupRepository implements GroupRepository {
  MemoryGroupRepository({this.uid = 'demo', Map<GroupChallenge, List<GroupMember>> initial = const {}}) {
    for (final e in initial.entries) {
      _groups[e.key.code] = _Live((challenge: e.key, members: e.value));
    }
  }

  final String uid;
  final _groups = <String, _Live<({GroupChallenge challenge, List<GroupMember> members})?>>{};

  /// Como si no hubiera conexión (pruebas).
  bool offline = false;

  _Live<({GroupChallenge challenge, List<GroupMember> members})?> _group(String code) => _groups.putIfAbsent(code, () => _Live(null));

  void _online() {
    if (offline) throw GroupError.offline;
  }

  /// Lo que hay guardado, sin importar quién mira (pruebas).
  ({GroupChallenge challenge, List<GroupMember> members})? peek(String code) => _group(code).value;

  @override
  Future<GroupChallenge?> find(String code) async {
    _online();
    return _group(code).value?.challenge;
  }

  @override
  Stream<GroupChallenge?> watch(String code) => _group(code).stream.map((g) => g?.challenge).distinct();

  @override
  Stream<List<GroupMember>?> watchMembers(String code) async* {
    await for (final g in _group(code).stream) {
      final inside = g != null && g.members.any((m) => m.id == uid);
      yield inside ? g.members : null;
      // Como la base: a quien no está dentro no le vuelve a responder.
      if (!inside) return;
    }
  }

  @override
  Future<void> create(GroupChallenge challenge, GroupMember me) async {
    _online();
    if (_group(challenge.code).value != null) throw GroupError.denied;
    _group(challenge.code).value = (challenge: challenge, members: [me]);
  }

  @override
  Future<void> join(String code, GroupMember me) async {
    _online();
    await update(code, me);
  }

  @override
  Future<void> update(String code, GroupMember me) async {
    final g = _group(code).value;
    if (g == null || me.id != uid) throw GroupError.denied;
    save(code, [for (final m in g.members) if (m.id != me.id) m, me]);
  }

  /// Deja así a las personas del reto; en las pruebas, también para mover a las demás.
  void save(String code, List<GroupMember> members, {String? owner}) {
    final c = _group(code).value!.challenge;
    _group(code).value = (challenge: owner == null ? c : GroupChallenge.fromMap(code, {...c.toMap(), 'owner': owner})!, members: members);
  }

  @override
  Future<void> remove(String code, String memberId, {String? heir}) async {
    final g = _group(code).value;
    if (g == null || (memberId != uid && g.challenge.owner != uid)) throw GroupError.denied;
    save(code, [for (final m in g.members) if (m.id != memberId) m], owner: heir);
  }

  @override
  Future<void> close(String code) async {
    if (_group(code).value?.challenge.owner != uid) throw GroupError.denied;
    _group(code).value = null;
  }
}

/// "Nube" en memoria para el respaldo de cardio.
class MemoryCardioRepository implements CardioRepository {
  MemoryCardioRepository({String uid = 'demo', List<({CardioActivity activity, CardioTrack track})> initial = const []}) {
    for (final e in initial) {
      _saved['$uid/${e.activity.id}'] = e;
    }
  }

  final _saved = <String, ({CardioActivity activity, CardioTrack track})>{};

  @override
  Future<void> saveActivity(String uid, CardioActivity activity, [CardioTrack? track]) async {
    final key = '$uid/${activity.id}';
    final current = track ?? _saved[key]?.track ?? const CardioTrack([]);
    _saved[key] = (activity: activity.copyWith(syncState: SyncState.synced), track: current);
  }

  @override
  Future<Map<String, int>> index(String uid) async => {
        for (final e in _saved.entries)
          if (e.key.startsWith('$uid/')) e.value.activity.id: e.value.activity.updatedAt,
      };

  @override
  Future<({CardioActivity activity, CardioTrack track})?> loadActivity(String uid, String id) async => _saved['$uid/$id'];

  @override
  Future<void> deleteActivity(String uid, String id) async => _saved.remove('$uid/$id');
}

/// Sin red: Open Food Facts y las instrucciones no están disponibles.
class OfflineLookupRepository implements LookupRepository {
  @override
  Future<OffDraft?> lookupBarcode(String code) async => null;

  @override
  Future<List<OffDraft>> searchProducts(String query) async => const [];

  @override
  Future<List<String>> exerciseInstructions(String exerciseId) async => const [];
}

/// Ruta de ejemplo: un circuito alrededor del Parque O'Higgins (Santiago) a
/// velocidad constante, con subidas y bajadas suaves.
({CardioActivity activity, CardioTrack track}) sampleCardio(Discipline d, {required int daysAgo, required double km, required double speedMs, double climbM = 20, int? rpe, int everyS = 2}) {
  final start = fromDateKey(addDays(todayKey(), -daysAgo)).add(const Duration(hours: 7, minutes: 30)).millisecondsSinceEpoch;
  final r = Recording(id: 'demo-${d.name}-$daysAgo', discipline: d, startedAt: start);
  final seconds = (km * 1000 / speedMs).round();
  // Un circuito de ~2,4 km de perímetro que se repite.
  const radius = 380.0;
  for (var s = 0; s <= seconds; s += everyS) {
    final angle = s * speedMs / radius;
    final wobble = 1 + 0.12 * math.sin(angle * 3);
    r.add(TrackPoint(
      lat: -33.4640 + radius * wobble * math.sin(angle) / 111195,
      lng: -70.6610 + radius * wobble * math.cos(angle) / (111195 * math.cos(33.464 * math.pi / 180)),
      t: start + s * 1000,
      alt: 545 + climbM / 2 * math.sin(angle),
      accuracy: 5,
    ));
  }
  return finishRecording(r, now: start + seconds * 1000, rpe: rpe);
}

/// Backend de demostración con el catálogo base cargado y algunos datos de ejemplo,
/// para recorrer la app sin configurar nada.
Backend memoryBackend({
  required List<Food> seedFoods,
  required LookupRepository lookup,
  bool withSampleData = true,
  bool signedIn = false,
  bool richSample = false,

  /// La cuenta ya pasó por los términos.
  bool consented = true,

  /// Semanas de historial de ejemplo, además de lo de los últimos días: con ellas se ven
  /// los rangos, las medallas y las tendencias (ver `demo_history.dart`).
  int historyWeeks = 0,
}) {
  final today = todayKey();
  final history = withSampleData ? demoHistory(today, historyWeeks) : const DemoHistory();
  final weights = withSampleData
      ? [
          ...history.weights,
          for (var i = 35; i >= 0; i -= 3) WeightEntry(date: addDays(today, -i), kg: 84.6 - (35 - i) * 0.07 + (i % 2) * 0.2),
        ]
      : <WeightEntry>[];

  Workout sample(int daysAgo, double kg, String id, {int? rpe, int minutes = 55}) {
    final start = fromDateKey(addDays(today, -daysAgo)).add(const Duration(hours: 19)).millisecondsSinceEpoch;
    return Workout(
      id: id,
      routineId: 'demo-pecho',
      name: 'Rutina de pecho',
      date: addDays(today, -daysAgo),
      startedAt: start,
      finishedAt: start + minutes * 60000,
      rpe: rpe,
      exercises: [
        WorkoutExercise(exerciseId: 'Barbell_Bench_Press_-_Medium_Grip', name: 'Press de banca con barra', sets: [
          const StrengthSet(type: SetType.warmup, kg: 30, reps: 10),
          StrengthSet(kg: kg, reps: 8),
          StrengthSet(kg: kg, reps: 7),
          StrengthSet(kg: kg, reps: 6),
        ]),
        const WorkoutExercise(exerciseId: 'Dips_-_Triceps_Version', name: 'Fondos en paralelas (tríceps)', sets: [
          StrengthSet(reps: 12),
          StrengthSet(reps: 10),
        ]),
      ],
    );
  }

  // Desayuno y almuerzo de los últimos 12 días (no hoy): muestran la racha, el
  // calendario y el botón para repetir las comidas de ayer.
  final foods = {for (final f in seedFoods) f.id: f};
  NewDiaryEntry? item(String foodId, double grams, MealSlot meal) {
    final f = foods[foodId];
    if (f == null) return null;
    return NewDiaryEntry(kind: EntryKind.food, refId: f.id, name: f.name, grams: grams, macros: macrosForGrams(f.per100g, grams), meal: meal);
  }

  final sampleDiary = <String, List<NewDiaryEntry>>{
    if (withSampleData)
      for (var i = historyWeeks > 0 ? 45 : 12; i >= 1; i--)
        addDays(today, -i): [
          ?item('avena-hojuelas', 60, MealSlot.desayuno),
          ?item('leche-semidescremada', 250, MealSlot.desayuno),
          ?item(i.isEven ? 'pechuga-pollo-cocida' : 'salmon-cocido', 170, MealSlot.almuerzo),
          ?item('arroz-blanco-cocido', 200, MealSlot.almuerzo),
        ],
    // Para las capturas: el día de hoy no parte vacío.
    if (withSampleData && richSample)
      today: [
        ?item('avena-hojuelas', 60, MealSlot.desayuno),
        ?item('leche-semidescremada', 250, MealSlot.desayuno),
        ?item('pechuga-pollo-cocida', 170, MealSlot.almuerzo),
        ?item('arroz-blanco-cocido', 200, MealSlot.almuerzo),
      ],
  };

  return Backend(
    kind: BackendKind.memory,
    auth: MemoryAuthRepository(signedIn: signedIn),
    foods: MemoryFoodRepository(seedFoods),
    // Para las capturas de la tesis: una receta ya guardada, para ver la lista de «Mis recetas».
    recipes: MemoryRecipeRepository(
      initial: withSampleData && richSample
          ? [
              () {
                const items = [RecipeIngredient(foodId: 'pechuga-pollo-cocida', grams: 150), RecipeIngredient(foodId: 'arroz-blanco-cocido', grams: 180), RecipeIngredient(foodId: 'tomate', grams: 80), RecipeIngredient(foodId: 'aceite-oliva', grams: 5)];
                final t = computeRecipe(items, 1, foods);
                return Recipe(id: 'demo-bowl', ownerId: demoUser.uid, name: 'Bowl de pollo y arroz', servings: 1, ingredients: items, totalGrams: t.totalGrams, totals: t.totals, perServing: t.perServing);
              }(),
            ]
          : const [],
    ),
    diary: MemoryDiaryRepository(initial: sampleDiary, uid: demoUser.uid),
    profile: MemoryProfileRepository(
      weights: weights,
      bodyGoal: withSampleData ? BodyGoal(type: GoalType.lose, targetKg: 80, startDate: addDays(today, -35)) : null,
      // Cuestionario ya respondido: el plan semanal sugerido se ve sin llenarlo.
      athlete: withSampleData ? exampleAthlete.copyWith(answeredAt: addDays(today, -1)) : null,
      consent: consented ? Consent(version: termsVersion, date: addDays(today, -35)) : null,
    ),
    strength: MemoryStrengthRepository(
      routines: withSampleData
          ? [
              const Routine(id: 'demo-pecho', name: 'Rutina de pecho', exercises: [
                RoutineExercise(exerciseId: 'Barbell_Bench_Press_-_Medium_Grip', sets: [
                  StrengthSet(type: SetType.warmup, kg: 30, reps: 10),
                  StrengthSet(kg: 55, reps: 8),
                  StrengthSet(kg: 55, reps: 8),
                  StrengthSet(kg: 55, reps: 8),
                ]),
                RoutineExercise(exerciseId: 'Dips_-_Triceps_Version', sets: [StrengthSet(reps: 12), StrengthSet(reps: 12)]),
              ]),
              ...history.routines,
            ]
          : const [],
      workouts: withSampleData
          ? [
              ...history.workouts,
              sample(9, 52.5, 'demo-w1', rpe: 7),
              sample(2, 55, 'demo-w2', rpe: richSample ? 8 : null, minutes: richSample ? 60 : 55),
              // Para las capturas: seis semanas de historia, con una última semana más exigente,
              // para que el resumen de carga tenga datos confiables y muestre la alerta.
              if (richSample) ...[
                for (final d in const [44, 40, 37, 33, 30, 26, 23, 19, 16, 12]) sample(d, 50, 'rich-w$d', rpe: 7, minutes: 60),
              ],
            ]
          : const [],
    ),
    cardio: MemoryCardioRepository(
      uid: demoUser.uid,
      initial: withSampleData
          ? [
              ...history.cardio,
              sampleCardio(Discipline.running, daysAgo: 1, km: 7.2, speedMs: 3.1, rpe: 6),
              sampleCardio(Discipline.cycling, daysAgo: 4, km: 24, speedMs: 7.5, climbM: 40),
              sampleCardio(Discipline.trekking, daysAgo: 6, km: richSample ? 5 : 9.5, speedMs: 1.3, climbM: 120),
              if (richSample)
                for (final d in const [42, 38, 35, 31, 28, 24, 21, 17, 14, 10]) sampleCardio(Discipline.running, daysAgo: d, km: 8, speedMs: 3, rpe: 6),
            ]
          : const [],
    ),
    settings: MemorySettingsRepository(),
    groups: MemoryGroupRepository(
      uid: demoUser.uid,
      initial: withSampleData
          ? {
              GroupChallenge(code: demoGroupCode, name: 'Verano en movimiento', metric: GroupMetric.sessions, target: 40, from: addDays(today, -9), to: addDays(today, 18), owner: 'amiga-1'): const [
                GroupMember(id: 'amiga-1', name: 'Cami', value: 6),
                GroupMember(id: 'amigo-2', name: 'Nico', value: 4),
                GroupMember(id: 'amiga-3', name: 'Vale', value: 7),
              ],
            }
          : const {},
    ),
    lookup: lookup,
  );
}
