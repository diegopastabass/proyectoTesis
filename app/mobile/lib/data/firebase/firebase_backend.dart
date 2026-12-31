/// Implementación con Firebase (Auth + Firestore).
///
/// Parte de las rutas y campos de la versión web (`src/services/*.ts`, ya en
/// desuso) y agrega el resumen por día (`users/{uid}/days/{fecha}`) y los datos
/// corporales del perfil. Todo queda bajo `users/{uid}`, salvo lo que se comparte en
/// un reto (`challenges/{código}`). Quién puede leer cada cosa está en `firestore.rules`.
library;

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fa;
import 'package:flutter/foundation.dart';

import '../../core/account/consent.dart';
import '../../core/activity/calendar.dart';
import '../../core/activity/streak.dart';
import '../../core/body/energy.dart';
import '../../core/body/measurements.dart';
import '../../core/body/progress.dart';
import '../../core/cardio/activity.dart';
import '../../core/common/date.dart';
import '../../core/groups/group_challenge.dart';
import '../../core/nutrition/models.dart';
import '../../core/nutrition/goals.dart';
import '../../core/strength/models.dart';
import '../../core/strength/plan.dart';
import '../../core/suggestions/profile.dart';
import '../../core/suggestions/reason.dart';
import '../../core/suggestions/weekly_plan.dart';
import '../../l10n/l10n.dart';
import '../repositories.dart';

AppUser? _toUser(fa.User? u) =>
    u == null ? null : AppUser(uid: u.uid, displayName: u.displayName, email: u.email, photoUrl: u.photoURL, isAnonymous: u.isAnonymous);

/// Espera una escritura de Firestore sin quedarse colgado sin internet.
///
/// Firestore aplica la escritura al instante en la copia local (las pantallas ya
/// la ven), pero su Future termina recién cuando el servidor la confirma: sin
/// red no termina nunca y la pantalla quedaba esperando (por ejemplo, "Terminar
/// entrenamiento" en un gimnasio sin señal). Se espera un momento para mostrar
/// los rechazos del servidor (permisos) y después se sigue: la escritura queda
/// guardada en el teléfono y Firestore la envía al volver la conexión.
Future<void> _sent(Future<void> write) async {
  write = write.catchError((Object e) {
    debugPrint('Escritura rechazada por Firestore: $e');
    throw e;
  });
  try {
    await write.timeout(const Duration(seconds: 2));
  } on TimeoutException {
    // Sin respuesta del servidor: queda pendiente en el teléfono.
    unawaited(write.catchError((Object _) {}));
  }
}

int _millis(Object? v) => v is Timestamp ? v.millisecondsSinceEpoch : (v is num ? v.toInt() : DateTime.now().millisecondsSinceEpoch);

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth, {required this.method});

  final fa.FirebaseAuth _auth;

  @override
  final SignInMethod method;

  @override
  AppUser? get currentUser => _toUser(_auth.currentUser);

  @override
  Stream<AppUser?> watchUser() => _auth.authStateChanges().map(_toUser);

  @override
  Future<void> signIn() async {
    if (method == SignInMethod.anonymous) {
      await _auth.signInAnonymously();
      return;
    }
    // Flujo web de Google dentro de la app (SFSafariViewController en iOS). Requiere
    // el esquema de URL de la app de iOS registrado en Info.plist (ver docs).
    await _auth.signInWithProvider(fa.GoogleAuthProvider());
  }

  @override
  Future<void> signOut() => _auth.signOut();
}

class FirestoreFoodRepository implements FoodRepository {
  FirestoreFoodRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection('foods');

  static Food _toFood(String id, Map<String, dynamic> d) => Food(
        id: id,
        name: d['name'] as String? ?? '',
        aliases: (d['aliases'] as List? ?? const []).cast<String>(),
        brand: d['brand'] as String?,
        barcode: d['barcode'] as String?,
        per100g: Macros.fromMap(d['per100g']),
        portions: [for (final p in d['portions'] as List? ?? const []) Portion.fromMap((p as Map).cast<String, dynamic>())],
        density: (d['density'] as num?)?.toDouble(),
        source: FoodSource.fromMap(d['source']),
        verified: d['verified'] == true,
        createdBy: d['createdBy'] as String? ?? '',
        fiberMissing: d['per100g'] is! Map || !(d['per100g'] as Map).containsKey('fiber'),
      );

