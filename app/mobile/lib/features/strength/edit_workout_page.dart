/// Corregir una sesión guardada (R23.1): nombre, fecha, horas, nota y series. Si el cambio
/// quita una marca o un rango, lo dice antes de guardar.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/strength_providers.dart';
import '../../app/theme.dart';
import '../../core/awards/ranks.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../core/common/units.dart';
import '../../core/strength/catalog.dart';
import '../../core/strength/history.dart';
import '../../core/strength/log_mode.dart';
import '../../core/strength/models.dart';
import '../../core/strength/session.dart';
import '../../core/strength/session_tools.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'exercise_block.dart';
import 'exercise_picker.dart';
import 'log_sheets.dart';
import 'unit_sheets.dart';

/// Las marcas y rangos que se pierden, en pocas líneas.
String lostMarksText(List<LostMark> lost, {double Function(String exerciseId)? factorOf}) {
  String mark(LostMark m) {
    final r = m.records!;
    final factor = factorOf?.call(r.exerciseId) ?? 1;
    String? value(double v) => v <= 0
        ? null
        : switch (m.kind!) {
            LostRecord.weight || LostRecord.oneRepMax => formatWeight(round1(v) * factor, r.unit),
            LostRecord.reps => l10n.common.reps(plainNumber(v)),
            LostRecord.time => secondsText(v),
            LostRecord.distance => '${plainNumber(v)} m',
            LostRecord.plates => l10n.gym.plateN(plainNumber(v)).toLowerCase(),
          };
    return l10n.gym.lostRecord(m.kind!, m.name, value(m.before) ?? '0', value(m.after));
  }

  String rank(LostMark m) => l10n.gym.lostRank(
        m.part == generalKey ? l10n.awards.general : muscleGroups.firstWhere((g) => g.id == m.part).label,
        l10n.awards.rank(m.rankBefore!),
        l10n.awards.rank(m.rankAfter!),
      );
  const max = 5;
  return [
    l10n.gym.lostTitle,
    for (final m in lost.take(max)) m.kind == null ? rank(m) : mark(m),
    if (lost.length > max) l10n.gym.andOthers(lost.length - max),
  ].join('\n');
}

