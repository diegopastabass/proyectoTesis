/// Lista de rutinas como una lista de canciones: tocar una la empieza, deslizar
/// hacia la derecha la edita y hacia la izquierda la elimina (con "Deshacer"),
/// como en las listas de iPhone.
/// El menú ⋮ tiene las mismas acciones y otras (y es el camino con VoiceOver).
///
/// Van ordenadas por la probabilidad de hacerlas hoy (ver core/strength/routine_rank).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/awards_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/strength/models.dart';
import '../../core/strength/muscles.dart';
import '../../core/strength/routine_rank.dart';
import '../../core/training/recovery.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import '../muscles/session_muscles.dart';
import 'strength_home_page.dart';

/// Elimina la rutina y ofrece deshacer. Funciona aunque la pantalla que la llamó
/// se cierre enseguida (el editor vuelve a Fuerza antes de borrar). Los
/// entrenamientos ya hechos se conservan.
Future<void> deleteRoutineWithUndo(BuildContext context, WidgetRef ref, Routine r, {VoidCallback? onUndo, VoidCallback? onError}) async {
  final messenger = ScaffoldMessenger.of(context);
  final colors = context.colors;
  final actions = ref.read(strengthActionsProvider);
  try {
    await actions.deleteRoutine(r.id);
  } on Object catch (e) {
    onError?.call();
    messenger.showSnackBar(SnackBar(content: Text(errorMessage(e)), backgroundColor: colors.danger));
    return;
  }
  showUndoOn(messenger, colors, l10n.strength.routineDeleted(r.name), () {
    onUndo?.call();
    actions.saveRoutine(name: r.name, exercises: r.exercises, id: r.id).ignore();
  });
}

Future<void> _duplicate(BuildContext context, WidgetRef ref, Routine r) async {
  await runGuarded(
    context,
    () => ref.read(strengthActionsProvider).saveRoutine(name: l10n.strength.copyOf(r.name), exercises: r.exercises),
    success: l10n.strength.routineDuplicated,
  );
}

enum _Action { start, edit, duplicate, delete }

class RoutineList extends ConsumerStatefulWidget {
  const RoutineList({super.key, required this.data});

  final StrengthData data;

  @override
  ConsumerState<RoutineList> createState() => _RoutineListState();
}

class _RoutineListState extends ConsumerState<RoutineList> {
  /// Eliminadas con el gesto que aún no desaparecen de los datos: un Dismissible
  /// deslizado no puede seguir en pantalla.
  final _gone = <String>{};

  /// La ayuda de los gestos se ve solo la primera vez que se entra con rutinas en la
  /// lista. Queda como vista apenas se muestra (no hace falta tocar nada) y se va al
  /// usar la lista o al cambiar de pestaña.
  late bool _guide = !ref.read(localFlagProvider(UiFlag.routineGesturesSeen));
  bool _guideShown = false;

  void _markGuideShown() {
    if (_guideShown) return;
    _guideShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(localFlagProvider(UiFlag.routineGesturesSeen).notifier).set(true);
    });
  }

  void _hideGuide() {
    if (_guide) setState(() => _guide = false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Con otra pestaña a la vista, la animación de esta queda apagada.
    final visible = TickerMode.valuesOf(context).enabled;
    if (_guideShown && !visible) _guide = false;
  }

  void _start(Routine r) {
    _hideGuide();
    startWorkout(context, ref, r);
  }

  void _edit(Routine r) {
    _hideGuide();
    context.push('/fuerza/rutinas/${r.id}');
  }

  void _delete(Routine r) {
    setState(() {
      _guide = false;
      _gone.add(r.id);
    });
    void back() {
      if (mounted) setState(() => _gone.remove(r.id));
    }

    deleteRoutineWithUndo(context, ref, r, onUndo: back, onError: back);
  }

  void _act(_Action a, Routine r) {
    switch (a) {
      case _Action.start:
        _start(r);
      case _Action.edit:
        _edit(r);
      case _Action.duplicate:
        _duplicate(context, ref, r);
      case _Action.delete:
        _delete(r);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.data;
    final today = todayKey();
    final ranks = rankRoutines(s.routines, s.workouts, today, programNext: ref.watch(nextRoutineProvider)?.id).where((r) => !_gone.contains(r.routine.id)).toList();
    final lastByRoutine = <String, String>{};
    for (final w in s.workouts) {
      if (w.routineId != null) {
        final prev = lastByRoutine[w.routineId!];
        if (prev == null || w.date.compareTo(prev) > 0) lastByRoutine[w.routineId!] = w.date;
      }
    }
    final recovery = ref.watch(recoveryProvider);
    final guide = _guide && ranks.isNotEmpty;
    if (guide) _markGuideShown();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (guide) _GestureGuide(onDone: _hideGuide),
      for (final (i, rank) in ranks.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _SwipeRow(
            key: ValueKey(rank.routine.id),
            // La primera vez, la primera rutina se asoma a cada lado para mostrar el gesto.
            peek: guide && i == 0,
            onEdit: () => _edit(rank.routine),
            onDelete: () => _delete(rank.routine),
            child: _RoutineTile(
              rank: rank,
              sets: routineMuscleSets(rank.routine.exercises, s.exercise),
              recovering: routineReadiness(rank.routine, s.exercise, recovery).reason(today),
              summary: () {
                final names = rank.routine.exercises.map((e) => s.nameOf(e.exerciseId)).toList();
                final first = names.take(3).join(', ');
                return names.length > 3 ? l10n.strength.andMore(first, names.length - 3) : first;
              }(),
              last: lastByRoutine[rank.routine.id],
              onTap: () => _start(rank.routine),
              onAction: (a) => _act(a, rank.routine),
            ),
          ),
        ),
    ]);
  }
}

