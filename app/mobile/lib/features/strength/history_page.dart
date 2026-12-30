import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/common/units.dart';
import '../../core/strength/export_csv.dart';
import '../../core/strength/models.dart';
import '../../core/strength/stats.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';

/// Comparte el historial como CSV (una fila por serie) para abrirlo en una planilla.
Future<void> exportWorkoutsCsv(BuildContext context, List<Workout> workouts) async {
  if (kIsWeb) {
    showToast(context, 'Exportar funciona en el iPhone.');
    return;
  }
  // El iPad necesita saber desde dónde abrir el menú para compartir.
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  await runGuarded(context, () async {
    final file = File('${(await getTemporaryDirectory()).path}/entrenamientos-${todayKey()}.csv');
    await file.writeAsString(workoutsCsv(workouts), flush: true);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'text/csv')], sharePositionOrigin: origin));
  });
}

class HistoryPage extends ConsumerWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncView(ref.watch(workoutsProvider), builder: (workouts) {
      final months = <String, List<Workout>>{};
      for (final w in workouts) {
        (months[w.date.substring(0, 7)] ??= []).add(w);
      }
      final unit = ref.watch(weightUnitProvider);
      final rows = <Widget>[
        for (final MapEntry(key: month, value: list) in months.entries) ...[
          _MonthTitle(month, list.length),
          for (final (i, w) in list.indexed) _WorkoutRow(w, unit: unit, first: i == 0, last: i == list.length - 1),
        ],
      ];
      return PageBody(rowCount: rows.length, rowBuilder: (_, i) => rows[i], children: [
        SectionTitle(
          'Historial',
          trailing: workouts.isEmpty
              ? null
              : TextButton.icon(onPressed: () => exportWorkoutsCsv(context, workouts), icon: const Icon(Icons.ios_share, size: 18), label: const Text('Exportar')),
        ),
        if (workouts.isEmpty)
          const AppCard(
            child: EmptyState(
              icon: Icons.history,
              title: 'Aún no terminas ningún entrenamiento',
              message: 'Cuando termines uno, aparecerá aquí con su volumen total y tus avances.',
            ),
          ),
      ]);
    });
  }
}

/// Título de un mes en el historial.
class _MonthTitle extends StatelessWidget {
  const _MonthTitle(this.month, this.count);

  /// YYYY-MM.
  final String month;
  final int count;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, top: 16, bottom: 6),
        child: Text(
          '${capitalize(monthYear('$month-01'))} · $count ${count == 1 ? 'entrenamiento' : 'entrenamientos'}',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: context.colors.muted),
        ),
      );
}

class _WorkoutRow extends StatelessWidget {
  const _WorkoutRow(this.workout, {required this.unit, required this.first, required this.last});

  final Workout workout;
  final WeightUnit unit;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final w = workout;
    final t = workoutTotals(w);
    return CardRow(
      first: first,
      last: last,
      onTap: () => context.push('/fuerza/historial/${w.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(children: [
          SizedBox(width: 52, child: Text(weekdayDay(w.date), style: TextStyle(fontSize: 12, color: c.muted))),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(w.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: c.fg)),
              Text('${t.exercises} ejercicios · ${t.sets} series · ${formatDuration(t.durationMin)}', style: TextStyle(fontSize: 12, color: c.faint)),
            ]),
          ),
          const SizedBox(width: 8),
          Text(formatVolume(t.volume, unit), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong, fontFeatures: tabular)),
          Icon(Icons.chevron_right, color: c.faint),
        ]),
      ),
    );
  }
}