class EditWorkoutPage extends ConsumerWidget {
  const EditWorkoutPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        body: AsyncView(ref.watch(strengthDataProvider), builder: (data) {
          final w = data.workouts.where((w) => w.id == id).firstOrNull;
          if (w == null) return LoadingView(text: l10n.strength.workoutNotFound);
          return _Editor(key: ValueKey(id), workout: w, data: data);
        }),
      );
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({super.key, required this.workout, required this.data});

  final Workout workout;
  final StrengthData data;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  double _factorOf(WorkoutExercise e) => ref.read(exercisePrefsProvider).factorOf(e.exerciseId, widget.data.exercise(e.exerciseId));

  late ActiveWorkout _draft = draftOf(widget.workout, factorOf: _factorOf);
  late final _name = TextEditingController(text: widget.workout.name);
  late final _note = TextEditingController(text: widget.workout.note);
  late DateTime _start = DateTime.fromMillisecondsSinceEpoch(widget.workout.startedAt);
  late DateTime _end = DateTime.fromMillisecondsSinceEpoch(widget.workout.finishedAt);
  bool _dirty = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  void _change(ActiveWorkout Function(ActiveWorkout w) fn) => setState(() {
        _dirty = true;
        _draft = fn(_draft);
      });

  void _exercise(String key, DraftExercise Function(DraftExercise e) fn) =>
      _change((w) => w.copyWith(exercises: [for (final e in w.exercises) e.key == key ? fn(e) : e]));

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final day = await pickDate(context, initial: _start, first: DateTime(2000), last: now);
    if (day == null) return;
    setState(() {
      final length = _end.difference(_start);
      _start = DateTime(day.year, day.month, day.day, _start.hour, _start.minute);
      _end = _start.add(length);
      _dirty = true;
    });
  }

  Future<void> _pickStart() async {
    final minutes = await pickTime(context, minutes: _start.hour * 60 + _start.minute, title: l10n.gym.startTime);
    if (minutes == null) return;
    setState(() {
      // La duración se mantiene: lo que se corrige es a qué hora fue.
      final length = _end.difference(_start);
      _start = DateTime(_start.year, _start.month, _start.day, 0, minutes);
      _end = _start.add(length);
      _dirty = true;
    });
  }

  Future<void> _pickEnd() async {
    final minutes = await pickTime(context, minutes: _end.hour * 60 + _end.minute, title: l10n.gym.endTime);
    if (minutes == null) return;
    setState(() {
      final same = DateTime(_start.year, _start.month, _start.day, 0, minutes);
      // Una hora anterior a la de inicio es del día siguiente.
      _end = same.isAfter(_start) ? same : DateTime(_start.year, _start.month, _start.day + 1, 0, minutes);
      _dirty = true;
    });
  }

  Future<void> _save() async {
    final data = widget.data;
    final edited = editedWorkout(
      widget.workout,
      _draft.copyWith(name: _name.text, note: _note.text),
      nameOf: data.nameOf,
      bodyKg: ref.read(bodyKgProvider),
      factorOf: _factorOf,
    );
    if (edited.exercises.isEmpty) {
      showToast(context, l10n.gym.noSets, error: true);
      return;
    }
    final moved = _start.millisecondsSinceEpoch != widget.workout.startedAt || _end.millisecondsSinceEpoch != widget.workout.finishedAt;
    final w = moved ? movedWorkout(edited, start: _start, minutes: (_end.difference(_start).inSeconds / 60).round()) : edited;
    final lost = ref.read(lostByChangeProvider)([for (final x in data.workouts) x.id == w.id ? w : x]);
    if (lost.isNotEmpty) {
      final ok = await confirm(context, lostMarksText(lost, factorOf: (id) => ref.read(loadFactorProvider(id))), accept: l10n.gym.saveAnyway, destructive: true);
      if (!ok || !mounted) return;
    }
    setState(() => _saving = true);
    final ok = await runGuarded(context, () => ref.read(strengthActionsProvider).restoreWorkout(w), success: l10n.gym.workoutSaved);
    if (!mounted) return;
    if (!ok) return setState(() => _saving = false);
    context.canPop() ? context.pop() : context.go('/fuerza/historial/${w.id}');
  }

  Future<void> _switchUnit(DraftExercise ex, WeightUnit to) async {
    final convert = await askUnitSwitch(context, to: to);
    if (convert != null) _exercise(ex.key, (e) => switchUnit(e, to, convert: convert));
  }

  Future<void> _logMode(DraftExercise ex, String name) async {
    final choice = await chooseLogMode(
      context,
      exerciseId: ex.exerciseId,
      name: name,
      exercise: widget.data.exercise(ex.exerciseId),
      current: LogChoice(ex.mode, pair: ex.pair, sum: ex.sum),
    );
    if (choice != null) _exercise(ex.key, (e) => e.withMode(choice.mode).withPair(pair: choice.pair, sum: choice.sum));
  }

  Future<void> _add() async {
    final chosen = await pickExercises(context, selected: [for (final e in _draft.exercises) e.exerciseId]);
    if (chosen == null || chosen.isEmpty || !mounted) return;
    final setup = ref.read(setupForProvider);
    _change((w) => w.copyWith(exercises: [
          ...w.exercises,
          for (final e in chosen) newDraftExercise(e.id, widget.data.workouts, setup(e.id)).withSets([DraftSet(key: newKey(), done: true)]),
        ]));
  }

  @override
  Widget build(BuildContext context) => UnsavedGuard(section: '/fuerza/historial', dirty: _dirty && !_saving, child: _body(context));

  Widget _body(BuildContext context) {
    final c = context.colors;
    final t = l10n.gym;
    final labels = groupLabels([for (final e in _draft.exercises) e.group]);
    final minutes = (_end.difference(_start).inSeconds / 60).round();
    Widget row(IconData icon, String label, String value, VoidCallback onTap) => InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(children: [
                Icon(icon, size: 20, color: c.muted),
                const SizedBox(width: 12),
                Expanded(
                  child: SideBySide(
                    gap: 8,
                    Text(label, style: TextStyle(fontSize: 14, color: c.fg)),
                    Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.primary, fontFeatures: tabular)),
                  ),
                ),
              ]),
            ),
          ),
        );
    return PageBody(gap: 12, bottomPadding: 48, children: [
      PageHeader(
        title: t.editWorkoutTitle,
        onBack: () => Navigator.of(context).maybePop(),
        actions: [FilledButton(onPressed: _saving || !_dirty ? null : _save, child: Text(l10n.common.save))],
      ),
      AppCard(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: _name,
            maxLength: 60,
            onChanged: (_) => setState(() => _dirty = true),
            decoration: InputDecoration(labelText: t.workoutName, counterText: ''),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _note,
            minLines: 1,
            maxLines: 5,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() => _dirty = true),
            decoration: InputDecoration(labelText: t.sessionNote, hintText: t.sessionNoteExample, counterText: ''),
          ),
        ]),
      ),
      CardList(children: [
        row(Icons.calendar_today, l10n.common.date, capitalize(longDate(toDateKey(_start))), _pickDay),
        row(Icons.play_arrow, t.startTime, clockAt(_start.millisecondsSinceEpoch), _pickStart),
        row(Icons.stop, t.endTime, '${clockAt(_end.millisecondsSinceEpoch)} · ${formatDuration(minutes)}', _pickEnd),
      ]),
      for (final (i, ex) in _draft.exercises.indexed)
        () {
          final name = widget.data.nameOf(ex.exerciseId, widget.workout.exercises.where((e) => e.exerciseId == ex.exerciseId).firstOrNull?.name);
          return ExerciseBlock(
            key: ValueKey(ex.key),
            index: i,
            total: _draft.exercises.length,
            exercise: widget.data.exercise(ex.exerciseId),
            name: name,
            rows: [for (final s in ex.sets) SetRow(key: s.key, type: s.type, kg: s.kg, reps: s.reps, reserve: s.reserve)],
            unit: ex.unit,
            onUnitChange: (to) => _switchUnit(ex, to),
            mode: ex.mode,
            pair: ex.pair,
            sum: ex.sum,
            onMode: () => _logMode(ex, name),
            onChange: (j, p) => _exercise(ex.key, (e) => e.withSets([for (var k = 0; k < e.sets.length; k++) k == j ? e.sets[k].copyWith(type: p.type, kg: p.kg, reps: p.reps) : e.sets[k]])),
            onRemoveSet: (j) => _exercise(ex.key, (e) => e.withSets([...e.sets]..removeAt(j))),
            onAddSet: () => _exercise(ex.key, (e) {
              final last = e.sets.lastOrNull;
              return e.withSets([...e.sets, DraftSet(key: newKey(), type: last?.type == SetType.warmup || last == null ? SetType.normal : last.type, kg: last?.kg ?? '', reps: last?.reps ?? '', done: true)]);
            }),
            onAddDrop: (j) => _exercise(ex.key, (e) => e.withSets([for (final s in insertDrop(e.sets, j, unit: e.unit, factor: e.sum ? 2 : 1)) s.done ? s : s.copyWith(done: true)])),
            restSec: ex.restSec,
            onRestChange: (sec) => _exercise(ex.key, (e) => e.withRest(sec)),
            groupLabel: labels[i],
            onJoinNext: () => _change((w) => w.copyWith(exercises: joinWithNext(w.exercises, i))),
            onLeaveGroup: () => _change((w) => w.copyWith(exercises: leaveGroup(w.exercises, i))),
            onRemove: () {
              HapticFeedback.lightImpact();
              _change((w) => w.copyWith(exercises: [for (final e in w.exercises) if (e.key != ex.key) e]));
            },
          );
        }(),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: Text(t.addExercises),
      ),
    ]);
  }
}
