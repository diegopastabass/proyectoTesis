import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../core/common/units.dart';
import '../../core/strength/models.dart';
import '../../core/strength/muscles.dart';
import '../../core/strength/session.dart';
import '../../core/strength/session_tools.dart';
import '../../core/strength/stats.dart';
import '../../core/strength/weights.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';
import '../muscles/session_muscles.dart';
import 'exercise_block.dart';
import 'exercise_note_sheet.dart';
import 'exercise_widgets.dart';
import 'routine_list.dart';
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
  _Block(this.exerciseId, this.sets, this.restSec, this.unit, {this.explicitUnit = false, this.group}) : key = newKey();

  /// Superserie (ver RoutineExercise.group).
  String? group;

  final String key;
  final String exerciseId;
  List<SetRow> sets;
  int restSec;

  /// Unidad de los pesos escritos (la de la máquina).
  WeightUnit unit;

  /// La rutina ya indicaba la unidad o el usuario la cambió: se guarda con ella.
  bool explicitUnit;
}

SetRow _row(SetType type, String kg, String reps) => SetRow(key: newKey(), type: type, kg: kg, reps: reps);

/// Peso guardado (kg) como texto en la unidad del ejercicio.
String _kgText(double? kg, WeightUnit unit) => kg == null ? '' : plainNumber(displayWeight(kg, unit, decimals: 2));

/// Los pesos se escriben en la unidad del ejercicio y se guardan en kg.
double? _parseKg(String text, WeightUnit unit) => switch (parseAmount(text)) { final v? => toKg(v, unit), null => null };

class _RoutineEditor extends ConsumerStatefulWidget {
  const _RoutineEditor({super.key, required this.routine, required this.data});

  final Routine? routine;
  final StrengthData data;

  @override
  ConsumerState<_RoutineEditor> createState() => _RoutineEditorState();
}

class _RoutineEditorState extends ConsumerState<_RoutineEditor> {
  late final _name = TextEditingController(text: widget.routine?.name ?? '');
  late final WeightUnit _preferred = ref.read(weightUnitProvider);

  WeightUnit _unitFor(String exerciseId) => unitForExercise(exerciseId, widget.data.workouts, fallback: _preferred);

  late final List<_Block> _blocks = [
    for (final e in widget.routine?.exercises ?? const <RoutineExercise>[])
      () {
        final unit = e.unit ?? _unitFor(e.exerciseId);
        return _Block(
          e.exerciseId,
          [for (final s in e.sets) _row(s.type, _kgText(s.kg, unit), formatRepsRange(s.reps, s.repsMax))],
          e.restSec ?? defaultRestSec,
          unit,
          explicitUnit: e.unit != null,
          group: e.group,
        );
      }(),
  ];
  bool _saving = false;

  /// Todo lo que se puede cambiar, como texto: si es igual a lo inicial, no hay nada que perder.
  String _snapshot() => jsonEncode([
        _name.text.trim(),
        for (final b in _blocks) [
          b.exerciseId, b.restSec, b.unit.name, b.group,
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
    super.dispose();
  }

  bool get _valid => _name.text.trim().isNotEmpty && _blocks.isNotEmpty && _blocks.every((b) => b.sets.isNotEmpty);

  List<RoutineExercise> _toExercises() => [
        for (final b in _blocks)
          RoutineExercise(
              exerciseId: b.exerciseId,
              restSec: b.restSec,
              unit: b.explicitUnit || b.unit != _preferred ? b.unit : null,
              // Un grupo de uno no es superserie.
              group: b.group != null && _blocks.where((x) => x.group == b.group).length > 1 ? b.group : null,
              sets: [
            for (final s in b.sets)
              () {
                final reps = parseRepsRange(s.reps);
                return StrengthSet(type: s.type, kg: _parseKg(s.kg, b.unit), reps: reps.min, repsMax: reps.max);
              }(),
          ]),
      ];

  Future<void> _save({bool start = false}) async {
    setState(() => _saving = true);
    try {
      final exercises = _toExercises();
      final name = _name.text.trim();
      final id = await ref.read(strengthActionsProvider).saveRoutine(name: name, exercises: exercises, id: widget.routine?.id);
      if (!mounted) return;
      showToast(context, l10n.strength.routineSaved);
      if (!start) {
        context.go('/fuerza');
        return;
      }
      if (ref.read(activeWorkoutProvider) != null &&
          !await confirm(context, l10n.strength.replaceWorkoutWithRoutine, accept: l10n.common.start, destructive: true)) {
        if (mounted) context.go('/fuerza');
        return;
      }
      final now = DateTime.now().millisecondsSinceEpoch;
      ref.read(activeWorkoutProvider.notifier).set(workoutFromRoutine(Routine(id: id, name: name, exercises: exercises), now, unitFor: _unitFor));
      if (mounted) context.pushReplacement('/fuerza/entrenar');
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
      b.unit = to;
      b.explicitUnit = true;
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
        child: TextField(
          controller: _name,
          maxLength: 60,
          autofocus: widget.routine == null,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: l10n.strength.routineName, hintText: l10n.strength.routineNameExample, counterText: ''),
        ),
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
          return ExerciseBlock(
            key: ValueKey(b.key),
            index: i,
            total: _blocks.length,
            exercise: data.exercise(b.exerciseId),
            name: data.nameOf(b.exerciseId),
            rows: b.sets,
            previous: [for (var j = 0; j < b.sets.length; j++) matchPrevious(last, types, j)],
            unit: b.unit,
            onUnitChange: (to) => _switchUnit(b, to),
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
              final drop = dropWeight(parseAmount(b.sets[at - 1].kg), b.unit);
              b.sets = [...b.sets]..insert(at, _row(SetType.drop, plainNumber(drop), ''));
            }),
            restSec: b.restSec,
            onRestChange: (sec) => setState(() => b.restSec = sec),
            onMove: (d) => setState(() => _blocks.insert(i + d, _blocks.removeAt(i))),
            onRemove: () => setState(() => _blocks.removeAt(i)),
            userNote: ref.watch(exerciseNotesProvider).value?[b.exerciseId],
            onEditNote: () => editExerciseNote(context, ref, exerciseId: b.exerciseId, name: data.nameOf(b.exerciseId)),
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
        onPressed: () async {
          final exercise = await pickExercise(context, selected: _blocks.map((b) => b.exerciseId).toList());
          if (exercise == null) return;
          final last = lastSetsFor(data.workouts, exercise.id);
          final unit = _unitFor(exercise.id);
          setState(() => _blocks.add(_Block(
                exercise.id,
                last != null && last.isNotEmpty
                    ? [for (final s in last) _row(s.type, _kgText(s.kg, unit), plainNumber(s.reps))]
                    : [for (var k = 0; k < 3; k++) _row(SetType.normal, '', '')],
                restForNewExercise(exercise.id, data.workouts),
                unit,
              )));
        },
        icon: const Icon(Icons.add),
        label: Text(l10n.strength.addExercise),
      ),
      SessionMuscles(
        title: l10n.muscles.works,
        sets: sumMuscleSets([for (final b in _blocks) (b.exerciseId, b.sets.where((s) => s.type != SetType.warmup).length)], data.exercise),
      ),
    ]);
  }
}
