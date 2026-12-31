/// Notificaciones y recordatorios.
library;

import '../core/nutrition/models.dart';
import '../core/progress/period.dart';
import 'progress.dart';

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
  String get cardioToday => 'Hoy toca cardio';
  String get cardioAny => 'Una salida corta también cuenta.';
  String cardioSession(String name, int minutes) => '$name, $minutes min. Si hoy no puedes, cámbiala de día.';
  String get waterTitle => '¿Un vaso de agua?';
  String waterSoFar(int ml, int goal) => 'Llevas $ml ml de $goal.';
  String get waterBody => 'Anótalo y sigue la cuenta del día.';
  String get weighTitle => 'Hoy toca pesarte';
  String get weighBody => 'En ayunas y con poca ropa se compara mejor.';
  String recapTitle(Period p) => '${const ProgressTexts().yours(p)} en resumen';
  String get recapBody => 'Lo mejor, lo que cambió y qué sigue.';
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
  String get cardioToday => 'Today is a cardio day';
  @override
  String get cardioAny => 'A short outing counts too.';
  @override
  String cardioSession(String name, int minutes) => "$name, $minutes min. If today doesn't work, move it to another day.";
  @override
  String get waterTitle => 'Time for a glass of water?';
  @override
  String waterSoFar(int ml, int goal) => "You're at $ml of $goal ml.";
  @override
  String get waterBody => 'Log it to keep track of your day.';
  @override
  String get weighTitle => 'Weigh-in day';
  @override
  String get weighBody => 'Before breakfast and in light clothes, numbers compare better.';
  @override
  String recapTitle(Period p) => '${const ProgressTextsEn().yours(p)} in review';
  @override
  String get recapBody => 'The highlights, what changed and what comes next.';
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
