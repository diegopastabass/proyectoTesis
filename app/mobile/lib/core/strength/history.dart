/// Buscar y corregir en el historial de fuerza (R23.1 a R23.3).
library;

import 'dart:math' as math;

import '../awards/ranks.dart';
import '../common/normalize.dart';
import 'catalog.dart';
import 'models.dart';
import 'records.dart';
import 'session.dart';

/// Lo que se busca. Vacío = todo.
class HistoryQuery {
  const HistoryQuery({this.text = '', this.part, this.routineId, this.month});

  final String text;

  /// Parte del cuerpo (id de [muscleGroups]).
  final String? part;
  final String? routineId;

  /// AAAA-MM.
  final String? month;

  bool get isEmpty => text.trim().isEmpty && part == null && routineId == null && month == null;

  HistoryQuery copyWith({String? text, String? Function()? part, String? Function()? routineId, String? Function()? month}) => HistoryQuery(
        text: text ?? this.text,
        part: part == null ? this.part : part(),
        routineId: routineId == null ? this.routineId : routineId(),
        month: month == null ? this.month : month(),
      );
}

/// Sesiones que cumplen todo lo pedido. El texto se busca en el nombre, la nota y los
/// ejercicios (también por su nombre en inglés y sus alias); la parte, en los músculos
/// principales de lo que se hizo.
List<Workout> searchWorkouts(List<Workout> workouts, HistoryQuery query, Exercise? Function(String id) exerciseOf) {
  if (query.isEmpty) return workouts;
  final words = normalize(query.text).split(' ').where((w) => w.isNotEmpty).toList();
  final muscles = query.part == null ? null : muscleGroups.where((g) => g.id == query.part).firstOrNull?.muscles;
  final names = <String, String>{};
  String nameOf(WorkoutExercise e) => names.putIfAbsent(e.exerciseId, () {
        final x = exerciseOf(e.exerciseId);
        return normalize([e.name, if (x != null) ...[x.name, x.nameEn, ...x.aliases]].join(' '));
      });
  return [
    for (final w in workouts)
      if ((query.month == null || w.date.startsWith(query.month!)) &&
          (query.routineId == null || w.routineId == query.routineId) &&
          (muscles == null || w.exercises.any((e) => exerciseOf(e.exerciseId)?.primary.any(muscles.contains) ?? false)) &&
          (words.isEmpty || _matches(words, w, nameOf)))
        w,
  ];
}

bool _matches(List<String> words, Workout w, String Function(WorkoutExercise e) nameOf) {
  bool all(String text) => words.every(text.contains);
  return all(normalize('${w.name} ${w.note}')) || w.exercises.any((e) => all(nameOf(e)));
}

/// Una marca o un rango que se pierde al corregir o borrar una sesión.
class LostMark {
  const LostMark.record(this.name, this.kind, this.before, this.after, this.records)
      : part = null,
        rankBefore = null,
        rankAfter = null;
  const LostMark.rank(this.part, this.rankBefore, this.rankAfter)
      : name = '',
        kind = null,
        before = 0,
        after = 0,
        records = null;

  final String name;
  final LostRecord? kind;
  final double before;
  final double after;
  final ExerciseRecords? records;

  /// Parte del cuerpo, o [generalKey].
  final String? part;
  final Rank? rankBefore;
  final Rank? rankAfter;
}

enum LostRecord { weight, oneRepMax, reps, time, distance, plates }

/// Lo que se perdería: compara las marcas y los rangos con y sin el cambio. Los ejercicios
/// que solo estaban en la sesión no cuentan: no había marca que defender.
List<LostMark> lostMarks({required List<Workout> before, required List<Workout> after, Ranks? ranksBefore, Ranks? ranksAfter}) {
  final kept = {for (final r in strengthRecords(after)) r.exerciseId: r};
  final out = <LostMark>[];
  for (final old in strengthRecords(before)) {
    final now = kept[old.exerciseId];
    if (now == null) continue;
    void check(LostRecord kind, RecordMark? a, RecordMark? b) {
      if (a != null && a.value > (b?.value ?? 0) + 0.05) out.add(LostMark.record(old.name, kind, a.value, b?.value ?? 0, old));
    }

    check(LostRecord.weight, old.weight, now.weight);
    // Si ya se avisó del peso, el 1RM estimado dice lo mismo.
    if (out.lastOrNull?.records != old) check(LostRecord.oneRepMax, old.oneRepMax, now.oneRepMax);
    if (old.weight == null) check(LostRecord.reps, old.reps, now.reps);
    check(LostRecord.time, old.time, now.time);
    check(LostRecord.distance, old.distance, now.distance);
    check(LostRecord.plates, old.plates, now.plates);
  }
  if (ranksBefore != null && ranksAfter != null) {
    final a = ranksBefore.snapshot, b = ranksAfter.snapshot;
    for (final part in [generalKey, for (final g in muscleGroups) g.id]) {
      final x = a[part] ?? 0, y = b[part] ?? 0;
      if (y < x) out.add(LostMark.rank(part, Rank.values[x], Rank.values[y]));
    }
  }
  return out;
}

