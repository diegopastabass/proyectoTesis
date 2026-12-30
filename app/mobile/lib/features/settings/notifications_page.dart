import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/activity/reminders.dart';
import '../../core/common/date.dart';
import '../../core/nutrition/models.dart';
import '../../core/strength/plan.dart';
import '../../l10n/l10n.dart';
import '../../platform/capability.dart';
import '../../platform/platform_providers.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import '../today/reminders_card.dart';

/// Recordatorios para registrar comidas, entrenar y mantener la racha.
class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final settings = ref.watch(reminderSettingsProvider);
    final status = ref.watch(notificationStatusProvider).value;
    final plan = ref.watch(trainingPlanProvider).value ?? const TrainingPlan();
    final nextRoutine = ref.watch(nextRoutineProvider);
    final upcoming = ref.watch(reminderPlanProvider) ?? const [];
    final ctrl = ref.read(reminderSettingsProvider.notifier);

    Future<void> update(ReminderSettings next, {bool enabling = false}) async {
      if (enabling) await ensureNotificationPermission(context, ref);
      ctrl.set(next);
    }

    Widget timeButton(int minutes, ValueChanged<int> onPicked, {required bool enabled}) => TextButton(
          onPressed: enabled ? () async => onPicked(await pickTime(context, minutes: minutes) ?? minutes) : null,
          child: Text(formatClock(minutes), style: const TextStyle(fontFeatures: tabular)),
        );

    return Scaffold(
      appBar: AppBar(title: BarTitle(l10n.common.notifications)),
      body: PageBody(gap: 12, children: [
        _PermissionCard(status: status, onRequest: () => ensureNotificationPermission(context, ref)),
        if (!settings.reminds)
          FilledButton.icon(
            onPressed: () => runGuarded(context, () => turnOnSuggestedReminders(context, ref)),
            icon: const Icon(Icons.notifications_active_outlined, size: 18),
            label: Text(l10n.settings.turnOnSuggested),
          ),
        SectionTitle(l10n.settings.meals),
        CardList(children: [
          for (final slot in MealSlot.values)
            _SwitchRow(
              icon: slot.icon,
              title: slot.label,
              subtitle: l10n.settings.mealsHint,
              value: settings.meals.containsKey(slot),
              onChanged: (on) => update(settings.withMeal(slot, on ? defaultMealTimes[slot] : null), enabling: on),
              trailing: timeButton(settings.meals[slot] ?? defaultMealTimes[slot]!, (m) => update(settings.withMeal(slot, m)),
                  enabled: settings.meals.containsKey(slot)),
            ),
        ]),
        SectionTitle(l10n.settings.training),
        CardList(children: [
          _SwitchRow(
            icon: Icons.fitness_center,
            title: l10n.notices.trainToday,
            subtitle: nextRoutine != null ? l10n.settings.trainingProgramHint : l10n.settings.trainingDaysHint,
            value: settings.training,
            onChanged: (on) => update(settings.copyWith(training: on), enabling: on),
            trailing: timeButton(settings.trainingAt, (m) => update(settings.copyWith(trainingAt: m)), enabled: settings.training),
          ),
          _SwitchRow(
            icon: Icons.speed,
            title: l10n.settings.fatigueAlerts,
            subtitle: l10n.settings.fatigueAlertsHint,
            value: settings.fatigue,
            onChanged: (on) => update(settings.copyWith(fatigue: on), enabling: on),
            trailing: const SizedBox.shrink(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(plan.hasProgram ? l10n.settings.programDays : l10n.settings.trainingDays, style: TextStyle(fontSize: 12, color: c.muted)),
              const SizedBox(height: 8),
              Row(children: [
                for (var d = 1; d <= 7; d++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: _DayToggle(
                        label: l10n.format.weekdayInitials[d - 1],
                        name: l10n.format.weekdays[d - 1],
                        selected: plan.weekdays.contains(d),
                        onTap: () {
                          final days = {...plan.weekdays};
                          if (!days.remove(d)) days.add(d);
                          runGuarded(context, () => ref.read(nutritionActionsProvider).saveTrainingPlan(plan.copyWith(weekdays: days)));
                        },
                      ),
                    ),
                  ),
              ]),
            ]),
          ),
        ]),
        if (ref.watch(streakVisibleProvider)) ...[
        SectionTitle(l10n.settings.streak),
        CardList(children: [
          _SwitchRow(
            icon: Icons.local_fire_department_outlined,
            title: l10n.settings.streakAtRisk,
            subtitle: l10n.settings.streakAtRiskHint,
            value: settings.streak,
            onChanged: (on) => update(settings.copyWith(streak: on), enabling: on),
            trailing: timeButton(settings.streakAt, (m) => update(settings.copyWith(streakAt: m)), enabled: settings.streak),
          ),
        ]),
        ],
        if (upcoming.isNotEmpty) ...[
          SectionTitle(l10n.settings.nextReminders),
          CardList(children: [
            for (final r in upcoming.take(6))
              ListTile(
                dense: true,
                leading: Icon(switch (r.kind) {
                  ReminderKind.meal => Icons.restaurant,
                  ReminderKind.training => Icons.fitness_center,
                  ReminderKind.streak => Icons.local_fire_department_outlined,
                  ReminderKind.fatigue => Icons.speed,
                }, size: 20, color: c.muted),
                title: Text(r.title, style: TextStyle(fontSize: 13, color: c.fgStrong)),
                subtitle: Text(
                  '${capitalize(relativeDayLabel(toDateKey(r.at)))} · ${formatClock(r.at.hour * 60 + r.at.minute)}',
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
              ),
          ]),
        ],
        Text(
          l10n.settings.remindersHow,
          style: TextStyle(fontSize: 11, color: c.faint, height: 1.5),
        ),
      ]),
    );
  }
}

