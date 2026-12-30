import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/strength_providers.dart';
import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../core/common/units.dart';
import '../../core/strength/log_mode.dart';
import '../../core/strength/models.dart';
import '../../core/strength/muscles.dart';
import '../../core/strength/session.dart';
import '../../core/strength/session_tools.dart';
import '../../core/strength/stats.dart';
import '../../core/strength/weights.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import '../muscles/session_muscles.dart';
import 'exercise_block.dart';
import 'exercise_note_sheet.dart';
import 'exercise_picker.dart';
import 'log_sheets.dart';
import 'routine_list.dart';
import 'start_workout.dart';
import 'unit_sheets.dart';

class RoutineEditorPage extends ConsumerWidget {
  const RoutineEditorPage({super.key, required this.id});

  /// "nueva" para crear.
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncView(ref.watch(strengthDataProvider), builder: (data) {
      final routine = id == 'nueva' ? null : data.routines.where((r) => r.id == id).firstOrNull;
      // Borrada (aquí o en otro dispositivo): de vuelta a Fuerza, nunca una pantalla vacía.
      if (id != 'nueva' && routine == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) context.go('/fuerza');
        });
        return Scaffold(body: LoadingView(text: l10n.strength.routineNotFound));
      }
      return _RoutineEditor(key: ValueKey(routine?.id ?? 'nueva'), routine: routine, data: data);
    });
  }
}

class _Block {
  _Block(this.exerciseId, this.sets, this.restSec, this.how, {this.explicitUnit = false, this.explicitMode = false, this.group}) : key = newKey();

  /// Superserie (ver RoutineExercise.group).
  String? group;

  final String key;
  String exerciseId;
  List<SetRow> sets;
  int restSec;

  /// Unidad de los pesos escritos (la de la máquina), modo y mancuernas.
  ExerciseSetup how;

  /// La rutina ya indicaba la unidad o el modo, o el usuario los cambió: se guarda con ellos.
  bool explicitUnit;
  bool explicitMode;

  WeightUnit get unit => how.unit;

  /// Sabe leer y escribir las dos columnas según cómo se anota.
  DraftExercise get draft => DraftExercise(key: key, exerciseId: exerciseId, sets: const [], restSec: restSec, unit: how.unit, mode: how.mode, pair: how.pair, sum: how.sum);
}

SetRow _row(SetType type, String kg, String reps) => SetRow(key: newKey(), type: type, kg: kg, reps: reps);

/// Una serie guardada, como se escribe en este ejercicio.
SetRow _rowOf(StrengthSet s, DraftExercise e) => _row(
      s.type,
      switch (s.first(e.mode)) { final v? => e.showFirst(v), null => '' },
      e.mode.countsReps ? formatRepsRange(s.reps, s.repsMax) : (switch (s.second(e.mode)) { final v? => e.showSecond(v), null => '' }),
    );

class _RoutineEditor extends ConsumerStatefulWidget {
  const _RoutineEditor({super.key, required this.routine, required this.data});

  final Routine? routine;
  final StrengthData data;

  @override
  ConsumerState<_RoutineEditor> createState() => _RoutineEditorState();
}

class _RoutineEditorState extends ConsumerState<_RoutineEditor> {
  late final _name = TextEditingController(text: widget.routine?.name ?? '');
  late final _note = TextEditingController(text: widget.routine?.note ?? '');
  late String _folder = widget.routine?.folder ?? '';
  late final WeightUnit _preferred = ref.read(weightUnitProvider);

  late final List<_Block> _blocks = [
    for (final e in widget.routine?.exercises ?? const <RoutineExercise>[])
      () {
        // La rutina no depende del gimnasio de hoy: manda lo que ella dice.
        final how = _setup(e.exerciseId, unit: e.unit, mode: e.mode);
        final b = _Block(e.exerciseId, const [], e.restSec ?? defaultRestSec, how, explicitUnit: e.unit != null, explicitMode: e.mode != null, group: e.group);
        return b..sets = [for (final s in e.sets) _rowOf(s, b.draft)];
      }(),
  ];

  ExerciseSetup _setup(String id, {WeightUnit? unit, LogMode? mode}) => setupFor(
        id,
        widget.data.exercise(id),
        workouts: widget.data.workouts,
        prefs: ref.read(exercisePrefsProvider),
        preferred: _preferred,
        routineUnit: unit,
        routineMode: mode,
      );
  bool _saving = false;

  /// Todo lo que se puede cambiar, como texto: si es igual a lo inicial, no hay nada que perder.
  String _snapshot() => jsonEncode([
        _name.text.trim(), _note.text.trim(), _folder,
        for (final b in _blocks) [
          b.exerciseId, b.restSec, b.unit.name, b.group, b.how.mode.name,
          for (final s in b.sets) [s.type.name, s.kg.trim(), s.reps.trim()],
        ],
      ]);

