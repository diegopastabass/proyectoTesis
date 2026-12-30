/// Lo que está en curso (una sesión de fuerza, una actividad de cardio), a la vista en
/// todos los módulos y a un toque de volver a ello (R17.4).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/cardio/recording_pill.dart';
import '../features/strength/active_workout_pill.dart';
import 'cardio_providers.dart';
import 'providers.dart';

/// Hay una sesión o una actividad en curso.
final liveSessionProvider = Provider<bool>((ref) {
  final workout = ref.watch(activeWorkoutProvider.select((w) => w != null));
  final recording = ref.watch(recordingProvider.select((r) => r != null));
  return workout || recording;
});

class LivePill extends ConsumerWidget {
  const LivePill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workout = ref.watch(activeWorkoutProvider.select((w) => w != null));
    final recording = ref.watch(recordingProvider.select((r) => r != null));
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (recording) const Expanded(child: ActiveRecordingPill()),
      if (recording && workout) const SizedBox(width: 8),
      if (workout) const Expanded(child: ActiveWorkoutPill()),
    ]);
  }
}
