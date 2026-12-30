/// Ayudas al entrenar (lógica pura): superseries, series de calentamiento
/// automáticas y récords en el momento de marcar la serie.
library;

import 'dart:math' as math;

import '../common/numbers.dart';
import '../common/units.dart';
import 'log_mode.dart';
import 'models.dart';
import 'session.dart';
import 'stats.dart';
import 'weights.dart';

// ---------------------------------------------------------------------------
// Superseries
// ---------------------------------------------------------------------------

/// Une el ejercicio `index` con el siguiente en una superserie (si alguno ya
/// estaba en una, el otro se suma a esa). Devuelve la lista sin cambios si es el último.
List<DraftExercise> joinWithNext(List<DraftExercise> list, int index) {
  if (index < 0 || index >= list.length - 1) return list;
  final group = list[index].group ?? list[index + 1].group ?? newKey();
  final old = list[index + 1].group;
  return [
    for (var i = 0; i < list.length; i++)
      // Si el siguiente ya tenía su propio grupo, se funden los dos.
      i == index || i == index + 1 || (old != null && list[i].group == old) ? list[i].withGroup(group) : list[i],
  ];
}

/// Saca el ejercicio de su superserie. Si queda uno solo en el grupo, también queda suelto.
List<DraftExercise> leaveGroup(List<DraftExercise> list, int index) {
  final group = list[index].group;
  if (group == null) return list;
  final out = [for (var i = 0; i < list.length; i++) i == index ? list[i].withGroup(null) : list[i]];
  final left = out.where((e) => e.group == group).length;
  return left == 1 ? [for (final e in out) e.group == group ? e.withGroup(null) : e] : out;
}

/// Etiquetas de superserie ("A1", "A2", "B1"…) por posición; null en los sueltos.
List<String?> groupLabels(List<String?> groups) {
  final letters = <String, String>{};
  final count = <String, int>{};
  return [
    for (final g in groups)
      if (g == null || groups.where((x) => x == g).length < 2)
        null
      else
        '${letters.putIfAbsent(g, () => String.fromCharCode(65 + letters.length % 26))}${count[g] = (count[g] ?? 0) + 1}',
  ];
}

/// Descanso al marcar la serie `setIndex` del ejercicio `exerciseIndex`: en una
/// superserie, ninguno mientras quede otro ejercicio del grupo por hacer en esa
/// vuelta (se pasa directo al siguiente); el descanso va al cerrar la vuelta.
int? restAfterInWorkout(List<DraftExercise> list, int exerciseIndex, int setIndex) {
  final e = list[exerciseIndex];
  final base = restAfter(e, setIndex);
  final group = e.group;
  if (base == null || group == null) return base;
  // ¿Hay después otro ejercicio del grupo que aún tenga esta vuelta pendiente?
  final round = e.sets.take(setIndex + 1).where((s) => s.type != SetType.warmup && s.type != SetType.drop).length;
  for (var i = exerciseIndex + 1; i < list.length; i++) {
    final other = list[i];
    if (other.group != group) continue;
    final effective = other.sets.where((s) => s.type != SetType.warmup && s.type != SetType.drop).toList();
    if (effective.length >= round && !effective[round - 1].done) return null;
  }
  // Cierra la vuelta: el descanso más largo del grupo.
  return list.where((x) => x.group == group).fold<int>(base, (m, x) => math.max(m, x.restSec));
}

// ---------------------------------------------------------------------------
// Calentamiento
// ---------------------------------------------------------------------------

/// Barra olímpica estándar de cada unidad.
double barWeight(WeightUnit unit) => unit == WeightUnit.kg ? 20 : 45;

/// Series de calentamiento hacia un peso de trabajo (en la unidad del ejercicio):
/// con barra, la barra sola y luego 40, 60 y 80 %; con mancuernas o máquina,
/// 50 y 75 %. Los pesos se redondean a lo que se puede armar (2,5 kg o 5 lb con
/// barra; 1 kg o 2,5 lb en el resto) y se omiten los que no suben.
List<({double weight, int reps})> warmupSets(double work, WeightUnit unit, {bool barbell = false}) {
  if (work <= 0) return const [];
  final step = barbell ? (unit == WeightUnit.kg ? 2.5 : 5.0) : (unit == WeightUnit.kg ? 1.0 : 2.5);
  final bar = barWeight(unit);
  final plan = barbell ? const [(0.4, 8), (0.6, 5), (0.8, 3)] : const [(0.5, 10), (0.75, 5)];
  final out = <({double weight, int reps})>[];
  if (barbell && work >= bar * 1.5) out.add((weight: bar, reps: 10));
  for (final (pct, reps) in plan) {
    final w = roundToStep(work * pct, step);
    final last = out.lastOrNull?.weight ?? 0;
    if (w <= last || w >= work || (barbell && w < bar)) continue;
    out.add((weight: w, reps: reps));
  }
  return out;
}

