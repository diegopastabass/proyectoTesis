/// Cierre de la sesión en una sola hoja (R22.11): hora de término, series sin marcar,
/// esfuerzo, nota y cambios a la rutina.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/plan_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/strength/models.dart';
import '../../core/strength/preview.dart';
import '../../core/strength/session.dart';
import '../../core/strength/unit_check.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/rpe.dart';
import '../../ui/widgets.dart';
import 'unit_sheets.dart';

class FinishAnswer {
  const FinishAnswer({required this.end, this.rpe, this.note = '', this.markPending = false, this.fixes = const [], this.updateRoutine = false, this.saveAsRoutine = false});

  /// Hora de término (ms).
  final int end;
  final int? rpe;
  final String note;

  /// Las series sin marcar también se hicieron.
  final bool markPending;

  /// Ejercicios que estaban en la otra unidad.
  final List<UnitSuspicion> fixes;
  final bool updateRoutine;
  final bool saveAsRoutine;
}

/// Lo que quedaría guardado, contando o no las series sin marcar.
typedef DoneSets = List<WorkoutExercise> Function({required bool pending});

/// `now` es la hora de tocar «Terminar». `onNote` va guardando la nota: no se pierde si la
/// hoja se cierra para seguir entrenando.
Future<FinishAnswer?> showFinishSheet(
  BuildContext context, {
  required ActiveWorkout active,
  required int now,
  required double volume,
  required List<UnitSuspicion> suspicions,
  required Routine? routine,
  required DoneSets done,
  required String Function(String id) nameOf,
  required ValueChanged<String> onNote,
}) =>
    showSheet<FinishAnswer>(
      context,
      title: l10n.strength.finishWorkout,
      builder: (_) => _FinishSheet(active: active, now: now, volume: volume, suspicions: suspicions, routine: routine, done: done, nameOf: nameOf, onNote: onNote),
    );

class _FinishSheet extends ConsumerStatefulWidget {
  const _FinishSheet({
    required this.active,
    required this.now,
    required this.volume,
    required this.suspicions,
    required this.routine,
    required this.done,
    required this.nameOf,
    required this.onNote,
  });

  final ActiveWorkout active;
  final int now;
  final double volume;
  final List<UnitSuspicion> suspicions;
  final Routine? routine;
  final DoneSets done;
  final String Function(String id) nameOf;
  final ValueChanged<String> onNote;

  @override
  ConsumerState<_FinishSheet> createState() => _FinishSheetState();
}

class _FinishSheetState extends ConsumerState<_FinishSheet> {
  late final _note = TextEditingController(text: widget.active.note);
  late final int? _lastSet = suggestedEnd(widget.active, widget.now);
  late final bool _forgotten = isForgotten(widget.active, widget.now);

  /// Si la última serie fue hace rato, se propone esa hora. Una sesión olvidada sin horas
  /// parte de una duración razonable.
  late int _end = widget.active.endsAt ?? _lastSet ?? (_forgotten ? widget.active.startedAt + 3600000 : widget.now);
  late final int _pending = pendingSets(widget.active);

  /// ¿Se hicieron las series sin marcar? null = sin responder.
  bool? _didPending;
  bool _missing = false;
  int? _rpe;
  late final _fixes = {for (final s in widget.suspicions) s.exerciseKey};
  bool _update = false;
  bool _saveNew = false;
  final _pendingKey = GlobalKey();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickEnd() async {
    final start = DateTime.fromMillisecondsSinceEpoch(widget.active.startedAt);
    final at = DateTime.fromMillisecondsSinceEpoch(_end);
    final minutes = await pickTime(context, minutes: at.hour * 60 + at.minute, title: l10n.common.whenDidYouFinish);
    if (minutes == null) return;
    // Una hora anterior a la de inicio es del día siguiente: la sesión pasó la medianoche.
    final same = DateTime(start.year, start.month, start.day, 0, minutes);
    final end = same.isBefore(start) ? DateTime(start.year, start.month, start.day + 1, 0, minutes) : same;
    setState(() => _end = end.millisecondsSinceEpoch);
  }

  void _save() {
    if (_pending > 0 && _didPending == null) {
      HapticFeedback.heavyImpact();
      setState(() => _missing = true);
      if (_pendingKey.currentContext case final at?) Scrollable.ensureVisible(at, duration: Motion.medium, alignment: 0.1);
      return;
    }
    Navigator.pop(
      context,
      FinishAnswer(
        end: math.max(widget.active.startedAt, _end),
        rpe: _rpe,
        note: _note.text,
        markPending: _didPending ?? false,
        fixes: [for (final s in widget.suspicions) if (_fixes.contains(s.exerciseKey)) s],
        updateRoutine: _update,
        saveAsRoutine: _saveNew,
      ),
    );
  }

