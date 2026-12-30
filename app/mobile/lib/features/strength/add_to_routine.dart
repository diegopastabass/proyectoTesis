import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/strength_providers.dart';
import '../../app/theme.dart';
import '../../core/strength/log_mode.dart';
import '../../core/strength/models.dart';
import '../../core/strength/session.dart';
import '../../core/strength/stats.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';

/// Elige una rutina y deja el ejercicio al final, con las series de la última vez (R18.5, R23.6).
Future<void> addToRoutine(BuildContext context, WidgetRef ref, Exercise exercise) async {
  final data = ref.read(strengthDataProvider).value;
  if (data == null) return;
  final t = l10n.muscles;
  // '' = una rutina nueva.
  final chosen = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    builder: (sheet) {
      final c = sheet.colors;
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.addToRoutine, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
            Text(exercise.name, style: TextStyle(fontSize: 14, color: c.muted)),
            const SizedBox(height: 10),
            for (final r in data.routines)
              ListTile(
                contentPadding: EdgeInsets.zero,
                minTileHeight: 52,
                title: Text(r.name),
                subtitle: Text(l10n.today.routineSize(r.exercises.length, r.exercises.fold(0, (n, e) => n + e.sets.where(countsAsSet).length))),
                trailing: r.exercises.any((e) => e.exerciseId == exercise.id) ? Icon(Icons.check, color: c.primary) : const Icon(Icons.add),
                onTap: () => Navigator.pop(sheet, r.id),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: () => Navigator.pop(sheet, ''), icon: const Icon(Icons.playlist_add), label: Text(t.newRoutineWith)),
          ]),
        ),
      );
    },
  );
  if (chosen == null || !context.mounted) return;

  final last = lastSetsFor(data.workouts, exercise.id);
  final how = ref.read(setupForProvider)(exercise.id);
  final added = RoutineExercise(
    exerciseId: exercise.id,
    sets: last != null && last.isNotEmpty ? last : [for (var i = 0; i < 3; i++) const StrengthSet()],
    restSec: restForNewExercise(exercise.id, data.workouts),
    unit: how.unit,
    mode: how.mode == defaultLogMode(exercise) ? null : how.mode,
  );
  final actions = ref.read(strengthActionsProvider);
  if (chosen.isEmpty) {
    String? id;
    final ok = await runGuarded(context, () async => id = await actions.saveRoutine(name: exercise.name, exercises: [added]));
    if (ok && context.mounted) context.push('/fuerza/rutinas/$id');
    return;
  }
  final routine = data.routines.firstWhere((r) => r.id == chosen);
  if (routine.exercises.any((e) => e.exerciseId == exercise.id)) {
    showToast(context, t.alreadyIn(exercise.name, routine.name));
    return;
  }
  await runGuarded(
    context,
    () => actions.saveRoutine(id: routine.id, name: routine.name, exercises: [...routine.exercises, added]),
    success: t.addedTo(exercise.name, routine.name),
  );
}