  late final String _initial = _snapshot();

  @override
  void initState() {
    super.initState();
    _initial; // se toma al abrir, antes de cualquier cambio
  }

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  bool get _valid => _name.text.trim().isNotEmpty && _blocks.isNotEmpty && _blocks.every((b) => b.sets.isNotEmpty);

  List<RoutineExercise> _toExercises() => [
        for (final b in _blocks)
          RoutineExercise(
              exerciseId: b.exerciseId,
              restSec: b.restSec,
              unit: b.explicitUnit || b.unit != _preferred ? b.unit : null,
              mode: b.explicitMode || b.how.mode != defaultLogMode(widget.data.exercise(b.exerciseId)) ? b.how.mode : null,
              // Un grupo de uno no es superserie.
              group: b.group != null && _blocks.where((x) => x.group == b.group).length > 1 ? b.group : null,
              sets: [
            for (final s in b.sets)
              () {
                final e = b.draft;
                final reps = e.mode.countsReps ? parseRepsRange(s.reps) : (min: e.readSecond(s.reps), max: null);
                return StrengthSet.of(e.mode, type: s.type, first: e.readFirst(s.kg), second: reps.min, secondMax: reps.max);
              }(),
          ]),
      ];

  Future<void> _save({bool start = false}) async {
    setState(() => _saving = true);
    try {
      final exercises = _toExercises();
      final name = _name.text.trim();
      final note = _note.text.trim();
      final id = await ref.read(strengthActionsProvider).saveRoutine(name: name, exercises: exercises, id: widget.routine?.id, note: note, folder: _folder);
      if (!mounted) return;
      showToast(context, l10n.strength.routineSaved);
      if (!start) {
        context.go('/fuerza');
        return;
      }
      final started = await startWorkout(context, ref, routine: Routine(id: id, name: name, exercises: exercises, note: note, folder: _folder), replace: true);
      // Prefirió seguir como estaba: la rutina ya quedó guardada.
      if (!started && mounted) context.go('/fuerza');
    } on Object catch (e) {
      if (!mounted) return;
      showToast(context, errorMessage(e), error: true);
      setState(() => _saving = false);
    }
  }

  Future<void> _switchUnit(_Block b, WeightUnit to) async {
    var convert = false;
    if (b.sets.any((s) => parseAmount(s.kg) != null)) {
      final answer = await askUnitSwitch(context, to: to);
      if (answer == null) return;
      convert = answer;
    }
    setState(() {
      if (convert) {
        b.sets = [
          for (final s in b.sets)
            switch (parseAmount(s.kg)) {
              final v? => SetRow(key: s.key, type: s.type, kg: plainNumber(round1(convertWeight(v, b.unit, to))), reps: s.reps),
              null => s,
            },
        ];
      }
      b.how = ExerciseSetup(unit: to, mode: b.how.mode, pair: b.how.pair, sum: b.how.sum);
      b.explicitUnit = true;
    });
  }

  /// Los textos de la tabla después de un cambio que los relee (modo o mancuernas).
  void _apply(_Block b, DraftExercise Function(DraftExercise e) change) {
    final next = change(b.draft.withSets([for (final s in b.sets) DraftSet(key: s.key, type: s.type, kg: s.kg, reps: s.reps)]));
    b.how = ExerciseSetup(unit: next.unit, mode: next.mode, pair: next.pair, sum: next.sum);
    b.sets = [for (final s in next.sets) SetRow(key: s.key, type: s.type, kg: s.kg, reps: s.reps)];
  }

  Future<void> _logMode(_Block b, String name) async {
    final choice = await chooseLogMode(
      context,
      exerciseId: b.exerciseId,
      name: name,
      exercise: widget.data.exercise(b.exerciseId),
      current: LogChoice(b.how.mode, pair: b.how.pair, sum: b.how.sum),
    );
    if (choice == null || !mounted) return;
    final sum = choice.pair ? choice.sum : ref.read(exercisePrefsProvider).sumDumbbells;
    final pairChanged = choice.pair != b.how.pair;
    setState(() {
      if (choice.mode != b.how.mode) b.explicitMode = true;
      _apply(b, (e) => e.withMode(choice.mode).withPair(pair: choice.pair, sum: sum));
      for (final other in _blocks) {
        if (other != b && other.how.pair) _apply(other, (e) => e.withPair(pair: true, sum: sum));
      }
    });
    final actions = ref.read(gymActionsProvider);
    await runGuarded(context, () async {
      if (pairChanged) await actions.setMode(b.exerciseId, choice.mode, pair: choice.pair);
      if (choice.pair && sum != ref.read(exercisePrefsProvider).sumDumbbells) await actions.setSumDumbbells(sum);
    });
  }

