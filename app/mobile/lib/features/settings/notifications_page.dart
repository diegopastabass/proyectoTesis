import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/group_providers.dart';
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
    // Con un plan semanal, los días los pone el plan.
    final week = ref.watch(weeklyPlanProvider).value;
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
            title: l10n.nav.strength,
            subtitle: week != null ? l10n.settings.planDaysHint : (nextRoutine != null ? l10n.settings.trainingProgramHint : l10n.settings.trainingDaysHint),
            value: settings.training,
            // Parte a la hora en que suele entrenar, mientras no haya elegido otra.
            onChanged: (on) => update(
                settings.copyWith(training: on, trainingAt: on && settings.trainingAt == ReminderSettings.defaultTrainingAt ? ref.read(usualNoticesProvider).strength : null),
                enabling: on),
            trailing: timeButton(settings.trainingAt, (m) => update(settings.copyWith(trainingAt: m)), enabled: settings.training),
          ),
          _SwitchRow(
            icon: Icons.directions_run,
            title: l10n.nav.cardio,
            subtitle: week != null ? l10n.settings.planDaysHint : l10n.settings.cardioDaysHint,
            value: settings.cardio,
            onChanged: (on) => update(
                settings.copyWith(cardio: on, cardioAt: on && settings.cardioAt == ReminderSettings.defaultCardioAt ? ref.read(usualNoticesProvider).cardio : null),
                enabling: on),
            trailing: timeButton(settings.cardioAt, (m) => update(settings.copyWith(cardioAt: m)), enabled: settings.cardio),
          ),
          if (week != null)
            ListTile(
              onTap: () => context.push('/semana'),
              title: Text(l10n.settings.daysFromWeek, style: TextStyle(fontSize: 13.5, height: 1.35, color: c.fg)),
              trailing: Icon(Icons.chevron_right, color: c.faint),
            )
          else ...[
            _DayPicker(
              title: plan.hasProgram ? l10n.settings.programDays : l10n.settings.strengthDays,
              days: plan.weekdays,
              onChanged: (days) => runGuarded(context, () => ref.read(nutritionActionsProvider).saveTrainingPlan(plan.copyWith(weekdays: days))),
            ),
            if (settings.cardio) _DayPicker(title: l10n.settings.cardioDays, days: settings.cardioDays, onChanged: (days) => update(settings.copyWith(cardioDays: days))),
          ],
          _SwitchRow(
            icon: Icons.speed,
            title: l10n.settings.fatigueAlerts,
            subtitle: l10n.settings.fatigueAlertsHint,
            value: settings.fatigue,
            onChanged: (on) => update(settings.copyWith(fatigue: on), enabling: on),
            trailing: const SizedBox.shrink(),
          ),
        ]),
        SectionTitle(l10n.settings.waterAndWeight),
        CardList(children: [
          _SwitchRow(
            icon: Icons.water_drop_outlined,
            title: l10n.settings.water,
            subtitle: l10n.settings.waterHint,
            value: settings.water,
            onChanged: (on) => update(settings.copyWith(water: on), enabling: on),
            trailing: Semantics(container: true, button: true, child: PopupMenuButton<int>(
              enabled: settings.water,
              tooltip: l10n.settings.howOften,
              initialValue: settings.waterEvery,
              onSelected: (h) => update(settings.copyWith(waterEvery: h)),
              itemBuilder: (_) => [for (final h in waterIntervals) PopupMenuItem(value: h, child: Text(l10n.settings.everyHours(h)))],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Text(l10n.settings.everyHours(settings.waterEvery), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: settings.water ? c.primary : c.fg.withValues(alpha: 0.38))),
              ),
            )),
          ),
          _SwitchRow(
            icon: Icons.monitor_weight_outlined,
            title: l10n.settings.weighIn,
            subtitle: l10n.settings.weighInHint,
            value: settings.weigh,
            onChanged: (on) => update(settings.copyWith(weigh: on), enabling: on),
            trailing: timeButton(settings.weighAt, (m) => update(settings.copyWith(weighAt: m)), enabled: settings.weigh),
          ),
          if (settings.weigh) _DayPicker(title: l10n.settings.weighDays, days: settings.weighDays, onChanged: (days) => update(settings.copyWith(weighDays: days))),
        ]),
        SectionTitle(l10n.settings.progress),
        CardList(children: [
          if (ref.watch(streakVisibleProvider))
            _SwitchRow(
              icon: Icons.local_fire_department_outlined,
              title: l10n.settings.streakAtRisk,
              subtitle: l10n.settings.streakAtRiskHint,
              value: settings.streak,
              onChanged: (on) => update(settings.copyWith(streak: on), enabling: on),
              trailing: timeButton(settings.streakAt, (m) => update(settings.copyWith(streakAt: m)), enabled: settings.streak),
            ),
          _SwitchRow(
            icon: Icons.auto_awesome,
            title: l10n.settings.recapReady,
            subtitle: l10n.settings.recapReadyHint(formatClock(recapAt)),
            value: settings.recap,
            onChanged: (on) => update(settings.copyWith(recap: on), enabling: on),
            trailing: const SizedBox.shrink(),
          ),
          // Quien no está en ningún reto no necesita la opción.
          if (ref.watch(joinedGroupsProvider).isNotEmpty)
            _SwitchRow(
              icon: Icons.groups_outlined,
              title: l10n.groups.title,
              subtitle: l10n.groups.noticeHint,
              value: settings.groups,
              onChanged: (on) => update(settings.copyWith(groups: on), enabling: on),
              trailing: const SizedBox.shrink(),
            ),
        ]),
        if (upcoming.isNotEmpty) ...[
          SectionTitle(l10n.settings.nextReminders),
          CardList(children: [
            for (final r in upcoming.take(6))
              ListTile(
                dense: true,
                leading: Icon(switch (r.kind) {
                  ReminderKind.meal => Icons.restaurant,
                  ReminderKind.training => Icons.fitness_center,
                  ReminderKind.cardio => Icons.directions_run,
                  ReminderKind.water => Icons.water_drop_outlined,
                  ReminderKind.weigh => Icons.monitor_weight_outlined,
                  ReminderKind.streak => Icons.local_fire_department_outlined,
                  ReminderKind.fatigue => Icons.speed,
                  ReminderKind.recap => Icons.auto_awesome,
                  ReminderKind.group => Icons.groups_outlined,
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
        // La hora va al lado y se toca aparte: el interruptor lleva su propio nombre.
        MergeSemantics(child: Semantics(label: title, child: Switch.adaptive(value: value, onChanged: onChanged))),
      ]),
    );
  }
}

/// Los siete días de la semana, para elegir algunos.
class _DayPicker extends StatelessWidget {
  const _DayPicker({required this.title, required this.days, required this.onChanged});

  final String title;
  final Set<int> days;
  final ValueChanged<Set<int>> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(fontSize: 12.5, color: c.muted)),
        const SizedBox(height: 6),
        Row(children: [
          for (var d = 1; d <= 7; d++)
            Expanded(
              child: _DayToggle(
                label: l10n.format.weekdayInitials[d - 1],
                name: '$title: ${l10n.format.weekdays[d - 1]}',
                selected: days.contains(d),
                onTap: () => onChanged(days.contains(d) ? days.difference({d}) : {...days, d}),
              ),
            ),
        ]),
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
      container: true,
      button: true,
      selected: selected,
      label: name,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        // El dibujo mide 36 y la zona que se toca, 44.
        child: Container(
          height: 36,
          margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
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
