/// Hojas de la sesión: cómo se anota un ejercicio y en qué orden van.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../core/strength/log_mode.dart';
import '../../core/strength/models.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'exercise_widgets.dart';

const modeIcon = {
  LogMode.weight: Icons.fitness_center,
  LogMode.bodyweight: Icons.accessibility_new,
  LogMode.assisted: Icons.support,
  LogMode.time: Icons.timer_outlined,
  LogMode.distance: Icons.straighten,
  LogMode.plates: Icons.layers_outlined,
};

class LogChoice {
  const LogChoice(this.mode, {required this.pair, required this.sum});

  final LogMode mode;
  final bool pair;
  final bool sum;
}

/// "Cómo se anota" (R22.9, R22.14, R22.16): modo del ejercicio y, con mancuernas, si son
/// dos y si el peso se escribe por una o por las dos.
Future<LogChoice?> chooseLogMode(BuildContext context, {required String exerciseId, required String name, required Exercise? exercise, required LogChoice current}) =>
    showSheet<LogChoice>(context, title: l10n.gym.howToLog, builder: (_) => _LogModeSheet(id: exerciseId, name: name, exercise: exercise, current: current));

class _LogModeSheet extends ConsumerStatefulWidget {
  const _LogModeSheet({required this.id, required this.name, required this.exercise, required this.current});

  final String id;
  final String name;
  final Exercise? exercise;
  final LogChoice current;

  @override
  ConsumerState<_LogModeSheet> createState() => _LogModeSheetState();
}

class _LogModeSheetState extends ConsumerState<_LogModeSheet> {
  late LogMode _mode = widget.current.mode;
  late bool _pair = widget.current.pair;
  late bool _sum = widget.current.sum;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.gym;
    final body = ref.watch(weightsProvider).value?.lastOrNull?.kg;
    final share = bodyShare(widget.id);
    final unit = ref.watch(weightUnitProvider);
    final dumbbell = widget.exercise?.equipment == 'dumbbell';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
          Text(widget.name, style: TextStyle(fontSize: 14, color: c.muted)),
          const SizedBox(height: 8),
          CardList(children: [
            for (final m in LogMode.values)
              ListTile(
                minTileHeight: 56,
                leading: Icon(modeIcon[m], color: m == _mode ? c.primary : c.muted),
                title: Text(t.mode(m)),
                subtitle: Text(t.modeHint(m), style: TextStyle(fontSize: 12, height: 1.3, color: c.muted)),
                trailing: m == _mode ? Icon(Icons.check, color: c.primary) : null,
                selected: m == _mode,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _mode = m);
                },
              ),
          ]),
          if (_mode == LogMode.bodyweight || _mode == LogMode.assisted) ...[
            const SizedBox(height: 10),
            Text(
              share == null
                  ? t.bodyNotCounted
                  : switch (body) {
                      null => t.bodyUnknown,
                      _ when !shown.weight => l10n.tracking.bodyShare((share * 100).round()),
                      final kg => t.bodyCounted((share * 100).round(), formatWeight(round1(kg * share), unit)),
                    },
              style: TextStyle(fontSize: 12.5, height: 1.35, color: c.muted),
            ),
          ],
          if (_mode == LogMode.weight && dumbbell) ...[
            const SizedBox(height: 12),
            AppCard(
              child: Column(children: [
                SwitchListTile.adaptive(
                  title: Text(t.twoDumbbells),
                  subtitle: Text(t.twoDumbbellsHint, style: TextStyle(fontSize: 12, height: 1.3, color: c.muted)),
                  value: _pair,
                  onChanged: (v) => setState(() => _pair = v),
                ),
                if (_pair)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text(t.dumbbellWeight, style: TextStyle(fontSize: 13, color: c.muted)),
                      const SizedBox(height: 8),
                      AppSegmented<bool>(
                        value: _sum,
                        segments: {false: Text(t.dumbbellEach), true: Text(t.dumbbellSum)},
                        onChanged: (v) => setState(() => _sum = v),
                      ),
                      const SizedBox(height: 6),
                      Text(t.dumbbellSumHint, style: TextStyle(fontSize: 11.5, height: 1.3, color: c.faint)),
                    ]),
                  ),
              ]),
            ),
          ],
        ]),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: FilledButton(onPressed: () => Navigator.pop(context, LogChoice(_mode, pair: _pair, sum: _pair && _sum)), child: Text(l10n.common.done)),
        ),
      ),
    ]);
  }
}

/// Un renglón de la hoja de orden.
class OrderItem {
  const OrderItem({required this.key, required this.name, required this.exercise, required this.detail, this.group});

  final String key;
  final String name;
  final Exercise? exercise;
  final String detail;

  /// Etiqueta de su superserie.
  final String? group;
}

/// Ordena los ejercicios arrastrándolos (R22.6). Devuelve las claves en el orden nuevo.
Future<List<String>?> reorderExercises(BuildContext context, List<OrderItem> items) =>
    showSheet<List<String>>(context, title: l10n.gym.reorder, builder: (_) => _OrderSheet(items: items));

class _OrderSheet extends StatefulWidget {
  const _OrderSheet({required this.items});

  final List<OrderItem> items;

  @override
  State<_OrderSheet> createState() => _OrderSheetState();
}

class _OrderSheetState extends State<_OrderSheet> {
  late final _items = [...widget.items];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Text(l10n.gym.reorderHint, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
      ),
      Expanded(
        child: ReorderableListView.builder(
          buildDefaultDragHandles: false,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: _items.length,
          onReorderItem: (from, to) {
            HapticFeedback.selectionClick();
            setState(() => _items.insert(to, _items.removeAt(from)));
          },
          proxyDecorator: (child, _, _) => Material(elevation: 6, color: c.card, shape: smoothShape(14), child: child),
          itemBuilder: (context, i) {
            final e = _items[i];
            return ReorderableDragStartListener(
              key: ValueKey(e.key),
              index: i,
              child: ListTile(
                minTileHeight: 60,
                leading: ExerciseThumb(e.exercise),
                title: ShortText(e.name, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
                subtitle: Text([?e.group, e.detail].join(' · '), style: TextStyle(fontSize: 12, color: c.muted)),
                trailing: Icon(Icons.drag_handle, color: c.faint),
              ),
            );
          },
        ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: FilledButton(onPressed: () => Navigator.pop(context, [for (final e in _items) e.key]), child: Text(l10n.common.done)),
        ),
      ),
    ]);
  }
}
