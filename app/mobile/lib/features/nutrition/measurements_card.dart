/// Medidas del cuerpo, con fecha y lado (R25.4).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/body/measurements.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/macros.dart' show DateNav;
import '../../ui/trend_chart.dart';
import '../../ui/widgets.dart';

String _cm(num v) => formatNumber(v, maxFractionDigits: 1);

String _signedCm(num v) => '${v > 0 ? '+' : v < 0 ? '−' : ''}${_cm(v.abs())}';

class MeasurementsCard extends ConsumerStatefulWidget {
  const MeasurementsCard({super.key});

  @override
  ConsumerState<MeasurementsCard> createState() => _MeasurementsCardState();
}

class _MeasurementsCardState extends ConsumerState<MeasurementsCard> {
  BodyMeasure? _selected;

  /// Lado que muestra el gráfico; null = el promedio.
  Side? _side;

  Future<void> _record(List<MeasurementEntry> entries) async {
    final result = await showSheet<MeasurementEntry>(context, title: l10n.body.logMeasurements, builder: (_) => _MeasureForm(entries: entries));
    if (result == null || !mounted) return;
    await runGuarded(context, () => ref.read(nutritionActionsProvider).saveMeasurement(result), success: l10n.body.measurementsSaved);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final entries = ref.watch(measurementsProvider).value ?? const <MeasurementEntry>[];
    final measured = [for (final m in BodyMeasure.values) if (measureSummary(entries, m) != null) m];
    final selected = measured.contains(_selected) ? _selected! : measured.firstOrNull;
    final sided = selected != null && lastSides(entries, selected) != null;
    final side = sided ? _side : null;
    final history = selected == null ? const <(String, double)>[] : measureHistory(entries, selected, side);

    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.straighten, size: 20, color: c.primary),
          const SizedBox(width: 10),
          Expanded(
            child: SideBySide(
              Text(l10n.body.measurements, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
              TextButton.icon(onPressed: () => _record(entries), icon: const Icon(Icons.add, size: 18), label: Text(l10n.body.log)),
            ),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (measured.isEmpty) Text(l10n.body.measurementsHint, style: TextStyle(fontSize: 13, color: c.muted, height: 1.35)),
            for (final m in measured) _row(m, entries, selected: m == selected),
            if (sided) ...[
              const SizedBox(height: 10),
              ChoicePills<Side?>(
                options: const [null, Side.left, Side.right],
                selected: side,
                onSelected: (s) => setState(() => _side = s),
                label: (s) => s == null ? l10n.tracking.bothSides : l10n.tracking.side(s),
              ),
            ],
            if (history.length > 1) ...[
              const SizedBox(height: 10),
              TrendChart<String>(
                key: ValueKey((selected, side)),
                points: [for (final (date, v) in history) TrendPoint(date: date, value: v, data: date)],
                unit: 'cm',
                label: selected!.label.toLowerCase(),
                minPad: 1,
              ),
            ],
            if (entries.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => showSheet<void>(context, title: l10n.body.loggedMeasurements, builder: (_) => const _MeasureHistory()),
                  child: Text(l10n.body.seeRecords),
                ),
              ),
          ]),
        ),
      ]),
    );
  }

  Widget _row(BodyMeasure m, List<MeasurementEntry> entries, {required bool selected}) {
    final c = context.colors;
    final s = measureSummary(entries, m)!;
    final sides = lastSides(entries, m);
    final change = s.change.abs() >= 0.05 ? l10n.body.sinceStart(_signedCm(s.change)) : null;
    return Semantics(
      container: true,
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _selected = m),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(color: selected ? c.primarySoft : null, borderRadius: BorderRadius.circular(10)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.label, style: TextStyle(fontSize: 14.5, color: c.fg)),
                if (sides != null || change != null)
                  Text(
                    [if (sides != null) l10n.tracking.bySide(_cm(sides.left), _cm(sides.right)), ?change?.trim()].join(' · '),
                    style: TextStyle(fontSize: 12, color: c.muted, fontFeatures: tabular),
                  ),
              ]),
            ),
            const SizedBox(width: 8),
            Text('${_cm(s.latest)} cm', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.fgStrong, fontFeatures: tabular)),
          ]),
        ),
      ),
    );
  }
}

typedef _FieldKey = (BodyMeasure, Side?);

class _MeasureForm extends StatefulWidget {
  const _MeasureForm({required this.entries});

  final List<MeasurementEntry> entries;

  @override
  State<_MeasureForm> createState() => _MeasureFormState();
}

class _MeasureFormState extends State<_MeasureForm> {
  static final List<_FieldKey> _keys = [
    for (final m in BodyMeasure.values) ...m.sided ? [(m, Side.left), (m, Side.right)] : [(m, null)],
  ];