  Widget _title(String text) => Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.colors.fgStrong));

  Widget _time() {
    final c = context.colors;
    final start = widget.active.startedAt;
    String took(int end) => formatDuration(((end - start) / 60000).round());
    final options = <(int, String)>[
      if (_lastSet case final at?) (at, l10n.strength.atLastSet(clockAt(at), took(at))),
      if (_forgotten && _lastSet == null) (start + 3600000, l10n.strength.aboutAnHour),
      if (!_forgotten && _lastSet != null) (widget.now, l10n.strength.atNow(clockAt(widget.now), took(widget.now))),
    ];
    final own = options.isNotEmpty && !options.any((o) => o.$1 == _end);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SideBySide(
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _title(l10n.common.duration),
            Text('${took(_end)} · ${clockAt(start)} – ${clockAt(_end)}', style: TextStyle(fontSize: 13, color: c.muted, fontFeatures: tabular)),
          ]),
          TextButton(onPressed: _pickEnd, child: Text(l10n.gym.changeTime)),
        ),
        if (options.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            _lastSet == null
                ? l10n.strength.startedAt(relativeDay(toDateKey(DateTime.fromMillisecondsSinceEpoch(start))), clockAt(start))
                : l10n.strength.lastSetAgo(formatDuration(((widget.now - _lastSet) / 60000).round())),
            style: TextStyle(fontSize: 12.5, height: 1.35, color: c.warning),
          ),
          RadioGroup<int>(
            groupValue: own ? null : _end,
            onChanged: (v) => setState(() => _end = v ?? _end),
            child: Column(children: [
              for (final (at, text) in options)
                RadioListTile<int>(contentPadding: EdgeInsets.zero, value: at, title: Text(text, style: TextStyle(fontSize: 14, color: c.fg))),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _pendingCard() {
    final c = context.colors;
    final names = [
      for (final e in widget.active.exercises)
        if (e.sets.where((s) => !s.done).length case final n when n > 0) l10n.gym.pendingLine(widget.nameOf(e.exerciseId), n),
    ];
    return AppCard(
      key: _pendingKey,
      borderColor: _missing && _didPending == null ? c.warning : null,
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _title(l10n.gym.pendingTitle(_pending)),
        const SizedBox(height: 2),
        Text(names.join(', '), style: TextStyle(fontSize: 12.5, height: 1.35, color: c.muted)),
        const SizedBox(height: 10),
        AppSegmented<bool>(
          value: _didPending,
          segments: {false: Text(l10n.gym.pendingNo), true: Text(l10n.gym.pendingYes)},
          onChanged: (v) => setState(() => _didPending = v),
        ),
        if (_didPending != null || _missing) ...[
          const SizedBox(height: 6),
          Text(
            switch (_didPending) { null => l10n.gym.pendingAnswer, true => l10n.gym.pendingYesHint, false => l10n.gym.pendingNoHint },
            style: TextStyle(fontSize: 12, height: 1.3, color: _didPending == null ? c.warning : c.muted),
          ),
        ],
      ]),
    );
  }

  Widget? _routineCard() {
    final c = context.colors;
    final r = widget.routine;
    if (r == null) {
      return AppCard(
        child: SwitchListTile.adaptive(
          value: _saveNew,
          onChanged: (v) => setState(() => _saveNew = v),
          title: Text(l10n.gym.saveAsRoutine),
          subtitle: Text(l10n.gym.saveAsRoutineHint, style: TextStyle(fontSize: 12, height: 1.3, color: c.muted)),
        ),
      );
    }
    // Hoy se hizo más suave o con el volumen de la semana: eso no es un cambio de la rutina.
    if (ref.read(tunedRoutineProvider(r.id))?.exercises case final tuned? when !identical(tuned, r.exercises)) return null;
    // Mientras no se responda, se compara con lo planeado: así solo se ve lo que de verdad cambió.
    final diff = routineDiff(r, widget.done(pending: _didPending ?? true));
    if (diff.isEmpty) return null;
    final t = l10n.gym;
    final lines = [
      for (final id in diff.added) t.diffAdded(widget.nameOf(id)),
      for (final id in diff.missing) t.diffMissing(widget.nameOf(id)),
      for (final (id, a, b) in diff.sets) t.diffSets(widget.nameOf(id), a, b),
      if (diff.reordered) t.diffOrder,
    ];
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SwitchListTile.adaptive(
          value: _update,
          onChanged: (v) => setState(() => _update = v),
          title: Text(t.updateRoutine(r.name)),
          subtitle: Text(t.updateRoutineHint, style: TextStyle(fontSize: 12, height: 1.3, color: c.muted)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final l in lines) Text('• $l', style: TextStyle(fontSize: 12.5, height: 1.45, color: c.fg)),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final unit = ref.watch(weightUnitProvider);
    return Column(children: [
      Expanded(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
          children: [
            Text(
              l10n.gym.finishLine(doneSets(widget.active), formatVolume(widget.volume, unit)),
              style: TextStyle(fontSize: 14, color: c.muted, fontFeatures: tabular),
            ),
            const SizedBox(height: 12),
            if (_pending > 0) ...[_pendingCard(), const SizedBox(height: 12)],
            if (widget.suspicions.isNotEmpty) ...[
              AppCard(
                padding: const EdgeInsets.all(14),
                child: UnitReview(
                  suspicions: widget.suspicions,
                  selected: _fixes,
                  nameOf: widget.nameOf,
                  onChanged: (key, {required fix}) => setState(() => fix ? _fixes.add(key) : _fixes.remove(key)),
                ),
              ),
              const SizedBox(height: 12),
            ],
            AppCard(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _title(l10n.strength.howHardWorkout),
                const SizedBox(height: 2),
                Text(l10n.common.effortHelp, style: TextStyle(fontSize: 12.5, height: 1.35, color: c.muted)),
                const SizedBox(height: 10),
                RpePicker(value: _rpe, onChanged: (v) => setState(() => _rpe = _rpe == v ? null : v)),
              ]),
            ),
            const SizedBox(height: 12),
            _time(),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              minLines: 1,
              maxLines: 5,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              onChanged: widget.onNote,
              decoration: InputDecoration(labelText: l10n.gym.sessionNote, hintText: l10n.gym.sessionNoteExample, counterText: ''),
            ),
            if (_routineCard() case final card?) ...[const SizedBox(height: 12), card],
          ],
        ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _save,
            icon: const Icon(Icons.check),
            label: Text(l10n.gym.saveSession),
          ),
        ),
      ),
    ]);
  }
}
