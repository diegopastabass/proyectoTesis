import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/strength/calendar.dart';
import '../../core/strength/models.dart';
import '../../core/strength/programs.dart';
import '../../core/strength/session.dart';
import '../../core/strength/stats.dart';
import '../../core/suggestions/alerts.dart';
import '../../data/ai/ai_service.dart';
import '../../core/suggestions/weekly_plan.dart';
import '../../l10n/l10n.dart';
import '../load/load_pages.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'programs_page.dart';
import 'routine_list.dart';

/// Empieza un entrenamiento (desde una rutina o libre), confirmando si ya hay otro en curso.
Future<void> startWorkout(BuildContext context, WidgetRef ref, [Routine? routine]) async {
  if (ref.read(activeWorkoutProvider) != null &&
      !await confirm(context, l10n.strength.replaceWorkout, accept: l10n.strength.startAnother, destructive: true)) {
    return;
  }
  final now = DateTime.now().millisecondsSinceEpoch;
  final workouts = ref.read(workoutsProvider).value ?? const <Workout>[];
  final preferred = ref.read(weightUnitProvider);
  ref.read(activeWorkoutProvider.notifier).set(routine != null
      ? workoutFromRoutine(routine, now, unitFor: (id) => unitForExercise(id, workouts, fallback: preferred))
      : emptyWorkout(now));
  if (context.mounted) context.push('/fuerza/entrenar');
}

/// Deja el plan semanal sugerido, tras confirmar. Devuelve true si se quitó.
Future<bool> confirmDeclineWeeklyPlan(BuildContext context, WidgetRef ref, WeeklyPlan plan) async {
  if (!await confirm(
    context,
    l10n.strength.leavePlanConfirm(withProgram: plan.programId != null),
    accept: l10n.strength.leavePlan,
    destructive: true,
  )) {
    return false;
  }
  if (!context.mounted) return false;
  final flags = ref.read(localFlagProvider(UiFlag.strengthSuggestionDismissed).notifier);
  final ok = await runGuarded(context, () => ref.read(strengthActionsProvider).declineWeeklyPlan(), success: l10n.strength.planRemoved);
  // Quien lo rechaza ya sabe qué entrenar: no se vuelve a sugerir.
  if (ok) flags.set(true);
  return ok;
}

/// "¿No sabes qué entrenar?" deja de aparecer después de estos entrenamientos.
const _suggestUntilWorkouts = 10;

/// Botón +: rutina desde cero, contar una sesión con el asistente o tomar un programa.
Future<void> _showNewRoutine(BuildContext context, WidgetRef ref) {
  final ai = ref.read(aiServiceProvider).mode != AiMode.off;
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (sheet) {
      final c = sheet.colors;
      Widget option(IconData icon, String title, String subtitle, String route) => ListTile(
            leading: GradientIcon(icon, size: 40),
            title: Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
            subtitle: Text(subtitle, style: TextStyle(fontSize: 12, color: c.muted)),
            onTap: () {
              Navigator.pop(sheet);
              context.push(route);
            },
          );
      return SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          option(Icons.playlist_add, l10n.strength.routineFromScratch, l10n.strength.routineFromScratchHint, '/fuerza/rutinas/nueva'),
          if (ai) option(Icons.auto_awesome, l10n.strength.describeSession, l10n.strength.describeSessionHint, '/ia/fuerza'),
          option(Icons.view_week_outlined, l10n.strength.fromProgram, l10n.strength.fromProgramHint, '/fuerza/programas'),
          const SizedBox(height: 8),
        ]),
      );
    },
  );
}

/// "¿No sabes qué entrenar?": arriba y destacada solo para quien recién llega;
/// después, al final y discreta, hasta que la cierre o entrene varias veces.
class _SuggestCard extends ConsumerWidget {
  const _SuggestCard({required this.prominent});

  final bool prominent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final answered = ref.watch(athleteProfileProvider).value != null;
    void open() => context.push(answered ? '/bienvenida/plan' : '/bienvenida/cuestionario');
    void dismiss() => ref.read(localFlagProvider(UiFlag.strengthSuggestionDismissed).notifier).set(true);
    final text = answered ? l10n.strength.weekReady : l10n.strength.weekOffer;
    if (!prominent) {
      return AppCard(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        onTap: open,
        child: Row(children: [
          Icon(Icons.auto_awesome, size: 20, color: c.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l10n.strength.notSureWhatToTrain, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.fgStrong)),
              Text(text, style: TextStyle(fontSize: 11, color: c.muted)),
            ]),
          ),
          IconButton(tooltip: l10n.strength.dontShowAgain, onPressed: dismiss, icon: Icon(Icons.close, size: 18, color: c.faint)),
        ]),
      );
    }
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: open,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const GradientIcon(Icons.auto_awesome, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l10n.strength.notSureWhatToTrain, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
              Text(text, style: TextStyle(fontSize: 12, color: c.muted)),
            ]),
          ),
          Icon(Icons.chevron_right, color: c.faint),
        ]),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(onPressed: dismiss, child: Text(l10n.strength.haveMyRoutines)),
        ),
      ]),
    );
  }
}