/// Primera vez en la lista: cómo se usa, en tres líneas.
class _GestureGuide extends StatelessWidget {
  const _GestureGuide({required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget row(IconData icon, Color color, String gesture, String what) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: '$gesture ', style: TextStyle(fontWeight: FontWeight.w600, color: c.fgStrong)),
                TextSpan(text: what, style: TextStyle(color: c.muted)),
              ]), style: const TextStyle(fontSize: 13)),
            ),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        borderColor: c.primary.withValues(alpha: 0.4),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.strength.gesturesTitle, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.fgStrong)),
          row(Icons.touch_app_outlined, c.primary, l10n.strength.gestureTap, l10n.strength.gestureTapHint),
          row(Icons.swipe_right_alt, c.primary, l10n.strength.gestureRight, l10n.strength.gestureRightHint),
          row(Icons.swipe_left_alt, c.danger, l10n.strength.gestureLeft, l10n.strength.gestureLeftHint),
          row(Icons.more_vert, c.muted, l10n.strength.gestureMenu, l10n.strength.gestureMenuHint),
          const SizedBox(height: 4),
          Text(l10n.strength.gestureOrder, style: TextStyle(fontSize: 11, color: c.faint)),
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: onDone, child: Text(l10n.common.gotIt))),
        ]),
      ),
    );
  }
}

/// Fila deslizable: a la derecha edita (y vuelve a su lugar), a la izquierda elimina.
/// Con `peek`, se asoma una vez a cada lado para enseñar el gesto.
class _SwipeRow extends StatefulWidget {
  const _SwipeRow({super.key, required this.child, required this.onEdit, required this.onDelete, this.peek = false});

  final Widget child;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final bool peek;

  @override
  State<_SwipeRow> createState() => _SwipeRowState();
}

class _SwipeRowState extends State<_SwipeRow> with SingleTickerProviderStateMixin {
  /// Cuánto se asoma (puntos).
  static const _peekDistance = 72.0;

