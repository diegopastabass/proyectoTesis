/// Menú del «+»: registrar algo desde cualquier pantalla (R17.2).
library;

class QuickTexts {
  const QuickTexts();

  String get title => 'Registrar';

  String get food => 'Comida';
  String mealToday(String meal) => '$meal de hoy';

  String get water => 'Agua';
  String waterSoFar(String ml, String goal) => 'Llevas $ml de $goal';
  String waterAdded(String amount) => 'Sumaste $amount de agua';

  String get weight => 'Peso';
  String lastWeight(String kg, String when) => 'Último: $kg, $when';
  String get firstWeight => 'Anota el de hoy';
  String get weightToday => 'Peso de hoy';
  String get weightHint => 'Lo mejor es pesarte en la mañana, antes de comer.';
  String weightSaved(String kg) => 'Peso de hoy: $kg';
  String weightLimits(String min, String max) => 'Escribe un peso entre $min y $max kg.';
  String get decrease => 'Bajar 100 g';
  String get increase => 'Subir 100 g';
  String get save => 'Guardar';

  String get workout => 'Sesión de fuerza';
  String get backToWorkout => 'Volver a la sesión en curso';
  String get chooseWorkout => 'Elegir una rutina o entrenar libre';
  String get otherWorkout => 'Otra rutina o entrenamiento libre';
  String get describeWorkout => 'Contar mi sesión';
  String get describeWorkoutText => 'La escribes o la dictas, y el asistente la ordena';
  String get free => 'Entrenamiento libre';
  String get freeText => 'Agregas los ejercicios a medida que los haces';

  String get cardio => 'Cardio';
  String get backToActivity => 'Volver a la actividad en curso';
}

class QuickTextsEn implements QuickTexts {
  const QuickTextsEn();

  @override
  String get title => 'Log';

  @override
  String get food => 'Food';
  @override
  String mealToday(String meal) => "Today's ${meal.toLowerCase()}";

  @override
  String get water => 'Water';
  @override
  String waterSoFar(String ml, String goal) => '$ml of $goal so far';
  @override
  String waterAdded(String amount) => 'Added $amount of water';

  @override
  String get weight => 'Weight';
  @override
  String lastWeight(String kg, String when) => 'Last: $kg, $when';
  @override
  String get firstWeight => "Log today's weight";
  @override
  String get weightToday => "Today's weight";
  @override
  String get weightHint => "It's best to weigh yourself in the morning, before eating.";
  @override
  String weightSaved(String kg) => "Today's weight: $kg";
  @override
  String weightLimits(String min, String max) => 'Enter a weight between $min and $max kg.';
  @override
  String get decrease => 'Lower by 100 g';
  @override
  String get increase => 'Raise by 100 g';
  @override
  String get save => 'Save';

  @override
  String get workout => 'Strength workout';
  @override
  String get backToWorkout => 'Back to the workout in progress';
  @override
  String get chooseWorkout => 'Pick a routine or train freely';
  @override
  String get otherWorkout => 'Another routine or an open workout';
  @override
  String get describeWorkout => 'Describe my workout';
  @override
  String get describeWorkoutText => 'Type it or dictate it, and the assistant sorts it out';
  @override
  String get free => 'Open workout';
  @override
  String get freeText => 'Add exercises as you do them';

  @override
  String get cardio => 'Cardio';
  @override
  String get backToActivity => 'Back to the activity in progress';
}
