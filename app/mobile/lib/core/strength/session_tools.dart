/// Ayudas al entrenar (lógica pura): superseries, series de calentamiento
/// automáticas y récords en el momento de marcar la serie.
library;

import 'dart:math' as math;

import '../common/numbers.dart';
import '../common/units.dart';
import 'models.dart';
import 'session.dart';
import 'stats.dart';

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
    for (final w in warm) DraftSet(key: newKey(), type: SetType.warmup, kg: plainNumber(w.weight), reps: '${w.reps}'),
    ...keep,
  ]);
}

/// Peso de trabajo del ejercicio en su unidad: el de la primera serie efectiva
/// escrita o, si no hay, la sugerencia de esa serie (en kg, ver [suggestion]).
double? workWeight(DraftExercise e, List<StrengthSet?> previous, {double? progressKg}) {
  for (var i = 0; i < e.sets.length; i++) {
    final s = e.sets[i];
    if (s.type == SetType.warmup || s.type == SetType.drop) continue;
    final typed = parseAmount(s.kg);
    if (typed != null && typed > 0) return typed;
    final hint = suggestion(s, i < previous.length ? previous[i] : null, progressKg: progressKg).kg;
    if (hint != null && hint > 0) return displayWeight(hint, e.unit);
  }
  return null;
}

// ---------------------------------------------------------------------------
// Récords en vivo
// ---------------------------------------------------------------------------

enum RecordKind { weight, oneRepMax }

class LiveRecord {
  const LiveRecord(this.kind, this.kg, this.previousKg);

  final RecordKind kind;

  /// Nuevo mejor valor y el anterior, en kg (peso de la serie o 1RM estimado).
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