  Future<void> _replace(_Block b) async {
    final from = widget.data.exercise(b.exerciseId);
    final others = {for (final x in _blocks) x.exerciseId};
    final to = from == null ? await pickExercise(context, selected: others.toList(), title: l10n.gym.replaceTitle) : await pickReplacement(context, ref, from, exclude: others);
    if (to == null || !mounted) return;
    setState(() {
      b.exerciseId = to.id;
      b.how = _setup(to.id);
      b.explicitUnit = b.explicitMode = false;
      // Las repeticiones sirven de objetivo; los pesos eran del otro ejercicio.
      b.sets = [for (final s in b.sets) SetRow(key: s.key, type: s.type, kg: '', reps: b.how.mode.countsReps ? s.reps : '')];
    });
  }

  Future<void> _reorder() async {
    final labels = groupLabels([for (final x in _blocks) x.group]);
    final keys = await reorderExercises(context, [
      for (final (i, b) in _blocks.indexed)
        OrderItem(key: b.key, name: widget.data.nameOf(b.exerciseId), exercise: widget.data.exercise(b.exerciseId), detail: l10n.strength.setCount(b.sets.length), group: labels[i]),
    ]);
    if (keys == null || !mounted) return;
    setState(() {
      _blocks.sort((a, b) => keys.indexOf(a.key).compareTo(keys.indexOf(b.key)));
      // Una superserie se hace seguida: el que quedó lejos de su grupo sale de él.
      for (var i = 0; i < _blocks.length; i++) {
        final g = _blocks[i].group;
        if (g == null) continue;
        final near = (i > 0 && _blocks[i - 1].group == g) || (i + 1 < _blocks.length && _blocks[i + 1].group == g);
        if (!near) _blocks[i].group = null;
      }
    });
  }

  Future<void> _add() async {
    final chosen = await pickExercises(context, selected: [for (final b in _blocks) b.exerciseId]);
    if (chosen == null || chosen.isEmpty || !mounted) return;
    final workouts = widget.data.workouts;
    setState(() {
      for (final e in chosen) {
        final b = _Block(e.id, const [], restForNewExercise(e.id, workouts), _setup(e.id));
        final last = lastSetsFor(workouts, e.id);
        b.sets = last != null && last.isNotEmpty ? [for (final s in last) _rowOf(s, b.draft)] : [for (var k = 0; k < 3; k++) _row(SetType.normal, '', '')];
        _blocks.add(b);
      }
    });
  }

  /// Primero se vuelve a Fuerza y después se borra: si se borrara antes, la
  /// rutina desaparece de los datos mientras el editor sigue abierto y la
  /// pantalla quedaba vacía (en negro) sin volver.
  Future<void> _delete() async {
    final r = widget.routine!;
    final del = deleteRoutineWithUndo(context, ref, r);
    context.go('/fuerza');
    await del;
  }

  @override
  Widget build(BuildContext context) => UnsavedGuard(section: '/fuerza', dirty: !_saving && _snapshot() != _initial, child: _body(context));