/// Pone las series de calentamiento al inicio del ejercicio (reemplaza las de
/// calentamiento aún sin marcar). `work` está en la unidad del ejercicio.
DraftExercise withWarmups(DraftExercise e, double work, {bool barbell = false}) {
  final warm = warmupSets(work, e.unit, barbell: barbell);
  if (warm.isEmpty) return e;
  final keep = e.sets.where((s) => s.type != SetType.warmup || s.done).toList();
  return e.withSets([
    // Las mancuernas de calentamiento se arman de a una; se escribe como la persona las anota.
    for (final w in warm) DraftSet(key: newKey(), type: SetType.warmup, kg: plainNumber(w.weight * (e.sum ? 2 : 1)), reps: '${w.reps}'),
    ...keep,
  ]);
}

/// Peso de trabajo del ejercicio en su unidad (el de una mancuerna): el de la primera serie
/// efectiva escrita o, si no hay, la sugerencia de esa serie (en kg, ver [suggestion]).
double? workWeight(DraftExercise e, List<StrengthSet?> previous, {double? progressKg}) {
  if (e.mode != LogMode.weight) return null;
  for (var i = 0; i < e.sets.length; i++) {
    final s = e.sets[i];
    if (s.type == SetType.warmup || s.type == SetType.drop) continue;
    final typed = parseAmount(s.kg);
    if (typed != null && typed > 0) return typed / (e.sum ? 2 : 1);
    final hint = suggestion(s, i < previous.length ? previous[i] : null, progressKg: progressKg).kg;
    if (hint != null && hint > 0) return displayWeight(hint, e.unit);
  }
  return null;
}

// ---------------------------------------------------------------------------
// Récords en vivo
// ---------------------------------------------------------------------------

enum RecordKind {
  /// Peso, lastre o placa, según cómo se anota.
  weight,
  oneRepMax,

  /// Más repeticiones con el peso del cuerpo.
  reps,

  /// Menos ayuda.
  assist,
  time,
  distance,
  plates,
}

class LiveRecord {
  const LiveRecord(this.kind, this.kg, this.previousKg);

  final RecordKind kind;

  /// Nuevo mejor valor y el anterior: kilos, o lo que mida el modo (segundos, metros…).
  final double kg;
  final double previousKg;
}

/// ¿La serie recién marcada (kg, reps) supera lo mejor de antes en este
/// ejercicio? Compara con el historial y con las series ya hechas hoy, para
/// avisar solo cuando de verdad sube. Sin historial no hay récord que batir.
LiveRecord? liveRecord({required double kg, required double reps, required List<ExerciseSession> history, required List<StrengthSet> doneToday}) {
  if (kg <= 0 || reps <= 0) return null;
  final weighted = history.where((h) => h.maxKg > 0).toList();
  if (weighted.isEmpty) return null;
  final today = doneToday.where(isEffective);
  final bestKg = math.max(weighted.fold(0.0, (m, h) => math.max(m, h.maxKg)), today.fold(0.0, (m, s) => math.max(m, s.kg ?? 0)));
  final best1rm = math.max(
    weighted.fold(0.0, (m, h) => math.max(m, h.best1RM)),
    today.fold(0.0, (m, s) => math.max(m, estimate1RM(s.kg ?? 0, s.reps ?? 0))),
  );
  // Medio kilo de margen: el redondeo de libras a kg no cuenta como récord.
  if (kg > bestKg + 0.5) return LiveRecord(RecordKind.weight, kg, bestKg);
  final e1rm = estimate1RM(kg, reps);
  // Si antes solo hubo series largas no hay 1RM con qué comparar.
  if (best1rm > 0 && e1rm > best1rm + 0.5) return LiveRecord(RecordKind.oneRepMax, e1rm, best1rm);
  return null;
}

