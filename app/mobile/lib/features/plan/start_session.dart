import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/cardio_providers.dart';
import '../../app/providers.dart';
import '../../core/suggestions/week_plan.dart';
import '../../core/suggestions/weekly_plan.dart';
import '../strength/start_workout.dart';

/// Abre una sesión del plan lista para empezar: la rutina en su vista previa, o cardio con su
/// deporte y su meta ya puestos.
void startSession(BuildContext context, WidgetRef ref, PlannedSession s, {String? routineId}) {
  if (s.kind == SessionKind.strength) {
    // Sin una rutina fija, la que toca.
    final routine = ref.read(routinesProvider).value?.where((r) => r.id == routineId).firstOrNull ?? ref.read(nextRoutineProvider);
    routine == null ? context.go('/fuerza') : openRoutine(context, ref, routine);
    return;
  }
  final d = s.discipline!;
  ref.read(cardioDisciplineProvider.notifier).set(d);
  ref.read(nextPlanProvider(d).notifier).set(outingGoal(s));
  context.go('/cardio');
}
