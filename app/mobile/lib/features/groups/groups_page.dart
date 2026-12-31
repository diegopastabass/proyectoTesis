/// Los retos en que participa la persona (R36).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/group_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../../ui/otter.dart';
import '../../ui/widgets.dart';
import 'group_widgets.dart';

class GroupsPage extends ConsumerWidget {
  const GroupsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = l10n.groups;
    final today = ref.watch(todayProvider);
    final states = ref.watch(groupStatesProvider);
    final ended = [for (final s in states) if (s.progress?.challenge.ended(today) ?? false) s];
    final active = [for (final s in states) if (!ended.contains(s)) s];
    final actions = [
      FilledButton.icon(onPressed: () => _open(context, active.length, '/retos/nuevo'), icon: const Icon(Icons.add, size: 20), label: Text(t.create)),
      OutlinedButton(onPressed: () => _open(context, active.length, '/retos/entrar'), child: Text(t.join)),
    ];
    return Scaffold(
      appBar: AppBar(title: BarTitle(t.title)),
      body: PageBody(children: [
        if (states.isEmpty) _Invite(actions),
        for (final s in active) _card(s),
        if (states.isNotEmpty) ...actions,
        if (ended.isNotEmpty) ...[SectionTitle(t.ended), for (final s in ended) _card(s)],
      ]),
    );
  }

  Widget _card(GroupState s) => switch (s) {
        GroupState(gone: true) => GoneGroup(s.joined.code),
        GroupState(progress: final p?) => GroupCard(p, muted: s.joined.muted),
        _ => const AppCard(child: SizedBox(height: 84, child: LoadingView())),
      };

  void _open(BuildContext context, int active, String route) => active >= maxGroups ? showToast(context, l10n.groups.tooMany(maxGroups), error: true) : context.push(route);
}

/// Un reto que terminaron, o del que la sacaron.
class GoneGroup extends ConsumerWidget {
  const GoneGroup(this.code, {super.key, this.onForget});

  final String code;
  final VoidCallback? onForget;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.groups;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t.gone, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
        const SizedBox(height: 2),
        Text(t.goneText, style: TextStyle(fontSize: 14, height: 1.35, color: c.fg)),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () async {
              if (await runGuarded(context, () => ref.read(groupActionsProvider).forget(code))) onForget?.call();
            },
            child: Text(t.forget),
          ),
        ),
      ]),
    );
  }
}

class _Invite extends StatelessWidget {
  const _Invite(this.actions);

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.groups;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Center(child: Otter(OtterPose.cheer, size: 150)),
        Text(t.inviteTitle, textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: c.fgStrong)),
        const SizedBox(height: 6),
        Text(t.intro, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.4, color: c.fg)),
        const SizedBox(height: 16),
        for (final (icon, text) in [(Icons.flag_outlined, t.point1), (Icons.visibility_outlined, t.point2), (Icons.logout, t.point3)])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 20, color: c.primary),
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: TextStyle(fontSize: 14.5, height: 1.35, color: c.fg))),
            ]),
          ),
        for (final a in actions) ...[const SizedBox(height: 8), a],
      ]),
    );
  }
}
