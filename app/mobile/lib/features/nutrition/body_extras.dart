/// Progreso corporal además del peso: medidas (perímetros) y fotos de progreso.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/body/measurements.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../ui/format.dart';
import '../../ui/trend_chart.dart';
import '../../ui/widgets.dart';
import '../ai/photo_picker.dart';

String _cm(num v) => formatNumber(v, maxFractionDigits: 1);

String _signedCm(num v) => '${v > 0 ? '+' : v < 0 ? '−' : ''}${_cm(v.abs())}';

// ---------------------------------------------------------------------------
// Medidas
// ---------------------------------------------------------------------------

class MeasurementsCard extends ConsumerStatefulWidget {
  const MeasurementsCard({super.key});

  @override
  ConsumerState<MeasurementsCard> createState() => _MeasurementsCardState();
}

class _MeasurementsCardState extends ConsumerState<MeasurementsCard> {
  BodyMeasure? _selected;

  Future<void> _record(List<MeasurementEntry> entries) async {
    final today = todayKey();
    final existing = entries.where((e) => e.date == today).firstOrNull;
    final latest = {for (final m in BodyMeasure.values) m: measureSummary(entries, m)?.latest};
    final result = await showSheet<MeasurementEntry>(context, title: 'Registrar medidas', builder: (_) => _MeasureForm(date: today, existing: existing, previous: latest));
    if (result == null || !mounted) return;
    await runGuarded(context, () => ref.read(nutritionActionsProvider).saveMeasurement(result), success: 'Medidas guardadas');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final entries = ref.watch(measurementsProvider).value ?? const <MeasurementEntry>[];
    final measured = [for (final m in BodyMeasure.values) if (measureSummary(entries, m) != null) m];
    final selected = measured.contains(_selected) ? _selected! : measured.firstOrNull;
    final history = selected == null ? const <(String, double)>[] : measureHistory(entries, selected);

    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.straighten, size: 18, color: c.primary),
          const SizedBox(width: 8),
          Expanded(child: Text('Medidas', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong))),
          TextButton.icon(onPressed: () => _record(entries), icon: const Icon(Icons.add, size: 18), label: const Text('Registrar')),
        ]),
        if (measured.isEmpty)
          Text('Anota la cintura, cadera o brazo cada 2–4 semanas: al ganar músculo y perder grasa el peso puede no moverse y las medidas sí.',
              style: TextStyle(fontSize: 12, color: c.muted, height: 1.35))
        else ...[
          const SizedBox(height: 4),
          for (final m in measured)
            () {
              final s = measureSummary(entries, m)!;
              final isSelected = m == selected;
              return InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => _selected = m),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  decoration: BoxDecoration(color: isSelected ? c.primarySoft : null, borderRadius: BorderRadius.circular(8)),
                  child: Row(children: [
                    Expanded(child: Text(m.label, style: TextStyle(fontSize: 14, color: c.fg))),
                    if (s.change.abs() >= 0.05)
                      Text('${_signedCm(s.change)} cm desde el inicio  ', style: TextStyle(fontSize: 11, color: c.faint, fontFeatures: tabular)),
                    Text('${_cm(s.latest)} cm', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong, fontFeatures: tabular)),
                  ]),
                ),
              );
            }(),
          if (history.length > 1) ...[
            const SizedBox(height: 10),
            TrendChart<String>(
              key: ValueKey(selected),
              points: [for (final (date, v) in history) TrendPoint(date: date, value: v, data: date)],
              unit: 'cm',
              label: selected!.label.toLowerCase(),
              minPad: 1,
            ),
          ],
          if (entries.isNotEmpty) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => showSheet<void>(context, title: 'Medidas registradas', builder: (_) => const _MeasureHistory()),
                child: const Text('Ver registros'),
              ),
            ),
          ],
        ],
      ]),
    );
  }
}

class _MeasureForm extends StatefulWidget {
  const _MeasureForm({required this.date, required this.existing, required this.previous});

  final String date;
  final MeasurementEntry? existing;
  final Map<BodyMeasure, double?> previous;

  @override
  State<_MeasureForm> createState() => _MeasureFormState();
}

