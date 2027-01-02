import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/navigation.dart';
import '../../app/theme.dart';
import '../../core/strength/catalog.dart';
import '../../core/strength/models.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';

/// Miniatura: foto de la posición inicial, o un ícono si no hay foto.
class ExerciseThumb extends StatelessWidget {
  const ExerciseThumb(this.exercise, {super.key, this.size = 40});

  final Exercise? exercise;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final src = exercise == null ? null : exerciseImage(exercise!);
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c.primarySoft, borderRadius: BorderRadius.circular(10)),
      child: Icon(Icons.fitness_center, size: size * 0.5, color: c.primary),
    );
    if (src == null) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.network(
        src,
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * 3).round(),
        errorBuilder: (_, _, _) => fallback,
        loadingBuilder: (context, child, progress) => progress == null ? child : Container(width: size, height: size, color: c.surface2),
      ),
    );
  }
}

/// "Animación" del ejercicio: alterna la foto inicial y la final con un fundido.
/// Se detiene si el sistema pide reducir el movimiento.
class ExerciseAnimation extends StatefulWidget {
  const ExerciseAnimation(this.exercise, {super.key});

  final Exercise exercise;

  @override
  State<ExerciseAnimation> createState() => _ExerciseAnimationState();
}

class _ExerciseAnimationState extends State<ExerciseAnimation> {
  int _frame = 0;
  bool? _playing;
  Timer? _timer;
  bool _failed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _playing ??= !MediaQuery.disableAnimationsOf(context);
    _sync();
  }

  void _sync() {
    _timer?.cancel();
    if (_playing == true) _timer = Timer.periodic(const Duration(milliseconds: 900), (_) => setState(() => _frame = 1 - _frame));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final start = exerciseImage(widget.exercise, 0);
    final end = exerciseImage(widget.exercise, 1);
    final placeholder = AspectRatio(
      aspectRatio: 3 / 2,
      child: Container(
        decoration: BoxDecoration(color: c.primarySoft, borderRadius: BorderRadius.circular(14)),
        child: Icon(Icons.fitness_center, size: 48, color: c.primary),
      ),
    );
    if (start == null || end == null || _failed) return placeholder;

    return AspectRatio(
      aspectRatio: 3 / 2,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(fit: StackFit.expand, children: [
          Container(color: c.surface2),
          for (final (i, src) in [(0, start), (1, end)])
            AnimatedOpacity(
              opacity: _frame == i ? 1 : 0,
              duration: const Duration(milliseconds: 500),
              child: Image.network(
                src,
                fit: BoxFit.cover,
                semanticLabel: l10n.strength.exercisePose(widget.exercise.name, first: i == 0),
                errorBuilder: (_, _, _) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && !_failed) setState(() => _failed = true);
                  });
                  return const SizedBox();
                },
              ),
            ),
          Positioned(
            left: 8,
            bottom: 10,
            child: Row(children: [
              for (final i in [0, 1])
                Container(
                  width: 20,
                  height: 4,
                  margin: const EdgeInsets.only(right: 4),
                  decoration: BoxDecoration(color: _frame == i ? c.primary : Colors.white38, borderRadius: BorderRadius.circular(2)),
                ),
            ]),
          ),
          Positioned(
            right: 6,
            bottom: 6,
            child: IconButton.filledTonal(
              tooltip: _playing == true ? l10n.strength.pauseAnimation : l10n.strength.playAnimation,
              onPressed: () => setState(() {
                _playing = !(_playing ?? false);
                _sync();
              }),
              icon: Icon(_playing == true ? Icons.pause : Icons.play_arrow),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Músculos principales (resaltados), secundarios y equipo.
class MuscleChips extends StatelessWidget {
  const MuscleChips(this.exercise, {super.key});

  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget chip(String text, bool primary) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: primary ? c.primarySoft : null,
            border: primary ? null : Border.all(color: c.border),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(text, style: TextStyle(fontSize: 12, fontWeight: primary ? FontWeight.w500 : null, color: primary ? c.primary : c.muted)),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final m in exercise.primary) chip(muscleLabel(m), true),
        for (final m in exercise.secondary) chip(muscleLabel(m), false),
      ]),
      const SizedBox(height: 6),
      Text(
        [equipmentLabel(exercise.equipment), if (exercise.nameEn.isNotEmpty && exercise.nameEn != exercise.name) exercise.nameEn].join(' · '),
        style: TextStyle(fontSize: 12, height: 1.35, color: c.muted),
      ),
    ]);
  }
}

/// Nombre y detalle de un ejercicio en una fila de lista.
class ExerciseRowInfo extends StatelessWidget {
  const ExerciseRowInfo(this.exercise, {super.key, this.already = false});

  final Exercise exercise;

  /// Ya está en la rutina o en la sesión.
  final bool already;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final muscles = exercise.primary.map(muscleLabel).join(', ');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ShortText(exercise.name, style: TextStyle(fontSize: 14, color: c.fg)),
      ShortText(
        [muscles, equipmentLabel(exercise.equipment), if (exercise.custom) l10n.strength.own].where((s) => s.isNotEmpty).join(' · '),
        style: TextStyle(fontSize: 11, color: c.faint),
      ),
      if (already) Text(l10n.strength.alreadyAdded, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.primary)),
    ]);
  }
}

/// Ficha rápida de un ejercicio: animación, músculos y acceso a su progreso.
Future<void> showExerciseInfo(BuildContext context, Exercise exercise) {
  final openDetail = context.detailOpener;
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(exercise.name, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: sheet.colors.fgStrong)),
          const SizedBox(height: 12),
          ExerciseAnimation(exercise),
          const SizedBox(height: 12),
          MuscleChips(exercise),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(sheet);
                openDetail('/fuerza/ejercicios/${Uri.encodeComponent(exercise.id)}');
              },
              icon: const Icon(Icons.show_chart),
              label: Text(l10n.nav.progress),
            ),
          ),
        ]),
      ),
    ),
  );
}
