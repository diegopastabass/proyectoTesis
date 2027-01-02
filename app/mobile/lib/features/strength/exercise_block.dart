import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../core/common/units.dart';
import '../../core/strength/catalog.dart';
import '../../core/strength/log_mode.dart';
import '../../core/strength/models.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'exercise_widgets.dart';
import 'set_options.dart';
import 'unit_sheets.dart';

/// Fila editable de la tabla de series (rutina, sesión en curso o sesión guardada).
class SetRow {
  const SetRow({required this.key, required this.type, required this.kg, required this.reps, this.done, this.hintKg, this.hintReps, this.reserve});

  final String key;
  final SetType type;

  /// Primera y segunda columna, tal como se escriben (ver [LogMode]).
  final String kg;
  final String reps;

  /// Solo en la sesión en curso.
  final bool? done;

  /// Sugerencias en gris cuando el campo está vacío, ya escritas en la unidad del ejercicio.
  final String? hintKg;
  final String? hintReps;

  /// Repeticiones que quedaban en reserva.
  final int? reserve;
}

class SetPatch {
  const SetPatch({this.type, this.kg, this.reps});

  final SetType? type;
  final String? kg;
  final String? reps;
}

/// La serie equivalente de la última sesión: cómo se lee y qué se escribe al copiarla.
class PreviousSet {
  const PreviousSet(this.label, {required this.kg, required this.reps});

  final String label;
  final String kg;
  final String reps;
}

/// Tarjeta de un ejercicio con su tabla de series.
class ExerciseBlock extends StatelessWidget {
  const ExerciseBlock({
    super.key,
    required this.index,
    required this.total,
    required this.exercise,
    required this.name,
    required this.rows,
    this.previous = const [],
    required this.onChange,
    required this.onRemoveSet,
    required this.onAddSet,
    required this.onAddDrop,
    required this.onRemove,
    required this.restSec,
    required this.onRestChange,
    this.onToggleDone,
    this.note,
    this.highlight,
    this.unit = WeightUnit.kg,
    this.onUnitChange,
    this.mode = LogMode.weight,
    this.pair = false,
    this.sum = false,
    this.onMode,
    this.userNote,
    this.onEditNote,
    this.onAddWarmup,
    this.groupLabel,
    this.onJoinNext,
    this.onLeaveGroup,
    this.onReplace,
    this.onReorder,
    this.onPlates,
    this.adviceAt,
    this.advice,
    this.reserveAt,
    this.onReserve,
    this.onStopReserve,
    this.ranges = false,
  });

  /// En las repeticiones se puede escribir un rango ("8-12"): solo en las rutinas.
  final bool ranges;

  /// Nota propia del ejercicio ("asiento en 4"); se edita con [onEditNote].
  final String? userNote;
  final VoidCallback? onEditNote;

  /// Agrega series de calentamiento hacia el peso de trabajo.
  final VoidCallback? onAddWarmup;

  /// "A1", "A2"… si está en una superserie.
  final String? groupLabel;

  /// Une con el ejercicio siguiente en una superserie / lo saca de la suya.
  final VoidCallback? onJoinNext;
  final VoidCallback? onLeaveGroup;

  final int index;
  final int total;
  final Exercise? exercise;
  final String name;
  final List<SetRow> rows;

  /// Serie equivalente de la última sesión con este ejercicio.
  final List<PreviousSet?> previous;
  final void Function(int setIndex, SetPatch patch) onChange;
  final void Function(int setIndex) onRemoveSet;
  final VoidCallback onAddSet;

  /// Agrega un drop set a la serie (después de ella y de sus drops).
  final void Function(int setIndex) onAddDrop;
  final VoidCallback onRemove;

  /// Cambia el ejercicio por otro, en el mismo lugar.
  final VoidCallback? onReplace;

  /// Abre la hoja para ordenar todos los ejercicios.
  final VoidCallback? onReorder;

  /// Descanso entre series del ejercicio (0 = sin temporizador).
  final int restSec;
  final ValueChanged<int> onRestChange;

  /// Si se entrega, se muestra la columna ✓ (sesión en curso).
  final void Function(int setIndex)? onToggleDone;

