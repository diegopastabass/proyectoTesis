/// Estado de la etapa 4 de fuerza: cómo se anota cada ejercicio, gimnasios, correcciones del
/// historial y traída de archivos.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/awards/ranks.dart';
import '../core/common/units.dart';
import '../core/strength/gyms.dart';
import '../core/strength/history.dart';
import '../core/strength/log_mode.dart';
import '../core/strength/models.dart';
import '../core/strength/session.dart';
import '../core/strength/stats.dart';
import '../core/strength/unit_history.dart';
import '../data/repositories.dart';
import 'providers.dart';

/// Favoritos, modos y mancuernas.
final exercisePrefsProvider = Provider<ExercisePrefs>((ref) => ExercisePrefs.fromMap(ref.watch(settingsDocProvider(SettingsDoc.exercises)).value ?? const {}));

final gymsProvider = Provider<Gyms>((ref) => Gyms.fromMap(ref.watch(settingsDocProvider(SettingsDoc.gyms)).value ?? const {}));

/// Cómo se anota un ejercicio hoy: unidad, modo y mancuernas.
typedef SetupFor = ExerciseSetup Function(String exerciseId, {WeightUnit? unit, LogMode? mode});

final setupForProvider = Provider<SetupFor>((ref) {
  final prefs = ref.watch(exercisePrefsProvider);
  final gym = ref.watch(gymsProvider).active;
  final preferred = ref.watch(weightUnitProvider);
  // Una sesión anotada en la unidad equivocada no debe decidir la de hoy.
  final workouts = withUnitFixes(ref.watch(workoutsProvider).value ?? const [], ref.watch(unitIssuesProvider));
  final catalog = ref.watch(exercisesProvider).value;
  return (id, {unit, mode}) =>
      setupFor(id, catalog?.byId[id], workouts: workouts, prefs: prefs, gym: gym, preferred: preferred, routineUnit: unit, routineMode: mode);
});

/// Kilos del cuerpo que se mueven en un ejercicio, con el último peso anotado.
final bodyKgProvider = Provider<BodyKg>((ref) {
  final kg = ref.watch(weightsProvider).value?.lastOrNull?.kg;
  return (id, mode) => bodyKgFor(id, mode, kg);
});

/// Cuántas mancuernas suma el peso que se muestra de un ejercicio (1 o 2).
final loadFactorProvider = Provider.family<double, String>((ref, id) => ref.watch(exercisePrefsProvider).factorOf(id, ref.watch(exercisesProvider).value?.byId[id]));

/// Lo que se perdería si el historial quedara como se le pasa: marcas y rangos.
final lostByChangeProvider = Provider.autoDispose<List<LostMark> Function(List<Workout> after)>((ref) {
  final data = ref.watch(strengthDataProvider).value;
  final weights = ref.watch(weightsProvider).value ?? const [];
  final sex = ref.watch(bodyProfileProvider).value?.sex;
  final pauses = ref.watch(awardOptionsProvider).value?.pauses ?? const [];
  final today = ref.watch(todayProvider);
  final visible = ref.watch(ranksVisibleProvider);
  if (data == null) return (_) => const [];
  Ranks of(List<Workout> list) => computeRanks(workouts: list, exercise: data.exercise, today: today, weights: weights, sex: sex, pauses: pauses);
  return (after) => lostMarks(before: data.workouts, after: after, ranksBefore: visible ? of(data.workouts) : null, ranksAfter: visible ? of(after) : null);
});

class GymActions {
  GymActions(this._ref);

  final Ref _ref;

  Future<void> _prefs(ExercisePrefs Function(ExercisePrefs p) change) async {
    final current = await readSettingsDoc(_ref, SettingsDoc.exercises);
    await saveSettingsDoc(_ref, SettingsDoc.exercises, change(ExercisePrefs.fromMap(current)).toMap());
  }

  Future<void> _gyms(Gyms Function(Gyms g) change) async {
    final current = await readSettingsDoc(_ref, SettingsDoc.gyms);
    await saveSettingsDoc(_ref, SettingsDoc.gyms, change(Gyms.fromMap(current)).toMap());
  }

  Future<void> toggleFavorite(String exerciseId) => _prefs((p) => p.toggleFavorite(exerciseId));

  Future<void> setSumDumbbells(bool on) => _prefs((p) => p.copyWith(sumDumbbells: on));

  Future<void> setAskReserve(bool on) => _prefs((p) => p.copyWith(askReserve: on));

  /// Modo y mancuernas de un ejercicio. El número de placa es de la máquina de un gimnasio:
  /// si hay uno elegido, se guarda ahí y no para todos.
  Future<void> setMode(String exerciseId, LogMode mode, {bool? pair}) async {
    final gym = Gyms.fromMap(await readSettingsDoc(_ref, SettingsDoc.gyms)).active;
    if (gym != null) {
      if (mode == LogMode.plates) return setMachine(gym, exerciseId, MachineUnit.plates);
      if (gym.machines[exerciseId] == MachineUnit.plates) await setMachine(gym, exerciseId, null);
    }
    await _prefs((p) => p.copyWith(modes: {...p.modes, exerciseId: mode}, pairs: pair == null ? null : {...p.pairs, exerciseId: pair}));
  }

  Future<void> saveGym(Gym gym) => _gyms((g) => g.save(gym));

  Future<void> removeGym(String id) => _gyms((g) => g.remove(id));

  Future<void> selectGym(String id) => _gyms((g) => g.select(id));

  Future<void> setMachine(Gym gym, String exerciseId, MachineUnit? unit) => _gyms((g) {
        final current = g.list.where((x) => x.id == gym.id).firstOrNull;
        return current == null ? g : g.save(current.withMachine(exerciseId, unit));
      });

  /// La unidad que se usó en una máquina queda guardada en el gimnasio de hoy. Las barras y
  /// las mancuernas no: esas son las del lugar.
  Future<void> rememberUnit(String exerciseId, Exercise? exercise, WeightUnit unit) async {
    final gym = _ref.read(gymsProvider).active;
    const machines = {'machine', 'cable'};
    if (gym == null || !machines.contains(exercise?.equipment) || gym.machines[exerciseId] == MachineUnit.of(unit)) return;
    await setMachine(gym, exerciseId, MachineUnit.of(unit));
  }
}

final gymActionsProvider = Provider<GymActions>(GymActions.new);

/// Ejercicios usados hace poco, del más reciente al más antiguo.
final recentExercisesProvider = Provider<List<String>>((ref) {
  final list = exerciseFrequency(ref.watch(workoutsProvider).value ?? const [])..sort((a, b) => b.lastAt.compareTo(a.lastAt));
  return [for (final f in list) f.exerciseId];
});

/// Carpetas en uso, en orden alfabético.
final routineFoldersProvider = Provider<List<String>>((ref) => {
      for (final r in ref.watch(routinesProvider).value ?? const <Routine>[])
        if (r.folder.isNotEmpty) r.folder,
    }.toList()
      ..sort());
