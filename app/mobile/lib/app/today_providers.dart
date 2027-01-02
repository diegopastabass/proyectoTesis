/// Datos de «Hoy»: el ritmo de la comida, qué entrenar, las series por músculo y las
/// tarjetas que la persona eligió ver.
library;

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/activity/calendar.dart' show LoggedDay;
import '../core/body/energy.dart';
import '../core/common/date.dart';
import '../core/nutrition/copy.dart';
import '../core/nutrition/macros.dart';
import '../core/nutrition/meals.dart';
import '../core/nutrition/models.dart';
import '../core/nutrition/pace.dart';
import '../core/nutrition/quick_foods.dart';
import '../core/strength/calendar.dart';
import '../core/strength/muscles.dart';
import '../core/strength/plan.dart';
import '../core/suggestions/today.dart';
import 'awards_providers.dart';
import 'cardio_providers.dart';
import 'language.dart';
import 'plan_providers.dart';
import 'providers.dart';

// ---------------------------------------------------------------------------
// Ritmo del día
// ---------------------------------------------------------------------------

/// Días bien anotados que se leen para saber cómo reparte la persona sus comidas.
const _splitDays = 12;

/// Lo que se aprende de los días anteriores: cómo reparte la persona sus comidas, cuáles
/// repite y qué alimentos usa. Leer esos días cuesta: se calcula una vez al día y se guarda
/// en el teléfono.
final usualDaysProvider = FutureProvider<({UsualSplit split, List<FrequentMeal> frequent, List<QuickFood> foods})>((ref) async {
  final uid = ref.watch(sessionUserProvider)?.uid;
  final today = ref.watch(todayProvider);
  if (uid == null) return (split: UsualSplit.common, frequent: const <FrequentMeal>[], foods: const <QuickFood>[]);
  final store = ref.read(localStoreProvider);
  if (store.usualSplit(uid) case final raw?) {
    try {
      final saved = jsonDecode(raw) as Map<String, dynamic>;
      if (saved case {'on': final on, 'meals': final List<dynamic> meals, 'foods': final List<dynamic> foods} when on == today) {
        return (
          split: UsualSplit.fromJson(saved),
          frequent: [for (final m in meals) FrequentMeal.fromMap(m as Map)],
          foods: [for (final f in foods) QuickFood.fromJson(f as Map<String, dynamic>)],
        );
      }
    } on Object {
      // Un dato ilegible se vuelve a calcular.
    }
  }
  final logged = await ref.watch(loggedDaysProvider.future);
  final recent = ([for (final d in logged) if (d.date.compareTo(today) < 0 && d.entries >= 3) d.date]..sort((a, b) => b.compareTo(a))).take(_splitDays);
  final diary = ref.read(backendProvider).diary;
  final days = await Future.wait([for (final date in recent) diary.watchDay(uid, date).first]);
  final split = usualSplit(days) ?? UsualSplit.common;
  final frequent = frequentMeals(days);
  final foods = foodsOfDays(days);
  await store.setUsualSplit(uid, jsonEncode({...split.toJson(), 'on': today, 'meals': [for (final m in frequent) m.toMap()], 'foods': [for (final f in foods) f.toJson()]}));
  return (split: split, frequent: frequent, foods: foods);
});

/// Reparto habitual de las comidas.
final usualSplitProvider = Provider<AsyncValue<UsualSplit>>((ref) => ref.watch(usualDaysProvider).whenData((d) => d.split));

/// Favoritos y recientes, sumando lo que se aprendió de los días anteriores.
final knownFoodsProvider = Provider<QuickFoodsState>((ref) {
  final quick = ref.watch(quickFoodsProvider);
  final learned = ref.watch(usualDaysProvider).value?.foods ?? const [];
  return learned.isEmpty ? quick : QuickFoodsState(recent: mergeRecents(quick.recent, learned), favorites: quick.favorites);
});

/// Alimentos que la persona usa, con lo que aporta su cantidad de siempre.
final usualFoodsProvider = Provider<List<UsualFood>>((ref) {
  final ctx = ref.watch(nutritionDataProvider).value?.ctx;
  if (ctx == null) return const [];
  final quick = ref.watch(knownFoodsProvider);
  final seen = <String>{};
  return [
    for (final q in [...quick.favorites, ...quick.recent])
      if (seen.add(q.key))
        if (macrosOf(q.kind, q.refId, q.grams, foods: ctx.foods, recipes: ctx.recipes) case final macros?)
          UsualFood(kind: q.kind, refId: q.refId, name: q.name, grams: q.grams, macros: macros),
  ];
});

/// Ritmo de un día; null mientras cargan sus registros.
final dayPaceProvider = Provider.autoDispose.family<DayPace?, String>((ref, date) {
  final entries = ref.watch(dayEntriesProvider(date)).value;
  final goals = ref.watch(dayGoalsProvider(date));
  if (entries == null || goals == null) return null;
  // La hora cuenta: se recalcula al volver a la app (ver `reminderClockProvider`).
  ref.watch(reminderClockProvider);
  final now = ref.watch(clockProvider)();
  return dayPace(
    totals: sumMacros(entries.map((e) => e.macros)),
    goals: goals,
    entries: entries.length,
    minuteOfDay: date == ref.watch(todayProvider) ? now.hour * 60 + now.minute : null,
    split: ref.watch(usualSplitProvider).value ?? UsualSplit.common,
    foods: ref.watch(usualFoodsProvider),
  );
});