/// "hoy", "mañana" o "jue, 30 oct".
String relativeDayLabel(String date) {
  final today = todayKey();
  if (date == today) return l10n.format.today;
  if (date == addDays(today, 1)) return l10n.format.tomorrow;
  return weekdayDate(date);
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({required this.status, required this.onRequest});

  final CapabilityStatus? status;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (icon, color, text) = switch (status) {
      CapabilityStatus.granted => (Icons.notifications_active, c.success, l10n.settings.notificationsAllowed),
      CapabilityStatus.denied => (Icons.notifications_off_outlined, c.danger, l10n.settings.notificationsBlocked),
      CapabilityStatus.notDetermined => (Icons.notifications_none, c.warning, l10n.settings.notificationsWillAsk),
      _ => (Icons.phone_iphone, c.faint, l10n.settings.notificationsOnIphone),
    };
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        Icon(icon, color: color),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: TextStyle(fontSize: 13, color: c.fg, height: 1.4))),
        if (status == CapabilityStatus.denied)
          TextButton(onPressed: () => launchUrl(Uri.parse('app-settings:')), child: Text(l10n.nav.settings))
        else if (status == CapabilityStatus.notDetermined)
          TextButton(onPressed: onRequest, child: Text(l10n.settings.allow)),
      ]),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.icon, required this.title, required this.subtitle, required this.value, required this.onChanged, required this.trailing});

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Con texto grande la hora no cabe al lado del interruptor: baja una línea.
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
      child: Row(children: [
        Icon(icon, size: 20, color: c.muted),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontSize: 14, color: c.fgStrong)),
            Text(subtitle, style: TextStyle(fontSize: 11, color: c.faint)),
            if (large) trailing,
          ]),
        ),
        if (!large) trailing,
        Switch.adaptive(value: value, onChanged: onChanged, activeTrackColor: c.primary),
      ]),
    );
  }
}

class _DayToggle extends StatelessWidget {
  const _DayToggle({required this.label, required this.name, required this.selected, required this.onTap});

  final String label;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      label: l10n.settings.trainOn(name),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: selected ? c.gradient : null,
            border: selected ? null : Border.all(color: c.border),
            shape: BoxShape.circle,
          ),
          child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: selected ? c.onPrimary : c.muted)),
        ),
      ),
    );
  }
}
