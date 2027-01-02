/// Un reto (R36.3, R36.5, R36.7): el avance del grupo, cada persona con su cifra y el código.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/group_providers.dart';
import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/groups/group_challenge.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'group_widgets.dart';
import 'groups_page.dart';

class GroupPage extends ConsumerStatefulWidget {
  const GroupPage(this.code, {super.key});

  final String code;

  @override
  ConsumerState<GroupPage> createState() => _GroupPageState();
}

class _GroupPageState extends ConsumerState<GroupPage> {
  /// Saliendo o terminándolo: mientras tanto no es «un reto que ya no está».
  var _leaving = false;

  /// Desde un aviso no hay nada detrás: vuelve a donde está su entrada.
  void _back() => context.backOr('/progreso/logros');

  Future<void> _leave(Future<void> Function() action, String success) async {
    setState(() => _leaving = true);
    final done = await runGuarded(context, action, success: success);
    if (!mounted) return;
    done ? _back() : setState(() => _leaving = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n.groups;
    final state = ref.watch(groupStateProvider(widget.code));
    final p = state?.progress;
    // Al verla aquí, la celebración ya no vuelve a salir en «Hoy».
    if (p != null && p.done && !state!.joined.celebrated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || (ref.read(groupStateProvider(widget.code))?.joined.celebrated ?? true)) return;
        HapticFeedback.heavyImpact();
        ref.read(groupActionsProvider).markCelebrated(widget.code).ignore();
      });
    }
    return Scaffold(
      appBar: AppBar(
        title: BarTitle(t.title),
        leading: context.canPop() ? null : BackButton(onPressed: _back),
        actions: [if (p != null && !_leaving) _menu(p, state!.joined)],
      ),
      body: switch (p) {
        _ when _leaving => const LoadingView(),
        _ when state == null || state.gone => PageBody(children: [GoneGroup(widget.code, onForget: _back)]),
        null => const LoadingView(),
        _ => _Body(p),
      },
    );
  }

  Widget _menu(GroupProgress p, JoinedGroup joined) {
    final t = l10n.groups;
    final me = ref.watch(sessionUserProvider)?.uid ?? '';
    final code = widget.code;
    final actions = ref.read(groupActionsProvider);
    return PopupMenuButton<String>(
      tooltip: t.options,
      icon: const Icon(Icons.more_horiz),
      onSelected: (v) async {
        switch (v) {
          case 'rename':
            await showSheet<void>(context, title: t.rename, builder: (_) => _Rename(code, p.members.where((m) => m.id == me).firstOrNull?.name ?? ''));
          case 'remove':
            await showSheet<void>(context, title: t.removeSomeone, builder: (_) => _Remove(code));
          case 'mute':
            await runGuarded(context, () => actions.setMuted(code, !joined.muted), success: joined.muted ? t.unmuted : t.muted);
          case 'leave':
            final alone = p.members.every((m) => m.id == me);
            final heir = GroupActions.heirOf(p, me)?.name;
            if (!await confirm(context, alone ? t.leaveLast : t.leaveConfirm(heir: heir), accept: t.leave, destructive: true) || !mounted) return;
            await _leave(() => actions.leave(code), t.leftIt);
          case 'close':
            if (!await confirm(context, t.closeConfirm, accept: t.close, destructive: true) || !mounted) return;
            await _leave(() => actions.close(code), t.closed);
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: 'rename', child: Text(t.rename)),
        PopupMenuItem(value: 'mute', child: Text(joined.muted ? t.unmute : t.mute)),
        if (p.challenge.owner == me && p.members.length > 1) PopupMenuItem(value: 'remove', child: Text(t.removeSomeone)),
        PopupMenuItem(value: 'leave', child: Text(t.leave)),
        if (p.challenge.owner == me && p.members.length > 1) PopupMenuItem(value: 'close', child: Text(t.close)),
      ],
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body(this.progress);

  final GroupProgress progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.groups;
    final p = progress, g = p.challenge;
    final today = ref.watch(todayProvider);
    final me = ref.watch(sessionUserProvider)?.uid ?? '';
    final ended = g.ended(today);
    return PageBody(children: [
      AppCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(g.name, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
          const SizedBox(height: 2),
          Text(g.goalText, style: TextStyle(fontSize: 14.5, height: 1.35, color: c.fg)),
          const SizedBox(height: 14),
          Text(t.groupProgress, style: TextStyle(fontSize: 13, color: c.muted)),
          const SizedBox(height: 2),
          Text(groupFigure(p), style: TextStyle(fontSize: 24, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: c.fgStrong, fontFeatures: tabular)),
          const SizedBox(height: 10),
          GroupBar(p.share, height: 10),
          const SizedBox(height: 10),
          Text(groupWhen(g, today), style: TextStyle(fontSize: 13.5, color: c.muted)),
        ]),
      ),
      if (p.done) GroupDoneCard(p),
      CardList(header: CardHeader(t.people(p.members.length)), children: [
        for (final m in p.ordered(me)) _Member(m, progress: p, mine: m.id == me),
      ]),
      if (p.members.length == 1 && !ended) Text(t.nobody, style: TextStyle(fontSize: 14, height: 1.4, color: c.fg)),
      if (!ended) _Code(g),
      Text(ended ? t.keptUntil(longDate(addDays(g.to, groupKeptDays))) : t.updates, style: TextStyle(fontSize: 13, height: 1.4, color: c.muted)),
    ]);
  }
}

