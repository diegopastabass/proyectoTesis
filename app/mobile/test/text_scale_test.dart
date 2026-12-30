// RNF-18: con el texto al doble de su tamaño (Ajustes de iOS › Texto más grande) ninguna
// pantalla se corta ni se desborda en el ancho de un iPhone.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

/// Pantallas reales de la app, con los datos de ejemplo.
const _routes = [
  '/', '/registrar', '/registrar?ejemplo=1', '/alimentos', '/recetas', '/recetas/nueva', '/progreso', '/objetivos',
  '/fuerza', '/fuerza/historial', '/fuerza/historial/demo-w1', '/fuerza/progreso', '/fuerza/carga', '/fuerza/ejercicios',
  '/fuerza/ejercicios/Barbell_Bench_Press_-_Medium_Grip', '/fuerza/programas', '/fuerza/rutinas/demo-pecho', '/fuerza/rutinas/nueva',
  '/cardio', '/cardio/historial', '/cardio/historial/demo-running-1', '/cardio/historial/demo-trekking-6/exportar', '/cardio/carga',
  '/ajustes', '/perfil', '/notificaciones', '/actividad', '/carga', '/metas', '/bienvenida/cuestionario', '/bienvenida/plan', '/ia/comida', '/ia/foto', '/ia/fuerza', '/pasos',
];

void main() {
  for (final scale in [1.35, 2.0]) {
    testWidgets('texto al ${(scale * 100).round()} %', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final container = await bootApp(tester);
      final problems = <String>{};
      var where = '';
      final previous = FlutterError.onError;
      FlutterError.onError = (d) => d.exceptionAsString().contains('overflowed') ? problems.add('$where: ${d.exceptionAsString().split('\n').first} ${_place(d)}') : previous!(d);
      for (final route in _routes) {
        where = route;
        await go(tester, container, route);
      }
      // La sesión en curso se abre desde la rutina.
      where = 'sesión en curso';
      await go(tester, container, '/fuerza');
      container.read(activeWorkoutProvider.notifier).set(workoutFromRoutine(container.read(routinesProvider).value!.first, DateTime.now().millisecondsSinceEpoch));
      await go(tester, container, '/fuerza/entrenar');
      FlutterError.onError = previous;
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }
}

/// Archivo y línea del widget que se desbordó.
String _place(FlutterErrorDetails d) => RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch(d.toDiagnosticsNode().toStringDeep())?[0] ?? '';