  /// Texto bajo el encabezado ("Objetivo: 8–12 reps").
  final String? note;

  /// Aviso destacado (sugerencia de subir el peso).
  final String? highlight;

  /// Unidad en que se escriben los pesos (la de la máquina o las pesas).
  final WeightUnit unit;

  /// Si se entrega, el menú permite cambiar entre kg y lb.
  final ValueChanged<WeightUnit>? onUnitChange;

  /// Cómo se anotan las series y, con dos mancuernas, si se escribe la suma.
  final LogMode mode;
  final bool pair;
  final bool sum;
  final VoidCallback? onMode;

  /// Abre la calculadora de discos.
  final VoidCallback? onPlates;

  /// Bajo qué serie va el ajuste sugerido, y su razón.
  final int? adviceAt;
  final String? advice;

  /// Serie en que se pregunta la reserva.
  final int? reserveAt;
  final void Function(int setIndex, int reserve)? onReserve;
  final VoidCallback? onStopReserve;

  bool get _hasUnit => mode != LogMode.plates;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final done = rows.where((r) => r.done == true).length;
    final muscles = exercise != null && exercise!.primary.isNotEmpty ? ' · ${exercise!.primary.map(muscleLabel).join(', ')}' : '';
    final userText = userNote?.trim() ?? '';
    PopupMenuItem<VoidCallback> item(IconData icon, String text, VoidCallback onTap, {Color? color}) => PopupMenuItem(
          value: onTap,
          child: Row(children: [
            Icon(icon, size: 20, color: color ?? c.muted),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: TextStyle(color: color))),
          ]),
        );
    return AppCard(
      borderColor: groupLabel != null ? c.primary.withValues(alpha: 0.6) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 4),
          child: Row(children: [
            if (groupLabel != null) ...[
              Tooltip(
                message: l10n.strength.supersetHint,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: c.primarySoft, borderRadius: BorderRadius.circular(6)),
                  child: Text(groupLabel!, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.primary)),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: TapArea(
                borderRadius: BorderRadius.circular(8),
                onTap: exercise == null ? null : () => showExerciseInfo(context, exercise!),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(children: [
                    ExerciseThumb(exercise),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        ShortText(name, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.primary)),
                        ShortText(
                          (onToggleDone != null ? l10n.strength.setsOf(done, rows.length) : l10n.strength.setCount(rows.length)) + muscles,
                          style: TextStyle(fontSize: 11, color: c.faint),
                        ),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
            PopupMenuButton<VoidCallback>(
              tooltip: l10n.strength.optionsOf(name),
              icon: Icon(Icons.more_vert, color: c.muted),
              onSelected: (run) => run(),
              itemBuilder: (_) => [
                if (onReplace != null) item(Icons.swap_horiz, l10n.gym.replaceExercise, onReplace!),
                if (onMode != null) item(Icons.tune, l10n.gym.howToLog, onMode!),
                if (onEditNote != null) item(Icons.sticky_note_2_outlined, userText.isEmpty ? l10n.strength.addNote : l10n.strength.editNote, onEditNote!),
                if (onAddWarmup != null && mode == LogMode.weight) item(Icons.whatshot_outlined, l10n.strength.addWarmup, onAddWarmup!),
                if (onLeaveGroup != null && groupLabel != null) item(Icons.link_off, l10n.strength.leaveSuperset, onLeaveGroup!),
                if (onJoinNext != null && index < total - 1) item(Icons.link, l10n.strength.supersetWithNext, onJoinNext!),
                if (onUnitChange != null && _hasUnit) item(Icons.straighten, l10n.strength.logIn(unit.other.plural, unit.other.symbol), () => onUnitChange!(unit.other)),
                if (onPlates != null && usesPlates(exercise?.equipment)) item(Icons.album_outlined, l10n.strength.plateCalculator, onPlates!),
                if (onReorder != null && total > 1) item(Icons.swap_vert, l10n.gym.reorder, onReorder!),
                item(Icons.delete_outline, l10n.strength.remove, onRemove, color: c.danger),
              ],
            ),
          ]),
        ),
        if (userText.isNotEmpty)
          TapArea(
            onTap: onEditNote,
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(color: c.warning.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.sticky_note_2_outlined, size: 16, color: c.warning),
                const SizedBox(width: 8),
                Expanded(child: Text(userText, style: TextStyle(fontSize: 12, color: c.fgStrong, height: 1.3))),
              ]),
            ),
          ),
        if (highlight != null)
          Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(color: c.success.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              Icon(Icons.trending_up, size: 18, color: c.success),
              const SizedBox(width: 8),
              Expanded(child: Text(highlight!, style: TextStyle(fontSize: 12, color: c.fgStrong, height: 1.3))),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 12, 0),
          child: Row(children: [
            RestChip(
              seconds: restSec,
              onTap: () async {
                final picked = await pickRest(context, current: restSec);
                if (picked != null) onRestChange(picked);
              },
            ),
            if (unit != WeightUnit.kg && _hasUnit) ...[
              const SizedBox(width: 4),
              _Badge(l10n.strength.inUnit(unit.symbol), tooltip: l10n.strength.weightsIn(unit.plural), onTap: onUnitChange == null ? null : () => onUnitChange!(unit.other)),
            ],
            if (mode != LogMode.weight && onMode != null) ...[
              const SizedBox(width: 4),
              Flexible(child: _Badge(l10n.gym.mode(mode), tooltip: l10n.gym.howToLog, onTap: onMode)),
            ],
            if (note != null) ...[
              const SizedBox(width: 8),
              Expanded(child: Text(note!, textAlign: TextAlign.end, style: TextStyle(fontSize: 11, color: c.muted))),
            ],
          ]),
        ),
        _SetTable(
          rows: rows,
          previous: previous,
          unit: unit,
          mode: mode,
          pair: pair,
          sum: sum,
          onChange: onChange,
          onRemove: onRemoveSet,
          onAddDrop: onAddDrop,
          onToggleDone: onToggleDone,
          adviceAt: adviceAt,
          advice: advice,
          ranges: ranges,
        ),
        if (onReserve != null)
          if (reserveAt case final at?)
            ReserveRow(value: rows[at].reserve, onChanged: (v) => onReserve!(at, v), onStop: onStopReserve),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: TextButton.icon(
            style: TextButton.styleFrom(backgroundColor: c.surface2, foregroundColor: c.muted, minimumSize: const Size.fromHeight(44)),
            onPressed: onAddSet,
            icon: const Icon(Icons.add, size: 18),
            label: Text(l10n.strength.addSet, style: const TextStyle(fontSize: 13)),
          ),
        ),
      ]),
    );
  }
}