class StrengthHomePage extends ConsumerWidget {
  const StrengthHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final data = ref.watch(strengthDataProvider);
    final plan = ref.watch(trainingPlanProvider).value;
    final next = ref.watch(nextRoutineProvider);
    final program = programById(plan?.programId);
    final remindersOn = ref.watch(reminderSettingsProvider).training;
    final weekly = ref.watch(weeklyPlanProvider).value;

    return AsyncView(data, builder: (s) {
      final today = todayKey();
      final monday = weekStart(today);
      final trainedDays = s.workouts.map((w) => w.date).toSet();
      final streak = weeklyStreak(trainedDays, today);
      final newUser = s.workouts.isEmpty && s.routines.isEmpty;
      final following = program != null && (plan?.hasProgram ?? false);
      final showSuggest = weekly == null && !following && !ref.watch(localFlagProvider(UiFlag.strengthSuggestionDismissed));

      return PageBody(children: [
        AppCard(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SideBySide(
              Text(l10n.common.thisWeek, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
              streak == 0
                  ? null
                  : Tooltip(
                      message: l10n.strength.weeksHint,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.local_fire_department, size: 16, color: c.warning),
                        Flexible(child: Text(l10n.strength.weeksInARowChip(streak), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.warning))),
                      ]),
                    ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: () {
                    final date = addDays(monday, i);
                    final done = trainedDays.contains(date);
                    final isToday = date == today;
                    final future = date.compareTo(today) > 0;
                    final planned = (plan?.weekdays.contains(i + 1) ?? false) || (weekly?.trainingWeekdays.contains(i + 1) ?? false);
                    return Column(children: [
                      Text(l10n.format.weekdayInitials[i], style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: isToday ? c.primary : c.faint)),
                      const SizedBox(height: 4),
                      AnimatedContainer(
                        duration: Motion.standardDuration,
                        curve: Motion.standard,
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: done ? c.gradient : null,
                          color: done ? null : (future ? null : c.bgHard),
                          shape: BoxShape.circle,
                          border: isToday && !done
                              ? Border.all(color: c.primary)
                              : (planned && !done ? Border.all(color: c.primary.withValues(alpha: 0.5)) : (future && !done ? Border.all(color: c.border) : null)),
                        ),
                        child: done
                            ? Icon(Icons.fitness_center, size: 15, color: c.onPrimary, semanticLabel: l10n.strength.trainedDay)
                            : Text('${fromDateKey(date).day}', style: TextStyle(fontSize: 12, color: future ? c.faint : c.muted)),
                      ),
                    ]);
                  }(),
                ),
            ]),
          ]),
        ),
        if (weekly != null && !ref.watch(localFlagProvider(UiFlag.weeklyPlanCardHidden))) _TodayInPlan(weekly),
        if (program != null && plan!.hasProgram)
          AppCard(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const GradientIcon(Icons.auto_awesome, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l10n.strength.yourProgram, style: TextStyle(fontSize: 11, color: c.muted)),
                    ShortText(program.name, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
                    Text(
                      plan.weekdays.isEmpty ? l10n.strength.noDaysChosen : l10n.strength.daysList(weekdaysLabel(plan.weekdays)),
                      style: TextStyle(fontSize: 11, color: c.faint),
                    ),
                  ]),
                ),
                PopupMenuButton<String>(
                  tooltip: l10n.strength.programOptions,
                  icon: Icon(Icons.more_vert, color: c.muted),
                  onSelected: (v) async {
                    switch (v) {
                      case 'days':
                        context.push('/notificaciones');
                      case 'change':
                        context.push('/fuerza/programas');
                      case 'leave':
                        if (await confirm(context, l10n.strength.leaveProgramConfirm(program.name), accept: l10n.strength.leaveProgram)) {
                          if (context.mounted) await runGuarded(context, () => ref.read(strengthActionsProvider).leaveProgram());
                        }
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'days', child: Text(l10n.strength.daysAndReminders)),
                    PopupMenuItem(value: 'change', child: Text(l10n.strength.changeProgram)),
                    PopupMenuItem(value: 'leave', child: Text(l10n.strength.leaveTheProgram)),
                  ],
                ),
              ]),
              if (next != null) ...[
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilledButton.icon(
                    onPressed: () => startWorkout(context, ref, next),
                    icon: const Icon(Icons.play_arrow, size: 18),
                    label: Text(l10n.strength.upNext(next.name)),
                  ),
                ),
              ],
              if (!remindersOn)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => context.push('/notificaciones'),
                    icon: const Icon(Icons.notifications_none, size: 16),
                    label: Text(l10n.strength.remindTrainingDays, style: const TextStyle(fontSize: 12)),
                  ),
                ),
            ]),
          )
        // Recién llegado (sin rutinas ni entrenamientos): la sugerencia va arriba.
        else if (showSuggest && newUser)
          const _SuggestCard(prominent: true),
        // La alerta más importante, arriba de todo lo demás del módulo.
        if (ref.watch(fatigueAlertsProvider).value?.where((a) => a.severity != Severity.info).firstOrNull case final alert?) AlertCard(alert: alert),
        SectionTitle(
          l10n.strength.routines,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            OutlinedButton.icon(
              onPressed: () => startWorkout(context, ref),
              icon: const Icon(Icons.play_arrow, size: 18),
              label: Text(l10n.strength.emptyWorkout),
            ),
            const SizedBox(width: 6),
            IconButton.filled(tooltip: l10n.strength.newRoutine, onPressed: () => _showNewRoutine(context, ref), icon: const Icon(Icons.add)),
          ]),
        ),
        if (s.routines.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.playlist_add,
              title: l10n.strength.firstRoutine,
              message: l10n.strength.firstRoutineHint,
            ),
          ),
        if (s.routines.isNotEmpty) RoutineList(data: s),
        if (s.workouts.isNotEmpty) ...[
          SectionTitle(
            l10n.strength.latestWorkouts,
            trailing: TextButton(onPressed: () => context.go('/fuerza/historial'), child: Text(l10n.common.seeAll)),
          ),
          CardList(children: [
            for (final w in s.workouts.take(3))
              ListTile(
                onTap: () => context.push('/fuerza/historial/${w.id}'),
                title: ShortText(w.name),
                subtitle: () {
                  final t = workoutTotals(w);
                  return Text(l10n.strength.workoutLine(shortDate(w.date), t.sets, formatVolume(t.volume, ref.watch(weightUnitProvider))), style: TextStyle(fontSize: 12, color: c.faint));
                }(),
                trailing: Icon(Icons.chevron_right, color: c.faint),
              ),
          ]),
        ],
        // Con el tiempo deja de aparecer: quien ya entrena con lo suyo no la necesita.
        if (showSuggest && !newUser && s.workouts.length < _suggestUntilWorkouts) const _SuggestCard(prominent: false),
      ]);
    });
  }
}

