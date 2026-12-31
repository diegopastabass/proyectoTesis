/// Libro de marcas (R21.2): lo mejor de cada ejercicio y de cada disciplina, con filtro.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/cardio_providers.dart';
import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/strength_providers.dart';
import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../core/cardio/efforts.dart';
import '../../core/common/normalize.dart';
import '../../core/common/numbers.dart';
import '../../core/strength/catalog.dart';
import '../../core/strength/log_mode.dart';
import '../../core/strength/models.dart';
import '../../core/strength/records.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import '../cardio/cardio_widgets.dart';
import '../strength/exercise_widgets.dart';
import '../share/share_page.dart';

/// Filtro que muestra solo el cardio (los demás son partes del cuerpo).
const _cardio = 'cardio';

class RecordsPage extends ConsumerStatefulWidget {
  const RecordsPage({super.key});

  @override
  ConsumerState<RecordsPage> createState() => _RecordsPageState();
}

class _RecordsPageState extends ConsumerState<RecordsPage> {
  final _query = TextEditingController();

  /// null = todo.
  String? _filter;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n.awards;
    final data = ref.watch(strengthDataProvider);
    final cardio = ref.watch(cardioActivitiesProvider);
    return AsyncView(combineAsync([data, cardio], () => (data.requireValue, cardio.requireValue)), builder: (value) {
      final (data, activities) = value;
      final q = normalize(_query.text);
      final all = strengthRecords(data.workouts);
      final routes = cardioRecords(activities);
      final muscles = muscleGroups.where((g) => g.id == _filter).firstOrNull?.muscles;
      final strength = _filter == _cardio
          ? const <ExerciseRecords>[]
          : [
              for (final r in all)
                if ((muscles == null || (data.exercise(r.exerciseId)?.primary.any(muscles.contains) ?? false)) && (q.isEmpty || normalize(data.nameOf(r.exerciseId, r.name)).contains(q))) r,
            ];
      final showCardio = q.isEmpty && (_filter == null || _filter == _cardio);
      final empty = all.isEmpty && routes.isEmpty;

      return PageBody(
        rowCount: strength.length,
        rowBuilder: (context, i) => CardRow(
          first: i == 0,
          last: i == strength.length - 1,
          onTap: () => context.openDetail('/fuerza/ejercicios/${Uri.encodeComponent(strength[i].exerciseId)}'),
          child: _ExerciseRow(record: strength[i], exercise: data.exercise(strength[i].exerciseId), name: data.nameOf(strength[i].exerciseId, strength[i].name)),
        ),
        children: [
          PageHeader(title: t.records, onBack: () => context.canPop() ? context.pop() : context.go('/progreso/logros')),
          if (empty)
            AppCard(child: EmptyState(icon: Icons.emoji_events_outlined, title: t.noRecords, message: t.noRecordsText))
          else ...[
            TextField(
              controller: _query,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: t.searchExercise,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.text.isEmpty ? null : IconButton(tooltip: l10n.awards.clearSearch, onPressed: () => setState(_query.clear), icon: const Icon(Icons.close)),
              ),
            ),
            ChoicePills<String?>(
              scrollable: true,
              options: [null, if (routes.isNotEmpty) _cardio, for (final g in muscleGroups) g.id],
              selected: _filter,
              onSelected: (f) => setState(() => _filter = f),
              label: (f) => f == null ? t.allRecords : (f == _cardio ? l10n.nav.cardio : muscleGroups.firstWhere((g) => g.id == f).label),
            ),
            if (showCardio)
              for (final r in routes) _CardioCard(records: r),
            if (strength.isEmpty && !showCardio) AppCard(child: EmptyState(icon: Icons.search_off, title: t.noMatches)),
            const SizedBox(height: 0),
          ],
        ],
      );
    });
  }
}

class _ExerciseRow extends ConsumerWidget {
  const _ExerciseRow({required this.record, required this.exercise, required this.name});