/// Etiqueta junto al descanso, para que se note que el ejercicio no se anota en kg o de la
/// forma habitual.
class _Badge extends StatelessWidget {
  const _Badge(this.text, {required this.tooltip, this.onTap});

  final String text;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tooltip(
      message: tooltip,
      child: TapArea(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            widthFactor: 1,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: c.warning.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(8)),
              child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.fgStrong)),
            ),
          ),
        ),
      ),
    );
  }
}

/// "¿Cuántas más podías hacer?" en la última serie del ejercicio (R22.8). Ya respondida,
/// queda en una línea que se puede tocar para corregirla.
class ReserveRow extends StatefulWidget {
  const ReserveRow({super.key, required this.value, required this.onChanged, this.onStop});

  final int? value;
  final ValueChanged<int> onChanged;

  /// Dejar de preguntarlo. null si no se ofrece.
  final VoidCallback? onStop;

  @override
  State<ReserveRow> createState() => _ReserveRowState();
}

class _ReserveRowState extends State<ReserveRow> {
  bool _editing = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final value = widget.value;
    if (value != null && !_editing) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: TapArea(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _editing = true),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(children: [
              Icon(Icons.speed, size: 16, color: c.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(l10n.gym.reserveDone(value, reserveToRpe(value)), style: TextStyle(fontSize: 12, color: c.muted))),
              Icon(Icons.edit_outlined, size: 14, color: c.faint),
            ]),
          ),
        ),
      );
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: ShapeDecoration(color: c.primarySoft, shape: smoothShape(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(l10n.gym.reserveAsk, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.fgStrong))),
          if (widget.onStop != null)
            PopupMenuButton<VoidCallback>(
              tooltip: l10n.gym.reserveOptions,
              icon: Icon(Icons.more_horiz, size: 20, color: c.muted),
              onSelected: (run) => run(),
              itemBuilder: (_) => [PopupMenuItem(value: widget.onStop, child: Text(l10n.gym.reserveStop))],
            ),
        ]),
        const SizedBox(height: 4),
        Row(children: [
          for (var i = 0; i <= maxReserve; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Semantics(
                container: true,
                button: true,
                enabled: true,
                selected: value == i,
                label: l10n.gym.reserveDone(i, reserveToRpe(i)),
                excludeSemantics: true,
                child: Material(
                  color: value == i ? c.primary : c.card,
                  shape: smoothShape(10),
                  child: InkWell(
                    customBorder: smoothShape(10),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _editing = false);
                      widget.onChanged(i);
                    },
                    child: SizedBox(
                      height: 44,
                      child: Center(
                        child: Text(
                          i == maxReserve ? '$i+' : '$i',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: value == i ? c.onPrimary : c.fgStrong, fontFeatures: tabular),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 6),
        Text(l10n.gym.reserveHint, style: TextStyle(fontSize: 11, color: c.muted, height: 1.3)),
      ]),
    );
  }
}

