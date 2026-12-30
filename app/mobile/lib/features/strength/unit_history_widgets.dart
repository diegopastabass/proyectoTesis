/// Revisión del historial: ejercicios guardados que parecen anotados en la otra
/// unidad (ver core/strength/unit_history.dart) y el cambio manual de la unidad
/// de un ejercicio ya guardado.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../core/common/units.dart';
import '../../core/strength/models.dart';
import '../../core/strength/unit_history.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'set_options.dart';

String _dateLabel(String date) => '${shortDate(date)} ${date.substring(0, 4)}';

/// Aviso donde se ven las curvas: hay registros que las arruinan. Filtra por
/// ejercicio o por sesión si se indica; no muestra nada si no hay.
class UnitIssuesBanner extends ConsumerWidget {
  const UnitIssuesBanner({super.key, this.exerciseId, this.workoutId});

  final String? exerciseId;
  final String? workoutId;

  bool _matches(HistoricUnitIssue i) => (exerciseId == null || i.exerciseId == exerciseId) && (workoutId == null || i.workoutId == workoutId);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final issues = ref.watch(unitIssuesProvider).where(_matches).toList();
    if (issues.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    final n = issues.length;
    final example = issues.first;
    return AppCard(
      borderColor: c.warning,
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.straighten, size: 20, color: c.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              n == 1 ? l10n.strength.unitIssue : l10n.strength.unitIssues(n),
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong),
            ),
          ),
        ]),
        const SizedBox(height: 6),
        Text(
          l10n.strength.unitIssueExample(example.name, _dateLabel(example.date), formatWeight(example.recordedKg, example.recorded), formatWeight(example.referenceKg, example.likely)),
          style: TextStyle(fontSize: 12, color: c.muted, height: 1.35),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => showUnitIssuesSheet(context, filter: _matches),
            icon: const Icon(Icons.fact_check_outlined, size: 18),
            label: Text(l10n.strength.review),
          ),
        ),
      ]),
    );
  }
}

/// Hoja con cada registro sospechoso: corregirlo o darlo por bueno.
Future<void> showUnitIssuesSheet(BuildContext context, {bool Function(HistoricUnitIssue)? filter}) =>
    showSheet<void>(context, title: l10n.strength.reviewUnits, builder: (_) => _UnitIssuesList(filter: filter ?? (_) => true));

class _UnitIssuesList extends ConsumerStatefulWidget {
  const _UnitIssuesList({required this.filter});

  final bool Function(HistoricUnitIssue) filter;

  @override
  ConsumerState<_UnitIssuesList> createState() => _UnitIssuesListState();
}

class _UnitIssuesListState extends ConsumerState<_UnitIssuesList> {
  /// Registros que se están guardando (sus botones quedan apagados).
  final _busy = <String>{};

  Future<void> _fix(List<HistoricUnitIssue> issues) async {
    setState(() => _busy.addAll(issues.map((i) => i.id)));
    final ok = await runGuarded(context, () => ref.read(strengthActionsProvider).fixUnits(issues),
        success: issues.length == 1 ? l10n.strength.recordFixed : l10n.strength.recordsFixed(issues.length));
    if (!mounted) return;
    setState(() => _busy.removeAll(issues.map((i) => i.id)));
    if (ok) HapticFeedback.lightImpact();
  }

  void _keep(HistoricUnitIssue issue) => ref.read(reviewedUnitIssuesProvider.notifier).add([issue.id]);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final issues = ref.watch(unitIssuesProvider).where(widget.filter).toList();
    if (issues.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.check_circle_outline, size: 40, color: c.success),
          const SizedBox(height: 8),
          Text(l10n.strength.allReviewed, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.fg)),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => Navigator.pop(context), child: Text(l10n.common.done)),
        ]),
      );
    }
    return ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
      Text(
        l10n.strength.reviewHint,
        style: TextStyle(fontSize: 13, color: c.muted, height: 1.35),
      ),
      const SizedBox(height: 12),
      if (issues.length > 1) ...[
        FilledButton.icon(
          onPressed: _busy.isNotEmpty ? null : () => _fix(issues),
          icon: const Icon(Icons.done_all),
          label: Text(l10n.strength.fixAll(issues.length)),
        ),
        const SizedBox(height: 12),
      ],
      for (final i in issues)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(i.name, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
              Text(capitalize(longDate(i.date)), style: TextStyle(fontSize: 12, color: c.faint)),
              const SizedBox(height: 6),
              Text(
                l10n.strength.unitIssueDetail(plainNumber(round1(i.typical)), i.recorded.symbol, formatWeight(i.recordedKg), formatWeight(i.referenceKg, i.likely), formatWeight(i.referenceKg), i.likely.plural, plainNumber(round1(i.typical)), i.likely.symbol, formatWeight(i.correctedKg)),
                style: TextStyle(fontSize: 12, color: c.muted, height: 1.35),
              ),
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(onPressed: _busy.contains(i.id) ? null : () => _keep(i), child: Text(l10n.strength.itsFine)),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: _busy.contains(i.id) ? null : () => _fix([i]),
                  child: Text(l10n.strength.wasIn(i.likely.plural)),
                ),
              ]),
            ]),
          ),
        ),
    ]);
  }
}

/// Cambia a mano la unidad con que se anotó un ejercicio de una sesión guardada.
/// Los números se mantienen: "100 kg" pasa a "100 lb" (45,4 kg).
Future<void> askSavedExerciseUnit(BuildContext context, WidgetRef ref, Workout w, int index) async {
  final e = w.exercises[index];
  final to = e.unit.other;
  final typed = typicalEntered(e);
  final c = context.colors;
  final change = await compactSheet<bool>(context, title: l10n.strength.loggedIn(to.plural), children: (sheet) => [
    Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Text(
        '${l10n.strength.wrongUnitHint(to.plural, e.unit.plural)}'
        '${typed == null ? '' : l10n.strength.becomes('${plainNumber(round1(typed))} ${e.unit.symbol}', '${plainNumber(round1(typed))} ${to.symbol}', formatWeight(toKg(typed, to)))}. '
        '${l10n.strength.curvesRecalculated}',
        style: TextStyle(fontSize: 13, color: c.muted, height: 1.35),
      ),
    ),
    Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: FilledButton(onPressed: () => Navigator.pop(sheet, true), child: Text(l10n.strength.yesItWas(to.plural))),
    ),
    TextButton(onPressed: () => Navigator.pop(sheet, false), child: Text(l10n.common.cancel)),
  ]);
  if (change != true || !context.mounted) return;
  await runGuarded(context, () => ref.read(strengthActionsProvider).setExerciseUnit(w, index, to), success: l10n.strength.unitFixed);
}
