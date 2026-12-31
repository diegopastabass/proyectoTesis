import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/cardio_providers.dart';
import '../../app/body_providers.dart' show reviewWeekday;
import '../../app/navigation.dart';
import '../../app/plan_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../app/today_providers.dart';
import '../../core/common/date.dart';
import '../../core/suggestions/today.dart';
import '../../core/suggestions/week_plan.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';
import '../cardio/cardio_widgets.dart';
import '../plan/session_sheet.dart';
import '../plan/start_session.dart';
import '../strength/start_workout.dart';
import 'today_page.dart';

/// El cuestionario está sin responder y su recordatorio sigue a la vista en «Hoy».
final setupPendingProvider = Provider<bool>((ref) {
  final athlete = ref.watch(athleteProfileProvider);
  return athlete.hasValue && athlete.value == null && !ref.watch(localFlagProvider(UiFlag.setupCardDismissed));
});

/// Hace lo que propone una sugerencia.
void openSuggestion(BuildContext context, WidgetRef ref, TodaySuggestion s) {
  switch (s.kind) {
    case TodayKind.alert:
      context.push('/carga/alerta/${s.alert!.id}');
    case TodayKind.strength:
      final routine = ref.read(routinesProvider).value?.where((r) => r.id == s.routineId).firstOrNull;
      if (routine != null) openRoutine(context, ref, routine);
    case TodayKind.cardio:
      if (s.session case final planned?) {
        startSession(context, ref, planned);
      } else {
        if (s.discipline case final d?) ref.read(cardioDisciplineProvider.notifier).set(d);
        context.go('/cardio');
      }
    case TodayKind.done:
      if (s.workoutId case final id?) context.openDetail('/fuerza/historial/$id');
    case TodayKind.questionnaire:
      context.push('/bienvenida/cuestionario');
    case TodayKind.plan:
      context.push('/bienvenida/plan');
    case TodayKind.program:
      context.push('/fuerza/programas');
    case TodayKind.newRoutine:
      context.push('/fuerza/rutinas/nueva');
    case TodayKind.free:
      startWorkout(context, ref);
    case TodayKind.rest:
      break;
  }
}

/// Texto del botón principal; null si la sugerencia no pide hacer nada (descanso).
String? suggestionAction(TodaySuggestion s) {
  final t = l10n.today;
  return switch (s.kind) {
    TodayKind.alert => t.seeWhy,
    TodayKind.strength => t.seeAndStart,
    TodayKind.free => t.start,
    TodayKind.cardio => t.goToCardio,
    TodayKind.done => s.workoutId == null ? null : t.seeSession,
    TodayKind.questionnaire => t.answer,
    TodayKind.plan => t.seePlan,
    TodayKind.program => t.chooseProgram,
    TodayKind.newRoutine => t.newRoutine,
    TodayKind.rest => null,
  };
}

IconData suggestionIcon(TodaySuggestion s) => switch (s.kind) {
      TodayKind.alert => Icons.warning_amber_rounded,
      TodayKind.strength => Icons.fitness_center,
      TodayKind.cardio => s.discipline == null ? Icons.monitor_heart_outlined : disciplineIcon(s.discipline!),
      TodayKind.rest => Icons.bedtime_outlined,
      TodayKind.done => Icons.check_circle_outline,
      TodayKind.questionnaire => Icons.auto_awesome,
      TodayKind.plan => Icons.insights,
      TodayKind.program => Icons.view_week_outlined,
      TodayKind.newRoutine => Icons.playlist_add,
      TodayKind.free => Icons.play_arrow,
    };

/// Una sola sugerencia de entrenamiento con su razón; las demás van plegadas (R17.3).
/// Con una sesión o una actividad en curso, muestra eso en su lugar (CU-28).
class TrainingCard extends ConsumerStatefulWidget {
  const TrainingCard({super.key});

  @override
  ConsumerState<TrainingCard> createState() => _TrainingCardState();
}

