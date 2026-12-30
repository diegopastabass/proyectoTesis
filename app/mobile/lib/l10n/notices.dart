/// Notificaciones y recordatorios.
library;

import '../core/nutrition/models.dart';

class NoticesTexts {
  const NoticesTexts();

  // --- Recordatorios ---
  String mealTitle(MealSlot slot) => '¿Ya registraste ${switch (slot) {
        MealSlot.desayuno => 'el desayuno',
        MealSlot.almuerzo => 'el almuerzo',
        MealSlot.once => 'la once',
        MealSlot.cena => 'la cena',
        MealSlot.snack => 'el snack',
      }}?';
  String mealKeepsStreak(int day) => 'Anótalo y sumas el día $day de tu racha.';
  String get mealBody => 'Anótalo ahora y mantén tus macros al día.';
  String get trainToday => 'Hoy toca entrenar';
  String trainRoutine(String? routine) => 'Te toca $routine. ¡A darle!';
  String get trainAny => 'Tu sesión de fuerza te espera.';
  String streakAtRisk(int days) => 'Tu racha de $days ${days == 1 ? 'día' : 'días'} está en riesgo';
  String get keepStreak => 'Mantén tu racha';
  String get streakBody => 'Registra una comida o un entrenamiento antes de medianoche.';
  String get ate => 'Comí';
  String snooze(int minutes) => 'En $minutes min';
  String get skip => 'Omitir';
  String get restDone => 'Descanso terminado';
  String get restDoneBody => 'Es hora de la siguiente serie.';
}

class NoticesTextsEn implements NoticesTexts {
  const NoticesTextsEn();

  // --- Recordatorios ---
  @override
  String mealTitle(MealSlot slot) => 'Have you logged ${switch (slot) {
        MealSlot.desayuno => 'breakfast',
        MealSlot.almuerzo => 'lunch',
        MealSlot.once => 'your afternoon tea',
        MealSlot.cena => 'dinner',
        MealSlot.snack => 'your snack',
      }} yet?';

  @override
  String mealKeepsStreak(int day) => 'Log it to make it day $day of your streak.';
  @override
  String get mealBody => 'Log it now and keep your macros up to date.';
  @override
  String get trainToday => 'Today is a training day';
  @override
  String trainRoutine(String? routine) => "It's $routine today. Let's go!";
  @override
  String get trainAny => 'Your strength workout is waiting for you.';
  @override
  String streakAtRisk(int days) => 'Your $days-day streak is at risk${days == 1 ? '' : ''}';
  @override
  String get keepStreak => 'Keep your streak going';
  @override
  String get streakBody => 'Log a meal or a workout before midnight.';
  @override
  String get ate => 'I ate';
  @override
  String snooze(int minutes) => 'In $minutes min';
  @override
  String get skip => 'Skip';
  @override
  String get restDone => 'Rest is over';
  @override
  String get restDoneBody => 'Time for your next set.';
}
