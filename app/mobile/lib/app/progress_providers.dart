/// Progreso en conjunto: resúmenes por período, tendencias por semana y relaciones (R27).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/awards/medals.dart' show Medal;
import '../core/common/date.dart';
import '../core/progress/period.dart';
import '../core/progress/relations.dart';
import '../core/progress/summary.dart';
import '../core/strength/calendar.dart' show weekStart;
import 'awards_providers.dart';
import 'body_providers.dart';
import 'cardio_providers.dart';
import 'providers.dart';

/// Todo lo registrado; null mientras carga.
final progressDataProvider = Provider<ProgressData?>((ref) {
  final data = ref.watch(strengthDataProvider).value;
  final cardio = ref.watch(cardioActivitiesProvider).value;
  final days = ref.watch(loggedDaysProvider).value;
  if (data == null || cardio == null || days == null || !ref.watch(weightsProvider).hasValue) return null;
  return ProgressData(
    workouts: data.workouts,
    cardio: cardio,
    days: days,
    weights: ref.watch(weightTrendProvider),
    medals: [for (final m in ref.watch(medalsProvider).value ?? const <Medal>[]) if (m.earned) m],
    exercise: data.exercise,
  );
});

final periodStatsProvider = Provider.family<PeriodStats?, Period>((ref, period) {
  final data = ref.watch(progressDataProvider);
  return data == null ? null : PeriodStats.of(period, data);
});

final periodRecordsProvider = Provider.autoDispose.family<List<PeriodRecord>, Period>((ref, period) {
  final data = ref.watch(progressDataProvider);
  return data == null ? const [] : periodRecords(period, data);
});

/// Las últimas cuatro semanas, con hoy, y las cuatro anteriores.
final recentPeriodsProvider = Provider<(Period, Period)>((ref) {
  final today = ref.watch(todayProvider);
  return (Period(PeriodKind.month, addDays(today, -27), today), Period(PeriodKind.month, addDays(today, -55), addDays(today, -28)));
});

/// Las últimas ocho semanas, de la más antigua a la actual.
final weekStatsProvider = Provider<List<(Period, PeriodStats)>>((ref) {
  final data = ref.watch(progressDataProvider);
  if (data == null) return const [];
  final monday = weekStart(ref.watch(todayProvider));
  return [
    for (var i = 7; i >= 0; i--)
      if (Period.of(PeriodKind.week, addDays(monday, -7 * i)) case final p) (p, PeriodStats.of(p, data)),
  ];
});

final weekPointsProvider = Provider<List<WeekPoint>>((ref) {
  final data = ref.watch(progressDataProvider);
  return data == null ? const [] : weekPoints(data, ref.watch(todayProvider));
});

/// Los resúmenes que ya se abrieron. Viven en el teléfono.
class SeenRecaps extends Notifier<Set<String>> {
  @override
  Set<String> build() => ref.read(localStoreProvider).seenRecaps;

  void add(Period period) {
    if (!period.closed(ref.read(todayProvider)) || state.contains(recapId(period))) return;
    // Bastan los recientes: solo se avisa de lo que acaba de cerrar.
    state = {...state.skip(state.length > 30 ? state.length - 30 : 0), recapId(period)};
    ref.read(localStoreProvider).setSeenRecaps(state);
  }
}

final seenRecapsProvider = NotifierProvider<SeenRecaps, Set<String>>(SeenRecaps.new);

String recapId(Period p) => '${p.kind.name}-${p.from}';

String recapPath(Period p) => '/progreso/resumen/${p.kind.name}/${p.from}';

/// Días en que se avisa de un período que cerró. El más largo manda: a comienzos de enero, el año.
const _notice = {PeriodKind.year: 20, PeriodKind.month: 5, PeriodKind.week: 3};

/// El período que acaba de cerrar y tiene algo que contar, sin abrir todavía (CU-43). Quien ya
/// abrió el del año no recibe aviso de la semana ni del mes que terminaron con él.
final recapReadyProvider = Provider<Period?>((ref) {
  if (ref.watch(captureProvider) != null) return null;
  final data = ref.watch(progressDataProvider);
  final today = ref.watch(todayProvider);
  if (data == null) return null;
  final seen = ref.watch(seenRecapsProvider);
  String? opened;
  for (final MapEntry(key: kind, value: days) in _notice.entries) {
    final closed = Period.of(kind, today).previous;
    if (daysBetween(closed.to, today) > days) continue;
    if (seen.contains(recapId(closed))) {
      opened ??= closed.to;
    } else if ((opened == null || closed.to.compareTo(opened) > 0) && PeriodStats.of(closed, data).trained) {
      return closed;
    }
  }
  return null;
});

/// Día en que se podrá ver el resumen de cada período que cierra dentro de una semana, y el de
/// hoy si no se ha abierto. Solo los que ya tienen algo que contar.
final comingRecapsProvider = Provider<Map<String, Period>>((ref) {
  final data = ref.watch(progressDataProvider);
  if (data == null) return const {};
  final today = ref.watch(todayProvider);
  final seen = ref.watch(seenRecapsProvider);
  final out = <String, Period>{};
  for (var i = 0; i < 7; i++) {
    final date = addDays(today, i);
    for (final kind in _notice.keys) {
      final closed = Period.of(kind, date).previous;
      if (closed.to != addDays(date, -1) || seen.contains(recapId(closed)) || !PeriodStats.of(closed, data).trained) continue;
      // Si cierran varios el mismo día, avisa el más largo.
      out[date] = closed;
      break;
    }
  }
  return out;
});