/// Tabla SERIE · ANTERIOR · KG · REPS · ✓. El título de las dos columnas del medio depende
/// de cómo se anota el ejercicio.
class _SetTable extends StatelessWidget {
  const _SetTable({
    required this.rows,
    required this.previous,
    required this.unit,
    required this.mode,
    required this.pair,
    required this.sum,
    required this.onChange,
    required this.onRemove,
    required this.onAddDrop,
    this.onToggleDone,
    this.adviceAt,
    this.advice,
    this.ranges = false,
  });

  final bool ranges;

  final List<SetRow> rows;
  final List<PreviousSet?> previous;
  final WeightUnit unit;
  final LogMode mode;
  final bool pair;
  final bool sum;
  final void Function(int, SetPatch) onChange;
  final void Function(int) onRemove;
  final void Function(int) onAddDrop;
  final void Function(int)? onToggleDone;
  final int? adviceAt;
  final String? advice;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final labels = setLabels(rows.map((r) => r.type).toList());
    final head = TextStyle(fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 0.5, color: c.faint);

    // Al armar una rutina o corregir una sesión no hay vez anterior: ese espacio es para escribir.
    final plain = previous.isEmpty && onToggleDone == null;
    Widget cells({required Widget serie, required Widget prev, required Widget kg, required Widget reps, Widget? check}) => Row(children: [
          SizedBox(width: 44, child: serie),
          const SizedBox(width: 2),
          if (plain) ...[
            const SizedBox(width: 8),
            Expanded(child: kg),
            const SizedBox(width: 8),
            Expanded(child: reps),
          ] else ...[
            Expanded(child: prev),
            const SizedBox(width: 6),
            SizedBox(width: 66, child: kg),
            const SizedBox(width: 6),
            SizedBox(width: 58, child: reps),
          ],
          if (check != null) ...[const SizedBox(width: 6), SizedBox(width: 44, child: check)],
        ]);
    Widget title(String text, {Alignment align = Alignment.center}) => FittedBox(fit: BoxFit.scaleDown, alignment: align, child: Text(text, style: head));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 2, 12, 2),
        child: cells(
          serie: title(l10n.strength.colSet),
          prev: previous.isEmpty ? const SizedBox() : title(l10n.strength.colPrevious, align: Alignment.centerLeft),
          kg: title(l10n.gym.firstColumn(mode, unit.symbol.toUpperCase(), pair: pair, sum: sum)),
          reps: title(l10n.gym.secondColumn(mode)),
          check: onToggleDone != null ? Icon(Icons.check, size: 14, color: c.faint) : null,
        ),
      ),
      for (var i = 0; i < rows.length; i++) ...[
        _SetRowView(
          key: ValueKey(rows[i].key),
          row: rows[i],
          label: labels[i],
          kgName: l10n.gym.firstField(labels[i], mode, unit.plural, pair: pair, sum: sum),
          prev: i < previous.length ? previous[i] : null,
          mode: mode,
          cells: cells,
          ranges: ranges,
          canDrop: i > 0,
          onChange: (p) => onChange(i, p),
          onRemove: () => onRemove(i),
          onAddDrop: () => onAddDrop(i),
          onToggleDone: onToggleDone == null ? null : () => onToggleDone!(i),
        ),
        if (i == adviceAt && advice != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 12, 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.auto_awesome, size: 14, color: c.primary),
              const SizedBox(width: 6),
              Expanded(child: Text(advice!, style: TextStyle(fontSize: 11.5, height: 1.3, color: c.muted))),
            ]),
          ),
      ],
    ]);
  }
}

