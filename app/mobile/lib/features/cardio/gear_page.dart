/// Zapatillas y bicicletas con sus kilómetros (R26.12).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/cardio_providers.dart';
import '../../app/gear_providers.dart';
import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../core/cardio/gear.dart';
import '../../core/common/numbers.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';
import 'cardio_widgets.dart';

String _km(double v) => formatNumber(v, maxFractionDigits: 0);

class GearPage extends ConsumerWidget {
  const GearPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.route;
    final list = ref.watch(gearProvider);
    final km = ref.watch(gearKmProvider);
    final active = [for (final g in list.items) if (!g.retired) g], retired = [for (final g in list.items) if (g.retired) g];
    return PageBody(gap: 12, children: [
      if (list.items.isNotEmpty) SectionTitle(t.gear, trailing: TextButton.icon(onPressed: () => showGearSheet(context), icon: const Icon(Icons.add, size: 18), label: Text(t.addGear))),
      if (list.items.isEmpty)
        AppCard(
          child: Column(children: [
            EmptyState(icon: Icons.directions_run, title: t.gearEmpty, message: t.gearHint),
            FilledButton.icon(onPressed: () => showGearSheet(context), icon: const Icon(Icons.add), label: Text(t.addGear)),
            const SizedBox(height: 8),
          ]),
        )
      else
        Text(t.gearHint, style: TextStyle(fontSize: 13.5, height: 1.4, color: c.muted)),
      for (final g in active) _GearCard(gear: g, km: km[g.id] ?? 0, usual: list.usual[g.discipline] == g.id),
      if (retired.isNotEmpty) ...[
        SectionTitle(t.retired),
        for (final g in retired) _GearCard(gear: g, km: km[g.id] ?? 0, usual: false),
      ],
    ]);
  }
}

class _GearCard extends StatelessWidget {
  const _GearCard({required this.gear, required this.km, required this.usual});

  final Gear gear;
  final double km;
  final bool usual;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.route;
    final g = gear;
    final limit = g.limitKm;
    final worn = gearWorn(g, km);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      onTap: () => showGearSheet(context, gear: g),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(disciplineIcon(g.discipline), size: 24, color: g.retired ? c.faint : c.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(g.name, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.fgStrong)),
              Text([t.gearKind(g.discipline), if (usual) t.usual].join(' · '), style: TextStyle(fontSize: 13, color: c.muted)),
            ]),
          ),
          const SizedBox(width: 8),
          Text('${_km(km)} km', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.fgStrong, fontFeatures: tabular)),
          Icon(Icons.chevron_right, size: 20, color: c.faint),
        ]),
        if (limit != null && !g.retired) ...[
          const SizedBox(height: 10),
          Semantics(
            label: t.gearKm(_km(km), _km(limit)),
            excludeSemantics: true,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(value: (km / limit).clamp(0, 1), minHeight: 6, backgroundColor: c.border, color: worn ? c.warning : c.primary),
            ),
          ),
          const SizedBox(height: 6),
          Text(worn ? t.gearWorn(_km(limit)) : t.gearKm(_km(km), _km(limit)), style: TextStyle(fontSize: 13, height: 1.35, color: worn ? c.fg : c.muted)),
        ],
      ]),
    );
  }
}

/// Agregar o editar. `discipline`: la que se propone al agregar.
Future<void> showGearSheet(BuildContext context, {Gear? gear, Discipline discipline = Discipline.running}) =>
    showSheet<void>(context, title: gear?.name ?? l10n.route.addGear, builder: (_) => _GearSheet(gear: gear, discipline: discipline));

class _GearSheet extends ConsumerStatefulWidget {
  const _GearSheet({required this.gear, required this.discipline});

  final Gear? gear;
  final Discipline discipline;

  @override
  ConsumerState<_GearSheet> createState() => _GearSheetState();
}

class _GearSheetState extends ConsumerState<_GearSheet> {
  late Discipline _discipline = widget.gear?.discipline ?? widget.discipline;
  late final _name = TextEditingController(text: widget.gear?.name ?? '');
  late final _start = TextEditingController(text: (widget.gear?.startKm ?? 0) > 0 ? plainNumber(widget.gear!.startKm) : '');
  late final _limit = TextEditingController(text: widget.gear?.limitKm == null ? '' : plainNumber(widget.gear!.limitKm!));
  bool _tried = false;