  Widget _body(BuildContext context) {
    final c = context.colors;
    final data = widget.data;
    return PageBody(gap: 12, bottomPadding: 48, children: [
      PageHeader(
        title: widget.routine != null ? l10n.strength.editRoutine : l10n.strength.newRoutine,
        onBack: () => Navigator.of(context).maybePop(),
        actions: [
          if (widget.routine != null) IconButton(tooltip: l10n.strength.deleteRoutine, onPressed: _delete, icon: Icon(Icons.delete_outline, color: c.danger)),
          IconButton.filledTonal(tooltip: l10n.strength.saveAndStart, onPressed: _valid && !_saving ? () => _save(start: true) : null, icon: const Icon(Icons.play_arrow)),
          const SizedBox(width: 4),
          FilledButton(onPressed: _valid && !_saving ? _save : null, child: Text(l10n.common.save)),
        ],
      ),
      AppCard(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: _name,
            maxLength: 60,
            autofocus: widget.routine == null,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: l10n.strength.routineName, hintText: l10n.strength.routineNameExample, counterText: ''),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _note,
            maxLength: 300,
            minLines: 1,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: l10n.gym.routineNote, hintText: l10n.gym.routineNoteExample, counterText: ''),
          ),
          const SizedBox(height: 2),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () async {
              final folder = await chooseFolder(context, ref, _folder);
              if (folder != null && mounted) setState(() => _folder = folder);
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(children: [
                Icon(Icons.folder_outlined, size: 20, color: c.muted),
                const SizedBox(width: 10),
                Text('${l10n.gym.folder}: ', style: TextStyle(fontSize: 14, color: c.muted)),
                Expanded(child: Text(_folder.isEmpty ? l10n.gym.noFolder : _folder, style: TextStyle(fontSize: 14, color: c.fgStrong))),
                Icon(Icons.expand_more, color: c.faint),
              ]),
            ),
          ),
        ]),
      ),
      if (_blocks.isEmpty)
        AppCard(
          child: EmptyState(
            icon: Icons.fitness_center,
            title: l10n.strength.addExercisesToRoutine,
            message: l10n.strength.routineHint,
          ),
        ),
      for (var i = 0; i < _blocks.length; i++)
        () {
          final b = _blocks[i];
          final labels = groupLabels([for (final x in _blocks) x.group]);
          final last = lastSetsFor(data.workouts, b.exerciseId);
          final types = b.sets.map((s) => s.type).toList();
          final draft = b.draft;
          final name = data.nameOf(b.exerciseId);
          return ExerciseBlock(
            key: ValueKey(b.key),
            index: i,
            total: _blocks.length,
            exercise: data.exercise(b.exerciseId),
            name: name,
            rows: b.sets,
            ranges: true,
            previous: [
              for (var j = 0; j < b.sets.length; j++)
                switch (matchPrevious(last, types, j)) {
                  final p? when p.first(draft.mode) != null || p.second(draft.mode) != null => PreviousSet(
                      formatStrengthSet(p, unit: b.unit, mode: draft.mode, factor: draft.sum ? 2 : 1),
                      kg: switch (p.first(draft.mode)) { final v? => draft.showFirst(v), null => '' },
                      reps: switch (p.second(draft.mode)) { final v? => draft.showSecond(v), null => '' },
                    ),
                  _ => null,
                },
            ],
            unit: b.unit,
            onUnitChange: (to) => _switchUnit(b, to),
            mode: b.how.mode,
            pair: b.how.pair,
            sum: b.how.sum,
            onMode: () => _logMode(b, name),
            onReplace: () => _replace(b),
            onReorder: _reorder,
            onChange: (j, p) => setState(() {
              final s = b.sets[j];
              b.sets = [...b.sets]..[j] = SetRow(key: s.key, type: p.type ?? s.type, kg: p.kg ?? s.kg, reps: p.reps ?? s.reps);
            }),
            onRemoveSet: (j) => setState(() => b.sets = [...b.sets]..removeAt(j)),
            onAddSet: () => setState(() {
              final prev = b.sets.lastWhere((s) => s.type != SetType.drop, orElse: () => _row(SetType.normal, '', ''));
              final type = prev.type == SetType.warmup || b.sets.lastOrNull?.type == SetType.drop ? SetType.normal : prev.type;
              b.sets = [...b.sets, _row(type, prev.kg, prev.reps)];
            }),
            onAddDrop: (j) => setState(() {
              final at = dropInsertIndex(types, j);
              // Los discos se bajan por mancuerna, aunque se escriba la suma.
              final factor = b.how.sum ? 2.0 : 1.0;
              final before = parseAmount(b.sets[at - 1].kg);
              final drop = b.how.mode == LogMode.plates ? null : dropWeight(before == null ? null : before / factor, b.unit);
              b.sets = [...b.sets]..insert(at, _row(SetType.drop, drop == null ? '' : plainNumber(drop * factor), ''));
            }),
            restSec: b.restSec,
            onRestChange: (sec) => setState(() => b.restSec = sec),
            onRemove: () => setState(() => _blocks.removeAt(i)),
            userNote: ref.watch(exerciseNotesProvider).value?[b.exerciseId],
            onEditNote: () => editExerciseNote(context, ref, exerciseId: b.exerciseId, name: name),
            groupLabel: labels[i],
            onJoinNext: () => setState(() {
              final next = _blocks[i + 1];
              final group = b.group ?? next.group ?? newKey();
              final old = next.group;
              for (final x in _blocks) {
                if (old != null && x.group == old) x.group = group;
              }
              b.group = group;
              next.group = group;
            }),
            onLeaveGroup: () => setState(() {
              final group = b.group;
              b.group = null;
              final rest = _blocks.where((x) => x.group == group).toList();
              if (rest.length == 1) rest.single.group = null;
            }),
          );
        }(),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: Text(l10n.gym.addExercises),
      ),
      SessionMuscles(
        title: l10n.muscles.works,
        sets: sumMuscleSets([for (final b in _blocks) (b.exerciseId, b.sets.where((s) => s.type != SetType.warmup).length)], data.exercise),
      ),
    ]);
  }
}
