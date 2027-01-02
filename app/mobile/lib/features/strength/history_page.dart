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
import '../../core/strength/catalog.dart';
import '../../core/strength/export_csv.dart';
import '../../core/strength/history.dart';
import '../../core/strength/models.dart';
import '../../core/strength/stats.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';

/// Comparte el historial como CSV (una fila por serie) para abrirlo en una planilla.
Future<void> exportWorkoutsCsv(BuildContext context, List<Workout> workouts) async {
  if (kIsWeb) {
    showToast(context, l10n.strength.exportOnIphone);
    return;
  }
  // El iPad necesita saber desde dónde abrir el menú para compartir.
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  await runGuarded(context, () async {
    final file = File('${(await getTemporaryDirectory()).path}/${l10n.strength.csvFile}-${todayKey()}.csv');
    await file.writeAsString(workoutsCsv(workouts), flush: true);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'text/csv')], sharePositionOrigin: origin));
  });
}

class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({super.key});

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  final _text = TextEditingController();
  HistoryQuery _query = const HistoryQuery();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _clear() => setState(() {
        _text.clear();
        _query = const HistoryQuery();
      });

  @override
  Widget build(BuildContext context) {
    final t = l10n.gym;
    return AsyncView(ref.watch(strengthDataProvider), builder: (data) {
      final all = data.workouts;
      final found = searchWorkouts(all, _query, data.exercise);
      final months = <String, List<Workout>>{};
      for (final w in found) {
        (months[w.date.substring(0, 7)] ??= []).add(w);
      }
      final unit = ref.watch(weightUnitProvider);
      final rows = <Widget>[
        for (final MapEntry(key: month, value: list) in months.entries) ...[
          _MonthTitle(month, list.length),
          for (final (i, w) in list.indexed) _WorkoutRow(w, unit: unit, first: i == 0, last: i == list.length - 1),
        ],
      ];
      final used = {for (final w in all) ?w.routineId};
      final routines = [for (final r in data.routines) if (used.contains(r.id)) r];
      return PageBody(gap: 10, rowCount: rows.length, rowBuilder: (_, i) => rows[i], children: [
        SectionTitle(
          l10n.nav.history,
          trailing: PopupMenuButton<VoidCallback>(
            tooltip: t.historyOptions,
            icon: Icon(Icons.more_vert, color: context.colors.muted),
            onSelected: (run) => run(),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: () => context.push('/fuerza/importar'),
                child: ListTile(leading: const Icon(Icons.download), title: Text(t.importHistory), contentPadding: EdgeInsets.zero),
              ),
              if (all.isNotEmpty)
                PopupMenuItem(
                  value: () => exportWorkoutsCsv(context, all),
                  child: ListTile(leading: const Icon(Icons.ios_share), title: Text(t.exportHistory), contentPadding: EdgeInsets.zero),
                ),
            ],
          ),
        ),
        if (all.isEmpty) ...[
          AppCard(
            child: EmptyState(
              icon: Icons.history,
              title: l10n.strength.noWorkoutsYet,
              message: l10n.strength.noWorkoutsHint,
            ),
          ),
          OutlinedButton.icon(onPressed: () => context.push('/fuerza/importar'), icon: const Icon(Icons.download), label: Text(t.importHistory)),
        ] else ...[
          TextField(
            controller: _text,
            onChanged: (v) => setState(() => _query = _query.copyWith(text: v)),
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: t.searchHistory),
          ),
          Wrap(spacing: 8, runSpacing: 4, children: [
            FilterMenu<String>(
              label: t.anyPart,
              value: _query.part,
              options: [for (final g in muscleGroups) (g.id, g.label)],
              onSelected: (v) => setState(() => _query = _query.copyWith(part: () => v)),
            ),
            if (routines.isNotEmpty)
              FilterMenu<String>(
                label: t.anyRoutine,
                value: _query.routineId,
                options: [for (final r in routines) (r.id, r.name)],
                onSelected: (v) => setState(() => _query = _query.copyWith(routineId: () => v)),
              ),
            FilterMenu<String>(
              label: t.anyDate,
              value: _query.month,
              options: [for (final m in {for (final w in all) w.date.substring(0, 7)}) (m, capitalize(monthYear('$m-01')))],
              onSelected: (v) => setState(() => _query = _query.copyWith(month: () => v)),
            ),
          ]),
          if (!_query.isEmpty)
            SideBySide(
              Text(found.isEmpty ? t.nothingFound : t.found(found.length), style: TextStyle(fontSize: 13, color: context.colors.muted)),
              TextButton(onPressed: _clear, child: Text(t.clearFilters)),
            ),
        ],
      ]);
    });
  }
}

/// Un filtro con menú: muestra lo elegido y permite volver a «cualquiera».
class FilterMenu<T extends Object> extends StatelessWidget {
  const FilterMenu({super.key, required this.label, required this.value, required this.options, required this.onSelected});

  /// Lo que dice sin nada elegido.
  final String label;
  final T? value;
  final List<(T, String)> options;
  final ValueChanged<T?> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final on = value != null;
    final text = options.where((o) => o.$1 == value).firstOrNull?.$2 ?? label;
    // Un menú no puede devolver null (es cerrar sin elegir): se elige por posición, 0 = todos.
    return Semantics(container: true, button: true, child: PopupMenuButton<int>(
      tooltip: text,
      onSelected: (i) => onSelected(i == 0 ? null : options[i - 1].$1),
      itemBuilder: (_) => [
        for (final (i, name) in [label, ...options.map((o) => o.$2)].indexed)
          PopupMenuItem(
            value: i,
            child: Row(children: [
              Expanded(child: Text(name)),
              if (i == 0 ? !on : options[i - 1].$1 == value) Icon(Icons.check, size: 18, color: c.primary),
            ]),
          ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Center(
          widthFactor: 1,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 7, 8, 7),
            decoration: ShapeDecoration(color: on ? c.primary : c.surface2.withValues(alpha: 0.7), shape: const StadiumBorder()),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: on ? c.onPrimary : c.fg))),
              const SizedBox(width: 2),
              Icon(Icons.expand_more, size: 18, color: on ? c.onPrimary : c.muted),
            ]),
          ),
        ),
      ),
    ));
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
          l10n.strength.monthWorkouts(capitalize(monthYear('$month-01')), count),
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
              ShortText(w.name, style: TextStyle(fontSize: 14, color: c.fg)),
              Text(l10n.strength.workoutSummary(t.exercises, t.sets, formatDuration(t.durationMin)), style: TextStyle(fontSize: 12, color: c.faint)),
              if (w.note.isNotEmpty) ShortText(w.note, lines: 1, largeLines: 3, style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: c.muted)),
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
