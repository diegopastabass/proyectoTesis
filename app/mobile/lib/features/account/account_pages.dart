/// Control de datos (CU-21) y suscripción (CU-24 y CU-25). Pantallas de diseño: el
/// pago y la cuenta aún no están conectados, y aquí nunca se borra ni se cobra nada real.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation.dart';
import '../../app/sim_providers.dart';
import '../../app/theme.dart';
import '../../core/account/consent.dart' show termsVersion;
import '../../core/common/date.dart';
import '../../data/simulated/sim_data.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/sim_widgets.dart';
import '../../ui/widgets.dart';

/// CU-21: revisar y corregir los datos, y decidir qué puede leer la aplicación.
class PrivacyPage extends ConsumerStatefulWidget {
  const PrivacyPage({super.key});

  @override
  ConsumerState<PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends ConsumerState<PrivacyPage> {
  bool _location = true;
  bool _notifications = true;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final health = ref.watch(simProvider).healthConnected;
    TextStyle title() => TextStyle(fontSize: 14, color: c.fgStrong);
    TextStyle sub() => TextStyle(fontSize: 12, color: c.muted);
    Widget data(String label, String value) => ListTile(
          dense: true,
          onTap: () => context.push('/perfil'),
          title: Text(label, style: title()),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(value, style: TextStyle(fontSize: 14, color: c.muted, fontFeatures: tabular)),
            Icon(Icons.chevron_right, color: c.faint),
          ]),
        );
    return Scaffold(
      appBar: AppBar(title: BarTitle(l10n.account.dataAndPrivacy)),
      body: PageBody(children: [
        SectionTitle(l10n.account.yourData),
        CardList(children: [
          data(l10n.common.name, l10n.common.demoUser),
          data(l10n.account.birthDate, l10n.account.birthDateSample),
          data(l10n.account.height, '178 cm'),
          data(l10n.common.weight, '82 kg'),
        ]),
        SectionTitle(l10n.account.permissions),
        CardList(children: [
          SwitchListTile.adaptive(
            value: health,
            onChanged: (v) {
              ref.read(simProvider.notifier).connectHealth(v);
              showToast(context, v ? l10n.account.healthConnected : l10n.account.healthDisconnected);
            },
            title: Text(l10n.account.healthData, style: title()),
            subtitle: Text(l10n.account.healthDataHint, style: sub()),
          ),
          SwitchListTile.adaptive(
            value: _location,
            onChanged: (v) => setState(() => _location = v),
            title: Text(l10n.account.location, style: title()),
            subtitle: Text(l10n.account.locationHint, style: sub()),
          ),
          SwitchListTile.adaptive(
            value: _notifications,
            onChanged: (v) => setState(() => _notifications = v),
            title: Text(l10n.common.notifications, style: title()),
            subtitle: Text(l10n.account.notificationsHint, style: sub()),
          ),
        ]),
        SectionTitle(l10n.account.yourAccount),
        CardList(children: [
          ListTile(
            dense: true,
            onTap: () => context.push('/bienvenida/terminos'),
            leading: const Icon(Icons.description_outlined),
            title: Text(l10n.account.terms, style: title()),
            subtitle: Text(l10n.account.termsAccepted(termsVersion), style: sub()),
            trailing: Icon(Icons.chevron_right, color: c.faint),
          ),
          ListTile(
            dense: true,
            onTap: () => context.push('/ajustes/datos/eliminar'),
            leading: Icon(Icons.delete_outline, color: c.danger),
            title: Text(l10n.account.deleteAccount, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.danger)),
            subtitle: Text(l10n.account.deleteAccountHint, style: sub()),
          ),
        ]),
      ]),
    );
  }
}

