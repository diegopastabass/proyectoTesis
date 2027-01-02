/// Gimnasios (R22.13, R22.15, R22.16): barras, discos y la unidad de cada máquina.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/strength_providers.dart';
import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../core/common/units.dart';
import '../../core/strength/gyms.dart';
import '../../core/strength/session.dart' show newKey;
import '../../core/strength/weights.dart';
import '../../data/repositories.dart' show SettingsDoc;
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';
import 'exercise_picker.dart';
import 'exercise_widgets.dart';

/// En qué gimnasio se entrena hoy. Sin gimnasios guardados no ocupa lugar.
class GymPicker extends ConsumerWidget {
  const GymPicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gyms = ref.watch(gymsProvider);
    if (gyms.list.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 2, 6, 2),
      onTap: () => chooseGym(context, ref),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(children: [
          Icon(Icons.location_on_outlined, size: 20, color: c.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(gyms.active?.name ?? l10n.gym.noGymChosen, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong))),
          Icon(Icons.expand_more, color: c.faint),
        ]),
      ),
    );
  }
}

/// Elegir el gimnasio de hoy, o ir a la lista para agregar otro.
Future<void> chooseGym(BuildContext context, WidgetRef ref) async {
  final gyms = ref.read(gymsProvider);
  // '' = administrar la lista.
  final id = await showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (sheet) {
      final c = sheet.colors;
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(l10n.gym.whereToday, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
            ),
            const SizedBox(height: 8),
            for (final g in gyms.list)
              ListTile(
                minTileHeight: 52,
                title: Text(g.name),
                subtitle: Text(l10n.gym.gymLine(g.unit.plural, g.machines.length), style: TextStyle(fontSize: 12, color: c.muted)),
                trailing: g.id == gyms.active?.id ? Icon(Icons.check, color: c.primary) : null,
                onTap: () => Navigator.pop(sheet, g.id),
              ),
            const SizedBox(height: 4),
            TextButton.icon(onPressed: () => Navigator.pop(sheet, ''), icon: const Icon(Icons.settings_outlined, size: 18), label: Text(l10n.gym.manageGyms)),
          ]),
        ),
      );
    },
  );
  if (id == null || !context.mounted) return;
  if (id.isEmpty) {
    context.push('/ajustes/gimnasios');
    return;
  }
  await runGuarded(context, () => ref.read(gymActionsProvider).selectGym(id));
}

class GymsPage extends ConsumerWidget {
  const GymsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.gym;
    final gyms = ref.watch(gymsProvider);
    final prefs = ref.watch(exercisePrefsProvider);
    final actions = ref.read(gymActionsProvider);
    return Scaffold(
      appBar: AppBar(title: BarTitle(t.gyms)),
      body: PageBody(children: [
        if (gyms.list.isEmpty)
          AppCard(child: EmptyState(icon: Icons.location_on_outlined, title: t.noGyms, message: t.noGymsHint))
        else
          CardList(children: [
            for (final g in gyms.list)
              ListTile(
                minTileHeight: 60,
                onTap: () => context.push('/ajustes/gimnasios/${g.id}'),
                leading: Icon(g.id == gyms.active?.id ? Icons.location_on : Icons.location_on_outlined, color: g.id == gyms.active?.id ? c.primary : c.muted),
                title: Text(g.name),
                subtitle: Text(
                  [if (g.id == gyms.active?.id) t.trainingHere, t.gymLine(g.unit.plural, g.machines.length)].join(' · '),
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
                trailing: Icon(Icons.chevron_right, color: c.faint),
              ),
          ]),
        FilledButton.icon(onPressed: () => context.push('/ajustes/gimnasios/nuevo'), icon: const Icon(Icons.add), label: Text(t.addGym)),
        SectionTitle(t.howToLog),
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.dumbbellWeight, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
            const SizedBox(height: 8),
            AppSegmented<bool>(
              value: prefs.sumDumbbells,
              segments: {false: Text(t.dumbbellEach), true: Text(t.dumbbellSum)},
              onChanged: (v) => runGuarded(context, () => actions.setSumDumbbells(v)),
            ),
            const SizedBox(height: 6),
            Text(t.dumbbellSumHint, style: TextStyle(fontSize: 12, height: 1.35, color: c.muted)),
          ]),
        ),
        AppCard(
          child: SwitchListTile.adaptive(
            value: prefs.askReserve,
            onChanged: (v) => runGuarded(context, () => actions.setAskReserve(v)),
            title: Text(t.reserveSetting),
            subtitle: Text(t.reserveSettingHint, style: TextStyle(fontSize: 12, height: 1.3, color: c.muted)),
          ),
        ),
      ]),
    );
  }
}

