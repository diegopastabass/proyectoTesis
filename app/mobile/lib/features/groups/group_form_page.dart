/// Crear un reto (R36.1, R36.2): nombre, meta y duración. Al terminar, se comparte el código.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/group_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../core/groups/group_challenge.dart';
import '../../core/strength/calendar.dart';
import '../../data/repositories.dart' show GroupError;
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/sim_widgets.dart';
import '../../ui/widgets.dart';
import 'group_widgets.dart';

/// Lo que se propone por persona y semana, y cuántas personas se suponen si la meta es común.
const _weekly = {GroupMetric.sessions: 3, GroupMetric.km: 10, GroupMetric.loggedDays: 5, GroupMetric.fullWeeks: 1};
const _usualPeople = 3;

class GroupFormPage extends ConsumerStatefulWidget {
  const GroupFormPage({super.key});

  @override
  ConsumerState<GroupFormPage> createState() => _GroupFormPageState();
}

/// Lo que falta para crearlo; el aviso va junto a su campo.
enum _Missing { name, target, mine }

class _GroupFormPageState extends ConsumerState<GroupFormPage> {
  final _name = TextEditingController(), _mine = TextEditingController(), _target = TextEditingController();
  final _focus = {for (final m in _Missing.values) m: FocusNode()};
  _Missing? _missing;
  var _metric = GroupMetric.sessions;
  var _together = true;
  var _weeks = 4;
  bool? _monday;

  /// La persona escribió la meta: ya no se propone otra.
  var _own = false;

  @override
  void initState() {
    super.initState();
    _mine.text = ref.read(groupNameProvider);
    _suggest();
  }

  @override
  void dispose() {
    _name.dispose();
    _mine.dispose();
    _target.dispose();
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _suggest() {
    if (!_own) _target.text = '${_weekly[_metric]! * _weeks * (_together ? _usualPeople : 1)}';
  }

  /// Al escribir se quita el aviso.
  void _typed() {
    if (_missing != null) setState(() => _missing = null);
  }

  void _set(VoidCallback change) => setState(() {
        change();
        _suggest();
      });

  @override
  Widget build(BuildContext context) {
    final t = l10n.groups;
    final c = context.colors;
    final today = ref.watch(todayProvider);
    // Las semanas completas van de lunes a domingo.
    final onlyMonday = _metric == GroupMetric.fullWeeks;
    final isMonday = weekStart(today) == today;
    final monday = !isMonday && (onlyMonday || (_monday ?? false));
    final from = monday ? addDays(weekStart(today), 7) : today;
    final to = addDays(from, 7 * _weeks - 1);
    return Scaffold(
      appBar: AppBar(title: BarTitle(t.create)),
      bottomNavigationBar: BottomActions(children: [FilledButton(onPressed: () => _create(from, to), child: Text(t.createIt))]),
      body: PageBody(children: [
        AppCard(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
          child: TextField(
            controller: _name,
            focusNode: _focus[_Missing.name],
            onChanged: (_) => _typed(),
            maxLength: maxGroupName,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(labelText: t.name, hintText: t.nameHint, counterText: '', errorText: _missing == _Missing.name ? t.needsName : null, errorMaxLines: 3),
          ),
        ),
        _Field(t.goalLabel, hint: t.metricHint(_metric), [
          ChoicePills<GroupMetric>(options: GroupMetric.values, selected: _metric, label: t.metric, onSelected: (m) => _set(() {
            // Otra unidad: lo escrito ya no sirve.
            if (m != _metric) _own = false;
            _metric = m;
          })),
        ]),
        _Field(t.howCounts, hint: _together ? t.togetherHint : t.eachHint, [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: AppSegmented<bool>(
              value: _together,
              segments: {true: FitText(t.together, style: const TextStyle(fontSize: 14)), false: FitText(t.each, style: const TextStyle(fontSize: 14))},
              onChanged: (v) => _set(() => _together = v),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: NumberField(
              controller: _target,
              focusNode: _focus[_Missing.target],
              error: _missing == _Missing.target,
              label: '${t.target} (${t.metric(_metric).toLowerCase()})',
              decimal: false,
              onChanged: (_) {
                _own = true;
                _typed();
              },
            ),
          ),
          if (_missing == _Missing.target) Padding(padding: const EdgeInsets.only(top: 6), child: Text(t.needsTarget(maxGroupTarget), style: TextStyle(fontSize: 13, color: c.danger))),
        ]),
        _Field(t.duration, hint: t.dates(longDate(from), longDate(to)), [
          ChoicePills<int>(options: const [1, 2, 4, 8], selected: _weeks, label: t.weeks, onSelected: (n) => _set(() => _weeks = n)),
          if (!isMonday && !onlyMonday) ...[
            const SizedBox(height: 12),
            Text(t.start, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
            const SizedBox(height: 8),
            ChoicePills<bool>(options: const [false, true], selected: monday, label: (m) => m ? t.monday : t.today, onSelected: (m) => setState(() => _monday = m)),
          ],
        ]),
        GroupNameField(_mine, focusNode: _focus[_Missing.mine]!, error: _missing == _Missing.mine ? t.needsMyName : null, onChanged: _typed),
      ]),
    );
  }

  Future<void> _create(String from, String to) async {
    final t = l10n.groups;
    final target = parseNum(_target.text)?.round() ?? 0;
    final missing = cleanName(_name.text, maxGroupName).isEmpty
        ? _Missing.name
        : target <= 0 || target > maxGroupTarget
            ? _Missing.target
            : cleanName(_mine.text, maxMemberName).isEmpty
                ? _Missing.mine
                : null;
    if (missing != null) {
      // Llevarlo al campo también lo deja a la vista.
      _focus[missing]!.requestFocus();
      return setState(() => _missing = missing);
    }
    try {
      final code = await ref.read(groupActionsProvider).create(name: _name.text, metric: _metric, target: target, from: from, to: to, together: _together, myName: _mine.text);
      if (!mounted) return;
      showToast(context, t.created);
      context.pushReplacement('/retos/$code');
    } on GroupError catch (e) {
      if (mounted) showToast(context, groupErrorText(e), error: true);
    }
  }
}

class _Field extends StatelessWidget {
  const _Field(this.title, this.children, {required this.hint});

  final String title;
  final List<Widget> children;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
        const SizedBox(height: 10),
        ...children,
        const SizedBox(height: 10),
        Padding(padding: const EdgeInsets.only(right: 8), child: Text(hint, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted))),
      ]),
    );
  }
}