class _Member extends StatelessWidget {
  const _Member(this.member, {required this.progress, required this.mine});

  final GroupMember member;
  final GroupProgress progress;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.groups;
    final g = progress.challenge;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Con un nombre largo la cifra baja una línea.
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 2, children: [
          Text.rich(TextSpan(children: [
            TextSpan(text: member.name),
            if (mine) TextSpan(text: '  ${t.you}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.primary)),
          ]), style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: c.fgStrong)),
          Text.rich(TextSpan(children: [
            if (!g.together && member.value >= g.target)
              WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: const EdgeInsets.only(right: 5), child: Icon(Icons.check_circle, size: 17, color: c.success))),
            TextSpan(text: g.together ? t.amount(g.metric, member.value) : t.of(g.metric, member.value, g.target)),
          ]), style: TextStyle(fontSize: 14, color: c.fg, fontFeatures: tabular)),
        ]),
        // Con la meta en común no se dibuja quién puso más.
        if (!g.together) ...[const SizedBox(height: 8), GroupBar(progress.shareOf(member), height: 6)],
      ]),
    );
  }
}

/// Quitar a alguien: solo lo ve quien está a cargo.
class _Remove extends ConsumerWidget {
  const _Remove(this.code);

  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.groups;
    final me = ref.watch(sessionUserProvider)?.uid ?? '';
    final others = [for (final m in ref.watch(groupStateProvider(code))?.progress?.ordered(me) ?? const <GroupMember>[]) if (m.id != me) m];
    return ListView(
      shrinkWrap: true,
      padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.paddingOf(context).bottom),
      children: [
        CardList(children: [
          for (final m in others)
            ListTile(
              title: Text(m.name),
              trailing: Icon(Icons.person_remove_outlined, color: c.danger),
              onTap: () async {
                if (!await confirm(context, t.removeConfirm(m.name), accept: t.removeMember(m.name), destructive: true) || !context.mounted) return;
                if (await runGuarded(context, () => ref.read(groupActionsProvider).removeMember(code, m.id)) && context.mounted) Navigator.pop(context);
              },
            ),
        ]),
      ],
    );
  }
}

/// El código, para copiarlo o mandar la invitación.
class _Code extends StatelessWidget {
  const _Code(this.challenge);

  final GroupChallenge challenge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.groups;
    final code = formatCode(challenge.code);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t.codeTitle, style: TextStyle(fontSize: 13, color: c.muted)),
        const SizedBox(height: 4),
        // Letra por letra, para que VoiceOver lo dicte.
        Semantics(
          label: challenge.code.split('').join(' '),
          excludeSemantics: true,
          child: FitText(code, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: 2, color: c.fgStrong, fontFeatures: tabular)),
        ),
        const SizedBox(height: 12),
        ButtonRow(children: [
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: code));
              showToast(context, t.copied);
            },
            icon: const Icon(Icons.copy, size: 18),
            label: Text(t.copy),
          ),
          Builder(
            builder: (context) => FilledButton.icon(
              onPressed: () {
                // El iPad necesita saber desde dónde abrir el menú para compartir.
                final box = context.findRenderObject() as RenderBox?;
                final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
                runGuarded(context, () => SharePlus.instance.share(ShareParams(text: groupInvitation(challenge), sharePositionOrigin: origin)));
              },
              icon: const Icon(Icons.ios_share, size: 18),
              label: Text(t.invite),
            ),
          ),
        ]),
      ]),
    );
  }
}

class _Rename extends ConsumerStatefulWidget {
  const _Rename(this.code, this.name);

  final String code;
  final String name;

  @override
  ConsumerState<_Rename> createState() => _RenameState();
}

class _RenameState extends ConsumerState<_Rename> {
  late final _name = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final t = l10n.groups;
    if (cleanName(_name.text, maxMemberName).isEmpty) return showToast(context, t.needsMyName, error: true);
    if (await runGuarded(context, () => ref.read(groupActionsProvider).rename(widget.code, _name.text), success: t.renamed) && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: _name,
            autofocus: true,
            maxLength: maxMemberName,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            decoration: InputDecoration(labelText: l10n.groups.myName, hintText: l10n.groups.myNameHint, counterText: ''),
          ),
          const SizedBox(height: 14),
          FilledButton(onPressed: _save, child: Text(l10n.common.save)),
        ]),
      );
}
