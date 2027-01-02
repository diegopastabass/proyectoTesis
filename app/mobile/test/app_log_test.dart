// Registro experto en la app completa (etapa 4): vista previa, sesión abierta, reemplazos,
// cierre, edición del historial, gimnasios y archivos de otras apps.

import 'package:asistente_deportivo/app/strength_providers.dart';
import 'package:asistente_deportivo/core/strength/gyms.dart';
import 'package:asistente_deportivo/features/strength/exercise_block.dart';
import 'package:asistente_deportivo/features/strength/exercise_picker.dart';
import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

const bench = 'Barbell_Bench_Press_-_Medium_Grip';

String at(ProviderContainer container) => container.read(routerProvider).routerDelegate.currentConfiguration.last.matchedLocation;

ActiveWorkout active(ProviderContainer container) => container.read(activeWorkoutProvider)!;

/// Una sesión abierta con una serie hecha y otra pendiente de press de banca.
void openBench(ProviderContainer container, {String name = 'Sesión suelta', List<DraftExercise> more = const []}) => container.read(activeWorkoutProvider.notifier).set(ActiveWorkout(
      name: name,
      startedAt: DateTime.now().millisecondsSinceEpoch - 600000,
      exercises: [
        const DraftExercise(key: 'b', exerciseId: bench, sets: [DraftSet(key: '1', kg: '50', reps: '8', done: true), DraftSet(key: '2')]),
        ...more,
      ],
    ));