  @override
  Stream<List<Food>> watchFoods() => _col.snapshots().map((s) => [for (final d in s.docs) _toFood(d.id, d.data())]);

  @override
  Future<String> createFood(FoodInput input, String uid, FoodSource source) async {
    final ref = _col.doc();
    await _sent(ref.set({
      ...input.toMap(),
      'source': source.toMap(),
      'verified': false,
      'createdBy': uid,
      'createdAt': FieldValue.serverTimestamp(),
    }));
    return ref.id;
  }

  @override
  Future<void> updateFood(String id, FoodInput input) =>
      _sent(_col.doc(id).update({...input.toMap(), 'updatedAt': FieldValue.serverTimestamp()}));

  @override
  Future<void> importSeed({required List<Food> missing, required List<Food> fiberPatches}) async {
    final ops = [...missing.map((f) => (true, f)), ...fiberPatches.map((f) => (false, f))];
    // Firestore admite hasta 500 escrituras por lote.
    for (var i = 0; i < ops.length; i += 400) {
      final batch = _db.batch();
      for (final (add, food) in ops.skip(i).take(400)) {
        final ref = _col.doc(food.id);
        if (add) {
          batch.set(ref, {
            ...FoodInput(
              name: food.name,
              aliases: food.aliases,
              brand: food.brand,
              barcode: food.barcode,
              per100g: food.per100g,
              portions: food.portions,
              density: food.density,
            ).toMap(),
            'source': food.source.toMap(),
            'verified': food.verified,
            'createdBy': food.createdBy,
            'createdAt': FieldValue.serverTimestamp(),
          });
        } else {
          batch.update(ref, {'per100g.fiber': food.per100g.fiber, 'updatedAt': FieldValue.serverTimestamp()});
        }
      }
      await _sent(batch.commit());
    }
  }
}

class FirestoreRecipeRepository implements RecipeRepository {
  FirestoreRecipeRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection('recipes');

  static Recipe _toRecipe(String id, Map<String, dynamic> d) => Recipe(
        id: id,
        ownerId: d['ownerId'] as String? ?? '',
        name: d['name'] as String? ?? '',
        aliases: (d['aliases'] as List? ?? const []).cast<String>(),
        servings: (d['servings'] as num?)?.toDouble() ?? 1,
        ingredients: [
          for (final i in d['ingredients'] as List? ?? const []) RecipeIngredient.fromMap((i as Map).cast<String, dynamic>()),
        ],
        totalGrams: (d['totalGrams'] as num?)?.toDouble() ?? 0,
        totals: Macros.fromMap(d['totals']),
        perServing: Macros.fromMap(d['perServing']),
      );

  @override
  Stream<List<Recipe>> watchRecipes(String uid) => _col
      .where('ownerId', isEqualTo: uid)
      .snapshots()
      .map((s) => [for (final d in s.docs) _toRecipe(d.id, d.data())]..sort((a, b) => a.name.compareTo(b.name)));

  @override
  Future<String> saveRecipe(Recipe recipe, {String? id}) async {
    if (id != null) {
      await _sent(_col.doc(id).set({...recipe.toMap(), 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true)));
      return id;
    }
    final ref = _col.doc();
    await _sent(ref.set({...recipe.toMap(), 'visibility': 'PRIVATE', 'createdAt': FieldValue.serverTimestamp()}));
    return ref.id;
  }

  @override
  Future<void> deleteRecipe(String id) => _sent(_col.doc(id).delete());
}

class FirestoreDiaryRepository implements DiaryRepository {
  FirestoreDiaryRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _days(String uid) => _db.collection('users').doc(uid).collection('days');

  DocumentReference<Map<String, dynamic>> _day(String uid, String date) => _days(uid).doc(date);

  CollectionReference<Map<String, dynamic>> _entries(String uid, String date) => _day(uid, date).collection('entries');

