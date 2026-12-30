import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/cardio_providers.dart';
import '../../app/language.dart';
import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/sim_providers.dart';
import '../../app/theme.dart';
import '../../core/common/units.dart';
import '../../data/ai/ai_service.dart';
import '../../data/repositories.dart';
import '../../l10n/l10n.dart';
import '../../platform/capability.dart';
import '../../platform/platform_providers.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import '../awards/awards_page.dart';
import '../today/customize_sheet.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final user = ref.watch(sessionUserProvider);
    final backend = ref.watch(backendProvider).kind;
    final theme = ref.watch(themeModeProvider);
    final weightUnit = ref.watch(weightUnitProvider);
    final ai = ref.watch(aiServiceProvider);
    final capabilities = ref.watch(capabilitiesProvider);
    final preview = ref.watch(previewEnabledProvider);
    final plan = ref.watch(simProvider).plan;
    final consent = ref.watch(consentProvider).value;

    return Scaffold(
      appBar: AppBar(title: BarTitle(l10n.nav.settings)),
      body: PageBody(children: [
        if (user != null)
          AppCard(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              CircleAvatar(
                backgroundColor: c.primarySoft,
                foregroundImage: user.photoUrl != null ? NetworkImage(user.photoUrl!) : null,
                child: Text(user.initial, style: TextStyle(color: c.primary, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SideBySide(
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(user.label, style: TextStyle(fontWeight: FontWeight.w600, color: c.fgStrong)),
                    if (user.email != null) Text(user.email!, style: TextStyle(fontSize: 12, color: c.muted)),
                  ]),
                  TextButton.icon(
                    onPressed: () async {
                      if (await confirm(context, l10n.settings.signOutAsk, accept: l10n.settings.signOut)) {
                        await ref.read(backendProvider).auth.signOut();
                      }
                    },
                    icon: const Icon(Icons.logout, size: 18),
                    label: Text(l10n.settings.leave),
                  ),
                ),
              ),
            ]),
          ),
        CardList(children: [
          ListTile(
            onTap: () => context.push('/perfil'),
            leading: const Icon(Icons.accessibility_new),
            title: Text(l10n.settings.bodyProfile, style: TextStyle(fontSize: 14, color: c.fgStrong)),
            subtitle: Text(l10n.settings.bodyProfileHint, style: TextStyle(fontSize: 12, color: c.muted)),
            trailing: Icon(Icons.chevron_right, color: c.faint),
          ),
          ListTile(
            onTap: () => context.push('/bienvenida/plan'),
            leading: const Icon(Icons.insights),
            title: Text(l10n.settings.weeklyPlan, style: TextStyle(fontSize: 14, color: c.fgStrong)),
            subtitle: Text(l10n.settings.weeklyPlanHint, style: TextStyle(fontSize: 12, color: c.muted)),
            trailing: Icon(Icons.chevron_right, color: c.faint),
          ),
          ListTile(
            onTap: () => context.push('/notificaciones'),
            leading: const Icon(Icons.notifications_none),
            title: Text(l10n.common.notifications, style: TextStyle(fontSize: 14, color: c.fgStrong)),
            subtitle: Text(l10n.settings.notificationsHint, style: TextStyle(fontSize: 12, color: c.muted)),
            trailing: Icon(Icons.chevron_right, color: c.faint),
          ),
        ]),
        if (preview)
          CardList(children: [
            ListTile(
              onTap: () => context.push(plan == SimPlan.free ? '/premium' : '/premium/suscripcion'),
              leading: const Icon(Icons.workspace_premium_outlined),
              title: Text(plan == SimPlan.free ? l10n.settings.premiumPlan : l10n.settings.mySubscription, style: TextStyle(fontSize: 14, color: c.fgStrong)),
              subtitle: Text(plan == SimPlan.free ? l10n.settings.premiumPlanHint : l10n.settings.mySubscriptionHint, style: TextStyle(fontSize: 12, color: c.muted)),
              trailing: Icon(Icons.chevron_right, color: c.faint),
            ),
            ListTile(
              onTap: () => context.push('/ajustes/datos'),
              leading: const Icon(Icons.shield_outlined),
              title: Text(l10n.settings.dataAndPrivacy, style: TextStyle(fontSize: 14, color: c.fgStrong)),
              subtitle: Text(l10n.settings.dataAndPrivacyHint, style: TextStyle(fontSize: 12, color: c.muted)),
              trailing: Icon(Icons.chevron_right, color: c.faint),
            ),
            ListTile(
              onTap: () => context.push('/bienvenida/terminos?estado=nuevo'),
              leading: const Icon(Icons.waving_hand_outlined),
              title: Text(l10n.settings.seeWelcome, style: TextStyle(fontSize: 14, color: c.fgStrong)),
              subtitle: Text(l10n.settings.seeWelcomeHint, style: TextStyle(fontSize: 12, color: c.muted)),
              trailing: Icon(Icons.chevron_right, color: c.faint),
            ),
          ]),
        SectionTitle(l10n.settings.language),
        AppSegmented<LanguageChoice>(
          value: ref.watch(languageChoiceProvider),
          segments: {
            LanguageChoice.system: Text(l10n.settings.languageSystem),
            LanguageChoice.es: Text(l10n.settings.spanish),
            LanguageChoice.en: Text(l10n.settings.english),
          },
          onChanged: (v) => ref.read(languageChoiceProvider.notifier).set(v),
        ),
        Text(l10n.settings.languageHint, style: TextStyle(fontSize: 11, color: c.faint, height: 1.4)),
        SectionTitle(l10n.settings.appearance),
        AppSegmented<ThemeMode>(
          value: theme,
          segments: {
            ThemeMode.system: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.brightness_auto), const SizedBox(width: 6), Text(l10n.settings.themeSystem)]),
            ThemeMode.light: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.light_mode), const SizedBox(width: 6), Text(l10n.settings.themeLight)]),
            ThemeMode.dark: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.dark_mode), const SizedBox(width: 6), Text(l10n.settings.themeDark)]),
          },
          onChanged: (m) => ref.read(themeModeProvider.notifier).set(m),
        ),
        SectionTitle(l10n.settings.today),
        CardList(children: [
          ListTile(
            onTap: () => showCustomizeToday(context),
            leading: const Icon(Icons.tune_rounded),
            title: Text(l10n.today.customize, style: TextStyle(fontSize: 14, color: c.fgStrong)),
            subtitle: Text(l10n.settings.customizeTodayHint, style: TextStyle(fontSize: 12, color: c.muted)),
            trailing: Icon(Icons.chevron_right, color: c.faint),
          ),
          SwitchListTile.adaptive(
            value: !ref.watch(localFlagProvider(UiFlag.paceHidden)),
            onChanged: (on) => ref.read(localFlagProvider(UiFlag.paceHidden).notifier).set(!on),
            secondary: Icon(Icons.av_timer, color: c.primary),
            title: Text(l10n.pace.setting, style: TextStyle(fontSize: 14, color: c.fgStrong)),
            subtitle: Text(l10n.pace.settingHint, style: TextStyle(fontSize: 12, color: c.muted)),
          ),
        ]),
        SectionTitle(l10n.tracking.whatYouSee),
        const CardList(children: [
          _ShowTile(flag: UiFlag.kcalHidden, icon: Icons.local_fire_department_outlined),
          _ShowTile(flag: UiFlag.weightHidden, icon: Icons.monitor_weight_outlined),
          _BodyLockTile(),
        ]),
        SectionTitle(l10n.awards.title),
        const AppCard(child: AwardOptionTiles()),
        SectionTitle(l10n.settings.units),
        AppSegmented<WeightUnit>(
          value: weightUnit,
          segments: {
            WeightUnit.kg: Text(l10n.settings.kilos),
            WeightUnit.lb: Text(l10n.settings.pounds),
          },
          onChanged: (u) => ref.read(weightUnitProvider.notifier).set(u),
        ),
        Text(
          l10n.settings.unitsHint,
          style: TextStyle(fontSize: 11, color: c.faint, height: 1.4),
        ),
        CardList(children: [
          ListTile(
            onTap: () => context.push('/ajustes/gimnasios'),
            leading: const Icon(Icons.location_on_outlined),
            title: Text(l10n.gym.gyms, style: TextStyle(fontSize: 14, color: c.fgStrong)),
            subtitle: Text(l10n.gym.gymsHint, style: TextStyle(fontSize: 12, color: c.muted)),
            trailing: Icon(Icons.chevron_right, color: c.faint),
          ),
        ]),
        SectionTitle(l10n.settings.routes),
        CardList(children: [
          SwitchListTile.adaptive(
            value: ref.watch(routeBonusEnabledProvider),
            onChanged: (on) => ref.read(routeBonusEnabledProvider.notifier).set(on),
            secondary: Icon(Icons.bolt, color: c.primary),
            title: Text(l10n.settings.routeBonus, style: TextStyle(fontSize: 14, color: c.fgStrong)),
            subtitle: Text(l10n.settings.routeBonusHint, style: TextStyle(fontSize: 12, color: c.muted)),
          ),
          SwitchListTile.adaptive(
            value: ref.watch(routeLiveActivityEnabledProvider),
            onChanged: (on) => ref.read(routeLiveActivityEnabledProvider.notifier).set(on),
            secondary: Icon(Icons.lock_clock, color: c.primary),
            title: Text(l10n.settings.lockScreenRoute, style: TextStyle(fontSize: 14, color: c.fgStrong)),
            subtitle: Text(l10n.settings.lockScreenRouteHint, style: TextStyle(fontSize: 12, color: c.muted)),
          ),
        ]),
        Text(
          l10n.settings.routeBonusNote,
          style: TextStyle(fontSize: 11, color: c.faint, height: 1.4),
        ),
        SectionTitle(l10n.settings.aiAssistant),
        AppCard(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Icon(Icons.auto_awesome, color: ai.mode == AiMode.off ? c.faint : c.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                switch (ai.mode) {
                  AiMode.gemini => l10n.settings.aiOn,
                  AiMode.demo => l10n.settings.aiDemo,
                  AiMode.off => l10n.settings.aiUnavailable,
                },
                style: TextStyle(fontSize: 13, color: c.fg),
              ),
            ),
          ]),
        ),
        SectionTitle(l10n.settings.systemIntegrations),
        AsyncView(
          capabilities,
          builder: (map) => CardList(children: [
            // Lo que la app todavía no hace no se anuncia.
            for (final entry in map.entries)
              if (entry.value != CapabilityStatus.notImplemented) _CapabilityRow(capability: entry.key, status: entry.value),
          ]),
        ),
        Text(
          l10n.settings.integrationsHint,
          style: TextStyle(fontSize: 11, color: c.faint, height: 1.4),
        ),
        SectionTitle(l10n.settings.data),
        AppCard(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Icon(backend == BackendKind.firebase ? Icons.cloud_done_outlined : Icons.science_outlined, color: c.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                switch (backend) {
                  BackendKind.firebase => l10n.settings.dataHint,
                  BackendKind.emulator => l10n.settings.dataEmulator,
                  BackendKind.memory => l10n.settings.dataDemo,
                },
                style: TextStyle(fontSize: 13, color: c.fg),
              ),
            ),
          ]),
        ),
        CardList(children: [
          ListTile(
            onTap: () => context.push('/bienvenida/terminos'),
            leading: const Icon(Icons.gavel_outlined),
            title: Text(l10n.welcome.terms, style: TextStyle(fontSize: 14, color: c.fgStrong)),
            subtitle: consent == null
                ? null
                : Text(l10n.settings.termsAccepted(consent.version, fullDate(consent.date)), style: TextStyle(fontSize: 12, color: c.muted)),
            trailing: Icon(Icons.chevron_right, color: c.faint),
          ),
          ListTile(
            onTap: () => context.push('/ajustes/creditos'),
            leading: const Icon(Icons.favorite_border),
            title: Text(l10n.settings.credits, style: TextStyle(fontSize: 14, color: c.fgStrong)),
            subtitle: Text(l10n.settings.creditsHint, style: TextStyle(fontSize: 12, color: c.muted)),
            trailing: Icon(Icons.chevron_right, color: c.faint),
          ),
        ]),
      ]),
    );
  }
}

