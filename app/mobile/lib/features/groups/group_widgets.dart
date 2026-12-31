/// Piezas de los retos en grupo (R36): el avance, la tarjeta de «Hoy» y lo que se comparte.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/group_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/groups/group_challenge.dart';
import '../../data/repositories.dart' show GroupError;
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/otter.dart';
import '../../ui/sim_widgets.dart';
import '../../ui/widgets.dart';
import '../today/today_page.dart' show TodayHeader;

/// Avance de 0 a 1.
class GroupBar extends StatelessWidget {
  const GroupBar(this.value, {super.key, this.height = 8});

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(height / 2),
          child: LinearProgressIndicator(value: value, minHeight: height, backgroundColor: context.colors.bgHard, color: context.colors.primary),
        ),
      );
}

/// "38 de 60 sesiones" o "2 de 4 ya cumplieron su parte".
String groupFigure(GroupProgress p) => p.challenge.together
    ? l10n.groups.of(p.challenge.metric, p.total, p.challenge.target)
    : l10n.groups.reached(p.reached, p.members.length);

/// "Quedan 12 días", "Parte el lunes, 4 de enero" o "Terminó el 14 ene".
String groupWhen(GroupChallenge g, String today) => !g.started(today)
    ? l10n.groups.startsOn(longDate(g.from))
    : g.ended(today)
        ? l10n.groups.endedOn(shortDate(g.to))
        : l10n.groups.left(g.daysLeft(today));

/// Nombre, avance y lo que queda, en dos líneas y una barra.
class GroupLine extends StatelessWidget {
  const GroupLine(this.progress, {super.key, required this.today});

  final GroupProgress progress;
  final String today;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final g = progress.challenge;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ShortText(g.name, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
      const SizedBox(height: 2),
      Text('${groupFigure(progress)} · ${groupWhen(g, today)}', style: TextStyle(fontSize: 13, height: 1.35, color: c.muted, fontFeatures: tabular)),
      const SizedBox(height: 8),
      GroupBar(progress.share),
    ]);
  }
}

/// Un reto en la lista.
class GroupCard extends ConsumerWidget {
  const GroupCard(this.progress, {super.key, this.muted = false});

  final GroupProgress progress;
  final bool muted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return AppCard(
      onTap: () => context.push('/retos/${progress.challenge.code}'),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 14),
      child: Row(children: [
        Expanded(child: GroupLine(progress, today: ref.watch(todayProvider))),
        const SizedBox(width: 6),
        if (muted) Padding(padding: const EdgeInsets.only(right: 4), child: Icon(Icons.notifications_off_outlined, size: 18, color: c.faint, semanticLabel: l10n.groups.muted)),
        Icon(Icons.chevron_right, color: c.faint),
      ]),
    );
  }
}

/// En «Hoy»: los retos en marcha. No aparece si no hay ninguno.
class GroupsTodayCard extends ConsumerWidget {
  const GroupsTodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(todayGroupsProvider);
    final today = ref.watch(todayProvider);
    return AppCard(
      onTap: () => context.push(list.length == 1 ? '/retos/${list.first.challenge.code}' : '/retos'),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TodayHeader(Icons.groups_outlined, l10n.groups.title),
        for (final p in list) Padding(padding: const EdgeInsets.fromLTRB(0, 12, 4, 0), child: GroupLine(p, today: today)),
      ]),
    );
  }
}

/// El grupo cumplió la meta (R36.7).
class GroupDoneCard extends StatelessWidget {
  const GroupDoneCard(this.progress, {super.key, this.onTap});

  final GroupProgress progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.groups;
    final g = progress.challenge;
    return AppCard(
      borderColor: c.primary.withValues(alpha: 0.5),
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
      child: Row(children: [
        const Otter(OtterPose.cheer, size: 84),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t.done(progress.members.length), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: c.fgStrong)),
            const SizedBox(height: 2),
            // En su propia página el nombre ya está arriba.
            Text(keepUnits(onTap == null ? t.doneText(g.goalText) : '${g.name}. ${t.doneText(g.goalText)}'), style: TextStyle(fontSize: 14, height: 1.35, color: c.fg)),
          ]),
        ),
        if (onTap != null) Icon(Icons.chevron_right, color: c.faint),
      ]),
    );
  }
}

/// El nombre con que lo verá el grupo y, al lado, todo lo que se comparte.
class GroupNameField extends StatelessWidget {
  const GroupNameField(this.controller, {super.key, required this.focusNode, required this.error, required this.onChanged});

  final TextEditingController controller;
  final FocusNode focusNode;
  final String? error;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final t = l10n.groups;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppCard(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          onChanged: (_) => onChanged(),
          maxLength: maxMemberName,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(labelText: t.myName, hintText: t.myNameHint, counterText: '', errorText: error, errorMaxLines: 3),
        ),
      ),
      const SizedBox(height: 12),
      InfoNote(icon: Icons.visibility_outlined, title: t.sharedTitle, text: t.sharedText),
    ]);
  }
}

/// Lo que se manda para invitar, con el camino dentro de la app.
String groupInvitation(GroupChallenge g) => l10n.groups.invitation(g.name, g.goalText, formatCode(g.code), where: '${l10n.nav.progress} › ${l10n.nav.awards} › ${l10n.groups.title}');

/// Lo que se dice cuando el servidor no deja o no hay señal.
String groupErrorText(Object error) => switch (error) { GroupError.denied => l10n.groups.notAllowed, _ => l10n.groups.offline };