class _MeasureFormState extends State<_MeasureForm> {
  late final _fields = {
    for (final m in BodyMeasure.values) m: TextEditingController(text: widget.existing?.cm[m] == null ? '' : plainEs(widget.existing!.cm[m])),
  };
  bool _invalid = false;

  @override
  void dispose() {
    for (final f in _fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _save() {
    final cm = <BodyMeasure, double>{};
    for (final MapEntry(key: m, value: f) in _fields.entries) {
      if (f.text.trim().isEmpty) continue;
      final v = parseNum(f.text);
      if (v == null || v < minMeasureCm || v > maxMeasureCm) {
        setState(() => _invalid = true);
        return;
      }
      cm[m] = round1(v);
    }
    if (cm.isEmpty) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.pop(context, MeasurementEntry(date: widget.date, cm: cm));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListView(padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom), children: [
      Text('Medidas de hoy en centímetros. Llena solo las que quieras seguir; mide siempre en el mismo punto y a la misma hora.',
          style: TextStyle(fontSize: 13, color: c.muted, height: 1.35)),
      const SizedBox(height: 12),
      for (final m in BodyMeasure.values)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
                Text(m.hint, style: TextStyle(fontSize: 11, color: c.faint)),
              ]),
            ),
            const SizedBox(width: 12),
            NumberField(controller: _fields[m], width: 96, hint: widget.previous[m] == null ? 'cm' : plainEs(widget.previous[m]), textAlign: TextAlign.right),
            const SizedBox(width: 4),
            Text('cm', style: TextStyle(fontSize: 12, color: c.faint)),
          ]),
        ),
      if (_invalid)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text('Escribe al menos una medida entre ${minMeasureCm.round()} y ${maxMeasureCm.round()} cm.', style: TextStyle(fontSize: 12, color: c.danger)),
        ),
      FilledButton(onPressed: _save, child: const Text('Guardar')),
    ]);
  }
}

class _MeasureHistory extends ConsumerWidget {
  const _MeasureHistory();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final entries = (ref.watch(measurementsProvider).value ?? const <MeasurementEntry>[]).reversed.toList();
    if (entries.isEmpty) return Center(child: Text('Sin registros.', style: TextStyle(color: c.muted)));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
      for (final e in entries)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(capitalize(weekdayDateYear(e.date))),
          subtitle: Text([for (final m in BodyMeasure.values) if (e.cm[m] != null) '${m.label} ${_cm(e.cm[m]!)}'].join(' · ')),
          trailing: IconButton(
            tooltip: 'Eliminar las medidas del ${shortDate(e.date)}',
            icon: Icon(Icons.delete_outline, color: c.danger),
            onPressed: () async {
              final actions = ref.read(nutritionActionsProvider);
              if (await runGuarded(context, () => actions.deleteMeasurement(e.date)) && context.mounted) {
                showUndo(context, 'Medidas del ${shortDate(e.date)} eliminadas', () => actions.saveMeasurement(e).ignore());
              }
            },
          ),
        ),
    ]);
  }
}

// ---------------------------------------------------------------------------
// Fotos de progreso
// ---------------------------------------------------------------------------

class ProgressPhotosCard extends ConsumerWidget {
  const ProgressPhotosCard({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final bytes = await ref.read(photoSourceProvider)(context, title: 'Foto de progreso');
    if (bytes == null || !context.mounted) return;
    await runGuarded(context, () => ref.read(progressPhotosProvider.notifier).add(todayKey(), bytes), success: 'Foto guardada en el teléfono');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final photos = ref.watch(progressPhotosProvider).value ?? const [];
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.photo_library_outlined, size: 18, color: c.primary),
          const SizedBox(width: 8),
          Expanded(child: Text('Fotos de progreso', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong))),
          TextButton.icon(onPressed: () => _add(context, ref), icon: const Icon(Icons.add_a_photo_outlined, size: 18), label: const Text('Agregar')),
        ]),
        Text(
          photos.isEmpty
              ? 'Una foto cada pocas semanas, con la misma luz y postura, muestra cambios que la báscula no ve. Se guardan solo en este teléfono.'
              : 'Se guardan solo en este teléfono, no en la nube.',
          style: TextStyle(fontSize: 12, color: c.muted, height: 1.35),
        ),
        if (photos.isNotEmpty) ...[
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 3 / 4,
            children: [
              for (var i = photos.length - 1; i >= 0; i--)
                Semantics(
                  button: true,
                  label: 'Foto del ${shortDate(photos[i].date)}',
                  child: InkWell(
                    onTap: () => _openViewer(context, i),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Stack(fit: StackFit.expand, children: [
                        Image(image: ResizeImage(photos[i].image, width: 300), fit: BoxFit.cover),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            color: Colors.black45,
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Text(shortDate(photos[i].date), textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.white)),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ),
            ],
          ),
          if (photos.length > 1)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => const _ComparePage())),
                icon: const Icon(Icons.compare, size: 18),
                label: const Text('Comparar antes y ahora'),
              ),
            ),
        ],
      ]),
    );
  }

  void _openViewer(BuildContext context, int index) =>
      Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => _PhotoViewer(initial: index)));
}