/// Escribe un tiempo solo con números: "130" se ve "1:30".
class _TimeFormatter extends TextInputFormatter {
  const _TimeFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue value) {
    final text = typedTime(value.text);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

class _SetRowView extends StatefulWidget {
  const _SetRowView({
    super.key,
    required this.row,
    required this.label,
    required this.kgName,
    required this.prev,
    required this.mode,
    required this.cells,
    required this.canDrop,
    required this.ranges,
    required this.onChange,
    required this.onRemove,
    required this.onAddDrop,
    this.onToggleDone,
  });

  final bool ranges;
  final SetRow row;
  final String label;

  /// Qué se escribe en la primera columna, para VoiceOver.
  final String kgName;
  final PreviousSet? prev;
  final LogMode mode;
  final Widget Function({required Widget serie, required Widget prev, required Widget kg, required Widget reps, Widget? check}) cells;

  /// Puede ser un drop (tiene una serie antes).
  final bool canDrop;
  final ValueChanged<SetPatch> onChange;
  final VoidCallback onRemove;
  final VoidCallback onAddDrop;
  final VoidCallback? onToggleDone;

  @override
  State<_SetRowView> createState() => _SetRowViewState();
}

class _SetRowViewState extends State<_SetRowView> {
  late final _kg = TextEditingController(text: widget.row.kg);
  late final _reps = TextEditingController(text: widget.row.reps);

  /// Cronómetro de una serie por tiempo: cuándo empezó.
  DateTime? _startedAt;
  Timer? _ticker;

  @override
  void didUpdateWidget(_SetRowView old) {
    super.didUpdateWidget(old);
    // Valores que cambian desde fuera (al marcar con sugerencia o al copiar la anterior).
    if (widget.row.kg != _kg.text) _kg.text = widget.row.kg;
    if (widget.row.reps != _reps.text) _reps.text = widget.row.reps;
    if (_startedAt != null && (widget.mode != LogMode.time || widget.row.done == true)) _stopTicker();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _kg.dispose();
    _reps.dispose();
    super.dispose();
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
    _startedAt = null;
  }

  int get _elapsed => _startedAt == null ? 0 : DateTime.now().difference(_startedAt!).inSeconds;

  /// Empieza a contar o termina: al terminar escribe el tiempo y marca la serie.
  void _toggleClock() {
    HapticFeedback.mediumImpact();
    if (_startedAt == null) {
      setState(() => _startedAt = DateTime.now());
      _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => setState(() {}));
      return;
    }
    final seconds = _elapsed;
    setState(_stopTicker);
    if (seconds <= 0) return;
    widget.onChange(SetPatch(reps: secondsText(seconds.toDouble())));
    if (widget.row.done != true) widget.onToggleDone?.call();
  }

  Future<void> _options() async {
    final option = await showSetOptions(context, label: widget.label, type: widget.row.type, canDrop: widget.canDrop);
    switch (option) {
      case ChangeSetType(:final type) when type != widget.row.type:
        widget.onChange(SetPatch(type: type));
      case AddDropSet():
        widget.onAddDrop();
      case RemoveSet():
        widget.onRemove();
      case ChangeSetType() || null:
        break;
    }
  }

  /// La serie de la última vez, como botón para copiarla.
  Widget _previous(AppColors c) {
    final prev = widget.prev;
    if (prev == null) return Text('—', style: TextStyle(fontSize: 12, color: c.faint));
    final same = widget.row.kg == prev.kg && widget.row.reps == prev.reps;
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        container: true,
        button: true,
        enabled: true,
        label: l10n.gym.copyPrevious(prev.label),
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () {
            HapticFeedback.selectionClick();
            widget.onChange(SetPatch(kg: prev.kg, reps: prev.reps));
          },
          child: SizedBox(
            height: 44,
            child: Center(
              widthFactor: 1,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                decoration: BoxDecoration(border: Border.all(color: c.border), borderRadius: BorderRadius.circular(8)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(child: FitText(prev.label, style: TextStyle(fontSize: 12, color: c.muted, fontFeatures: tabular))),
                  const SizedBox(width: 4),
                  Icon(same ? Icons.check : Icons.content_copy, size: 11, color: c.primary),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final row = widget.row;
    final done = row.done == true;
    final drop = row.type == SetType.drop;
    final timed = widget.mode == LogMode.time;
    final running = _startedAt != null;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      color: done ? c.primarySoft : Colors.transparent,
      padding: const EdgeInsets.fromLTRB(6, 2, 12, 2),
      child: widget.cells(
        serie: Tooltip(
          message: l10n.strength.setTypeHint(setTypeName(row.type)),
          child: Semantics(
            container: true,
            button: true,
            enabled: true,
            label: l10n.strength.setOptions(widget.label),
            excludeSemantics: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: _options,
              child: SizedBox(
                height: 44,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  // Los drops cuelgan de la serie anterior.
                  if (drop) Icon(Icons.subdirectory_arrow_right, size: 12, color: setTypeColor(c, row.type)),
                  Text(widget.label, style: TextStyle(fontSize: drop ? 12 : 14, fontWeight: FontWeight.bold, color: setTypeColor(c, row.type))),
                  Icon(Icons.expand_more, size: 12, color: c.faint),
                ]),
              ),
            ),
          ),
        ),
        prev: timed && widget.onToggleDone != null && !done
            ? Row(children: [
                if (widget.prev != null && !running) Expanded(child: _previous(c)) else const Spacer(),
                IconButton(
                  tooltip: running ? l10n.gym.stopClock : l10n.gym.startClock,
                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                  padding: EdgeInsets.zero,
                  onPressed: _toggleClock,
                  icon: Icon(running ? Icons.stop_circle : Icons.play_circle_outline, size: 26, color: running ? c.danger : c.primary),
                ),
              ])
            : _previous(c),
        kg: NumberField(
          controller: _kg,
          spoken: widget.kgName,
          dense: true,
          decimal: widget.mode != LogMode.plates,
          textAlign: TextAlign.center,
          hint: row.hintKg ?? (widget.mode == LogMode.weight ? '0' : '–'),
          onChanged: (v) => widget.onChange(SetPatch(kg: v)),
        ),
        reps: running
            ? Container(
                height: 44,
                alignment: Alignment.center,
                child: FitText(secondsText(_elapsed.toDouble()), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.primary, fontFeatures: tabular)),
              )
            : NumberField(
                controller: _reps,
                spoken: l10n.gym.secondField(widget.label, widget.mode),
                dense: true,
                decimal: false,
                allowRange: widget.ranges && widget.mode.countsReps,
                formatters: timed ? const [_TimeFormatter()] : null,
                textAlign: TextAlign.center,
                hint: row.hintReps ?? (timed ? '0:00' : '0'),
                onChanged: (v) => widget.onChange(SetPatch(reps: v)),
              ),
        check: widget.onToggleDone == null
            ? null
            : Semantics(
                container: true,
                button: true,
                // Sin `enabled`, iOS lo anuncia como atenuado.
                enabled: true,
                toggled: done,
                label: done ? l10n.strength.unmarkSet(widget.label) : l10n.strength.markSet(widget.label),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: running ? _toggleClock : widget.onToggleDone,
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: done ? c.gradient : null,
                      color: done ? null : c.surface2,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.check, size: 20, color: done ? c.onPrimary : c.faint),
                  ),
                ),
              ),
      ),
    );
  }
}