void main() {
  testWidgets('vista previa: los cambios de hoy valen solo por hoy', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/fuerza/previa/demo-pecho');
    final routine = container.read(routinesProvider).value!.firstWhere((r) => r.id == 'demo-pecho');
    final names = [for (final e in routine.exercises) container.read(strengthDataProvider).value!.nameOf(e.exerciseId)];
    expect(find.text('Duración'), findsOneWidget);
    expect(find.text('Solo por hoy'), findsNothing);
    await tap(tester, find.byTooltip('Dejar fuera ${names.last} por hoy'));
    await tap(tester, find.byTooltip('Una serie más de ${names.first}'));
    expect(find.text('Hoy no'), findsOneWidget);
    expect(find.text('Solo por hoy'), findsOneWidget);
    expect(container.read(activeWorkoutProvider), isNull, reason: 'el tiempo corre desde «Empezar»');

    await tap(tester, find.text('Empezar'));
    expect(at(container), '/fuerza/entrenar');
    expect(active(container).exercises, hasLength(routine.exercises.length - 1));
    expect(active(container).exercises.first.sets, hasLength(routine.exercises.first.sets.length + 1));
    expect(container.read(routinesProvider).value!.firstWhere((r) => r.id == 'demo-pecho').exercises, hasLength(routine.exercises.length));

    // Minimizar vuelve a donde estaba: la vista previa ya no está debajo.
    await tap(tester, find.byTooltip('Minimizar (la sesión sigue)'));
    expect(at(container), '/fuerza');
  });

  testWidgets('vista previa: el calentamiento se nombra aparte y quitar series no lo toca', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/fuerza/previa/demo-pecho');
    final first = container.read(routinesProvider).value!.firstWhere((r) => r.id == 'demo-pecho').exercises.first;
    final name = container.read(strengthDataProvider).value!.nameOf(first.exerciseId);
    expect(first.sets.map((s) => s.type), [SetType.warmup, SetType.normal, SetType.normal, SetType.normal]);
    // Las series de cada ejercicio suman lo mismo que la cifra de arriba.
    expect((find.text('3 series').evaluate().length, find.text('2 series').evaluate().length, find.text('5').evaluate().length), (1, 1, 1));
    expect(find.textContaining('más 1 de calentamiento'), findsOneWidget);

    final less = find.byTooltip('Una serie menos de $name');
    await tap(tester, less);
    await tap(tester, less);
    expect(find.text('1 serie'), findsOneWidget);
    expect(tester.widget<IconButton>(find.ancestor(of: find.byIcon(Icons.remove), matching: find.byType(IconButton)).first).onPressed, isNull, reason: 'queda al menos una');

    await tap(tester, find.text('Empezar'));
    expect(active(container).exercises.first.sets.map((s) => s.type), [SetType.warmup, SetType.normal]);
  });

  testWidgets('guardar y empezar desde el editor abre la sesión y no la cierra', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/fuerza/rutinas/demo-pecho');
    await tap(tester, find.byTooltip('Guardar y empezar'));
    expect(at(container), '/fuerza/entrenar');
    expect(find.text('Terminar'), findsOneWidget);
  });

  testWidgets('con otra sesión abierta ofrece seguir, guardar o descartar', (tester) async {
    final container = await bootApp(tester);
    final before = container.read(workoutsProvider).value!.length;
    openBench(container);
    await go(tester, container, '/fuerza/previa/demo-pecho');
    await tap(tester, find.text('Empezar'));
    expect(find.text('Tienes un entrenamiento abierto'), findsOneWidget);
    expect(find.text('Descartarlo (1 serie) y empezar el nuevo'), findsOneWidget);
    await tap(tester, find.text('Seguir con ese'));
    expect((at(container), active(container).name), ('/fuerza/entrenar', 'Sesión suelta'));

    await go(tester, container, '/fuerza/previa/demo-pecho');
    await tap(tester, find.text('Empezar'));
    await tap(tester, find.text('Guardarlo y empezar el nuevo'));
    expect(active(container).name, 'Rutina de pecho');
    final saved = container.read(workoutsProvider).value!;
    expect(saved, hasLength(before + 1));
    expect(saved.firstWhere((w) => w.name == 'Sesión suelta').exercises.single.sets.single.kg, 50);
  });

  testWidgets('cambiar un ejercicio conserva lo hecho y se puede deshacer', (tester) async {
    final container = await bootApp(tester);
    openBench(container);
    await go(tester, container, '/fuerza/entrenar');
    await tap(tester, find.byTooltip('Opciones de Press de banca con barra'));
    await tap(tester, find.text('Cambiar por otro'));
    expect(find.textContaining('Primero van los que trabajan lo mismo: Pecho'), findsOneWidget);
    await tap(tester, find.byType(AlternativeTile).first);
    final ids = [for (final e in active(container).exercises) e.exerciseId];
    expect(ids, hasLength(2));
    expect(ids.first, bench);
    expect(active(container).exercises.first.sets.single.done, isTrue);
    expect(find.textContaining('La serie que hiciste queda en Press de banca con barra'), findsOneWidget);
    await tap(tester, find.text('Deshacer'));
    expect([for (final e in active(container).exercises) e.exerciseId], [bench]);
    expect(active(container).exercises.single.sets, hasLength(2));
  });

  testWidgets('agregar varios ejercicios de una vez, con filtros', (tester) async {
    final container = await bootApp(tester);
    openBench(container);
    await go(tester, container, '/fuerza/entrenar');
    await tap(tester, find.text('Agregar ejercicios'));
    await tester.enterText(find.widgetWithText(TextField, 'Buscar en español o inglés…'), 'curl martillo');
    await settle(tester);
    await tap(tester, find.byType(ListTile).at(0));
    await tap(tester, find.byType(ListTile).at(1));
    await tap(tester, find.text('Agregar 2 ejercicios'));
    expect(active(container).exercises, hasLength(3));
  });

  testWidgets('la reserva se pregunta en la última serie y queda como esfuerzo', (tester) async {
    final container = await bootApp(tester);
    openBench(container);
    await go(tester, container, '/fuerza/entrenar');
    expect(find.text('¿Cuántas más podías hacer?'), findsNothing);
    await tap(tester, find.bySemanticsLabel('Marcar serie 2 como hecha'));
    expect(find.text('¿Cuántas más podías hacer?'), findsOneWidget);
    await tap(tester, find.bySemanticsLabel(RegExp(r'^Podías hacer 2 más')));
    expect(active(container).exercises.single.sets.last.reserve, 2);
    expect(find.text('¿Cuántas más podías hacer?'), findsNothing);

    // «No volver a preguntar» vale para las siguientes.
    await tester.runAsync(() => container.read(gymActionsProvider).setAskReserve(false));
    container.read(activeWorkoutProvider.notifier).update((w) => w.copyWith(exercises: [w.exercises.single.withSets([const DraftSet(key: '9', kg: '50', reps: '8')])]));
    await settle(tester);
    await tap(tester, find.bySemanticsLabel('Marcar serie 1 como hecha'));
    expect(find.text('¿Cuántas más podías hacer?'), findsNothing);
  });

  testWidgets('plancha: se anota por tiempo y el cronómetro escribe los segundos', (tester) async {
    final container = await bootApp(tester);
    openBench(container);
    container.read(activeWorkoutProvider.notifier).set(ActiveWorkout(name: 'Core', startedAt: DateTime.now().millisecondsSinceEpoch, exercises: const [
      DraftExercise(key: 'p', exerciseId: 'Plank', mode: LogMode.time, sets: [DraftSet(key: '1'), DraftSet(key: '2')]),
    ]));
    await go(tester, container, '/fuerza/entrenar');
    expect(find.text('TIEMPO'), findsOneWidget);
    final field = find.descendant(of: find.byType(ExerciseBlock), matching: find.byType(TextField));
    expect(field, findsNWidgets(4), reason: 'por serie: el lastre, si hay, y el tiempo');
    await tester.enterText(field.at(1), '130');
    await settle(tester);
    await tap(tester, find.bySemanticsLabel('Marcar serie 1 como hecha'));
    expect(active(container).exercises.single.sets.first.reps, '1:30');
    await tap(tester, find.byTooltip('Empezar a contar').first);
    expect(find.byTooltip('Terminar y anotar el tiempo'), findsOneWidget);
  });

  testWidgets('cierre: lo pendiente se guarda con lo sugerido y la rutina se actualiza', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/fuerza/previa/demo-pecho');
    await tap(tester, find.text('Empezar'));
    await tap(tester, find.text('Agregar ejercicios'));
    await tester.enterText(find.widgetWithText(TextField, 'Buscar en español o inglés…'), 'plancha');
    await settle(tester);
    await tap(tester, find.byType(ListTile).first);
    await tap(tester, find.text('Agregar 1 ejercicio'));
    final added = active(container).exercises.last;
    container.read(activeWorkoutProvider.notifier).update((w) => w.copyWith(exercises: [
          for (final e in w.exercises) e.key == added.key ? e.withSets([const DraftSet(key: 'x', reps: '1:00', done: true)]) : e,
        ]));
    await settle(tester);
    await tap(tester, find.text('Terminar'));
    await tap(tester, find.text('Sí las hice'));
    expect(find.text('Actualizar «Rutina de pecho»'), findsOneWidget);
    expect(find.textContaining('• Se agrega'), findsOneWidget);
    await tap(tester, find.text('Actualizar «Rutina de pecho»'));
    await tap(tester, find.text('Guardar entrenamiento'));
    expect(find.text('¡Entrenamiento terminado!'), findsOneWidget);
    final saved = container.read(workoutsProvider).value!.first;
    final routine = container.read(routinesProvider).value!.firstWhere((r) => r.id == 'demo-pecho');
    expect(saved.exercises, hasLength(routine.exercises.length));
    expect(routine.exercises.last.exerciseId, added.exerciseId);
    expect(routine.exercises.last.mode, LogMode.time);
  });

  testWidgets('editar una sesión avisa la marca que se pierde y guarda', (tester) async {
    final container = await bootApp(tester);
    final list = container.read(workoutsProvider).value!;
    // La sesión con el mayor peso en press de banca.
    double top(Workout w) => [for (final e in w.exercises) if (e.exerciseId == bench) for (final s in e.sets) s.kg ?? 0].fold(0, (a, b) => a > b ? a : b);
    final best = list.reduce((a, b) => top(b) > top(a) ? b : a);
    await go(tester, container, '/fuerza/historial/${best.id}');
    await tap(tester, find.byTooltip('Opciones del entrenamiento'));
    await tap(tester, find.text('Editar'));
    expect(at(container), '/fuerza/editar/${best.id}');
    final e = best.exercises.firstWhere((e) => e.exerciseId == bench);
    final i = e.sets.indexWhere((s) => s.kg == top(best));
    final fields = find.descendant(of: find.byType(ExerciseBlock).at(best.exercises.indexOf(e)), matching: find.byType(TextField));
    await Scrollable.ensureVisible(tester.element(fields.at(i * 2)), alignment: 0.4);
    await tester.enterText(fields.at(i * 2), '20');
    await settle(tester);
    await tap(tester, find.text('Guardar'));
    expect(find.textContaining('Con este cambio se pierde:'), findsOneWidget);
    await tap(tester, find.text('Guardar igual'));
    final after = container.read(workoutsProvider).value!.firstWhere((w) => w.id == best.id);
    expect(after.exercises.firstWhere((e) => e.exerciseId == bench).sets[i].kg, 20);
    expect((after.startedAt, after.finishedAt), (best.startedAt, best.finishedAt));
    expect(find.text('Cambios guardados'), findsOneWidget);
  });

  testWidgets('repetir una sesión y guardarla como rutina', (tester) async {
    final container = await bootApp(tester);
    final w = container.read(workoutsProvider).value!.first;
    final routines = container.read(routinesProvider).value!.length;
    await go(tester, container, '/fuerza/historial/${w.id}');
    await tap(tester, find.byTooltip('Opciones del entrenamiento'));
    await tap(tester, find.text('Guardar como rutina'));
    expect(container.read(routinesProvider).value!, hasLength(routines + 1));
    await go(tester, container, '/fuerza/historial/${w.id}');
    await tap(tester, find.byTooltip('Opciones del entrenamiento'));
    await tap(tester, find.text('Repetir hoy'));
    expect(active(container).exercises.map((e) => e.exerciseId), w.exercises.map((e) => e.exerciseId));
    expect(active(container).exercises.every((e) => e.sets.every((s) => !s.done)), isTrue);
  });

  testWidgets('buscar en el historial por ejercicio y quitar los filtros', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/fuerza/historial');
    final all = container.read(workoutsProvider).value!.length;
    await tester.enterText(find.widgetWithText(TextField, 'Ejercicio, sesión o nota'), 'xyz');
    await settle(tester);
    expect(find.text('Ningún entrenamiento cumple con eso.'), findsOneWidget);
    await tap(tester, find.text('Quitar filtros'));
    expect(find.text('Ningún entrenamiento cumple con eso.'), findsNothing);
    await tester.enterText(find.widgetWithText(TextField, 'Ejercicio, sesión o nota'), 'press de banca');
    await settle(tester);
    expect(find.textContaining(RegExp(r'^\d+ entrenamientos?$')), findsOneWidget);
    expect(container.read(workoutsProvider).value!, hasLength(all));
  });

  testWidgets('traer el historial pegando el archivo, y deshacerlo', (tester) async {
    final container = await bootApp(tester);
    final before = container.read(workoutsProvider).value!.length;
    await go(tester, container, '/fuerza/importar');
    await tester.enterText(find.widgetWithText(TextField, 'Pega aquí el texto del archivo CSV.'), '''
Date;Workout Name;Duration;Exercise Name;Set Order;Weight;Reps;Distance;Seconds;Notes;Workout Notes;RPE
2024-03-20 09:30:00;Mañana;45m;Squat (Barbell);1;100;5;0;0;;;
2024-03-20 09:30:00;Mañana;45m;Aparato raro;1;30;12;0;0;;;
2024-03-22 09:30:00;Tarde;45m;Squat (Barbell);1;105;5;0;0;;;
''');
    await settle(tester);
    await tap(tester, find.text('Leer'));
    expect(find.text('2 entrenamientos de Strong'), findsOneWidget);
    expect(find.text('¿En qué unidad están los pesos?'), findsOneWidget);
    expect(find.text('Aparato raro'), findsOneWidget);
    await tap(tester, find.text('Traer 2 entrenamientos'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await settle(tester);
    final list = container.read(workoutsProvider).value!;
    expect(list, hasLength(before + 2));
    expect(list.where((w) => w.date == '2024-03-20').single.exercises.map((e) => e.exerciseId), ['Barbell_Squat']);

    await go(tester, container, '/fuerza/importar');
    await tap(tester, find.text('Deshacer la última importación'));
    await tap(tester, find.text('Deshacer').last);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await settle(tester);
    expect(container.read(workoutsProvider).value!, hasLength(before));
  });

  testWidgets('gimnasios: se crea en Ajustes y recuerda la unidad de cada máquina', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/ajustes/gimnasios');
    await tap(tester, find.text('Agregar gimnasio'));
    await tester.enterText(find.widgetWithText(TextField, 'Nombre'), 'Uni');
    await settle(tester);
    await tap(tester, find.text('Guardar'));
    expect(container.read(gymsProvider).active?.name, 'Uni');

    // Cambiar la unidad de una máquina mientras se entrena la deja guardada en el gimnasio.
    container.read(activeWorkoutProvider.notifier).set(ActiveWorkout(name: 'Pierna', startedAt: DateTime.now().millisecondsSinceEpoch, exercises: const [
      DraftExercise(key: 'l', exerciseId: 'Leg_Extensions', sets: [DraftSet(key: '1')]),
    ]));
    await go(tester, container, '/fuerza/entrenar');
    await tap(tester, find.byTooltip(RegExp('^Opciones de Extensi')));
    await tap(tester, find.text('Anotar en libras (lb)'));
    expect(container.read(gymsProvider).active!.machines['Leg_Extensions'], MachineUnit.lb);
    expect(container.read(setupForProvider)('Leg_Extensions').unit, WeightUnit.lb);
  });

  testWidgets('un ejercicio propio se edita, se une con otro y se deshace', (tester) async {
    final container = await bootApp(tester);
    final actions = container.read(strengthActionsProvider);
    final own = (await tester.runAsync(() => actions.createCustomExercise(name: 'Prensa vieja', primary: const ['quadriceps'], equipment: 'machine')))!;
    await settle(tester);
    await go(tester, container, '/fuerza/ejercicios/${own.id}');
    await tap(tester, find.byTooltip('Opciones del ejercicio'));
    expect(find.text('Editar ejercicio'), findsOneWidget);
    expect(find.text('Unir con otro'), findsOneWidget);
    expect(find.text('Borrar ejercicio'), findsOneWidget);
  });

  testWidgets('contar una sesión de otro día: lee cuánto duró y a qué hora fue', (tester) async {
    final container = await bootApp(tester);
    await go(tester, container, '/ia/fuerza');
    await tester.enterText(find.byType(TextField).first, 'Ayer a las 19:00, 50 minutos: sentadilla 4 de 8 con 80');
    await settle(tester);
    await tester.tap(find.text('Ordenar con el asistente'));
    await settle(tester);
    expect(find.text('Salió de tu texto. Cámbialo si no fue así.'), findsOneWidget);
    expect(find.text('Terminé a las 19:50'), findsOneWidget);
    expect(find.text('Duró 50 min'), findsOneWidget);
    // Se puede corregir con la rueda.
    await tap(tester, find.text('Duró 50 min'));
    expect(find.text('¿Cuánto duró?'), findsOneWidget);
    await tester.drag(find.byType(CupertinoPicker).last, const Offset(0, -100));
    await settle(tester);
    await tester.tap(find.text('Listo'));
    await settle(tester);
    expect(find.text('Duró 50 min'), findsNothing);
    expect(find.textContaining('Duró '), findsOneWidget);
  });
}