/// La sesión guardada como borrador, para corregirla con la misma tabla de siempre.
ActiveWorkout draftOf(Workout w, {double Function(WorkoutExercise e)? factorOf}) => ActiveWorkout(
      routineId: w.routineId,
      name: w.name,
      startedAt: w.startedAt,
      endsAt: w.finishedAt,
      note: w.note,
      exercises: [
        for (final e in w.exercises)
          () {
            final base = DraftExercise(
              key: newKey(),
              exerciseId: e.exerciseId,
              sets: const [],
              restSec: e.restSec ?? defaultRestSec,
              unit: e.unit,
              group: e.group,
              mode: e.mode,
              pair: e.pair,
              sum: e.pair && (factorOf?.call(e) ?? 1) == 2,
            );
            return base.withSets([
              for (final s in e.sets)
                DraftSet(
                  key: newKey(),
                  type: s.type,
                  kg: switch (s.first(e.mode)) { final v? => base.showFirst(v), null => '' },
                  reps: switch (s.second(e.mode)) { final v? => base.showSecond(v), null => '' },
                  done: true,
                  reserve: s.reserve,
                ),
            ]);
          }(),
      ],
    );

/// La sesión corregida: conserva lo que el editor no toca (kilos del cuerpo de ese día, y
/// los pesos que no se editaron, sin el redondeo de volver a escribirlos).
Workout editedWorkout(Workout original, ActiveWorkout draft, {required String Function(String id) nameOf, BodyKg? bodyKg, double Function(WorkoutExercise e)? factorOf}) {
  final before = draftOf(original, factorOf: factorOf);
  WorkoutExercise? source(DraftExercise e) => original.exercises.where((x) => x.exerciseId == e.exerciseId && x.mode == e.mode && x.unit == e.unit).firstOrNull;
  final exercises = <WorkoutExercise>[];
  for (final e in draft.exercises) {
    final old = source(e);
    final oldDraft = old == null ? null : before.exercises[original.exercises.indexOf(old)];
    final done = e.finished(nameOf(e.exerciseId), bodyKg: old?.bodyKg ?? bodyKg?.call(e.exerciseId, e.mode));
    if (done.sets.isEmpty) continue;
    // Si solo cambiaron las series, lo demás queda como estaba (una sesión antigua puede no
    // tener anotado el descanso, por ejemplo).
    final same = old != null && old.group == done.group && old.pair == done.pair && e.restSec == (old.restSec ?? defaultRestSec);
    exercises.add((same ? old : done).withSets([
      for (final s in done.sets)
        // Si lo escrito es igual a lo que mostraba una serie original, vale el dato original.
        () {
          final i = oldDraft?.sets.indexWhere((d) => oldDraft.read(d) == s) ?? -1;
          return i >= 0 ? old!.sets[i] : s;
        }(),
    ]));
  }
  return original.copyWith(
    name: draft.name.trim().isEmpty ? original.name : draft.name.trim(),
    exercises: exercises,
    note: draft.note.trim(),
  );
}

/// La sesión en otro día u hora, con la misma duración o con otra.
Workout movedWorkout(Workout w, {required DateTime start, required int minutes}) {
  final at = start.millisecondsSinceEpoch;
  String two(int n) => n.toString().padLeft(2, '0');
  return w.copyWith(
    date: '${start.year}-${two(start.month)}-${two(start.day)}',
    startedAt: at,
    finishedAt: at + math.max(1, minutes) * 60000,
  );
}

/// Los ejercicios de una sesión, listos para repetirla o guardarla como rutina: las mismas
/// series, con lo que se hizo como objetivo.
List<RoutineExercise> routineFromWorkout(NewWorkout w) => routineExercisesFrom(w);