  @override
  void dispose() {
    for (final c in [_name, _start, _limit]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _tried = true);
      return;
    }
    final limit = parseNum(_limit.text);
    final gear = Gear(
      id: widget.gear?.id ?? newActivityId(DateTime.now().millisecondsSinceEpoch),
      name: _name.text.trim(),
      discipline: _discipline,
      startKm: parseNum(_start.text) ?? 0,
      limitKm: limit == null || limit <= 0 ? null : limit,
      retired: widget.gear?.retired ?? false,
    );
    if (await runGuarded(context, () => ref.read(gearActionsProvider).save(gear)) && mounted) Navigator.pop(context);
  }

  Future<void> _then(Future<void> Function() change, {String? success}) async {
    if (await runGuarded(context, change, success: success) && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.route;
    final g = widget.gear;
    final actions = ref.read(gearActionsProvider);
    final usual = g != null && ref.watch(gearProvider).usual[g.discipline] == g.id;
    return PageBody(gap: 14, children: [
      // Al editar no cambia: sus kilómetros son de esa disciplina.
      if (g == null) ChoicePills<Discipline>(options: Discipline.routes, selected: _discipline, label: t.gearKind, onSelected: (d) => setState(() => _discipline = d)),
      TextField(
        controller: _name,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: t.gearName, hintText: t.gearNameHint, errorText: _tried && _name.text.trim().isEmpty ? t.enterName : null),
        onChanged: (_) => setState(() {}),
      ),
      NumberField(controller: _start, label: t.startKm),
      NumberField(controller: _limit, label: t.limitKm),
      Text(t.limitHint, style: TextStyle(fontSize: 13, height: 1.4, color: c.muted)),
      FilledButton(onPressed: _save, child: Text(l10n.common.save)),
      if (g != null) ...[
        if (!g.retired && !usual) OutlinedButton.icon(onPressed: () => _then(() => actions.setUsual(g.discipline, g.id)), icon: const Icon(Icons.push_pin_outlined, size: 18), label: Text(t.makeUsual)),
        OutlinedButton.icon(
          onPressed: () => _then(() => actions.save(g.copyWith(retired: !g.retired))),
          icon: Icon(g.retired ? Icons.undo : Icons.inventory_2_outlined, size: 18),
          label: Text(g.retired ? t.useAgain : t.retire),
        ),
        TextButton(
          onPressed: () async {
            if (await confirm(context, t.deleteGearAsk(g.name), accept: l10n.common.delete, destructive: true) && mounted) await _then(() => actions.remove(g.id), success: t.gearDeleted);
          },
          child: Text(l10n.common.delete, style: TextStyle(color: c.danger)),
        ),
      ],
    ]);
  }
}

/// Elegir el equipo de una salida: «Ninguna», las que hay y agregar otra.
class GearPicker extends ConsumerWidget {
  const GearPicker({super.key, required this.discipline, required this.selected, required this.onChanged});

  final Discipline discipline;
  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(gearProvider);
    final options = list.of(discipline);
    final current = switch (list.byId(selected)) { final g? when g.discipline == discipline => g, _ => null };
    return ChoicePills<String?>(
      // La que ya se usó sigue a la vista aunque se haya dejado de usar.
      options: [null, for (final g in options) g.id, if (current != null && !options.contains(current)) current.id],
      selected: current?.id,
      label: (id) => id == null ? l10n.route.noGear : list.byId(id)!.name,
      onSelected: onChanged,
    );
  }
}

/// En el detalle de una actividad: con qué se hizo.
class GearTile extends ConsumerWidget {
  const GearTile({super.key, required this.activity});

  final CardioActivity activity;

  /// Solo si hay algo que elegir.
  static bool applies(WidgetRef ref, CardioActivity a) => a.discipline != Discipline.other && ref.watch(gearProvider).of(a.discipline).isNotEmpty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.route;
    final a = activity;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t.whichGear, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
        const SizedBox(height: 10),
        GearPicker(
          discipline: a.discipline,
          selected: a.gearId,
          onChanged: (id) => runGuarded(context, () => ref.read(cardioActivitiesProvider.notifier).edit(a.copyWith(gearId: id, clearGear: id == null))),
        ),
      ]),
    );
  }
}