/// Lo mismo para cualquier modo: en una plancha manda el tiempo; en una máquina sin unidad,
/// la placa; con el peso del cuerpo, el lastre y, sin lastre, las repeticiones.
LiveRecord? liveRecordFor(LogMode mode, StrengthSet set, {required List<ExerciseSession> history, required List<StrengthSet> doneToday}) {
  if (!isEffective(set) || set.isEmpty) return null;
  final same = [for (final h in history) if (h.mode == mode) h];
  if (mode == LogMode.weight) return liveRecord(kg: set.kg ?? 0, reps: set.reps ?? 0, history: history, doneToday: doneToday);
  final today = doneToday.where(isEffective);
  LiveRecord? higher(RecordKind kind, double value, double Function(ExerciseSession h) before, double? Function(StrengthSet s) now, {double margin = 0}) {
    final past = same.fold(0.0, (m, h) => math.max(m, before(h)));
    if (past <= 0) return null;
    final best = today.fold(past, (m, s) => math.max(m, now(s) ?? 0));
    return value > best + margin ? LiveRecord(kind, value, best) : null;
  }

  return switch (mode) {
    LogMode.weight => null,
    LogMode.bodyweight => (set.kg ?? 0) > 0
        ? higher(RecordKind.weight, set.kg!, (h) => h.maxKg, (s) => s.kg, margin: 0.5)
        // Con lastre se hacen menos: solo se comparan las sesiones hechas sin él.
        : (same.any((h) => h.maxKg > 0) ? null : higher(RecordKind.reps, set.reps ?? 0, (h) => h.maxReps, (s) => s.reps)),
    LogMode.assisted => () {
        final past = [for (final h in same) ?h.assistKg, for (final s in today) ?s.assistKg];
        final help = set.assistKg;
        if (help == null || past.isEmpty) return null;
        final best = past.reduce(math.min);
        return help < best - 0.5 ? LiveRecord(RecordKind.assist, help, best) : null;
      }(),
    LogMode.time => higher(RecordKind.time, set.seconds ?? 0, (h) => h.seconds, (s) => s.seconds),
    LogMode.distance => higher(RecordKind.distance, set.meters ?? 0, (h) => h.meters, (s) => s.meters),
    LogMode.plates => higher(RecordKind.plates, set.plates ?? 0, (h) => h.plates, (s) => s.plates),
  };
}

// ---------------------------------------------------------------------------
// La serie que sigue (R22.10)
// ---------------------------------------------------------------------------

enum AdviceKind {
  /// Faltaron dos repeticiones o más: conviene bajar.
  lower,

  /// Sobraron: conviene subir.
  raise,

  /// Se cambió el peso a mano: la que sigue parte de ahí.
  follow,
}

/// Peso que conviene probar en la serie que sigue y por qué.
class SetAdvice {
  const SetAdvice({required this.kind, required this.kg, required this.reps, this.goal, this.reserve});

  final AdviceKind kind;

  /// En kilos (los de una mancuerna).
  final double kg;

  /// Lo que se hizo en la serie anterior y lo que se buscaba (mínimo o tope del rango).
  final double reps;
  final double? goal;
  final int? reserve;
}

/// Ajuste del peso de la serie `index`, todavía sin hacer, según cómo salió la anterior.
///
/// - Con dos repeticiones o más bajo el mínimo, el peso que permite llegar a ese mínimo
///   con el mismo esfuerzo (la fórmula de Epley al revés), hacia abajo al disco más cercano.
/// - Con dos o más sobre el tope, o con cuatro o más en reserva, un salto más.
/// - Si cambió el peso a mano y las dos series iban con el mismo, sigue con el nuevo.
///
/// null si no hay nada que ajustar o si la persona ya escribió el peso.
SetAdvice? setAdvice(DraftExercise e, int index, List<StrengthSet?> previous, {double? progressKg, Exercise? exercise}) {
  if (e.mode != LogMode.weight && e.mode != LogMode.bodyweight) return null;
  bool effective(DraftSet s) => s.type != SetType.warmup && s.type != SetType.drop;
  final set = e.sets[index];
  if (set.done || !effective(set) || set.kg.trim().isNotEmpty) return null;
  final from = [for (var i = index - 1; i >= 0; i--) if (effective(e.sets[i])) i].firstOrNull;
  if (from == null || !e.sets[from].done) return null;
  final before = e.sets[from];
  final kg = e.readFirst(before.kg), reps = e.readSecond(before.reps);
  if (kg == null || kg <= 0 || reps == null || reps <= 0) return null;

  StrengthSet? last(int i) => i < previous.length ? previous[i] : null;
  final min = before.targetReps ?? last(from)?.reps;
  final max = before.targetRepsMax ?? min;
  final step = progressionStepIn(exercise, e.unit);
  final now = displayWeight(kg, e.unit);
  if (min != null && reps <= min - 2 && before.type != SetType.failure) {
    final fits = now * (1 + reps / 30) / (1 + min / 30);
    final grid = weightStep(e.unit, value: now);
    // Nunca más de un 15 % de una vez: si hace falta más, se verá en la que sigue.
    final lower = math.max((fits / grid).floorToDouble() * grid, roundToStep(now * 0.85, grid));
    if (lower > 0 && lower < now) return SetAdvice(kind: AdviceKind.lower, kg: toKg(lower, e.unit), reps: reps, goal: min);
  }
  final spare = before.reserve ?? 0;
  if ((max != null && reps >= max + 2) || (spare >= maxReserve && (min == null || reps >= min))) {
    return SetAdvice(kind: AdviceKind.raise, kg: toKg(now + step, e.unit), reps: reps, goal: max, reserve: before.reserve);
  }
  final hintHere = suggestion(set, last(index), progressKg: progressKg, mode: e.mode).kg;
  final hintBefore = suggestion(before, last(from), progressKg: progressKg, mode: e.mode).kg;
  final straight = hintHere == null || (hintBefore != null && (hintHere - hintBefore).abs() < 0.1);
  if (straight && (hintHere == null || (hintHere - kg).abs() > 0.1)) return SetAdvice(kind: AdviceKind.follow, kg: kg, reps: reps);
  return null;
}

