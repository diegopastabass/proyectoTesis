/// Traer el historial de otra app (R23.9): elegir o pegar el CSV, revisar qué trae, decir a
/// qué ejercicio corresponde cada nombre dudoso y guardarlo. Lo último traído se puede quitar.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/common/units.dart';
import '../../core/strength/import_csv.dart';
import '../../core/strength/models.dart';
import '../../data/repositories.dart' show SettingsDoc;
import '../../l10n/l10n.dart';
import '../../platform/platform_providers.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'exercise_form.dart';
import 'exercise_picker.dart';
import 'exercise_widgets.dart';

class ImportPage extends ConsumerStatefulWidget {
  const ImportPage({super.key});

  @override
  ConsumerState<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends ConsumerState<ImportPage> {
  final _paste = TextEditingController();
  String? _text;
  ImportFile? _file;
  String? _error;
  late WeightUnit _unit = ref.read(weightUnitProvider);

  /// Nombre en el archivo → ejercicio elegido (null = no se trae).
  Map<String, String?> _matches = {};

  /// Los que no se reconocieron con seguridad.
  List<String> _doubtful = const [];

  /// Guardadas hasta ahora; null si no se está guardando.
  int? _progress;

  @override
  void dispose() {
    _paste.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    String? text;
    final ok = await runGuarded(context, () async => text = await ref.read(deviceServiceProvider).pickTextFile());
    if (ok && text != null && mounted) _read(text!);
  }

  void _read(String text) {
    final catalog = ref.read(exercisesProvider).value;
    if (catalog == null) return;
    try {
      final file = readImport(text, unit: _unit);
      final found = {for (final n in file.names.keys) n: matchExercise(n, catalog.exercises, catalog.index)};
      setState(() {
        _text = text;
        _file = file;
        _error = file.workouts.isEmpty ? l10n.gym.importEmpty : null;
        _matches = {for (final e in found.entries) e.key: e.value.exerciseId};
        _doubtful = [for (final e in found.entries) if (!e.value.sure) e.key];
      });
    } on ImportException {
      setState(() {
        _file = null;
        _error = l10n.gym.importUnreadable;
      });
    }
  }

  void _setUnit(WeightUnit u) => setState(() {
        _unit = u;
        // Los pesos se leen de nuevo; lo ya elegido se mantiene.
        _file = readImport(_text!, unit: u);
      });

  Future<void> _import(List<ImportedWorkout> fresh) async {
    final data = ref.read(strengthDataProvider).value;
    if (data == null) return;
    final list = importedWorkouts(fresh, _matches, data.exercise, fallbackName: l10n.strength.workout, unit: _unit);
    if (list.isEmpty) return;
    setState(() => _progress = 0);
    final ok = await runGuarded(
      context,
      () => ref.read(strengthActionsProvider).importWorkouts(list, onProgress: (n) {
        if (mounted) setState(() => _progress = n);
      }),
      success: l10n.gym.imported(list.length),
    );
    if (!mounted) return;
    setState(() => _progress = null);
    if (ok) context.go('/fuerza/historial');
  }

  Future<void> _undo(int count) async {
    if (!await confirm(context, l10n.gym.undoImportAsk(count), accept: l10n.common.undo, destructive: true) || !mounted) return;
    var gone = 0;
    final ok = await runGuarded(context, () async => gone = await ref.read(strengthActionsProvider).undoImport());
    if (ok && mounted) showToast(context, l10n.gym.importUndone(gone));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.gym;
    final device = ref.watch(deviceServiceProvider);
    final last = ref.watch(settingsDocProvider(SettingsDoc.imports)).value ?? const {};
    final lastIds = last['ids'] as List? ?? const [];
    final file = _file;
    return Scaffold(
      appBar: AppBar(title: BarTitle(t.importTitle)),
      body: AsyncView(ref.watch(exercisesProvider), loadingText: l10n.strength.loadingCatalog, builder: (_) {
        if (_progress case final n?) {
          return Center(child: LoadingView(text: t.importing(n, file == null ? n : newOnly(file, ref.read(workoutsProvider).value ?? const []).length)));
        }
        return PageBody(gap: 12, children: [
          if (file == null || file.workouts.isEmpty) ...[
            Text(t.importIntro, style: TextStyle(fontSize: 14, height: 1.4, color: c.fg)),
            AppCard(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.importWhereHevy, style: TextStyle(fontSize: 13, height: 1.4, color: c.muted)),
                const SizedBox(height: 4),
                Text(t.importWhereStrong, style: TextStyle(fontSize: 13, height: 1.4, color: c.muted)),
              ]),
            ),
            if (_error != null) Text(_error!, style: TextStyle(fontSize: 13, height: 1.35, color: c.danger)),
            if (device.picksFiles)
              FilledButton.icon(onPressed: _pick, icon: const Icon(Icons.folder_open), label: Text(t.importPick))
            else
              Text(t.importNotHere, style: TextStyle(fontSize: 13, color: c.muted)),
            AppCard(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TextField(
                  controller: _paste,
                  minLines: 3,
                  maxLines: 8,
                  autocorrect: false,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: t.importPaste, hintText: t.importPasteHint, alignLabelWithHint: true),
                ),
                const SizedBox(height: 8),
                OutlinedButton(onPressed: _paste.text.trim().isEmpty ? null : () => _read(_paste.text), child: Text(t.importRead)),
              ]),
            ),
            if (lastIds.isNotEmpty)
              CardList(children: [
                ListTile(
                  leading: Icon(Icons.undo, color: c.muted),
                  title: Text(t.undoImport),
                  subtitle: Text(
                    t.undoImportHint(lastIds.length, shortDate(toDateKey(DateTime.fromMillisecondsSinceEpoch((last['at'] as num?)?.toInt() ?? 0)))),
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                  onTap: () => _undo(lastIds.length),
                ),
              ]),
          ] else
            ..._review(file),
        ]);
      }),
    );
  }

  List<Widget> _review(ImportFile file) {
    final c = context.colors;
    final t = l10n.gym;
    final byId = ref.watch(exercisesProvider).value!.byId;
    final fresh = newOnly(file, ref.watch(workoutsProvider).value ?? const []);
    final repeated = file.workouts.length - fresh.length;
    final names = file.names;
    final missing = names.keys.where((n) => _matches[n] == null).length;
    String day(DateTime d) => '${shortDate(toDateKey(d))} ${d.year}';
    return [
      AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.importFound(t.sourceName(file.source), file.workouts.length), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.3, color: c.fgStrong)),
          const SizedBox(height: 2),
          Text(t.importRange(day(file.workouts.first.start), day(file.workouts.last.start)), style: TextStyle(fontSize: 13, color: c.muted)),
          Text(t.importKnown(names.length - _doubtful.length), style: TextStyle(fontSize: 13, color: c.muted)),
          if (repeated > 0) Text(t.importRepeated(repeated), style: TextStyle(fontSize: 13, height: 1.35, color: c.fg)),
          if (file.skipped > 0) Text(t.importSkipped(file.skipped), style: TextStyle(fontSize: 13, height: 1.35, color: c.warning)),
        ]),
      ),
      if (!file.unitKnown)
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.importUnit, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
            Text(t.importUnitHint, style: TextStyle(fontSize: 12.5, color: c.muted)),
            const SizedBox(height: 8),
            AppSegmented<WeightUnit>(
              value: _unit,
              segments: {WeightUnit.kg: Text(l10n.settings.kilos), WeightUnit.lb: Text(l10n.settings.pounds)},
              onChanged: _setUnit,
            ),
          ]),
        ),
      if (_doubtful.isNotEmpty)
        CardList(header: CardHeader(t.importMatches), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: Text(t.importMatchesHint(_doubtful.length), style: TextStyle(fontSize: 12.5, height: 1.35, color: c.muted)),
          ),
          for (final n in _doubtful)
            () {
              final Exercise? e = _matches[n] == null ? null : byId[_matches[n]];
              return ListTile(
                minTileHeight: 60,
                leading: ExerciseThumb(e, size: 36),
                title: Text(n, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
                subtitle: Text('→ ${e?.name ?? t.importNoMatch}', style: TextStyle(fontSize: 13, color: e == null ? c.warning : c.primary)),
                trailing: IconButton(
                  tooltip: t.importCreate,
                  icon: const Icon(Icons.add),
                  onPressed: () async {
                    final created = await showExerciseForm(context, name: n);
                    if (created != null && mounted) setState(() => _matches = {..._matches, n: created.id});
                  },
                ),
                onTap: () async {
                  final chosen = await pickExercise(context, title: n);
                  if (chosen != null && mounted) setState(() => _matches = {..._matches, n: chosen.id});
                },
              );
            }(),
        ]),
      if (missing > 0) Text(t.importUnmatched(missing), style: TextStyle(fontSize: 13, height: 1.35, color: c.warning)),
      if (fresh.isEmpty)
        Text(t.importNothing, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.muted))
      else
        FilledButton.icon(onPressed: () => _import(fresh), icon: const Icon(Icons.download_done), label: Text(t.importDo(fresh.length))),
      TextButton(onPressed: () => setState(() => _file = null), child: Text(l10n.common.cancel)),
    ];
  }
}