/// Un gimnasio. `id` "nuevo" para agregarlo.
class GymPage extends ConsumerWidget {
  const GymPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gym = ref.watch(gymsProvider).list.where((g) => g.id == id).firstOrNull;
    final loading = ref.watch(settingsDocProvider(SettingsDoc.gyms)).isLoading;
    if (gym == null && id != 'nuevo') return Scaffold(appBar: AppBar(), body: loading ? const LoadingView() : EmptyState(icon: Icons.location_off_outlined, title: l10n.gym.gymNotFound));
    return _GymEditor(key: ValueKey(id), gym: gym);
  }
}

class _GymEditor extends ConsumerStatefulWidget {
  const _GymEditor({super.key, required this.gym});

  final Gym? gym;

  @override
  ConsumerState<_GymEditor> createState() => _GymEditorState();
}

class _GymEditorState extends ConsumerState<_GymEditor> {
  late Gym _gym = widget.gym ?? Gym(id: newKey(), name: '', unit: ref.read(weightUnitProvider));
  late final _name = TextEditingController(text: _gym.name);
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final ok = await runGuarded(context, () => ref.read(gymActionsProvider).saveGym(_gym.copyWith(name: _name.text.trim())), success: l10n.gym.gymSaved);
    if (!mounted) return;
    ok ? context.backOr('/ajustes/gimnasios') : setState(() => _saving = false);
  }

  Future<void> _delete() async {
    final actions = ref.read(gymActionsProvider);
    final gym = widget.gym!;
    final messenger = ScaffoldMessenger.of(context);
    final colors = context.colors;
    if (!await runGuarded(context, () => actions.removeGym(gym.id)) || !mounted) return;
    showUndoOn(messenger, colors, l10n.gym.gymDeleted(gym.name), () => actions.saveGym(gym).ignore());
    context.backOr('/ajustes/gimnasios');
  }

  /// Agrega una barra o un disco que no está en la lista habitual.
  Future<void> _addWeight({required bool bar}) async {
    final v = await showDialog<double>(context: context, builder: (_) => _WeightDialog(unit: _gym.unit, title: bar ? l10n.gym.addBar : l10n.gym.addPlate));
    if (v == null || v <= 0) return;
    setState(() => bar ? _setBars({..._gym.bars, v}) : _setPlates({..._gym.plates, v}));
  }

  void _setBars(Set<double> v) => _gym = _gym.copyWith(bars: v.toList()..sort((a, b) => b.compareTo(a)));

  void _setPlates(Set<double> v) => _gym = _gym.copyWith(plates: v.toList()..sort((a, b) => b.compareTo(a)));

  Widget _weights(String title, String hint, List<double> own, List<double> usual, void Function(Set<double> v) onChanged, VoidCallback onAdd) {
    final c = context.colors;
    final all = {...usual, ...own}.toList()..sort((a, b) => b.compareTo(a));
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
        const SizedBox(height: 2),
        Text(hint, style: TextStyle(fontSize: 12, height: 1.35, color: c.muted)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final w in all)
            FilterChip(
              label: Text('${plainNumber(w)} ${_gym.unit.symbol}'),
              selected: own.contains(w),
              // Siempre queda al menos uno: sin barras ni discos no hay qué calcular.
              onSelected: own.length == 1 && own.contains(w)
                  ? null
                  : (on) {
                      HapticFeedback.selectionClick();
                      setState(() => onChanged(on ? {...own, w} : ({...own}..remove(w))));
                    },
            ),
          ActionChip(avatar: const Icon(Icons.add, size: 16), label: Text(l10n.gym.another), onPressed: onAdd),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.gym;
    final catalog = ref.watch(exercisesProvider).value;
    final machines = _gym.machines.entries.toList();
    return Scaffold(
      appBar: AppBar(
        title: BarTitle(widget.gym == null ? t.addGym : t.editGym),
        actions: [
          if (widget.gym != null) IconButton(tooltip: t.deleteGym, onPressed: _delete, icon: Icon(Icons.delete_outline, color: c.danger)),
          TextButton(onPressed: _saving || _name.text.trim().isEmpty ? null : _save, child: Text(l10n.common.save)),
        ],
      ),
      body: PageBody(children: [
        TextField(
          controller: _name,
          autofocus: widget.gym == null,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: t.gymName, hintText: t.gymNameExample, counterText: ''),
        ),
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.gymUnit, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
            const SizedBox(height: 8),
            AppSegmented<WeightUnit>(
              value: _gym.unit,
              segments: {WeightUnit.kg: Text(l10n.settings.kilos), WeightUnit.lb: Text(l10n.settings.pounds)},
              onChanged: (u) => setState(() => _gym = _gym.copyWith(unit: u)),
            ),
          ]),
        ),
        _weights(t.bars, t.barsHint, _gym.bars, standardBars[_gym.unit]!, _setBars, () => _addWeight(bar: true)),
        _weights(t.plates, t.platesHint, _gym.plates, standardPlates[_gym.unit]!, _setPlates, () => _addWeight(bar: false)),
        CardList(
          header: CardHeader(t.machines),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: Text(t.machinesHint, style: TextStyle(fontSize: 12, height: 1.35, color: c.muted)),
            ),
            for (final m in machines)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    ExerciseThumb(catalog?.byId[m.key], size: 32),
                    const SizedBox(width: 10),
                    Expanded(child: ShortText(catalog?.byId[m.key]?.name ?? m.key, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong))),
                    IconButton(
                      tooltip: t.removeMachine,
                      onPressed: () => setState(() => _gym = _gym.withMachine(m.key, null)),
                      icon: Icon(Icons.close, size: 18, color: c.faint),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: AppSegmented<MachineUnit>(
                      value: m.value,
                      segments: {MachineUnit.kg: const Text('kg'), MachineUnit.lb: const Text('lb'), MachineUnit.plates: Text(t.plateNumber)},
                      onChanged: (u) => setState(() => _gym = _gym.withMachine(m.key, u)),
                    ),
                  ),
                ]),
              ),
            TextButton.icon(
              style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: () async {
                final e = await pickExercise(context, selected: _gym.machines.keys.toList(), title: t.addMachine);
                if (e != null) setState(() => _gym = _gym.withMachine(e.id, _gym.machines[e.id] ?? MachineUnit.lb));
              },
              icon: const Icon(Icons.add, size: 18),
              label: Text(t.addMachine),
            ),
          ],
        ),
      ]),
    );
  }
}

class _WeightDialog extends StatefulWidget {
  const _WeightDialog({required this.unit, required this.title});

  final WeightUnit unit;
  final String title;

  @override
  State<_WeightDialog> createState() => _WeightDialogState();
}

class _WeightDialogState extends State<_WeightDialog> {
  String _text = '';

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: NumberField(label: widget.unit.symbol, onChanged: (v) => _text = v, onSubmitted: (_) => Navigator.pop(context, parseNum(_text))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.common.cancel)),
          TextButton(onPressed: () => Navigator.pop(context, parseNum(_text)), child: Text(l10n.common.add)),
        ],
      );
}
