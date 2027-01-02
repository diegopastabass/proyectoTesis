import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation.dart';
import '../../app/theme.dart';
import '../../core/awards/medals.dart';
import '../../core/awards/ranks.dart';
import '../../core/common/numbers.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/otter.dart';
import '../../ui/widgets.dart';
import '../share/share_page.dart';

/// Un decimal como mucho: "22,5".
String pointsText(double v) => formatNumber(v, maxFractionDigits: 1);

/// Pose de la nutria en una medalla.
OtterPose medalPose(Medal m) => switch (m.kind) {
      MedalKind.rank => poseOfPart(m.key),
      MedalKind.lift => switch (m.key) { 'pecho' => OtterPose.bench, 'piernas' => OtterPose.squat, _ => OtterPose.deadlift },
      MedalKind.tonnage || MedalKind.records => OtterPose.deadlift,
      MedalKind.sessions => OtterPose.curl,
      MedalKind.distance || MedalKind.cardioKm || MedalKind.climb => OtterPose.run,
      MedalKind.loggedDays => OtterPose.eat,
      MedalKind.fullWeek || MedalKind.hybridWeek || MedalKind.activeWeeks => OtterPose.cheer,
    };

/// Texto corto que distingue los niveles de una familia; null en los rangos, que llevan puntos.
String? medalBadge(Medal m) {
  String n(double v) => v >= 1000 ? '${formatNumber(v / 1000, maxFractionDigits: 1)}k' : formatNumber(v, maxFractionDigits: 2);
  return switch (m.kind) {
    MedalKind.rank => null,
    MedalKind.lift => '×${n(m.target)}',
    MedalKind.distance => '${formatNumber(m.target, maxFractionDigits: 0)}K',
    MedalKind.tonnage => '${n(m.target)} t',
    _ => n(m.target),
  };
}

/// El borde: su rango o, en las demás, el que corresponde a su nivel.
Rank medalFinish(Medal m) => m.kind == MedalKind.rank ? m.rank : Rank.values[m.level.clamp(1, Rank.values.length - 1)];

class MedalIcon extends StatelessWidget {
  const MedalIcon(this.medal, {super.key, this.size = 76});

  final Medal medal;
  final double size;

  @override
  Widget build(BuildContext context) => MedalView(pose: medalPose(medal), rank: medalFinish(medal), badge: medalBadge(medal), size: size, locked: !medal.earned);
}

/// Medallas en columnas, cada una con su nombre; las que están en curso, con su avance.
class MedalGrid extends StatelessWidget {
  const MedalGrid({super.key, required this.medals, this.showProgress = false});

  final List<Medal> medals;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    final columns = largeText(context) ? 2 : 3;
    return Column(children: [
      for (var i = 0; i < medals.length; i += columns)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var j = i; j < i + columns; j++) Expanded(child: j < medals.length ? _MedalCell(medals[j], showProgress: showProgress) : const SizedBox()),
        ]),
    ]);
  }
}

class _MedalCell extends StatelessWidget {
  const _MedalCell(this.medal, {required this.showProgress});

  final Medal medal;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final m = medal;
    return Semantics(
      container: true,
      button: true,
      label: l10n.awards.medalLabel(m, m.date == null ? null : fullDate(m.date!)),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => showMedal(context, m),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Column(children: [
            MedalIcon(m),
            const SizedBox(height: 6),
            Text(m.title, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.2, fontWeight: FontWeight.w500, color: m.earned ? c.fgStrong : c.muted)),
            if (m.earned)
              Text(shortDate(m.date!), textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: c.muted))
            else if (showProgress) ...[
              const SizedBox(height: 5),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: _Bar(m.progress)),
            ],
          ]),
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.value, {this.height = 5});

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: LinearProgressIndicator(value: value.clamp(0.0, 1.0), minHeight: height, backgroundColor: context.colors.bgHard, color: context.colors.primary),
      );
}

