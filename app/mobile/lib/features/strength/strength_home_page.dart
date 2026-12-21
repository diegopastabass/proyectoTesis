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
import '../load/load_pages.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'active_workout_pill.dart';
import 'programs_page.dart';
import 'routine_list.dart';

const _weekDays = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

/// Empieza un entrenamiento (desde una rutina o libre), confirmando si ya hay otro en curso.
Future<void> startWorkout(BuildContext context, WidgetRef ref, [Routine? routine]) async {
  if (ref.read(activeWorkoutProvider) != null &&
      !await confirm(context, 'Ya tienes un entrenamiento en curso. ¿Descartarlo y empezar otro?', accept: 'Empezar otro', destructive: true)) {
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
    'Se quita el plan semanal sugerido${plan.programId != null ? ' y su programa de fuerza' : ''}. Tus rutinas y entrenamientos se conservan.',
    accept: 'Dejar el plan',
    destructive: true,
  )) {
    return false;
  }
  if (!context.mounted) return false;
  final flags = ref.read(localFlagProvider(UiFlag.strengthSuggestionDismissed).notifier);
  final ok = await runGuarded(context, () => ref.read(strengthActionsProvider).declineWeeklyPlan(), success: 'Plan sugerido quitado');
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
          option(Icons.playlist_add, 'Rutina desde cero', 'Eliges los ejercicios y sus series', '/fuerza/rutinas/nueva'),
          if (ai) option(Icons.auto_awesome, 'Contar mi sesión', 'Escríbela o díctala con tus palabras y el asistente la ordena', '/ia/fuerza'),
          option(Icons.view_week_outlined, 'Desde un programa', 'Rutinas armadas para 2 a 6 días por semana', '/fuerza/programas'),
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
    final text = answered ? 'Tu semana sugerida de fuerza y cardio está lista.' : 'Responde 10 preguntas y te armamos una semana de fuerza y cardio.';
    if (!prominent) {
      return AppCard(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        onTap: open,
        child: Row(children: [
          Icon(Icons.auto_awesome, size: 20, color: c.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('¿No sabes qué entrenar?', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.fgStrong)),
              Text(text, style: TextStyle(fontSize: 11, color: c.muted)),
            ]),
          ),
          IconButton(tooltip: 'No mostrar más', onPressed: dismiss, icon: Icon(Icons.close, size: 18, color: c.faint)),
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
              Text('¿No sabes qué entrenar?', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
              Text(text, style: TextStyle(fontSize: 12, color: c.muted)),
            ]),
          ),
          Icon(Icons.chevron_right, color: c.faint),
        ]),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(onPressed: dismiss, child: const Text('Ya tengo mis rutinas')),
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
    final active = ref.watch(activeWorkoutProvider);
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
        if (active != null)
          AppCard(
            borderColor: c.primary.withValues(alpha: 0.5),
            padding: const EdgeInsets.all(12),
            onTap: () => context.push('/fuerza/entrenar'),
            child: Row(children: [
              const GradientIcon(Icons.timer_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Entrenamiento en curso', style: TextStyle(fontSize: 12, color: c.muted)),
                  Row(children: [
                    Flexible(
                      child: Text('${active.name} · ', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
                    ),
                    ElapsedText(active.startedAt, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
                  ]),
                ]),
              ),
              Icon(Icons.chevron_right, color: c.faint),
            ]),
          ),
        AppCard(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text('Esta semana', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong))),
              if (streak > 0)
                Tooltip(
                  message: 'Semanas seguidas con al menos un entrenamiento',
                  child: Row(children: [
                    Icon(Icons.local_fire_department, size: 16, color: c.warning),
                    Text(' $streak ${streak == 1 ? 'semana seguida' : 'semanas seguidas'}',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.warning)),
                  ]),
                ),
            ]),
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
                      Text(_weekDays[i], style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: isToday ? c.primary : c.faint)),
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
                            ? Icon(Icons.fitness_center, size: 15, color: c.onPrimary, semanticLabel: 'Entrenaste')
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
                    Text('Tu programa', style: TextStyle(fontSize: 11, color: c.muted)),
                    Text(program.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
                    Text(
                      plan.weekdays.isEmpty ? 'Sin días elegidos' : 'Días: ${weekdaysLabel(plan.weekdays)}',
                      style: TextStyle(fontSize: 11, color: c.faint),
                    ),
                  ]),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Opciones del programa',
                  icon: Icon(Icons.more_vert, color: c.muted),
                  onSelected: (v) async {
                    switch (v) {
                      case 'days':
                        context.push('/notificaciones');
                      case 'change':
                        context.push('/fuerza/programas');
                      case 'leave':
                        if (await confirm(context, '¿Dejar de seguir ${program.name}? Sus rutinas se conservan.', accept: 'Dejar programa')) {
                          if (context.mounted) await runGuarded(context, () => ref.read(strengthActionsProvider).leaveProgram());
                        }
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'days', child: Text('Días y recordatorios')),
                    PopupMenuItem(value: 'change', child: Text('Cambiar de programa')),
                    PopupMenuItem(value: 'leave', child: Text('Dejar el programa')),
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
                    label: Text('Toca: ${next.name}'),
                  ),
                ),
              ],
              if (!remindersOn)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => context.push('/notificaciones'),
                    icon: const Icon(Icons.notifications_none, size: 16),
                    label: const Text('Avisarme los días de entrenamiento', style: TextStyle(fontSize: 12)),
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
          'Rutinas',
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            OutlinedButton.icon(
              onPressed: () => startWorkout(context, ref),
              icon: const Icon(Icons.play_arrow, size: 18),
              label: const Text('Libre'),
            ),
            const SizedBox(width: 6),
            IconButton.filled(tooltip: 'Nueva rutina', onPressed: () => _showNewRoutine(context, ref), icon: const Icon(Icons.add)),
          ]),
        ),
        if (s.routines.isEmpty)
          const AppCard(
            child: EmptyState(
              icon: Icons.playlist_add,
              title: 'Crea tu primera rutina',
              message: 'Por ejemplo "Rutina de pecho": eliges los ejercicios y sus series una vez y después solo la empiezas y la rellenas.',
            ),
          ),
        if (s.routines.isNotEmpty) RoutineList(data: s),
        if (s.workouts.isNotEmpty) ...[
          SectionTitle(
            'Últimos entrenamientos',
            trailing: TextButton(onPressed: () => context.go('/fuerza/historial'), child: const Text('Ver todo')),
          ),
          CardList(children: [
            for (final w in s.workouts.take(3))
              ListTile(
                onTap: () => context.push('/fuerza/historial/${w.id}'),
                title: Text(w.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: () {
                  final t = workoutTotals(w);
                  return Text('${shortDate(w.date)} · ${t.sets} series · ${formatVolume(t.volume, ref.watch(weightUnitProvider))}', style: TextStyle(fontSize: 12, color: c.faint));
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
    final label = day == today ? 'Hoy en tu plan' : 'Hoy descansas · ${weekdayShort[day - 1].toLowerCase()}';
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
              Text(
                '${s.kind == SessionKind.strength ? 'Fuerza: ' : ''}${s.title} · ${s.minutes} min',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong),
              ),
          ]),
        ),
        PopupMenuButton<String>(
          tooltip: 'Opciones del plan',
          icon: Icon(Icons.more_vert, color: c.muted),
          onSelected: (v) async {
            switch (v) {
              case 'see':
                context.push('/bienvenida/plan');
              case 'hide':
                ref.read(localFlagProvider(UiFlag.weeklyPlanCardHidden).notifier).set(true);
                showToast(context, 'Listo. El plan sigue activo: lo ves en Ajustes › Mi plan semanal.', icon: Icons.visibility_off_outlined);
              case 'decline':
                await confirmDeclineWeeklyPlan(context, ref, plan);
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'see', child: Text('Ver el plan')),
            PopupMenuItem(value: 'hide', child: Text('Ocultar de esta pantalla')),
            PopupMenuItem(value: 'decline', child: Text('Dejar el plan sugerido')),
          ],
        ),
      ]),
    );
  }
}
