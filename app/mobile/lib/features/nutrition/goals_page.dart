import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/models.dart';
import '../../core/nutrition/goals.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';

/// Rango diario de cada nutriente: contra ellos se mide el ritmo del día.
class GoalsPage extends ConsumerWidget {
  const GoalsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncView(
      ref.watch(goalsProvider),
      builder: (goals) => _GoalsEditor(key: ValueKey(goals.toMap().toString()), goals: goals),
    );
  }
}

class _Draft {
  _Draft(Range r)
      : min = TextEditingController(text: plainNumber(r.min)),
        max = TextEditingController(text: plainNumber(r.max));

  final TextEditingController min;
  final TextEditingController max;
}

class _GoalsEditor extends ConsumerStatefulWidget {
  const _GoalsEditor({super.key, required this.goals});

  final Goals goals;

  @override
  ConsumerState<_GoalsEditor> createState() => _GoalsEditorState();
}

class _GoalsEditorState extends ConsumerState<_GoalsEditor> {
  late final Map<MacroKey, _Draft> _draft = _toDraft(widget.goals);
  bool _saving = false;

  Map<MacroKey, _Draft> _toDraft(Goals g) => {for (final k in MacroKey.values) k: _Draft(g.range(k))};

  @override
  void dispose() {
    for (final d in _draft.values) {
      d.min.dispose();
      d.max.dispose();
    }
    super.dispose();
  }

  void _reset() => setState(() {
        for (final k in MacroKey.values) {
          _draft[k]!.min.text = plainNumber(defaultGoals.range(k).min);
          _draft[k]!.max.text = plainNumber(defaultGoals.range(k).max);
        }
      });

  bool _invalid(MacroKey k) {
    final min = parseNum(_draft[k]!.min.text);
    final max = parseNum(_draft[k]!.max.text);
    return !(min != null && max != null && min >= 0 && max >= min);
  }

  Future<void> _save() async {
    final goals = Goals(
      ranges: {for (final k in MacroKey.values) k: Range(parseNum(_draft[k]!.min.text)!, parseNum(_draft[k]!.max.text)!)},
      weights: widget.goals.weights,
    );
    setState(() => _saving = true);
    await runGuarded(context, () => ref.read(nutritionActionsProvider).saveGoals(goals), success: l10n.nutrition.goalsSaved);
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasErrors = MacroKey.values.any(_invalid);

    return PageBody(gap: 12, children: [
      SectionTitle(
        l10n.nutrition.dailyGoals,
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(tooltip: l10n.nutrition.fromProfile, onPressed: () => context.push('/perfil'), icon: const Icon(Icons.calculate_outlined)),
          IconButton(tooltip: l10n.nutrition.restoreDefaults, onPressed: _reset, icon: const Icon(Icons.restart_alt)),
          FilledButton(onPressed: hasErrors || _saving ? null : _save, child: Text(l10n.common.save)),
        ]),
      ),
      CardList(children: [
        for (final k in MacroKey.values)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: () {
              final large = largeText(context);
              Widget field(TextEditingController controller) {
                final input = NumberField(controller: controller, width: large ? null : 76, dense: true, textAlign: TextAlign.right, error: _invalid(k), onChanged: (_) => setState(() {}));
                return large ? Expanded(child: input) : input;
              }

              final name = [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: c.macro(k), shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Expanded(child: Text(k.label, style: TextStyle(fontSize: 14, color: c.fg))),
                Text(k.unit, style: TextStyle(fontSize: 12, color: c.faint)),
              ];
              final range = [
                field(_draft[k]!.min),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text('–', style: TextStyle(color: c.faint))),
                field(_draft[k]!.max),
              ];
              return large
                  ? Column(children: [Row(children: name), const SizedBox(height: 6), Row(children: range)])
                  : Row(children: [...name, const SizedBox(width: 8), ...range]);
            }(),
          ),
      ]),
      Text(
        l10n.nutrition.goalsHint,
        style: TextStyle(fontSize: 12, color: c.faint, height: 1.5),
      ),
    ]);
  }
}
