import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../app/today_providers.dart';
import '../../core/common/numbers.dart';
import '../../core/strength/catalog.dart';
import '../../core/strength/models.dart';
import '../../core/strength/muscles.dart';
import '../../l10n/l10n.dart';
import '../../ui/body_map.dart';
import '../../ui/widgets.dart';

String _n(double v) => formatNumber(v, maxFractionDigits: 1);

/// Qué trabaja una sesión o una rutina (R18.7): el mapa chico y las mismas partes con sus
/// series, que es lo que lee VoiceOver.
class SessionMuscles extends ConsumerWidget {
  const SessionMuscles({super.key, required this.sets, this.title, this.height = 132, this.onTap});

  final MuscleSets sets;
  final String? title;
  final double height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (sets.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    final figure = ref.watch(bodyFigureProvider);
    final parts = [for (final g in muscleGroups) if (sets.part(g.id) > 0) g]..sort((a, b) => sets.part(b.id).compareTo(sets.part(a.id)));
    final colors = shareColors(c, sets);
    final map = Row(mainAxisSize: MainAxisSize.min, children: [
      BodyMap(figure: figure, side: BodySide.front, colors: colors, height: height),
      const SizedBox(width: 6),
      BodyMap(figure: figure, side: BodySide.back, colors: colors, height: height),
    ]);
    final list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisAlignment: MainAxisAlignment.center, children: [
      for (final g in parts)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: SideBySide(
            gap: 8,
            Text(g.label, style: TextStyle(fontSize: 14, color: c.fg)),
            Text(l10n.muscles.sets(_n(sets.part(g.id))), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong, fontFeatures: tabular)),
          ),
        ),
    ]);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title ?? l10n.muscles.worked, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
        const SizedBox(height: 10),
        if (largeText(context)) ...[Center(child: map), const SizedBox(height: 10), list] else Row(children: [map, const SizedBox(width: 18), Expanded(child: list)]),
      ]),
    );
  }
}

/// Músculos de un ejercicio: el principal más intenso que los que ayudan.
class ExerciseMuscles extends ConsumerWidget {
  const ExerciseMuscles(this.exercise, {super.key, this.height = 120});

  final Exercise exercise;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final figure = ref.watch(bodyFigureProvider);
    final colors = shareColors(context.colors, sumMuscleSets([(exercise.id, 1)], (_) => exercise));
    return Row(mainAxisSize: MainAxisSize.min, children: [
      BodyMap(figure: figure, side: BodySide.front, colors: colors, height: height),
      const SizedBox(width: 6),
      BodyMap(figure: figure, side: BodySide.back, colors: colors, height: height),
    ]);
  }
}

/// La portada de una rutina en una lista: lo que más trabaja y, encima, su estado de hoy.
class RoutineCover extends ConsumerWidget {
  const RoutineCover({super.key, required this.sets, this.likely = false, this.done = false, this.size = 56});

  final MuscleSets sets;

  /// Es la que probablemente toca hoy.
  final bool likely;
  final bool done;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final figure = ref.watch(bodyFigureProvider);
    final shape = RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(14));
    final badge = done ? Icons.check : (likely ? Icons.play_arrow_rounded : null);
    return ExcludeSemantics(
      child: SizedBox(
        width: size + 4,
        height: size + 4,
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            width: size,
            height: size,
            decoration: ShapeDecoration(color: c.bgHard, shape: shape),
            foregroundDecoration: ShapeDecoration(shape: shape.copyWith(side: likely ? BorderSide(color: c.primary, width: 1.6) : BorderSide(color: c.border))),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            child: sets.isEmpty ? Icon(Icons.fitness_center, size: 22, color: c.muted) : BodyThumb(figure: figure, sets: sets, size: size),
          ),
          if (badge != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(shape: BoxShape.circle, color: done ? c.success : c.primary, border: Border.all(color: c.card, width: 2)),
                child: Icon(badge, size: done ? 13 : 16, color: c.onPrimary),
              ),
            ),
        ]),
      ),
    );
  }
}