/// Una mitad del rango: su nombre, cuánto lleva y la barra.
class PointsBar extends StatelessWidget {
  const PointsBar({super.key, required this.label, required this.value, required this.max});

  final String label;
  final double value;
  final double max;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, children: [
        Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.fg)),
        Text(l10n.awards.pointsOf(pointsText(value), pointsText(max)), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong, fontFeatures: tabular)),
      ]),
      const SizedBox(height: 5),
      ExcludeSemantics(child: _Bar(max <= 0 ? 0 : value / max, height: 8)),
    ]);
  }
}

/// Avance hacia el rango que sigue, entre los dos umbrales.
class NextRankBar extends StatelessWidget {
  const NextRankBar({super.key, required this.score, this.height = 8});

  final double score;
  final double height;

  @override
  Widget build(BuildContext context) {
    final rank = Rank.of(score);
    final next = rank.next;
    return ExcludeSemantics(child: _Bar(next == null ? 1 : (score - rank.from) / (next.from - rank.from), height: height));
  }
}

/// Las medallas que trajo una sesión o una ruta, en su propia página.
class MedalsWonCard extends StatelessWidget {
  const MedalsWonCard(this.medals, {super.key});

  final List<Medal> medals;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return CardList(
      header: CardHeader(l10n.awards.medalsWon(medals.length), icon: Icons.military_tech_outlined),
      children: [
        for (final m in medals)
          ListTile(
            leading: MedalIcon(m, size: 52),
            title: Text(m.title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
            subtitle: Text(m.description, style: TextStyle(fontSize: 13, height: 1.3, color: c.muted)),
            trailing: Icon(Icons.chevron_right, color: c.faint),
            onTap: () => showMedal(context, m, withSource: false),
          ),
      ],
    );
  }
}

/// Una medalla en grande: qué es, cuándo se ganó y con qué sesión, o cuánto se lleva.
/// `withSource: false` cuando ya se está en esa sesión.
Future<void> showMedal(BuildContext context, Medal m, {bool withSource = true}) {
  final router = GoRouter.of(context);
  final openDetail = context.detailOpener;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    builder: (sheet) {
      final c = sheet.colors;
      final t = l10n.awards;
      final source = !withSource
          ? null
          : m.workoutId == null
              ? (m.activityId == null ? null : '/cardio/historial/${m.activityId}')
              : '/fuerza/historial/${m.workoutId}';
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: MedalIcon(m, size: 172)),
            const SizedBox(height: 14),
            Text(m.title, textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: c.fgStrong)),
            const SizedBox(height: 6),
            Text(m.description, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.4, color: c.fg)),
            const SizedBox(height: 14),
            if (m.earned)
              Text(t.earnedOn(fullDate(m.date!)), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.primary))
            else ...[
              _Bar(m.progress, height: 8),
              const SizedBox(height: 6),
              Text(t.progress(t.amount(m.kind, m.value), t.amount(m.kind, m.target)), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.muted)),
            ],
            if (m.earned) ...[
              const SizedBox(height: 16),
              ButtonRow(children: [
                if (source != null)
                  OutlinedButton(
                    onPressed: () {
                      Navigator.pop(sheet);
                      openDetail(source);
                    },
                    child: Text(t.seeSource),
                  ),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(sheet);
                    router.push(sharePath(ShareKind.medalla, m.id));
                  },
                  icon: const Icon(Icons.ios_share, size: 19),
                  label: Text(l10n.progress.share),
                ),
              ]),
            ],
          ]),
        ),
      );
    },
  );
}

/// Fila que lleva a otra pantalla: ícono o dibujo, nombre, dato y flecha.
class LinkRow extends ConsumerWidget {
  const LinkRow({super.key, required this.icon, required this.title, this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return AppCard(
      onTap: onTap,
      child: ListTile(
        leading: Icon(icon, color: c.primary),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: Icon(Icons.chevron_right, color: c.faint),
      ),
    );
  }
}