/// Fotos a pantalla completa (deslizar para pasar), con borrar y "Deshacer".
class _PhotoViewer extends ConsumerStatefulWidget {
  const _PhotoViewer({required this.initial});

  final int initial;

  @override
  ConsumerState<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends ConsumerState<_PhotoViewer> {
  late final _pages = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photos = ref.watch(progressPhotosProvider).value ?? const [];
    if (photos.isEmpty) return const Scaffold(backgroundColor: Colors.black);
    final i = _index.clamp(0, photos.length - 1);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(capitalize(weekdayDateYear(photos[i].date)), style: const TextStyle(fontSize: 16)),
        actions: [
          IconButton(
            tooltip: 'Eliminar foto',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final photo = photos[i];
              final notifier = ref.read(progressPhotosProvider.notifier);
              final messenger = ScaffoldMessenger.of(context);
              final bytes = await notifier.remove(photo.id);
              if (!context.mounted) return;
              Navigator.pop(context);
              if (bytes != null) {
                messenger.showSnackBar(SnackBar(
                  content: Text('Foto del ${shortDate(photo.date)} eliminada'),
                  duration: const Duration(seconds: 5),
                  persist: false,
                  action: SnackBarAction(label: 'Deshacer', onPressed: () => notifier.add(photo.date, bytes).ignore()),
                ));
              }
            },
          ),
        ],
      ),
      body: PageView.builder(
        controller: _pages,
        itemCount: photos.length,
        onPageChanged: (p) => setState(() => _index = p),
        itemBuilder: (_, p) => InteractiveViewer(child: Center(child: Image(image: photos[p].image, fit: BoxFit.contain))),
      ),
    );
  }
}

/// Primera y última foto lado a lado (se puede elegir cualquier par).
class _ComparePage extends ConsumerStatefulWidget {
  const _ComparePage();

  @override
  ConsumerState<_ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends ConsumerState<_ComparePage> {
  int? _before;
  int? _after;

  @override
  Widget build(BuildContext context) {
    final photos = ref.watch(progressPhotosProvider).value ?? const [];
    if (photos.length < 2) return const Scaffold(backgroundColor: Colors.black);
    final before = (_before ?? 0).clamp(0, photos.length - 1);
    final after = (_after ?? photos.length - 1).clamp(0, photos.length - 1);
    final days = dayIndex(photos[after].date) - dayIndex(photos[before].date);

    Widget side(String label, int index, ValueChanged<int> onPick) => Expanded(
          child: Column(children: [
            Expanded(child: Image(image: photos[index].image, fit: BoxFit.contain)),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(fontSize: 12, color: Colors.white70)),
            DropdownButton<int>(
              value: index,
              dropdownColor: Colors.grey.shade900,
              style: const TextStyle(color: Colors.white),
              underline: const SizedBox.shrink(),
              items: [for (var k = 0; k < photos.length; k++) DropdownMenuItem(value: k, child: Text(shortDate(photos[k].date)))],
              onChanged: (v) => v == null ? null : onPick(v),
            ),
          ]),
        );

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(days > 0 ? 'Antes y ahora · $days días' : 'Antes y ahora', style: const TextStyle(fontSize: 16)),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            side('Antes', before, (v) => setState(() => _before = v)),
            const SizedBox(width: 8),
            side('Ahora', after, (v) => setState(() => _after = v)),
          ]),
        ),
      ),
    );
  }
}