/// Lo que el plan semanal sugiere para hoy (y, si hoy es descanso, lo próximo).
class _TodayInPlan extends ConsumerWidget {
  const _TodayInPlan(this.plan);

  final WeeklyPlan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final today = DateTime.now().weekday;
    var day = today;
    var sessions = plan.on(day);
    for (var k = 1; sessions.isEmpty && k < 7; k++) {
      day = (today - 1 + k) % 7 + 1;
      sessions = plan.on(day);
    }
    final label = day == today ? l10n.strength.todayInPlan : l10n.strength.restTodayThen(l10n.format.weekdays[day - 1]);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      onTap: () => context.push('/bienvenida/plan'),
      child: Row(children: [
        const GradientIcon(Icons.insights, size: 36),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontSize: 11, color: c.muted)),
            for (final s in sessions)
              ShortText(
                l10n.strength.planSessionLine(s.title, s.minutes, isStrength: s.kind == SessionKind.strength),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong),
              ),
          ]),
        ),
        PopupMenuButton<String>(
          tooltip: l10n.strength.planOptions,
          icon: Icon(Icons.more_vert, color: c.muted),
          onSelected: (v) async {
            switch (v) {
              case 'see':
                context.push('/bienvenida/plan');
              case 'hide':
                ref.read(localFlagProvider(UiFlag.weeklyPlanCardHidden).notifier).set(true);
                showToast(context, l10n.strength.planHidden, icon: Icons.visibility_off_outlined);
              case 'decline':
                await confirmDeclineWeeklyPlan(context, ref, plan);
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'see', child: Text(l10n.strength.seePlan)),
            PopupMenuItem(value: 'hide', child: Text(l10n.strength.hideFromHere)),
            PopupMenuItem(value: 'decline', child: Text(l10n.strength.leaveSuggestedPlan)),
          ],
        ),
      ]),
    );
  }
}