/// Ver o no las calorías y el peso (R25.6).
class _ShowTile extends ConsumerWidget {
  const _ShowTile({required this.flag, required this.icon});

  final UiFlag flag;
  final IconData icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.tracking;
    final kcal = flag == UiFlag.kcalHidden;
    return SwitchListTile.adaptive(
      value: !ref.watch(localFlagProvider(flag)),
      onChanged: (on) => ref.read(localFlagProvider(flag).notifier).set(!on),
      secondary: Icon(icon, color: c.primary),
      title: Text(kcal ? t.showKcal : t.showWeight, style: TextStyle(fontSize: 14, color: c.fgStrong)),
      subtitle: Text(kcal ? t.showKcalHint : t.showWeightHint, style: TextStyle(fontSize: 12, color: c.muted)),
    );
  }
}

/// Fotos y medidas con Face ID (R25.7).
class _BodyLockTile extends ConsumerWidget {
  const _BodyLockTile();

  Future<void> _set(BuildContext context, WidgetRef ref, bool on) async {
    var done = false;
    final ok = await runGuarded(context, () async => done = await ref.read(bodyLockProvider.notifier).setEnabled(on));
    // Sin código en el teléfono no hay con qué proteger; si la persona canceló, no se dice nada.
    if (ok && !done && on && context.mounted && !await ref.read(deviceServiceProvider).canAuthenticate() && context.mounted) {
      showToast(context, l10n.tracking.lockUnavailable, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return SwitchListTile.adaptive(
      value: ref.watch(localFlagProvider(UiFlag.bodyLocked)),
      onChanged: (on) => _set(context, ref, on),
      secondary: Icon(Icons.lock_outline, color: c.primary),
      title: Text(l10n.tracking.lockBody, style: TextStyle(fontSize: 14, color: c.fgStrong)),
      subtitle: Text(l10n.tracking.lockBodyHint, style: TextStyle(fontSize: 12, color: c.muted)),
    );
  }
}

class _CapabilityRow extends ConsumerWidget {
  const _CapabilityRow({required this.capability, required this.status});

  final Capability capability;
  final CapabilityStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final icon = switch (capability) {
      Capability.health => Icons.favorite_border,
      Capability.pedometer => Icons.directions_walk,
      Capability.location => Icons.location_on_outlined,
      Capability.camera => Icons.qr_code_scanner,
      Capability.notifications => Icons.notifications_none,
    };
    final connectable = capability == Capability.health || capability == Capability.notifications;
    final (text, color) = switch (status) {
      CapabilityStatus.granted => (capability == Capability.health ? l10n.settings.connected : l10n.settings.activeStatus, c.success),
      CapabilityStatus.denied => (l10n.settings.noPermission, c.danger),
      CapabilityStatus.notDetermined => (connectable ? l10n.settings.connect : l10n.settings.askedWhenUsed, connectable ? c.primary : c.muted),
      CapabilityStatus.notImplemented || CapabilityStatus.unsupported => (l10n.settings.notAvailableHere, c.faint),
    };
    final canConnect = connectable && status == CapabilityStatus.notDetermined;
    final large = largeText(context, from: 1.3);
    final purpose = Text(capability.purpose, style: TextStyle(fontSize: 12, color: c.muted));
    final state = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(6)),
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.fgStrong)),
    );
    return ListTile(
      onTap: canConnect
          ? () => runGuarded(context, () => capability == Capability.health ? connectHealth(ref) : requestNotifications(ref))
          : null,
      leading: Icon(icon),
      title: Text(capability.label, style: TextStyle(fontSize: 14, color: c.fgStrong)),
      subtitle: large ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [purpose, const SizedBox(height: 6), state]) : purpose,
      trailing: large ? null : state,
    );
  }
}