/// Cómo quedó cada día de la semana de `date`, de lunes a domingo. Hoy cuenta cuando ya
/// está en su rango; los días por venir quedan en null.
final weekPaceProvider = Provider.autoDispose.family<List<PaceStatus?>, String>((ref, date) {
  final today = ref.watch(todayProvider);
  final logged = {for (final d in ref.watch(loggedDaysProvider).value ?? const <LoggedDay>[]) d.date: d};
  final monday = weekStart(date);
  return [
    for (var i = 0; i < 7; i++)
      () {
        final day = addDays(monday, i);
        final goals = ref.watch(dayGoalsProvider(day));
        if (day.compareTo(today) > 0 || goals == null) return null;
        final d = logged[day];
        final status = closedDayStatus(d?.kcal ?? 0, goals.range(MacroKey.kcal), entries: d?.entries ?? 0);
        // Hoy aún no termina: solo se marca si ya llegó.
        return day == today && status != PaceStatus.inRange && status != PaceStatus.over ? null : status;
      }(),
  ];
});

// ---------------------------------------------------------------------------
// Entrenamiento
// ---------------------------------------------------------------------------

/// Qué entrenar hoy: la primera es la sugerencia y las demás van plegadas.
final todaySuggestionsProvider = Provider<AsyncValue<List<TodaySuggestion>>>((ref) {
  ref.watch(languageProvider);
  ref.watch(reminderClockProvider);
  final routines = ref.watch(routinesProvider);
  final workouts = ref.watch(workoutsProvider);
  final cardio = ref.watch(cardioActivitiesProvider);
  final training = ref.watch(trainingPlanProvider);
  final weekly = ref.watch(weeklyPlanProvider);
  final tuning = ref.watch(tuningProvider);
  final athlete = ref.watch(athleteProfileProvider);
  final alerts = ref.watch(fatigueAlertsProvider);
  return combineAsync(
    [routines, workouts, cardio, training, weekly, athlete, alerts],
    () => todaySuggestions(TodayContext(
      now: ref.watch(clockProvider)(),
      routines: routines.requireValue,
      workouts: workouts.requireValue,
      cardio: cardio.requireValue,
      training: training.value ?? const TrainingPlan(),
      weekly: ref.watch(upcomingPlanProvider),
      sessionRoutine: ref.watch(upcomingRoutinesProvider),
      choice: ref.watch(todayCheckinProvider).choice,
      volume: tuning.volume,
      deload: tuning.deload,
      alerts: alerts.requireValue,
      answered: athlete.value != null,
      recovery: ref.watch(recoveryProvider),
      exercise: ref.watch(strengthDataProvider).value?.exercise,
    )),
  );
});

/// Series por músculo de los últimos 7 días (null mientras cargan).
final weekMusclesProvider = Provider<MuscleSets?>((ref) {
  final data = ref.watch(strengthDataProvider).value;
  return data == null ? null : weekMuscleSets(data.workouts, data.exercise, ref.watch(todayProvider));
});

/// Figura con que se dibuja a la persona.
final bodyFigureProvider = Provider<BodyFigure>((ref) => (ref.watch(bodyProfileProvider).value ?? const BodyProfile()).figure);

// ---------------------------------------------------------------------------
// Tarjetas
// ---------------------------------------------------------------------------

enum TodayCard {
  food,
  readiness,
  training,
  muscles,
  groups,
  steps,
  water,
  streak,
  weight;

  /// Van de a dos por fila.
  bool get small => index >= steps.index;
}

class TodayLayout {
  const TodayLayout({this.order = TodayCard.values, this.hidden = const {}});

  final List<TodayCard> order;
  final Set<TodayCard> hidden;

  List<TodayCard> get visible => [for (final c in order) if (!hidden.contains(c)) c];

  bool get isDefault => hidden.isEmpty && order.indexed.every((e) => e.$2 == TodayCard.values[e.$1]);
}

class TodayLayoutController extends Notifier<TodayLayout> {
  @override
  TodayLayout build() {
    final store = ref.read(localStoreProvider);
    TodayCard? card(String name) => TodayCard.values.where((c) => c.name == name).firstOrNull;
    final order = [for (final name in store.todayOrder ?? const <String>[]) ?card(name)];
    // Una tarjeta que no existía al guardar el orden aparece en su lugar de siempre.
    for (final c in TodayCard.values) {
      if (!order.contains(c)) order.insert(c.index.clamp(0, order.length), c);
    }
    return TodayLayout(order: order, hidden: {for (final name in store.todayHidden) ?card(name)});
  }

  void _save(TodayLayout next) {
    state = next;
    ref.read(localStoreProvider).setTodayCards(order: [for (final c in next.order) c.name], hidden: [for (final c in next.hidden) c.name]);
  }

  void setVisible(TodayCard card, bool on) => _save(TodayLayout(order: state.order, hidden: on ? ({...state.hidden}..remove(card)) : {...state.hidden, card}));

  void move(int from, int to) {
    final order = [...state.order];
    order.insert(to, order.removeAt(from));
    _save(TodayLayout(order: order, hidden: state.hidden));
  }

  void reset() => _save(const TodayLayout());
}

final todayLayoutProvider = NotifierProvider<TodayLayoutController, TodayLayout>(TodayLayoutController.new);