  String _date = todayKey();
  late final Map<_FieldKey, TextEditingController> _fields = {for (final k in _keys) k: TextEditingController(text: _saved(k))};
  bool _invalid = false;

  MeasurementEntry? get _existing => widget.entries.where((e) => e.date == _date).firstOrNull;

  /// Lo anotado ese día. Una medida antigua sin lado vale para los dos.
  String _saved(_FieldKey k) {
    final (m, side) = k;
    final e = _existing;
    final v = e?.value(m, side) ?? (side != null && e?.sides[m] == null ? e?.cm[m] : null);
    return v == null ? '' : plainNumber(round1(v));
  }

  double? _previous(_FieldKey k) => (measureSummary(widget.entries, k.$1, k.$2) ?? measureSummary(widget.entries, k.$1))?.latest;

  void _setDate(String date) => setState(() {
        _date = date;
        for (final k in _keys) {
          _fields[k]!.text = _saved(k);
        }
      });

  @override
  void dispose() {
    for (final f in _fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _save() {
    final single = <BodyMeasure, double>{};
    final sides = <BodyMeasure, Map<Side, double>>{};
    for (final MapEntry(key: (m, side), value: f) in _fields.entries) {
      if (f.text.trim().isEmpty) continue;
      final v = parseNum(f.text);
      if (v == null || v < minMeasureCm || v > maxMeasureCm) {
        setState(() => _invalid = true);
        return;
      }
      side == null ? single[m] = round1(v) : (sides[m] ??= {})[side] = round1(v);
    }
    if (single.isEmpty && sides.isEmpty) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.pop(context, MeasurementEntry.of(_date, single, sides));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final width = MediaQuery.textScalerOf(context).scale(84);
    Widget field(_FieldKey k) => NumberField(
          controller: _fields[k],
          width: k.$2 == null ? width : null,
          label: k.$2 == null ? null : l10n.tracking.side(k.$2!),
          spoken: k.$1.label,
          hint: switch (_previous(k)) { final v? => plainNumber(round1(v)), null => 'cm' },
          textAlign: TextAlign.right,
        );
    return ListView(padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom), children: [
      Text(l10n.body.measureHowTo, style: TextStyle(fontSize: 13, color: c.muted, height: 1.35)),
      const SizedBox(height: 4),
      SideBySide(
        Text(l10n.tracking.measuredOn, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
        DateNav(date: _date, past: true, onChanged: _setDate),
      ),
      const SizedBox(height: 8),
      for (final m in BodyMeasure.values)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: () {
            final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.label, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.fgStrong)),
              Text(m.hint, style: TextStyle(fontSize: 12, height: 1.3, color: c.muted)),
            ]);
            if (!m.sided) return Row(children: [Expanded(child: text), const SizedBox(width: 12), field((m, null))]);
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              text,
              const SizedBox(height: 8),
              Row(children: [Expanded(child: field((m, Side.left))), const SizedBox(width: 10), Expanded(child: field((m, Side.right)))]),
            ]);
          }(),
        ),
      if (_invalid)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(l10n.body.measureRange(minMeasureCm.round(), maxMeasureCm.round()), style: TextStyle(fontSize: 13, color: c.danger)),
        ),
      FilledButton(onPressed: _save, child: Text(l10n.common.save)),
    ]);
  }
}

class _MeasureHistory extends ConsumerWidget {
  const _MeasureHistory();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final entries = (ref.watch(measurementsProvider).value ?? const <MeasurementEntry>[]).reversed.toList();
    if (entries.isEmpty) return Center(child: Text(l10n.body.noRecords, style: TextStyle(color: c.muted)));
    String line(MeasurementEntry e, BodyMeasure m) => switch (e.sides[m]) {
          {Side.left: final left, Side.right: final right} => '${m.label} ${l10n.tracking.bySide(_cm(left), _cm(right))}',
          _ => '${m.label} ${_cm(e.cm[m]!)}',
        };
    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
      for (final e in entries)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(capitalize(weekdayDateYear(e.date))),
          subtitle: Text([for (final m in BodyMeasure.values) if (e.cm[m] != null) line(e, m)].join(' · ')),
          trailing: IconButton(
            tooltip: l10n.body.deleteMeasurements(shortDate(e.date)),
            icon: Icon(Icons.delete_outline, color: c.danger),
            onPressed: () async {
              final actions = ref.read(nutritionActionsProvider);
              if (await runGuarded(context, () => actions.deleteMeasurement(e.date)) && context.mounted) {
                showUndo(context, l10n.body.measurementsDeleted(shortDate(e.date)), () => actions.saveMeasurement(e).ignore());
              }
            },
          ),
        ),
    ]);
  }
}
