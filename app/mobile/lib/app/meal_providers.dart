/// Datos para registrar comida: búsqueda, comidas guardadas, ideas que calzan y agua propia.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/body/energy.dart';
import '../core/body/progress.dart';
import '../core/nutrition/food_search.dart';
import '../core/nutrition/macros.dart';
import '../core/nutrition/meals.dart';
import '../core/nutrition/models.dart';
import '../core/nutrition/pace.dart';
import '../core/strength/session.dart' show newKey;
import '../data/repositories.dart';
import '../ui/format.dart' show mealForNow;
import 'providers.dart';
import 'today_providers.dart';

/// Comidas guardadas y vasos propios.
final mealBookProvider = Provider<MealBook>((ref) => MealBook.fromMap(ref.watch(settingsDocProvider(SettingsDoc.meals)).value ?? const {}));

/// Búsqueda de alimentos, recetas y comidas; null mientras carga el catálogo.
final foodSearchProvider = Provider<FoodSearch?>((ref) {
  final ctx = ref.watch(nutritionDataProvider).value?.ctx;
  if (ctx == null) return null;
  final quick = ref.watch(knownFoodsProvider);
  return FoodSearch(
    ctx: ctx,
    meals: ref.watch(mealBookProvider).meals,
    recent: quick.recent,
    favorites: quick.favorites,
    uid: ref.watch(sessionUserProvider)?.uid,
    now: DateTime.now().millisecondsSinceEpoch,
  );
});

/// Comidas que la persona repite.
final frequentMealsProvider = Provider<List<FrequentMeal>>((ref) => ref.watch(usualDaysProvider).value?.frequent ?? const []);

/// La comida que viene: la de esta hora o, si ya se anotó, la siguiente.
MealSlot nextSlot(MealSlot now, Set<MealSlot> done) {
  if (!done.contains(now)) return now;
  const order = [MealSlot.desayuno, MealSlot.almuerzo, MealSlot.once, MealSlot.cena];
  return order.where((m) => m.index > now.index && !done.contains(m)).firstOrNull ?? MealSlot.snack;
}

/// Qué comer hoy que calce con lo que falta (R24.10), y en qué comida.
final mealIdeasProvider = Provider.autoDispose<({MealSlot slot, List<MealIdea> ideas})?>((ref) {
  final today = ref.watch(todayProvider);
  final pace = ref.watch(dayPaceProvider(today));
  final entries = ref.watch(dayEntriesProvider(today)).value;
  final goals = ref.watch(dayGoalsProvider(today));
  final data = ref.watch(nutritionDataProvider).value;
  if (pace == null || entries == null || goals == null || data == null) return null;
  final done = {for (final e in entries) if (!e.fromRoute) e.meal};
  final slot = nextSlot(mealForNow(), done);
  final ideas = mealIdeas(
    pace: pace,
    eaten: sumMacros(entries.map((e) => e.macros)),
    goals: goals,
    slot: slot,
    done: done,
    split: ref.watch(usualSplitProvider).value ?? UsualSplit.common,
    foods: data.ctx.foods,
    recipes: data.ctx.recipes,
    saved: ref.watch(mealBookProvider).meals,
    frequent: ref.watch(frequentMealsProvider),
  );
  return ideas.isEmpty ? null : (slot: slot, ideas: ideas);
});

/// Metas que se proponen a la persona y de dónde salen (R24.9); null si faltan datos.
final suggestedGoalsProvider = Provider<({Goals goals, int tdee, GoalType goal})?>((ref) {
  final current = ref.watch(goalsProvider).value;
  final tdee = ref.watch(dailyExpenditureProvider);
  final kg = ref.watch(weightsProvider).value?.lastOrNull?.kg;
  if (current == null || tdee == null || kg == null) return null;
  final goal = ref.watch(bodyGoalProvider).value?.type ?? GoalType.maintain;
  return (goals: suggestGoals(tdee: tdee, kg: kg, goal: goal, current: current, restingKcal: ref.watch(formulaEnergyProvider)?.bmr), tdee: tdee, goal: goal);
});

class MealActions {
  MealActions(this._ref);

  final Ref _ref;

  Future<void> _book(MealBook Function(MealBook b) change) async =>
      saveSettingsDoc(_ref, SettingsDoc.meals, change(MealBook.fromMap(await readSettingsDoc(_ref, SettingsDoc.meals))).toMap());

  /// Guarda una comida como plantilla; sin id, crea una nueva.
  Future<SavedMeal> save(SavedMeal meal) async {
    final saved = meal.id.isEmpty ? meal.copyWith(id: newKey()) : meal;
    await _book((b) => b.save(saved));
    return saved;
  }

  Future<void> remove(String id) => _book((b) => b.remove(id));

  Future<void> setWaters(Iterable<int> values) => _book((b) => b.withWaters(values));

  /// Registra una comida guardada, completa o en parte. Devuelve lo registrado.
  Future<List<DiaryEntry>> log(SavedMeal meal, String date, MealSlot slot, {double factor = 1}) async {
    final ctx = _ref.read(nutritionDataProvider).value?.ctx;
    final entries = meal.entries(slot, foods: ctx?.foods ?? const {}, recipes: ctx?.recipes ?? const {}, factor: factor);
    final added = await _ref.read(nutritionActionsProvider).addEntries(date, entries);
    await _book((b) => b.used(meal.id, slot, DateTime.now().millisecondsSinceEpoch));
    return added;
  }
}

final mealActionsProvider = Provider<MealActions>(MealActions.new);