  late final _peek = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  late final Animation<double> _offset = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0.0, end: _peekDistance).chain(CurveTween(curve: Curves.easeOutCubic)), weight: 2),
    TweenSequenceItem(tween: ConstantTween(_peekDistance), weight: 1.5),
    TweenSequenceItem(tween: Tween(begin: _peekDistance, end: 0.0).chain(CurveTween(curve: Curves.easeInOutCubic)), weight: 2),
    TweenSequenceItem(tween: Tween(begin: 0.0, end: -_peekDistance).chain(CurveTween(curve: Curves.easeOutCubic)), weight: 2),
    TweenSequenceItem(tween: ConstantTween(-_peekDistance), weight: 1.5),
    TweenSequenceItem(tween: Tween(begin: -_peekDistance, end: 0.0).chain(CurveTween(curve: Curves.easeInOutCubic)), weight: 2),
  ]).animate(_peek);

  @override
  void initState() {
    super.initState();
    _schedulePeek();
  }

  @override
  void didUpdateWidget(_SwipeRow old) {
    super.didUpdateWidget(old);
    if (widget.peek && !old.peek) _schedulePeek();
    if (!widget.peek && _peek.isAnimating) _peek.reset();
  }

  void _schedulePeek() {
    if (!widget.peek) return;
    // Sin animaciones (Reducir movimiento), la tarjeta de ayuda basta.
    Future.delayed(const Duration(milliseconds: 700), () {
      if (!mounted || !widget.peek || MediaQuery.of(context).disableAnimations) return;
      _peek.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _peek.dispose();
    super.dispose();
  }

  Widget _side(Color color, IconData icon, String label, Alignment align) => Container(
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: align,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: Colors.white),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final delete = _side(c.danger, Icons.delete_outline, l10n.common.delete, Alignment.centerRight);
    final edit = _side(c.primary, Icons.edit_outlined, l10n.common.edit, Alignment.centerLeft);
    final row = Dismissible(
      key: ValueKey(('deslizar', widget.key)),
      // Hacia la derecha (deja ver el lado izquierdo): editar.
      background: edit,
      // Hacia la izquierda: eliminar, con un recorrido más largo.
      secondaryBackground: delete,
      dismissThresholds: const {DismissDirection.startToEnd: 0.3, DismissDirection.endToStart: 0.4},
      confirmDismiss: (direction) async {
        HapticFeedback.mediumImpact();
        if (direction == DismissDirection.startToEnd) {
          // Editar no saca la fila de la lista: vuelve a su lugar y se abre el editor.
          widget.onEdit();
          return false;
        }
        return true;
      },
      onDismissed: (_) => widget.onDelete(),
      child: widget.child,
    );
    // La estructura no cambia durante la animación: si cambiara, un arrastre que
    // empieza a mitad del asomo perdería el gesto. Al tocar, el asomo se detiene.
    return Listener(
      onPointerDown: (_) {
        if (_peek.isAnimating || _peek.value != 0) _peek.reset();
      },
      child: AnimatedBuilder(
        animation: _peek,
        child: row,
        builder: (context, child) {
          final dx = _offset.value;
          return Stack(children: [
            Positioned.fill(child: Opacity(opacity: dx == 0 ? 0 : 1, child: dx < 0 ? delete : edit)),
            Transform.translate(offset: Offset(dx, 0), child: child),
          ]);
        },
      ),
    );
  }
}

class _RoutineTile extends StatelessWidget {
  const _RoutineTile({required this.rank, required this.sets, this.recovering, required this.summary, required this.last, required this.onTap, required this.onAction});

  final RoutineRank rank;
  final MuscleSets sets;

  /// Qué parte del cuerpo aún no se recupera para hacerla.
  final String? recovering;
  final String summary;
  final String? last;
  final VoidCallback onTap;
  final ValueChanged<_Action> onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = rank.routine;
    final count = r.exercises.fold<int>(0, (n, e) => n + e.sets.length);
    final detail = rank.reason ?? (last != null ? l10n.strength.lastTime(relativeDay(last!)) : l10n.strength.neverDone);
    return Semantics(
      button: true,
      label: l10n.strength.startRoutine(r.name),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(10, 10, 0, 10),
        borderColor: rank.likely ? c.primary.withValues(alpha: 0.5) : null,
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: Row(children: [
          // Como la portada de una lista: el mapa dice de un vistazo qué trabaja, y la marca,
          // cuál es la de hoy.
          RoutineCover(sets: sets, likely: rank.likely, done: rank.doneToday),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ShortText(r.name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: rank.doneToday ? c.muted : c.fgStrong)),
              ShortText(summary, lines: 1, largeLines: 3, style: TextStyle(fontSize: 12, color: c.muted)),
              const SizedBox(height: 2),
              ShortText(
                l10n.strength.routineLine(detail, r.exercises.length, count),
                style: TextStyle(fontSize: 11, fontWeight: rank.likely ? FontWeight.w600 : FontWeight.w400, color: rank.likely ? c.primary : c.faint),
              ),
              if (recovering != null && !rank.doneToday) Text(recovering!, style: TextStyle(fontSize: 11.5, height: 1.3, color: c.warning)),
            ]),
          ),
          PopupMenuButton<_Action>(
            tooltip: l10n.strength.optionsOf(r.name),
            icon: Icon(Icons.more_vert, color: c.muted),
            onSelected: onAction,
            itemBuilder: (_) => [
              PopupMenuItem(value: _Action.start, child: ListTile(leading: const Icon(Icons.play_arrow), title: Text(l10n.common.start), contentPadding: EdgeInsets.zero)),
              PopupMenuItem(value: _Action.edit, child: ListTile(leading: const Icon(Icons.edit_outlined), title: Text(l10n.common.edit), contentPadding: EdgeInsets.zero)),
              PopupMenuItem(value: _Action.duplicate, child: ListTile(leading: const Icon(Icons.copy_outlined), title: Text(l10n.strength.duplicate), contentPadding: EdgeInsets.zero)),
              PopupMenuItem(
                value: _Action.delete,
                child: ListTile(leading: Icon(Icons.delete_outline, color: c.danger), title: Text(l10n.common.delete, style: TextStyle(color: c.danger)), contentPadding: EdgeInsets.zero),
              ),
            ],
          ),
        ]),
      ),
    );
  }
}