/// Última serie efectiva del ejercicio, donde se pregunta la reserva (R22.8). Solo cuando ya
/// están todas hechas y no terminó en el fallo (ahí no queda ninguna).
int? reserveQuestionAt(DraftExercise e) {
  if (!e.mode.countsReps || e.sets.isEmpty || e.sets.any((s) => !s.done && s.type != SetType.drop)) return null;
  final i = e.sets.lastIndexWhere((s) => s.type != SetType.warmup && s.type != SetType.drop);
  return i < 0 || !e.sets[i].done || e.sets[i].type == SetType.failure || e.sets[i].reserve != null ? null : i;
}

/// Marca lo que quedó sin marcar, completando lo vacío con la sugerencia de cada serie
/// (R22.11). Las que no tienen con qué completarse quedan sin hacer.
ActiveWorkout markPendingSets(ActiveWorkout w, List<Workout> history, {required int now, Exercise? Function(String id)? exerciseOf}) => w.copyWith(exercises: [
      for (final (i, e) in w.exercises.indexed)
        () {
          final prev = previousFor(e, history, w.startedAt, earlier: earlierSetsOf(w, i));
          final progress = progressionKg(e, prev, step: progressionStepIn(exerciseOf?.call(e.exerciseId), e.unit));
          return e.withSets([for (final (j, s) in e.sets.indexed) s.done ? s : toggleDone(s, prev[j], progressKg: progress, now: now, exercise: e) ?? s]);
        }(),
    ]);

// ---------------------------------------------------------------------------
// Cambiar y ordenar ejercicios
// ---------------------------------------------------------------------------

/// Reemplaza un ejercicio sin perder su lugar (R22.4). Las series ya hechas se quedan con el
/// original; el nuevo recibe las que faltaban, sin los pesos (son de otro ejercicio).
List<DraftExercise> replaceExercise(List<DraftExercise> list, int index, DraftExercise Function(List<DraftSet> pending) replacement) {
  final old = list[index];
  final done = [for (final s in old.sets) if (s.done) s];
  final pending = [for (final s in old.sets) if (!s.done && s.type != SetType.drop) s.cleared()];
  final next = replacement(pending.isEmpty ? [DraftSet(key: newKey())] : pending).withGroup(old.group);
  return [
    for (var i = 0; i < list.length; i++)
      if (i != index) list[i] else ...[if (done.isNotEmpty) old.withSets(done), next],
  ];
}

/// Mueve un ejercicio de lugar. Una superserie se mantiene junta: si el que se mueve queda
/// lejos de su grupo, sale de él.
List<DraftExercise> moveExercise(List<DraftExercise> list, int from, int to) {
  if (from == to || from < 0 || from >= list.length) return list;
  final out = [...list];
  final item = out.removeAt(from);
  out.insert(to.clamp(0, out.length), item);
  return tidyGroups(out);
}

/// Deja sueltos los ejercicios que ya no están junto a otro de su superserie.
List<DraftExercise> tidyGroups(List<DraftExercise> list) => [
      for (var i = 0; i < list.length; i++)
        if (list[i].group == null || (i > 0 && list[i - 1].group == list[i].group) || (i + 1 < list.length && list[i + 1].group == list[i].group))
          list[i]
        else
          list[i].withGroup(null),
    ];
