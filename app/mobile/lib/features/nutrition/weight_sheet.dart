/// Anotar el peso de hoy desde cualquier parte: «Hoy», el «+» o Progreso.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/body/progress.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'progress_page.dart';

/// Pesos que se aceptan (kg).
const minWeightKg = 20.0;
const maxWeightKg = 400.0;

/// "Último: 78,4 kg, ayer", o solo cuándo si la persona no quiere ver el número.
String lastWeightLine(WeightEntry last) => shown.weight
    ? l10n.quick.lastWeight('${formatKgValue(last.kg)} kg', relativeDay(last.date))
    : l10n.tracking.lastLogged(relativeDay(last.date));

/// Hoja corta con el último peso ya puesto: si no cambió, basta con guardar.
Future<void> showWeightSheet(BuildContext context, WidgetRef ref) async {
  final weights = ref.read(weightsProvider).value ?? const <WeightEntry>[];
  final goal = ref.read(bodyGoalProvider).value;
  final today = todayKey();
  final kg = await showModalBottomSheet<double>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => _WeightSheet(initial: weights.lastOrNull),
  );
  if (kg == null || !context.mounted) return;
  final actions = ref.read(nutritionActionsProvider);
  final before = weights.where((w) => w.date == today).firstOrNull;
  final entry = WeightEntry(date: today, kg: kg);
  if (!await runGuarded(context, () => actions.saveWeight(entry)) || !context.mounted) return;
  showUndo(
    context,
    shown.weight ? l10n.quick.weightSaved('${formatKgValue(kg)} kg') : l10n.tracking.weightSaved,
    () => (before == null ? actions.deleteWeight(today) : actions.saveWeight(before)).ignore(),
    icon: Icons.monitor_weight_outlined,
  );
  await afterWeight(context, ref, weights, goal, entry, onNewGoal: () => context.go('/progreso/cuerpo'));
}

class _WeightSheet extends StatefulWidget {
  const _WeightSheet({required this.initial});

  final WeightEntry? initial;

  @override
  State<_WeightSheet> createState() => _WeightSheetState();
}

class _WeightSheetState extends State<_WeightSheet> {
  late final _field = TextEditingController(text: _prefilled ? plainNumber(round1(widget.initial!.kg)) : '');
  bool _showError = false;

  /// El último peso ya escrito, con − y + para corregirlo. Si está oculto se escribe entero.
  bool get _prefilled => widget.initial != null && shown.weight;

  double? get _value => switch (parseNum(_field.text)) { final v? when v >= minWeightKg && v <= maxWeightKg => round1(v), _ => null };

  void _step(double by) {
    HapticFeedback.selectionClick();
    final from = parseNum(_field.text) ?? widget.initial?.kg ?? 70;
    setState(() => _field.text = plainNumber(round1((from + by).clamp(minWeightKg, maxWeightKg))));
  }

  void _save() {
    final kg = _value;
    if (kg == null) {
      setState(() => _showError = true);
      return;
    }
    Navigator.pop(context, kg);
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.quick;
    Widget step(IconData icon, String label, double by) => IconButton.filledTonal(
          tooltip: label,
          style: IconButton.styleFrom(minimumSize: const Size(52, 52), backgroundColor: c.surface2, foregroundColor: c.fgStrong),
          onPressed: () => _step(by),
          icon: Icon(icon),
        );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.weightToday, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
            const SizedBox(height: 4),
            Text(
              widget.initial == null ? t.weightHint : lastWeightLine(widget.initial!),
              style: TextStyle(fontSize: 14, color: c.muted),
            ),
            const SizedBox(height: 18),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (shown.weight) ...[step(Icons.remove, t.decrease, -0.1), const SizedBox(width: 12)],
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 170),
                  child: TextField(
                    controller: _field,
                    autofocus: !_prefilled,
                    textAlign: TextAlign.center,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                    onChanged: (_) => setState(() => _showError = false),
                    onSubmitted: (_) => _save(),
                    style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: -1, color: c.fgStrong, fontFeatures: tabular),
                    decoration: InputDecoration(
                      suffixText: 'kg',
                      suffixStyle: TextStyle(fontSize: 16, color: c.muted),
                      hintText: '0',
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                  ),
                ),
              ),
              if (shown.weight) ...[const SizedBox(width: 12), step(Icons.add, t.increase, 0.1)],
            ]),
            if (_showError) ...[
              const SizedBox(height: 10),
              Text(t.weightLimits(formatKgValue(minWeightKg), formatKgValue(maxWeightKg)), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: c.danger)),
            ],
            const SizedBox(height: 18),
            FilledButton(onPressed: _save, child: Text(t.save)),
          ]),
        ),
      ),
    );
  }
}