  @override
  Stream<List<DiaryEntry>> watchDay(String uid, String date) => _entries(uid, date).snapshots().map((s) {
        final rows = [
          for (final d in s.docs)
            (
              DiaryEntry(
                id: d.id,
                kind: d.data()['kind'] == 'recipe' ? EntryKind.recipe : EntryKind.food,
                refId: d.data()['refId'] as String? ?? '',
                name: d.data()['name'] as String? ?? '',
                grams: (d.data()['grams'] as num?)?.toDouble() ?? 0,
                servings: (d.data()['servings'] as num?)?.toDouble(),
                macros: Macros.fromMap(d.data()['macros']),
                meal: MealSlot.values.where((m) => m.name == d.data()['meal']).firstOrNull ?? MealSlot.snack,
                rawInput: d.data()['rawInput'] as String?,
                source: EntrySource.from(d.data()['source']),
                activityId: d.data()['activityId'] as String?,
                // Mientras la escritura está pendiente, el servidor aún no fija la hora.
                createdAt: _millis(d.data()['createdAt']),
              ),
              (d.data()['position'] as num?)?.toInt() ?? 0,
            ),
        ];
        rows.sort((a, b) {
          final byTime = a.$1.createdAt.compareTo(b.$1.createdAt);
          return byTime != 0 ? byTime : a.$2.compareTo(b.$2);
        });
        return [for (final r in rows) r.$1];
      });

