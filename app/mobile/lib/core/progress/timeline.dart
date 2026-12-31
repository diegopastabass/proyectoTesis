/// Lo que pasó en un día, en orden (R27.2): cómo amaneció, el peso, las comidas, los
/// entrenamientos y los logros.
library;

import '../awards/medals.dart';
import '../body/progress.dart';
import '../cardio/activity.dart';
import '../common/date.dart';
import '../nutrition/models.dart';
import '../strength/models.dart';
import '../suggestions/readiness.dart';

sealed class TimelineItem {
  const TimelineItem(this.at, {this.exact = true});

  /// Minutos desde medianoche.
  final int at;

  /// false si la hora es la habitual de esa comida y no la real: no se muestra.
  final bool exact;
}

class FeelItem extends TimelineItem {
  const FeelItem(this.feel) : super(0, exact: false);

  final Feel feel;
}

class WeightItem extends TimelineItem {
  const WeightItem(this.entry) : super(1, exact: false);

  final WeightEntry entry;
}

class MealItem extends TimelineItem {
  const MealItem(this.meal, this.entries, super.at, {super.exact});

  final MealSlot meal;
  final List<DiaryEntry> entries;
}

class WorkoutItem extends TimelineItem {
  const WorkoutItem(this.workout, super.at);

  final Workout workout;
}

class OutingItem extends TimelineItem {
  const OutingItem(this.activity, super.at);

  final CardioActivity activity;
}

class MedalItem extends TimelineItem {
  const MedalItem(this.medal, super.at) : super(exact: false);

  final Medal medal;
}

/// Hora habitual de cada comida, para ordenar lo que se anotó después.
const _usualTime = {MealSlot.desayuno: 8 * 60, MealSlot.almuerzo: 13 * 60 + 30, MealSlot.snack: 16 * 60, MealSlot.once: 18 * 60, MealSlot.cena: 20 * 60 + 30};

int _clock(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return d.hour * 60 + d.minute;
}

List<TimelineItem> dayTimeline(
  String date, {
  Iterable<DiaryEntry> entries = const [],
  Iterable<Workout> workouts = const [],
  Iterable<CardioActivity> cardio = const [],
  Iterable<WeightEntry> weights = const [],
  Iterable<Medal> medals = const [],
  Feel? feel,
}) {
  final meals = <MealSlot, List<DiaryEntry>>{};
  for (final e in entries) {
    meals.putIfAbsent(e.meal, () => []).add(e);
  }
  final out = <TimelineItem>[
    if (feel != null) FeelItem(feel),
    for (final w in weights) if (w.date == date) WeightItem(w),
    for (final MapEntry(key: slot, value: list) in meals.entries)
      () {
        // Lo que se comió en una salida se anota al guardarla: vale la hora habitual.
        final own = [for (final e in list) if (!e.fromRoute && toDateKey(DateTime.fromMillisecondsSinceEpoch(e.createdAt)) == date) _clock(e.createdAt)];
        final usual = _usualTime[slot]!;
        // Una comida anotada muy lejos de su hora se anotó después, no se comió a esa hora.
        final at = own.isEmpty ? null : own.reduce((a, b) => a < b ? a : b);
        final real = at != null && (slot == MealSlot.snack || (at - usual).abs() <= 180);
        return MealItem(slot, list, real ? at : usual, exact: real);
      }(),
    for (final w in workouts) if (w.date == date) WorkoutItem(w, _clock(w.startedAt)),
    for (final a in cardio) if (a.date == date) OutingItem(a, _clock(a.startedAt)),
  ];
  for (final m in medals) {
    if (m.date != date) continue;
    // Justo después de la sesión en que se ganó.
    final source = out.where((i) => i is WorkoutItem && i.workout.id == m.workoutId || i is OutingItem && i.activity.id == m.activityId).firstOrNull;
    out.add(MedalItem(m, source == null ? 24 * 60 : source.at));
  }
  // Orden estable: en el mismo minuto queda como se agregó.
  final order = {for (final (i, item) in out.indexed) item: i};
  return out..sort((a, b) => a.at != b.at ? a.at.compareTo(b.at) : order[a]!.compareTo(order[b]!));
}
