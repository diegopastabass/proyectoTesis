/// Historial de fuerza como CSV (lógica pura): una fila por serie, para abrirlo
/// en Excel, Numbers o Google Sheets.
///
/// Usa punto y coma y coma decimal, que es lo que espera Excel con la
/// configuración regional de Chile (y del resto de Latinoamérica y España).
library;

import '../common/numbers.dart';
import '../common/units.dart';
import 'models.dart';
import 'stats.dart';

const _typeLabel = {SetType.normal: 'Normal', SetType.warmup: 'Calentamiento', SetType.failure: 'Al fallo', SetType.drop: 'Drop'};

const csvHeader = [
  'Fecha',
  'Hora',
  'Entrenamiento',
  'Duración (min)',
  'Esfuerzo (1-10)',
  'Ejercicio',
  'Superserie',
  'Serie',
  'Tipo',
  'Peso',
  'Unidad',
  'Peso (kg)',
  'Repeticiones',
  'Volumen (kg)',
];

String _cell(Object? v) {
  final s = switch (v) {
    null => '',
    final double d => _num(d),
    _ => '$v',
  };
  // Comillas si el texto trae el separador, comillas o saltos de línea.
  return s.contains(RegExp('[;"\n\r]')) ? '"${s.replaceAll('"', '""')}"' : s;
}

String _num(double v) => plain(round2(v)).replaceAll('.', ',');

String _two(int n) => n.toString().padLeft(2, '0');

/// Filas del CSV (sin encabezado), de la sesión más antigua a la más reciente.
List<List<Object?>> workoutRows(List<Workout> workouts) {
  final rows = <List<Object?>>[];
  for (final w in sortWorkouts(workouts)) {
    final start = DateTime.fromMillisecondsSinceEpoch(w.startedAt);
    final minutes = ((w.finishedAt - w.startedAt) / 60000).round();
    for (final e in w.exercises) {
      for (var i = 0; i < e.sets.length; i++) {
        final s = e.sets[i];
        rows.add([
          w.date,
          '${_two(start.hour)}:${_two(start.minute)}',
          w.name,
          minutes < 0 ? null : minutes,
          w.rpe,
          e.name,
          e.group == null ? null : 'Sí',
          i + 1,
          _typeLabel[s.type],
          s.kg == null ? null : round2(fromKg(s.kg!, e.unit)),
          s.kg == null ? null : e.unit.symbol,
          s.kg,
          s.reps,
          isEffective(s) ? setVolume(s) : 0.0,
        ]);
      }
    }
  }
  return rows;
}

/// CSV completo con encabezado. Empieza con la marca UTF-8 (BOM) para que Excel
/// muestre bien las tildes.
String workoutsCsv(List<Workout> workouts) {
  final lines = [csvHeader, ...workoutRows(workouts)].map((r) => r.map(_cell).join(';'));
  return '﻿${lines.join('\r\n')}\r\n';
}
