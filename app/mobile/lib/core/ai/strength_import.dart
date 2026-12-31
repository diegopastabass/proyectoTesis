/// Sesión de fuerza contada con palabras (CU-02) → ejercicios del catálogo.
///
/// El modelo devuelve el nombre en español y en inglés; el cruce con el catálogo
/// (más de 800 ejercicios, en inglés con nombres en español) se hace aquí, sin
/// mandarle el catálogo al modelo. Lo que no se reconoce queda para elegirlo de
/// la lista, como dice la tesis.
library;

import 'dart:math' as math;

import '../../l10n/l10n.dart';
import '../common/date.dart';
import '../common/normalize.dart';
import '../common/numbers.dart';
import '../common/units.dart';
import '../nutrition/matcher.dart';
import '../strength/catalog.dart';
import '../strength/models.dart';
import '../strength/session.dart';
import 'ai_models.dart';

/// Similitud mínima entre lo que dijo el modelo y el nombre del ejercicio.
const exerciseAccept = 0.6;

class ImportedExercise {
  const ImportedExercise({required this.source, this.exercise, required this.confidence});

  final AiExercise source;

  /// Ejercicio del catálogo; null = falta elegirlo.
  final Exercise? exercise;
  final double confidence;

  bool get recognized => exercise != null;

  ImportedExercise pick(Exercise e) => ImportedExercise(source: source, exercise: e, confidence: 1);

  WeightUnit get unit => source.pounds ? WeightUnit.lb : WeightUnit.kg;
}

double _similarity(AiExercise e, Exercise x) {
  var best = 0.0;
  for (final q in [e.nameEn, e.name, e.written]) {
    if (q.isEmpty) continue;
    for (final t in [x.name, x.nameEn, ...x.aliases]) {
      final s = phraseSimilarity(q, t);
      if (s > best) best = s;
    }
  }
  return best;
}

/// Busca cada ejercicio en el catálogo (primero por el nombre en inglés, que es el del catálogo).
List<ImportedExercise> matchExercises(List<AiExercise> parsed, ExerciseIndex index) => [
  for (final e in parsed)
    () {
      Exercise? best;
      var score = 0.0;
      for (final q in {e.nameEn, e.name, e.written}..remove('')) {
        for (final x in index.search(query: q, limit: 5)) {
          final s = _similarity(e, x);
          if (s > score) {
            score = s;
            best = x;
          }
        }
      }
      return ImportedExercise(source: e, exercise: score >= exerciseAccept ? best : null, confidence: score);
    }(),
];

const _weekdays = {
  'lunes': 1, 'martes': 2, 'miercoles': 3, 'jueves': 4, 'viernes': 5, 'sabado': 6, 'domingo': 7,
  'monday': 1, 'tuesday': 2, 'wednesday': 3, 'thursday': 4, 'friday': 5, 'saturday': 6, 'sunday': 7,
};
const _daysAgo = {
  'un': 1, 'dos': 2, 'tres': 3, 'cuatro': 4, 'cinco': 5, 'seis': 6, 'siete': 7,
  'a': 1, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6, 'seven': 7,
};

final _number = '(\\d{1,2}|${_daysAgo.keys.join('|')})';
final _dayBefore = RegExp(r'\b(anteayer|antier|antes de ayer|the day before yesterday)\b');
final _yesterday = RegExp(r'\b(ayer|anoche|yesterday|last night)\b');
final _ago = RegExp('\\b(?:hace $_number dias?|$_number days? ago)\\b');
final _onWeekday = RegExp('\\b(?:el|este|on|last|this) (${_weekdays.keys.join('|')})\\b');

/// Día del que habla el texto ("ayer hice sentadilla", "el lunes", "3 days ago"), como
/// clave de fecha. null si no lo dice: se entiende que es hoy.
String? mentionedDay(String text, String today) {
  final t = stripAccents(text.toLowerCase());
  if (_dayBefore.hasMatch(t)) return addDays(today, -2);
  if (_yesterday.hasMatch(t)) return addDays(today, -1);
  final ago = _ago.firstMatch(t);
  if (ago?[1] ?? ago?[2] case final n?) return addDays(today, -(int.tryParse(n) ?? _daysAgo[n]!));
  if (_onWeekday.firstMatch(t)?[1] case final name?) {
    // El último que pasó: dicho un lunes, "el lunes" es el de la semana pasada.
    final back = (fromDateKey(today).weekday - _weekdays[name]! + 7) % 7;
    return addDays(today, -(back == 0 ? 7 : back));
  }
  return null;
}

/// Texto de una serie para revisar: "80 kg × 8" o "12 reps".
String setLabel(AiSet s, WeightUnit unit) =>
    s.weight != null && s.weight! > 0 ? '${plainNumber(s.weight!)} ${unit.symbol} × ${plainNumber(s.reps)}' : l10n.ai.reps(plainNumber(s.reps));

/// Duración aproximada para la carga: unos 2,5 minutos por serie con su descanso.
int estimatedMinutes(List<ImportedExercise> items) => (items.fold<int>(0, (n, i) => n + i.source.sets.length) * 2.5).round().clamp(10, 150);

/// Sesión en curso con todo lo contado ya marcado como hecho: el usuario la revisa
/// en la pantalla de siempre y la guarda con "Terminar" (y su esfuerzo).
/// `endedAt`: hora en que terminó, si no fue recién (ms). `minutes`: cuánto duró, si se sabe.
ActiveWorkout workoutFromImport(List<ImportedExercise> items, {required int now, int? endedAt, int? minutes, String? name}) {
  final end = math.min(now, endedAt ?? now);
  final startedAt = end - (minutes ?? estimatedMinutes(items)) * 60000;
  return ActiveWorkout(
    name: name ?? l10n.strength.describedSession,
    startedAt: startedAt,
    endsAt: endedAt == null ? null : end,
    exercises: [
      for (final i in items)
        if (i.exercise != null)
          DraftExercise(
            key: newKey(),
            exerciseId: i.exercise!.id,
            unit: i.unit,
            sets: [
              for (final s in i.source.sets)
                DraftSet(
                  key: newKey(),
                  type: s.warmup ? SetType.warmup : SetType.normal,
                  kg: s.weight == null ? '' : plainNumber(s.weight!),
                  reps: plainNumber(s.reps),
                  done: true,
                  doneAt: end,
                ),
            ],
          ),
    ],
  );
}
