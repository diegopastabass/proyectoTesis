import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/activity/reminders.dart';
import '../../core/strength/plan.dart';
import '../../l10n/l10n.dart';
import '../../platform/capability.dart';
import '../../platform/platform_providers.dart';
import '../../ui/widgets.dart';

/// Se ofrecen los recordatorios a quien aceptó un plan o ya registró algo, y todavía no
/// los configura en este teléfono (R32.2).
final remindersOfferProvider = Provider<bool>((ref) {
  if (ref.watch(localFlagProvider(UiFlag.remindersOffered)) || ref.watch(reminderSettingsProvider).configured) return false;
  final status = ref.watch(notificationStatusProvider).value;
  if (status != CapabilityStatus.granted && status != CapabilityStatus.notDetermined) return false;
  return ref.watch(weeklyPlanProvider).value != null || (ref.watch(streakProvider).value?.current ?? 0) > 0;
});

/// Pide el permiso la primera vez que se activa un recordatorio.
Future<void> ensureNotificationPermission(BuildContext context, WidgetRef ref) async {
  final status = await ref.read(notificationStatusProvider.future);
  if (status != CapabilityStatus.notDetermined) return;
  final result = await requestNotifications(ref);
  if (result == CapabilityStatus.denied && context.mounted) showToast(context, l10n.welcome.remindersDenied, error: true);
}

/// Días en que se avisa si no hay un plan que los diga.
Set<int> reminderDays(TrainingPlan plan) => plan.weekdays.isEmpty ? defaultWeekdays(3) : plan.weekdays;

/// Activa los recordatorios sugeridos.
Future<void> turnOnSuggestedReminders(BuildContext context, WidgetRef ref) async {
  final plan = ref.read(trainingPlanProvider).value ?? const TrainingPlan();
  final settings = ref.read(reminderSettingsProvider.notifier);
  final actions = ref.read(nutritionActionsProvider);
  final usual = ref.read(usualNoticesProvider);
  final hasWeek = ref.read(weeklyPlanProvider).value != null;
  await ensureNotificationPermission(context, ref);
  settings.set(ReminderSettings.suggested.copyWith(trainingAt: usual.strength, cardioAt: usual.cardio));
  if (plan.weekdays.isEmpty && !hasWeek) await actions.saveTrainingPlan(plan.copyWith(weekdays: reminderDays(plan)));
}

/// Tarjeta que propone activar los recordatorios. Se responde una sola vez.
class RemindersCard extends ConsumerWidget {
  const RemindersCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.welcome;
    final week = ref.watch(weeklyPlanProvider).value;
    final days = (week == null ? reminderDays(ref.watch(trainingPlanProvider).value ?? const TrainingPlan()) : {for (final s in week.sessions) s.weekday}).toList()..sort();
    void answered() => ref.read(localFlagProvider(UiFlag.remindersOffered).notifier).set(true);
    return AppCard(
      borderColor: c.primary.withValues(alpha: 0.5),
      padding: const EdgeInsets.fromLTRB(14, 8, 4, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.notifications_active_outlined, size: 20, color: c.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(t.reminders, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong))),
          IconButton(tooltip: t.notNow, onPressed: answered, icon: Icon(Icons.close, size: 20, color: c.muted)),
        ]),
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
              t.remindersText(l10n.format.list([for (final d in days) l10n.format.weekdays[d - 1]])),
              style: TextStyle(fontSize: 14, height: 1.35, color: c.fg),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () async {
                await runGuarded(context, () => turnOnSuggestedReminders(context, ref), success: t.remindersOn);
                answered();
              },
              child: Text(t.turnOn),
            ),
            TextButton(
              onPressed: () {
                answered();
                context.push('/notificaciones');
              },
              child: Text(t.chooseReminders),
            ),
          ]),
        ),
      ]),
    );
  }
}