  final ExerciseRecords record;
  final Exercise? exercise;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final r = record;
    final factor = ref.watch(loadFactorProvider(r.exerciseId));
    // La marca que manda depende de cómo se anota: kilos, segundos, metros, placa o ayuda.
    final (best, value) = switch (r.mode) {
      LogMode.time when r.time != null => (r.time, secondsText(r.time!.value)),
      LogMode.distance when r.distance != null => (r.distance, '${plainNumber(r.distance!.value)} m'),
      LogMode.plates when r.plates != null => (r.plates, l10n.gym.plateN(plainNumber(r.plates!.value))),
      LogMode.assisted when r.assist != null => (r.assist, formatStrengthSet(StrengthSet(assistKg: r.assist!.value, reps: r.assist!.reps), unit: r.unit)),
      _ => (
          r.weight ?? r.reps,
          r.weight != null
              ? formatStrengthSet(StrengthSet(kg: r.weight!.kg, reps: r.weight!.reps), unit: r.unit, mode: r.mode, factor: factor)
              : (r.reps == null ? '–' : l10n.awards.reps(r.reps!.value.round())),
        ),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      child: Row(children: [
        ExerciseThumb(exercise, size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: SideBySide(
            gap: 8,
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: c.fgStrong)),
              Text(
                [if (r.oneRepMax != null) l10n.muscles.e1rm(formatWeight(round1(r.oneRepMax!.value) * factor, r.unit)), if (best != null) relativeDay(best.date)].join(' · '),
                style: TextStyle(fontSize: 12.5, height: 1.3, color: c.muted),
              ),
            ]),
            Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.fgStrong, fontFeatures: tabular)),
          ),
        ),
        const SizedBox(width: 2),
        Icon(Icons.chevron_right, size: 20, color: c.faint),
      ]),
    );
  }
}

class _CardioCard extends ConsumerWidget {
  const _CardioCard({required this.records});

  final CardioRecords records;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.awards;
    final r = records;
    final pace = r.discipline == Discipline.running;
    final activities = ref.watch(cardioActivitiesProvider).value ?? const <CardioActivity>[];
    final rows = [
      // Mejores tiempos en las distancias de siempre (R26.8), aunque la salida fuera más larga.
      for (final m in effortRecords(r.discipline, activities))
        (l10n.route.effort(m.meters), formatClockDuration(m.seconds.toDouble()), RecordMark(value: m.seconds.toDouble(), date: m.date, sourceId: m.activityId), '${r.discipline.name}-${m.meters}'),
      if (r.distance case final m?) (t.longestDistance, formatKm(m.value), m, null),
      if (r.duration case final m?) (t.longestTime, formatDuration((m.value / 60).round()), m, null),
      if (r.climb case final m? when m.value >= 1) (t.mostClimb, '${formatNumber(m.value, maxFractionDigits: 0)} m', m, null),
      if (r.speed case final m?)
        (
          t.bestSpeed(pace: pace, from: r.discipline == Discipline.cycling ? '10' : '3'),
          pace ? formatPace(1000 / m.value) : formatSpeed(m.value),
          m,
          null,
        ),
    ];
    return CardList(
      header: CardHeader(r.discipline.label, icon: disciplineIcon(r.discipline), trailing: Text(t.activities(r.activities), style: TextStyle(fontSize: 13, color: c.muted))),
      children: [
        for (final (label, value, mark, share) in rows)
          TapArea(
            onTap: () => context.openDetail('/cardio/historial/${mark.sourceId}'),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: EdgeInsets.fromLTRB(14, share == null ? 8 : 2, share == null ? 10 : 0, share == null ? 8 : 2),
                child: Row(children: [
                  Expanded(
                    child: SideBySide(
                      gap: 8,
                      Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(label, style: TextStyle(fontSize: 14.5, color: c.fg)),
                        Text(shortDate(mark.date), style: TextStyle(fontSize: 12.5, color: c.muted)),
                      ]),
                      Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.fgStrong, fontFeatures: tabular)),
                    ),
                  ),
                  if (share == null) Icon(Icons.chevron_right, size: 20, color: c.faint) else ShareButton(ShareKind.marca, share, quiet: true),
                ]),
              ),
            ),
          ),
      ],
    );
  }
}
