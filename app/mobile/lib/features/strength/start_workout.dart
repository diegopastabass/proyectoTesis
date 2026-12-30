/// Empezar a entrenar: con otra sesión abierta, primero se decide qué hacer con ella (R22.2).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/strength_providers.dart';
import '../../app/theme.dart';
import '../../core/strength/models.dart';
import '../../core/strength/session.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';
import 'active_workout_pill.dart';

/// Abre una rutina: su vista previa o, si es la que se está haciendo, la sesión.
void openRoutine(BuildContext context, WidgetRef ref, Routine routine) =>
    context.push(ref.read(activeWorkoutProvider)?.routineId == routine.id ? '/fuerza/entrenar' : '/fuerza/previa/${routine.id}');

/// Empieza un entrenamiento, con una rutina (tal como se le pase) o libre. El tiempo corre
/// desde aquí. `replace`: la sesión toma el lugar de la pantalla actual. Devuelve si se abrió
/// una sesión (false: se cerró la pregunta por la que ya estaba abierta).
Future<bool> startWorkout(BuildContext context, WidgetRef ref, {Routine? routine, bool replace = false}) async {
  final open = ref.read(activeWorkoutProvider);
  if (open != null) {
    final choice = await _askOpenWorkout(context, open);
    if (choice == null || !context.mounted) return false;
    if (choice == _Open.resume) {
      replace ? context.pushReplacement('/fuerza/entrenar') : context.push('/fuerza/entrenar');
      return true;
    }
    if (choice == _Open.save && !await saveOpenWorkout(context, ref, open)) return false;
    if (!context.mounted) return false;
  }
  final now = DateTime.now().millisecondsSinceEpoch;
  final setup = ref.read(setupForProvider);
  ref.read(activeWorkoutProvider.notifier).set(routine != null ? workoutFromRoutine(routine, now, setup: (e) => setup(e.exerciseId, unit: e.unit, mode: e.mode)) : emptyWorkout(now));
  replace ? context.pushReplacement('/fuerza/entrenar') : context.push('/fuerza/entrenar');
  return true;
}

/// Guarda la sesión que quedó abierta tal como está, con la hora de su última serie.
Future<bool> saveOpenWorkout(BuildContext context, WidgetRef ref, ActiveWorkout open) async {
  final now = DateTime.now().millisecondsSinceEpoch;
  final data = ref.read(strengthDataProvider).value;
  final actions = ref.read(strengthActionsProvider);
  final ctrl = ref.read(activeWorkoutProvider.notifier);
  final bodyKg = ref.read(bodyKgProvider);
  return runGuarded(
    context,
    () async {
      await actions.saveWorkout(finishWorkout(open, suggestedEnd(open, now) ?? now, (id) => data?.nameOf(id) ?? id, bodyKg: bodyKg));
      ctrl.set(null);
    },
    success: l10n.gym.openSaved(open.name),
  );
}

enum _Open { resume, save, discard }

Future<_Open?> _askOpenWorkout(BuildContext context, ActiveWorkout open) {
  final t = l10n.gym;
  final done = doneSets(open);
  return showModalBottomSheet<_Open>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (sheet) {
      final c = sheet.colors;
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.openTitle, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
            const SizedBox(height: 4),
            DefaultTextStyle.merge(
              style: TextStyle(fontSize: 14, height: 1.35, color: c.muted),
              child: Wrap(spacing: 6, children: [
                Text(open.name, style: TextStyle(fontWeight: FontWeight.w600, color: c.fg)),
                Text(l10n.strength.setsDone(done)),
                SessionClock(open),
              ]),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(onPressed: () => Navigator.pop(sheet, _Open.resume), icon: const Icon(Icons.arrow_forward, size: 18), label: Text(t.openResume)),
            // Sin series hechas no hay nada que guardar.
            if (done > 0) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(onPressed: () => Navigator.pop(sheet, _Open.save), icon: const Icon(Icons.save_outlined, size: 18), label: Text(t.openSave)),
            ],
            const SizedBox(height: 8),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: c.danger, minimumSize: const Size.fromHeight(44)),
              onPressed: () => Navigator.pop(sheet, _Open.discard),
              icon: const Icon(Icons.delete_outline, size: 18),
              label: Text(done > 0 ? t.openDiscard(done) : t.openDiscardEmpty),
            ),
          ]),
        ),
      );
    },
  );
}
