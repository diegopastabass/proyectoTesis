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
              n == 1 ? 'Un registro parece anotado en la otra unidad' : '$n registros parecen anotados en la otra unidad',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong),
            ),
          ),
        ]),
        const SizedBox(height: 6),
        Text(
          'Por ejemplo, ${example.name} el ${_dateLabel(example.date)}: ${formatWeight(example.recordedKg, example.recorded)} '
          'cuando las sesiones cercanas rondan ${formatWeight(example.referenceKg, example.likely)}. '
          'Mientras no se corrijan, el progreso muestra subidas y caídas que no existieron.',
          style: TextStyle(fontSize: 12, color: c.muted, height: 1.35),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => showUnitIssuesSheet(context, filter: _matches),
            icon: const Icon(Icons.fact_check_outlined, size: 18),
            label: const Text('Revisar'),
          ),
        ),
      ]),
    );
  }
}

/// Hoja con cada registro sospechoso: corregirlo o darlo por bueno.
Future<void> showUnitIssuesSheet(BuildContext context, {bool Function(HistoricUnitIssue)? filter}) =>
    showSheet<void>(context, title: 'Revisar unidades', builder: (_) => _UnitIssuesList(filter: filter ?? (_) => true));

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
        success: issues.length == 1 ? 'Registro corregido' : '${issues.length} registros corregidos');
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
          Text('Todo revisado. Tu progreso ya compara pesos en la misma unidad.', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.fg)),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Listo')),
        ]),
      );
    }
    return ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
      Text(
        'Al leerlos en la otra unidad calzan con las sesiones cercanas: lo más probable es que hayas anotado el número '
        'de la máquina con la unidad equivocada. Al corregir, los números anotados se mantienen y cambia la unidad.',
        style: TextStyle(fontSize: 13, color: c.muted, height: 1.35),
      ),
      const SizedBox(height: 12),
      if (issues.length > 1) ...[
        FilledButton.icon(
          onPressed: _busy.isNotEmpty ? null : () => _fix(issues),
          icon: const Icon(Icons.done_all),
          label: Text('Corregir los ${issues.length}'),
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
                'Anotaste ${plainEs(round1(i.typical))} ${i.recorded.symbol} (${formatWeight(i.recordedKg)}). '
                'Las sesiones cercanas rondan ${formatWeight(i.referenceKg, i.likely)} (${formatWeight(i.referenceKg)}). '
                'Si la máquina estaba en ${i.likely.plural}: ${plainEs(round1(i.typical))} ${i.likely.symbol} = ${formatWeight(i.correctedKg)}.',
                style: TextStyle(fontSize: 12, color: c.muted, height: 1.35),
              ),
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(onPressed: _busy.contains(i.id) ? null : () => _keep(i), child: const Text('Está bien')),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: _busy.contains(i.id) ? null : () => _fix([i]),
                  child: Text('Era en ${i.likely.plural}'),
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
  final change = await compactSheet<bool>(context, title: '¿Se anotó en ${to.plural}?', children: (sheet) => [
    Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Text(
        'Úsalo si la máquina estaba en ${to.plural} y quedó anotado en ${e.unit.plural}. Los números se mantienen y cambia la unidad'
        '${typed == null ? '' : ': ${plainEs(round1(typed))} ${e.unit.symbol} pasa a ${plainEs(round1(typed))} ${to.symbol} (${formatWeight(toKg(typed, to))})'}. '
        'Las curvas de progreso se recalculan.',
        style: TextStyle(fontSize: 13, color: c.muted, height: 1.35),
      ),
    ),
    Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: FilledButton(onPressed: () => Navigator.pop(sheet, true), child: Text('Sí, estaba en ${to.plural}')),
    ),
    TextButton(onPressed: () => Navigator.pop(sheet, false), child: const Text('Cancelar')),
  ]);
  if (change != true || !context.mounted) return;
  await runGuarded(context, () => ref.read(strengthActionsProvider).setExerciseUnit(w, index, to), success: 'Unidad corregida');
}