  @override
  Future<List<String>> addEntries(String uid, String date, List<NewDiaryEntry> entries) async {
    final batch = _db.batch();
    final docs = [for (final _ in entries) _entries(uid, date).doc()];
    // Las entradas de un mismo lote comparten createdAt; `position` conserva el orden de la lista.
    for (var i = 0; i < entries.length; i++) {
      batch.set(docs[i], {...entries[i].toMap(), 'position': i, 'createdAt': FieldValue.serverTimestamp()});
    }
    batch.set(
      _day(uid, date),
      {
        'entries': FieldValue.increment(entries.length),
        'kcal': FieldValue.increment(entries.fold<double>(0, (s, e) => s + e.macros.kcal)),
        // Nunca se vuelve a false: basta un registro a tiempo para que el día sume a la racha.
        if (loggedOnTime(date, todayKey())) 'onTime': true,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    await _sent(batch.commit());
    return [for (final d in docs) d.id];
  }

  @override
  Future<void> updateEntry(String uid, String date, DiaryEntry before, DiaryEntry after, {required String to}) async {
    final batch = _db.batch();
    final data = {
      ...after.toMap(),
      // Lo que dejó de tener se borra: si no, al combinar quedaría el valor de antes.
      if (after.source == null) 'source': FieldValue.delete(),
      if (after.activityId == null) 'activityId': FieldValue.delete(),
      'createdAt': Timestamp.fromMillisecondsSinceEpoch(before.createdAt),
    };
    Map<String, dynamic> summary({required int entries, required double kcal}) => {
          if (entries != 0) 'entries': FieldValue.increment(entries),
          'kcal': FieldValue.increment(kcal),
          'updatedAt': FieldValue.serverTimestamp(),
        };
    final merge = SetOptions(merge: true);
    batch.set(_entries(uid, to).doc(before.id), data, merge);
    if (to == date) {
      batch.set(_day(uid, date), summary(entries: 0, kcal: after.macros.kcal - before.macros.kcal), merge);
    } else {
      batch
        ..delete(_entries(uid, date).doc(before.id))
        ..set(_day(uid, date), summary(entries: -1, kcal: -before.macros.kcal), merge)
        ..set(_day(uid, to), {...summary(entries: 1, kcal: after.macros.kcal), if (loggedOnTime(to, todayKey())) 'onTime': true}, merge);
    }
    await _sent(batch.commit());
  }

  @override
  Future<void> deleteEntry(String uid, String date, DiaryEntry entry) async {
    final batch = _db.batch()
      ..delete(_entries(uid, date).doc(entry.id))
      ..set(
        _day(uid, date),
        {'entries': FieldValue.increment(-1), 'kcal': FieldValue.increment(-entry.macros.kcal), 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
    await _sent(batch.commit());
  }

  @override
  Stream<double> watchWater(String uid, String date) => _day(uid, date).snapshots().map((s) => (s.data()?['waterMl'] as num?)?.toDouble() ?? 0);

  @override
  Future<void> addWater(String uid, String date, double ml) async {
    final day = _day(uid, date);
    if (ml < 0) {
      // Restar sin pasar de cero: se lee lo que hay (de la copia local si no hay red).
      final current = ((await day.get()).data()?['waterMl'] as num?)?.toDouble() ?? 0;
      ml = -(current < -ml ? current : -ml);
      if (ml == 0) return;
    }
    await _sent(day.set({'waterMl': FieldValue.increment(ml)}, SetOptions(merge: true)));
  }

  @override
  Future<void> restoreEntry(String uid, String date, DiaryEntry entry) async {
    final batch = _db.batch()
      ..set(_entries(uid, date).doc(entry.id), {...entry.toMap(), 'position': 0, 'createdAt': Timestamp.fromMillisecondsSinceEpoch(entry.createdAt)})
      ..set(
        _day(uid, date),
        {'entries': FieldValue.increment(1), 'kcal': FieldValue.increment(entry.macros.kcal), 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
    await _sent(batch.commit());
  }

  @override
  Stream<List<LoggedDay>> watchLoggedDays(String uid) => _days(uid)
      .where('entries', isGreaterThan: 0)
      .snapshots()
      .map((s) => [for (final d in s.docs) LoggedDay.fromMap(d.id, d.data())]..sort((a, b) => a.date.compareTo(b.date)));

  /// Sube si cambia la forma del resumen y hay que reconstruirlo.
  static const _dayIndexVersion = 1;

  /// Días hacia atrás que se revisan al crear el resumen (la app existe desde octubre de 2026).
  static const _backfillDays = 400;

  @override
  Future<void> ensureDayIndex(String uid) async {
    final user = _db.collection('users').doc(uid);
    if ((await user.get()).data()?['dayIndexVersion'] == _dayIndexVersion) return;
    // Los documentos de día no existían: solo se puede saber qué días tienen
    // registros consultando cada uno. Es una vez por cuenta (~400 lecturas).
    final today = todayKey();
    final dates = [for (var i = 0; i <= _backfillDays; i++) addDays(today, -i)];
    // Del servidor: sin red, la copia local vacía haría creer que no hay días que
    // resumir y el resumen quedaría marcado como hecho sin estarlo.
    final snaps = await Future.wait(dates.map((d) => _entries(uid, d).get(const GetOptions(source: Source.server))));
    var batch = _db.batch();
    var ops = 0;
    for (var i = 0; i < dates.length; i++) {
      final docs = snaps[i].docs;
      if (docs.isEmpty) continue;
      batch.set(
        _day(uid, dates[i]),
        {
          'entries': docs.length,
          'kcal': docs.fold<double>(0, (s, d) => s + Macros.fromMap(d.data()['macros']).kcal),
          // Lo registrado antes de existir la racha cuenta completo.
          'onTime': true,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      if (++ops == 400) {
        await batch.commit();
        batch = _db.batch();
        ops = 0;
      }
    }
    batch.set(user, {'dayIndexVersion': _dayIndexVersion}, SetOptions(merge: true));
    await batch.commit();
  }
}

class FirestoreProfileRepository implements ProfileRepository {
  FirestoreProfileRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _user(String uid) => _db.collection('users').doc(uid);

  CollectionReference<Map<String, dynamic>> _weights(String uid) => _user(uid).collection('weights');

  @override
  Stream<Goals> watchGoals(String uid) => _user(uid).snapshots().map((s) => goalsFromMap(s.data()?['goals']));

  @override
  Future<void> saveGoals(String uid, Goals goals) =>
      _sent(_user(uid).set({'goals': goals.toMap(), 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true)));

  @override
  Stream<BodyGoal?> watchBodyGoal(String uid) => _user(uid).snapshots().map((s) => BodyGoal.fromMap(s.data()?['bodyGoal']));

  @override
  Future<void> saveBodyGoal(String uid, BodyGoal goal) =>
      _sent(_user(uid).set({'bodyGoal': goal.toMap(), 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true)));

  @override
  Stream<List<WeightEntry>> watchWeights(String uid) => _weights(uid).snapshots().map(
        (s) => sortByDate([for (final d in s.docs) WeightEntry(date: d.id, kg: (d.data()['kg'] as num?)?.toDouble() ?? 0)]),
      );

  @override
  Future<void> saveWeight(String uid, WeightEntry entry) =>
      _sent(_weights(uid).doc(entry.date).set({'kg': entry.kg, 'updatedAt': FieldValue.serverTimestamp()}));

  CollectionReference<Map<String, dynamic>> _measurements(String uid) => _user(uid).collection('measurements');

  @override
  Stream<List<MeasurementEntry>> watchMeasurements(String uid) => _measurements(uid)
      .snapshots()
      .map((s) => [for (final d in s.docs) MeasurementEntry.fromMap(d.id, d.data())]..sort((a, b) => a.date.compareTo(b.date)));

  @override
  Future<void> saveMeasurement(String uid, MeasurementEntry entry) =>
      _sent(_measurements(uid).doc(entry.date).set({...entry.toMap(), 'updatedAt': FieldValue.serverTimestamp()}));

  @override
  Future<void> deleteMeasurement(String uid, String date) => _sent(_measurements(uid).doc(date).delete());

  @override
  Future<void> deleteWeight(String uid, String date) => _sent(_weights(uid).doc(date).delete());

  @override
  Stream<BodyProfile> watchBodyProfile(String uid) => _user(uid).snapshots().map((s) => BodyProfile.fromMap(s.data()?['body']));

  @override
  Future<void> saveBodyProfile(String uid, BodyProfile profile) =>
      _sent(_user(uid).set({'body': profile.toMap(), 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true)));

  @override
  Stream<Consent?> watchConsent(String uid) => _user(uid).snapshots().map((s) => Consent.fromMap(s.data()?['consent']));

  @override
  Future<void> saveConsent(String uid, Consent consent) =>
      _sent(_user(uid).set({'consent': consent.toMap(), 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true)));

  @override
  Stream<Set<int>> watchStreakRestDays(String uid) => _user(uid).snapshots().map((s) => weekdaysFrom(s.data()?['streakRestDays']));

  @override
  Future<void> saveStreakRestDays(String uid, Set<int> weekdays) =>
      _sent(_user(uid).set({'streakRestDays': (weekdays.toList()..sort())}, SetOptions(merge: true)));

  @override
  Stream<StreakCelebration?> watchStreakCelebration(String uid) =>
      _user(uid).snapshots().map((s) => StreakCelebration.fromMap(s.data()?['streakCelebrated']));

  @override
  Future<void> saveStreakCelebration(String uid, StreakCelebration celebration) =>
      _sent(_user(uid).set({'streakCelebrated': celebration.toMap()}, SetOptions(merge: true)));

  @override
  Stream<TrainingPlan> watchTrainingPlan(String uid) => _user(uid).snapshots().map((s) => TrainingPlan.fromMap(s.data()?['trainingPlan']));

  // `toMap` escribe todos los campos (null incluido), así el merge no deja restos del programa anterior.
  @override
  Future<void> saveTrainingPlan(String uid, TrainingPlan plan) =>
      _sent(_user(uid).set({'trainingPlan': plan.toMap(), 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true)));

  @override
  Stream<AthleteProfile?> watchAthleteProfile(String uid) => _user(uid).snapshots().map((s) => AthleteProfile.fromMap(s.data()?['athlete']));

  @override
  Future<void> saveAthleteProfile(String uid, AthleteProfile profile) =>
      _sent(_user(uid).set({'athlete': profile.toMap(), 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true)));

  @override
  Stream<Map<String, SuggestionResponse>> watchSuggestionResponses(String uid) => _user(uid)
      .collection('suggestions')
      .snapshots()
      .map((s) => {for (final d in s.docs) d.id: SuggestionResponse.fromMap(d.id, d.data())});

  @override
  Future<void> saveSuggestionResponse(String uid, SuggestionResponse response) =>
      _sent(_user(uid).collection('suggestions').doc(response.id).set({...response.toMap(), 'at': FieldValue.serverTimestamp()}));

  @override
  Stream<WeeklyPlan?> watchWeeklyPlan(String uid) => _user(uid).snapshots().map((s) => WeeklyPlan.fromMap(s.data()?['weeklyPlan']));

  @override
  Future<void> saveWeeklyPlan(String uid, WeeklyPlan? plan) =>
      _sent(_user(uid).set({'weeklyPlan': plan?.toMap(), 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true)));
}

class FirestoreStrengthRepository implements StrengthRepository {
  FirestoreStrengthRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid, String name) => _db.collection('users').doc(uid).collection(name);

  static List<WorkoutExercise> _workoutExercises(Object? data) => [for (final e in data is List ? data : const []) WorkoutExercise.fromMap(e as Map)];

  @override
  Stream<List<Routine>> watchRoutines(String uid) => _col(uid, 'routines').snapshots().map((s) => [
        for (final d in s.docs)
          Routine.fromMap(d.id, d.data(), updatedAt: d.data()['updatedAt'] is Timestamp ? (d.data()['updatedAt'] as Timestamp).millisecondsSinceEpoch : 0),
      ]..sort((a, b) => a.name.compareTo(b.name)));

  @override
  Future<String> saveRoutine(String uid, {required String name, required List<RoutineExercise> exercises, String? id, String? note, String? folder}) async {
    final data = {
      'name': name,
      'exercises': exercises.map((e) => e.toMap()).toList(),
      'note': ?note,
      'folder': ?folder,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (id != null) {
      await _sent(_col(uid, 'routines').doc(id).set(data, SetOptions(merge: true)));
      return id;
    }
    final ref = _col(uid, 'routines').doc();
    await _sent(ref.set({...data, 'createdAt': FieldValue.serverTimestamp()}));
    return ref.id;
  }

  @override
  Future<void> deleteRoutine(String uid, String id) => _sent(_col(uid, 'routines').doc(id).delete());

  @override
  Stream<List<Workout>> watchWorkouts(String uid) => _col(uid, 'workouts').snapshots().map((s) => [
        for (final d in s.docs)
          Workout(
            id: d.id,
            routineId: d.data()['routineId'] as String?,
            name: d.data()['name'] as String? ?? l10n.strength.workout,
            date: d.data()['date'] as String? ?? '',
            startedAt: _millis(d.data()['startedAt']),
            finishedAt: _millis(d.data()['finishedAt']),
            exercises: _workoutExercises(d.data()['exercises']),
            rpe: (d.data()['rpe'] as num?)?.toInt(),
            note: d.data()['note'] as String? ?? '',
          ),
      ]..sort((a, b) => b.startedAt.compareTo(a.startedAt)));

  @override
  Future<String> saveWorkout(String uid, NewWorkout workout) async {
    // El id se crea en el teléfono: así funciona sin internet (add() espera al servidor).
    final ref = _col(uid, 'workouts').doc();
    await _sent(ref.set({...workout.toMap(), 'createdAt': FieldValue.serverTimestamp()}));
    return ref.id;
  }

  @override
  Future<void> deleteWorkout(String uid, String id) => _sent(_col(uid, 'workouts').doc(id).delete());

  @override
  Future<void> restoreWorkout(String uid, Workout workout) =>
      _sent(_col(uid, 'workouts').doc(workout.id).set({...workout.toMap(), 'createdAt': FieldValue.serverTimestamp()}));

  @override
  Future<void> setWorkoutRpe(String uid, String id, int rpe) => _sent(_col(uid, 'workouts').doc(id).update({'rpe': rpe}));

  @override
  Future<void> setWorkoutExercises(String uid, String id, List<WorkoutExercise> exercises) =>
      _sent(_col(uid, 'workouts').doc(id).update({'exercises': exercises.map((e) => e.toMap()).toList()}));

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) => _db.collection('users').doc(uid);

  @override
  Stream<Map<String, String>> watchExerciseNotes(String uid) => _userDoc(uid).snapshots().map((s) {
        final raw = s.data()?['exerciseNotes'];
        return raw is Map ? {for (final e in raw.entries) if (e.value is String) e.key as String: e.value as String} : const <String, String>{};
      });

  @override
  Future<void> saveExerciseNote(String uid, String exerciseId, String note) => _sent(_userDoc(uid).set({
        'exerciseNotes': {exerciseId: note.trim().isEmpty ? FieldValue.delete() : note.trim()},
      }, SetOptions(merge: true)));

  @override
  Stream<List<Exercise>> watchCustomExercises(String uid) => _col(uid, 'exercises').snapshots().map((s) => [
        for (final d in s.docs)
          Exercise(
            id: '$customExercisePrefix${d.id}',
            name: d.data()['name'] as String? ?? '',
            equipment: d.data()['equipment'] as String?,
            primary: (d.data()['primary'] as List? ?? const []).cast<String>(),
            secondary: (d.data()['secondary'] as List? ?? const []).cast<String>(),
            custom: true,
          ),
      ]);

  @override
  Future<Exercise> createCustomExercise(String uid, {required String name, String? equipment, required List<String> primary, List<String> secondary = const []}) async {
    final e = Exercise(id: '$customExercisePrefix${_col(uid, 'exercises').doc().id}', name: name, equipment: equipment, primary: primary, secondary: secondary, custom: true);
    await saveCustomExercise(uid, e);
    return e;
  }

  DocumentReference<Map<String, dynamic>> _exerciseDoc(String uid, String id) => _col(uid, 'exercises').doc(id.replaceFirst(customExercisePrefix, ''));

  @override
  Future<void> saveCustomExercise(String uid, Exercise exercise) => _sent(_exerciseDoc(uid, exercise.id).set({
        'name': exercise.name,
        'equipment': exercise.equipment,
        'primary': exercise.primary,
        'secondary': exercise.secondary,
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)));

  @override
  Future<void> deleteCustomExercise(String uid, String id) => _sent(_exerciseDoc(uid, id).delete());
}

class FirestoreSettingsRepository implements SettingsRepository {
  FirestoreSettingsRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid, SettingsDoc doc) => _db.collection('users').doc(uid).collection('settings').doc(doc.name);

  @override
  Stream<Map<String, dynamic>> watch(String uid, SettingsDoc doc) => _doc(uid, doc).snapshots().map((s) => s.data() ?? const {});

  @override
  Future<void> save(String uid, SettingsDoc doc, Map<String, dynamic> data) => _sent(_doc(uid, doc).set(data));
}

/// Retos entre personas: `challenges/{código}` (la invitación) y `challenges/{código}/members/{uid}`
/// (nombre elegido y cifra). Quién lee y escribe lo decide `firestore.rules`.
class FirestoreGroupRepository implements GroupRepository {
  FirestoreGroupRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String code) => _db.collection('challenges').doc(code);

  CollectionReference<Map<String, dynamic>> _members(String code) => _doc(code).collection('members');

  /// Una transacción no queda pendiente si no hay conexión: falla, y nada se guarda después sin que
  /// la persona lo sepa.
  Future<T> _online<T>(Future<T> Function(Transaction tx) action) async {
    try {
      return await _db.runTransaction(action, timeout: const Duration(seconds: 12), maxAttempts: 2);
    } on FirebaseException catch (e) {
      debugPrint('Reto rechazado por Firestore: ${e.code}');
      throw e.code == 'permission-denied' ? GroupError.denied : GroupError.offline;
    } on TimeoutException {
      throw GroupError.offline;
    }
  }

  @override
  Future<GroupChallenge?> find(String code) => _online((tx) async => GroupChallenge.fromMap(code, (await tx.get(_doc(code))).data()));

  // Sin señal y sin copia en el teléfono, Firestore responde «no existe»: solo se le cree al servidor.
  @override
  Stream<GroupChallenge?> watch(String code) =>
      _doc(code).snapshots(includeMetadataChanges: true).where((s) => s.exists || !s.metadata.isFromCache).map((s) => GroupChallenge.fromMap(code, s.data()));

  @override
  Stream<List<GroupMember>?> watchMembers(String code) => _members(code)
      .snapshots(includeMetadataChanges: true)
      .where((s) => s.docs.isNotEmpty || !s.metadata.isFromCache)
      .map<List<GroupMember>?>((s) => [for (final d in s.docs) GroupMember.fromMap(d.id, d.data())])
      // Ya no está dentro: la base deja de responderle.
      .transform(StreamTransformer.fromHandlers(handleError: (e, stack, sink) => e is FirebaseException && e.code == 'permission-denied' ? sink.add(null) : sink.addError(e, stack)));

  @override
  Future<void> create(GroupChallenge challenge, GroupMember me) => _online((tx) async {
        if ((await tx.get(_doc(challenge.code))).exists) throw GroupError.denied;
        tx
          ..set(_doc(challenge.code), challenge.toMap())
          ..set(_members(challenge.code).doc(me.id), me.toMap());
      });

  @override
  Future<void> join(String code, GroupMember me) => _online((tx) async {
        // Leerlo obliga a tener conexión y confirma que sigue existiendo.
        if (!(await tx.get(_doc(code))).exists) throw GroupError.denied;
        tx.set(_members(code).doc(me.id), me.toMap());
      });

  @override
  Future<void> update(String code, GroupMember me) => _sent(_members(code).doc(me.id).update(me.toMap()));

  @override
  Future<void> remove(String code, String memberId, {String? heir}) {
    final batch = _db.batch();
    if (heir != null) batch.update(_doc(code), {'owner': heir});
    batch.delete(_members(code).doc(memberId));
    return _sent(batch.commit());
  }

  @override
  Future<void> close(String code) async {
    final batch = _db.batch();
    for (final d in (await _members(code).get()).docs) {
      batch.delete(d.reference);
    }
    batch.delete(_doc(code));
    await _sent(batch.commit());
  }
}

/// Actividades de cardio: `users/{uid}/activities/{id}` (resumen) y
/// `users/{uid}/activities/{id}/track/{n}` (la ruta en trozos de 2000 puntos).
class FirestoreCardioRepository implements CardioRepository {
  FirestoreCardioRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid) => _db.collection('users').doc(uid).collection('activities');

  CollectionReference<Map<String, dynamic>> _track(String uid, String id) => _col(uid).doc(id).collection('track');

  @override
  Future<void> saveActivity(String uid, CardioActivity activity, [CardioTrack? track]) async {
    final batch = _db.batch()..set(_col(uid).doc(activity.id), {...activity.toMap(), 'savedAt': FieldValue.serverTimestamp()});
    if (track != null) {
      final chunks = trackToChunks(track, activity.startedAt);
      for (var i = 0; i < chunks.length; i++) {
        batch.set(_track(uid, activity.id).doc('$i'), chunks[i]);
      }
    }
    await batch.commit();
  }

  @override
  Future<Map<String, int>> index(String uid) async {
    final snap = await _col(uid).get();
    return {for (final d in snap.docs) d.id: (d.data()['updatedAt'] as num?)?.toInt() ?? 0};
  }

  @override
  Future<({CardioActivity activity, CardioTrack track})?> loadActivity(String uid, String id) async {
    // Del servidor: sin red, la copia local tiene el resumen (quedó al leer el
    // índice) pero no la ruta, y se guardaría como bajada con la ruta vacía. Si
    // falla, se reintenta en el próximo respaldo.
    const server = GetOptions(source: Source.server);
    final doc = await _col(uid).doc(id).get(server);
    final data = doc.data();
    if (data == null) return null;
    final activity = CardioActivity.fromMap(id, data).copyWith(syncState: SyncState.synced);
    final chunks = (await _track(uid, id).get(server)).docs.toList()..sort((a, b) => int.parse(a.id).compareTo(int.parse(b.id)));
    return (activity: activity, track: trackFromChunks([for (final c in chunks) c.data()], activity.startedAt));
  }

  @override
  Future<void> deleteActivity(String uid, String id) async {
    final batch = _db.batch();
    for (final d in (await _track(uid, id).get()).docs) {
      batch.delete(d.reference);
    }
    batch.delete(_col(uid).doc(id));
    await batch.commit();
  }
}