class _TrainingCardState extends ConsumerState<TrainingCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final t = l10n.today;
    final recording = ref.watch(recordingProvider.select((r) => r?.recording.discipline));
    final workout = ref.watch(activeWorkoutProvider.select((w) => w?.name));
    if (recording != null) {
      return _live(disciplineIcon(recording), recording.label, t.backToActivity, '/cardio/grabar');
    }
    if (workout != null) return _live(Icons.fitness_center, workout, t.backToWorkout, '/fuerza/entrenar');

    final setup = ref.watch(setupPendingProvider);
    final week = ref.watch(weekProgressProvider(ref.watch(thisMondayProvider)));
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (week == null)
          Padding(padding: const EdgeInsets.only(top: 12), child: TodayHeader(Icons.fitness_center, t.training, link: false))
        else
          // Con un plan, el encabezado lleva a la semana completa.
          InkWell(
            onTap: () => context.push('/semana'),
            child: Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 2),
              child: TodayHeader(Icons.fitness_center, t.training, note: l10n.adapt.weekNote(week.doneCount, week.expected)),
            ),
          ),
        const SizedBox(height: 10),
        AsyncView(
          ref.watch(todaySuggestionsProvider),
          builder: (all) {
            // El recordatorio de arriba ya ofrece el cuestionario.
            final list = [for (final s in all) if (!(setup && s.kind == TodayKind.questionnaire)) s];
            return _suggestions(list);
          },
        ),
        const _LateSession(),
        const _AdjustRow(),
      ]),
    );
  }

  Widget _live(IconData icon, String name, String action, String route) {
    final c = context.colors;
    return AppCard(
      borderColor: c.primary.withValues(alpha: 0.6),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      onTap: () => context.push(route),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TodayHeader(icon, l10n.today.inProgress, link: false),
        const SizedBox(height: 8),
        Text(name, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
        const SizedBox(height: 12),
        FilledButton.icon(onPressed: () => context.push(route), icon: const Icon(Icons.arrow_forward, size: 18), label: Text(action)),
      ]),
    );
  }

  Widget _suggestions(List<TodaySuggestion> list) {
    final c = context.colors;
    final t = l10n.today;
    final main = list.first;
    final others = list.skip(1).toList();
    final action = suggestionAction(main);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(main.title, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
      if (main.detail != null) ...[
        const SizedBox(height: 3),
        Text(main.detail!, style: TextStyle(fontSize: 14, height: 1.35, color: c.fg)),
      ],
      if (main.reason != null) ...[
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 1), child: Icon(Icons.info_outline, size: 16, color: c.muted)),
          const SizedBox(width: 6),
          Expanded(child: Text(main.reason!, style: TextStyle(fontSize: 13, height: 1.3, color: c.muted))),
        ]),
      ],
      if (action != null) ...[
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => openSuggestion(context, ref, main),
          icon: Icon(main.kind == TodayKind.strength ? Icons.play_arrow_rounded : suggestionIcon(main), size: 20),
          label: Text(action, textAlign: TextAlign.center),
        ),
      ],
      if (others.isNotEmpty) ...[
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size.fromHeight(44)),
          onPressed: () => setState(() => _open = !_open),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(child: Text(_open ? t.hideOptions : t.otherOptions(others.length))),
            const SizedBox(width: 4),
            AnimatedRotation(turns: _open ? 0.5 : 0, duration: Motion.medium, curve: Motion.standard, child: const Icon(Icons.expand_more, size: 20)),
          ]),
        ),
        AnimatedSize(
          duration: Motion.reduced(context) ? Duration.zero : Motion.medium,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Column(children: [for (final s in others) ...[const Divider(), SuggestionRow(s, onTap: () => openSuggestion(context, ref, s))]]),
        ),
      ] else
        const SizedBox(height: 8),
    ]);
  }
}

/// La sesión de esta semana que quedó sin hacer: se ofrece otro día o saltarla (CU-42).
class _LateSession extends ConsumerWidget {
  const _LateSession();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final late = ref.watch(lateSessionsProvider);
    final monday = ref.watch(thisMondayProvider);
    final week = ref.watch(planWeekProvider(monday));
    if (late.isEmpty || week == null) return const SizedBox.shrink();
    final c = context.colors;
    final t = l10n.adapt;
    final s = late.first;
    final today = fromDateKey(ref.watch(todayProvider)).weekday;
    final to = bestDay(s.session, [for (final o in week.sessions) if (!o.skipped && o.id != s.id) o.session], from: today) ?? today;
    final name = ref.watch(weekNamesProvider(monday))[s.id] ?? s.session.title;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Divider(),
      const SizedBox(height: 10),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.schedule, size: 18, color: c.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            [t.lateSession(name, s.weekday), if (late.length > 1) t.moreLate(late.length - 1)].join('. '),
            style: TextStyle(fontSize: 14, height: 1.35, color: c.fg),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      ButtonRow(children: [
        OutlinedButton(onPressed: () => applyPlanChange(context, ref, t.moved(to), (a) => a.move(monday, s.id, to), close: false), child: Text(t.moveTo(to, today: today), textAlign: TextAlign.center)),
        TextButton(onPressed: () => applyPlanChange(context, ref, t.sessionSkipped, (a) => a.skip(monday, s.id), icon: Icons.remove_circle_outline, close: false), child: Text(t.skip, textAlign: TextAlign.center)),
      ]),
      const SizedBox(height: 6),
    ]);
  }
}

/// Los primeros días de la semana, la propuesta de subir, bajar o descargar (R29.3).
class _AdjustRow extends ConsumerWidget {
  const _AdjustRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final proposal = ref.watch(volumeProposalProvider);
    if (proposal == null || !proposal.changes || ref.watch(volumeAnswerProvider) != null || !reviewWeekday(ref.watch(todayProvider))) return const SizedBox.shrink();
    final c = context.colors;
    final t = l10n.adapt;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Divider(),
      InkWell(
        onTap: () => context.push('/semana'),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(children: [
            Icon(Icons.tune, size: 20, color: c.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(t.weeklyAdjust, style: TextStyle(fontSize: 12.5, color: c.muted)),
                Text(t.advice(proposal.advice), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
              ]),
            ),
            Icon(Icons.chevron_right, size: 20, color: c.faint),
          ]),
        ),
      ),
    ]);
  }
}

/// Una opción de la lista plegada (y del «+»): qué es y por qué está ahí.
class SuggestionRow extends StatelessWidget {
  const SuggestionRow(this.suggestion, {super.key, required this.onTap});

  final TodaySuggestion suggestion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = suggestion;
    final starts = s.kind == TodayKind.strength || s.kind == TodayKind.free;
    return InkWell(
      onTap: s.kind == TodayKind.rest ? null : onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            Icon(suggestionIcon(s), size: 20, color: s.kind == TodayKind.alert ? c.warning : c.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: c.fgStrong)),
                if (s.reason ?? s.detail case final text?) Text(text, style: TextStyle(fontSize: 12.5, height: 1.3, color: c.muted)),
              ]),
            ),
            const SizedBox(width: 8),
            Icon(starts ? Icons.play_circle_outline : Icons.chevron_right, size: starts ? 24 : 20, color: starts ? c.primary : c.faint),
          ]),
        ),
      ),
    );
  }
}