/// CU-21: confirmación para eliminar la cuenta. Es de diseño: no borra nada.
class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({super.key, this.example = false});

  final bool example;

  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  late final _confirm = TextEditingController(text: widget.example ? l10n.account.confirmWord : '');

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ready = _confirm.text.trim().toUpperCase() == l10n.account.confirmWord;
    return Scaffold(
      appBar: AppBar(title: BarTitle(l10n.account.deleteAccount)),
      bottomNavigationBar: BottomActions(children: [
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: c.danger),
          onPressed: ready
              ? () {
                  showToast(context, l10n.account.demoNothingDeleted);
                  context.backOr('/ajustes/datos');
                }
              : null,
          child: Text(l10n.account.deleteForever),
        ),
        OutlinedButton(onPressed: () => context.backOr('/ajustes/datos'), child: Text(l10n.common.cancel)),
      ]),
      body: PageBody(children: [
        InfoNote(icon: Icons.warning_amber_rounded, color: c.danger, title: l10n.account.cantUndo, text: l10n.account.deletionLaw),
        CardList(header: CardHeader(l10n.account.whatIsDeleted), children: [
          for (final (icon, text) in [
            (Icons.fitness_center, l10n.account.delWorkouts),
            (Icons.restaurant, l10n.account.delMeals),
            (Icons.route_outlined, l10n.account.delRoutes),
            (Icons.groups_outlined, l10n.account.delPosts),
          ])
            ListTile(dense: true, leading: Icon(icon, color: c.muted), title: Text(text, style: TextStyle(fontSize: 14, color: c.fgStrong))),
        ]),
        InfoNote(icon: Icons.credit_card_off_outlined, color: c.warning, text: l10n.account.cancelInStore),
        Text(l10n.account.typeToConfirm, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
        TextField(controller: _confirm, onChanged: (_) => setState(() {}), textCapitalization: TextCapitalization.characters, decoration: InputDecoration(hintText: l10n.account.confirmWord)),
      ]),
    );
  }
}

/// CU-24: qué incluye el plan premium, su precio final y cada cuánto se cobra.
class PremiumPage extends ConsumerStatefulWidget {
  const PremiumPage({super.key, this.estado});

  /// activo o rechazado (los usa el modo de capturas).
  final String? estado;

  @override
  ConsumerState<PremiumPage> createState() => _PremiumPageState();
}

class _PremiumPageState extends ConsumerState<PremiumPage> {
  late final bool _declined = widget.estado == 'rechazado';

  Future<void> _buy() async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      builder: (sheet) => const _StoreSheet(),
    );
    if (ok == true) ref.read(simProvider.notifier).setPlan(SimPlan.premium);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final active = widget.estado == 'activo' || ref.watch(simProvider).plan == SimPlan.premium;
    return Scaffold(
      appBar: AppBar(title: BarTitle(l10n.account.premiumPlan)),
      bottomNavigationBar: BottomActions(children: [
        if (active)
          FilledButton(onPressed: () => context.push('/premium/suscripcion'), child: Text(l10n.account.seeSubscription))
        else ...[
          FilledButton(onPressed: _buy, child: Text(l10n.account.subscribeFor(simPremiumPrice))),
          TextButton(onPressed: () => context.backOr('/ajustes'), child: Text(l10n.account.stayFree)),
        ],
      ]),
      body: PageBody(children: [
        if (active)
          InfoNote(icon: Icons.check_circle, color: c.success, title: l10n.account.alreadyPremium, text: l10n.account.allActive)
        else
          Column(children: [
            const GradientIcon(Icons.workspace_premium_outlined, size: 62),
            const SizedBox(height: 12),
            Text(l10n.account.premiumPitch, textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: c.fgStrong)),
          ]),
        if (_declined) InfoNote(icon: Icons.error_outline, color: c.danger, title: l10n.account.paymentFailed, text: l10n.account.paymentRejected),
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l10n.account.perMonth(simPremiumPrice), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: c.fgStrong, fontFeatures: tabular)),
                Text(l10n.account.finalPrice, style: TextStyle(fontSize: 12, color: c.muted)),
                Text(l10n.account.billedMonthly, style: TextStyle(fontSize: 12, color: c.muted)),
                Text(l10n.account.cancelAnytime, style: TextStyle(fontSize: 12, color: c.muted)),
              ]),
            ),
          ]),
        ),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Row(children: [
                Expanded(child: Text(l10n.account.whatsIncluded, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong))),
                SizedBox(width: 56, child: Text(l10n.account.free, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.muted))),
                SizedBox(width: 56, child: Text(l10n.account.premium, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.primary))),
              ]),
            ),
            for (final (text, free) in l10n.account.planRows) ...[
              const Divider(indent: 14),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 7, 14, 7),
                child: Row(children: [
                  Expanded(child: Text(text, style: TextStyle(fontSize: 13, height: 1.25, color: c.fg))),
                  SizedBox(width: 56, child: Icon(free ? Icons.check : Icons.remove, size: 18, color: free ? c.primary : c.faint)),
                  SizedBox(width: 56, child: Icon(Icons.check, size: 18, color: c.primary)),
                ]),
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}

/// Lugar donde se abre el pago de la tienda. Es una representación: no hay cobros.
class _StoreSheet extends StatelessWidget {
  const _StoreSheet();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.account.storePayment, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: c.fgStrong)),
          const SizedBox(height: 6),
          Text(l10n.account.storePaymentHint, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
          const SizedBox(height: 14),
          AppCard(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(child: Text(l10n.account.premiumMonthly, style: TextStyle(fontSize: 14, color: c.fgStrong))),
              Text(simPremiumPrice, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.fgStrong)),
            ]),
          ),
          const SizedBox(height: 14),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.account.simulateApproved)),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.nav.close)),
        ]),
      ),
    );
  }
}

/// CU-25: datos de la suscripción y cancelación.
class SubscriptionPage extends ConsumerWidget {
  const SubscriptionPage({super.key, this.canceled = false});

  final bool canceled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final isCanceled = canceled || ref.watch(simProvider).plan == SimPlan.canceled;
    final next = longDate(addDays(todayKey(), 18));
    return Scaffold(
      appBar: AppBar(title: BarTitle(l10n.account.mySubscription)),
      bottomNavigationBar: isCanceled
          ? BottomActions(children: [
              FilledButton(
                onPressed: () {
                  ref.read(simProvider.notifier).setPlan(SimPlan.premium);
                  showToast(context, l10n.account.premiumStillActive);
                },
                child: Text(l10n.account.reactivate),
              ),
            ])
          : BottomActions(children: [
              OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: c.danger),
                onPressed: () async {
                  if (await confirm(context, l10n.account.toStoreHint, accept: l10n.account.goToStore, destructive: true)) {
                    ref.read(simProvider.notifier).setPlan(SimPlan.canceled);
                  }
                },
                child: Text(l10n.account.cancelSubscription),
              ),
            ]),
      body: PageBody(children: [
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const GradientIcon(Icons.workspace_premium_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l10n.account.premiumPlan, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.3, color: c.fgStrong)),
                  Text(l10n.account.monthlyWithVat(simPremiumPrice), style: TextStyle(fontSize: 13, color: c.muted)),
                ]),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: ShapeDecoration(color: (isCanceled ? c.warning : c.success).withValues(alpha: 0.16), shape: const StadiumBorder()),
                child: Text(isCanceled ? l10n.account.cancelled : l10n.account.active, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: isCanceled ? c.warning : c.success)),
              ),
            ]),
          ]),
        ),
        CardList(children: [
          ListTile(dense: true, leading: const Icon(Icons.event), title: Text(isCanceled ? l10n.account.premiumUntil : l10n.account.nextCharge, style: TextStyle(fontSize: 14, color: c.fgStrong)), trailing: Text(next, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong))),
          ListTile(dense: true, leading: const Icon(Icons.storefront_outlined), title: Text(l10n.account.paidThrough, style: TextStyle(fontSize: 14, color: c.fgStrong)), trailing: Text('App Store', style: TextStyle(fontSize: 14, color: c.muted))),
          ListTile(dense: true, leading: const Icon(Icons.autorenew), title: Text(l10n.account.renewal, style: TextStyle(fontSize: 14, color: c.fgStrong)), trailing: Text(isCanceled ? l10n.account.renewalOff : l10n.account.monthly, style: TextStyle(fontSize: 14, color: c.muted))),
        ]),
        if (isCanceled)
          InfoNote(icon: Icons.info_outline, color: c.warning, title: l10n.account.subscriptionCancelled, text: l10n.account.keepUntil(next))
        else
          Text(l10n.account.cancelInStoreHint, style: TextStyle(fontSize: 12, height: 1.35, color: c.faint)),
      ]),
    );
  }
}
