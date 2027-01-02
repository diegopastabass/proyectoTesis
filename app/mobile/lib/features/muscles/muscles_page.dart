/// Mapa corporal completo (R18): series, recuperación o rango de cada músculo, la misma
/// información en una lista y el equilibrio entre partes (R19.5).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/awards_providers.dart';
import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../app/today_providers.dart';
import '../../core/awards/ranks.dart';
import '../../core/common/numbers.dart';
import '../../core/strength/balance.dart';
import '../../core/strength/catalog.dart';
import '../../core/strength/muscles.dart';
import '../../core/training/recovery.dart';
import '../../l10n/l10n.dart';
import '../../ui/body_map.dart';
import '../../ui/otter.dart';
import '../../ui/widgets.dart';
import 'radar.dart';
import '../share/share_page.dart';

/// Lo que muestra el color del mapa (R18.4).
enum MapLayer { sets, recovery, ranks }

String _n(double v) => formatNumber(v, maxFractionDigits: 1);

class MusclesPage extends ConsumerStatefulWidget {
  const MusclesPage({super.key, this.initialLayer = MapLayer.sets});

  final MapLayer initialLayer;

  @override
  ConsumerState<MusclesPage> createState() => _MusclesPageState();
}

class _MusclesPageState extends ConsumerState<MusclesPage> {
  late MapLayer _layer = widget.initialLayer;
  MusclePeriod _period = MusclePeriod.week;

  @override
  void didUpdateWidget(MusclesPage old) {
    super.didUpdateWidget(old);
    // La pantalla sigue viva entre visitas: un enlace a otra capa la cambia igual.
    if (widget.initialLayer != old.initialLayer) _layer = widget.initialLayer;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.muscles;
    final showRanks = ref.watch(ranksVisibleProvider);
    final layer = !showRanks && _layer == MapLayer.ranks ? MapLayer.sets : _layer;
    final sets = ref.watch(periodMusclesProvider(_period));
    final figure = ref.watch(bodyFigureProvider);
    final gap = ref.watch(partGapProvider);
    if (sets == null) return const PageBody(children: [LoadingView()]);

    final recovery = ref.watch(recoveryProvider);
    final ranks = showRanks ? ref.watch(ranksProvider).value ?? const Ranks() : const Ranks();
    final colors = switch (layer) {
      MapLayer.sets => setColors(c, sets),
      MapLayer.recovery => recoveryColors(c, recovery),
      MapLayer.ranks => rankColors(c, ranks),
    };
    void open(String muscle) => layer == MapLayer.ranks
        ? context.openDetail('/progreso/logros/rango/${partOfMuscle(muscle)?.id ?? 'pecho'}')
        : context.openDetail('/progreso/musculos/${Uri.encodeComponent(muscle)}');
    final empty = layer == MapLayer.sets && sets.isEmpty;
    // Más grande donde hay espacio, sin pasar de lo que deja ver la lista.
    final height = math.min(330.0, MediaQuery.sizeOf(context).height * 0.4);

    return PageBody(children: [
      AppSegmented<MapLayer>(
        value: layer,
        segments: {
          MapLayer.sets: Text(t.layerSets),
          MapLayer.recovery: Text(t.layerRecovery),
          if (showRanks) MapLayer.ranks: Text(t.layerRanks),
        },
        onChanged: (v) => setState(() => _layer = v),
      ),
      if (layer == MapLayer.sets)
        ChoicePills<MusclePeriod>(scrollable: true, options: MusclePeriod.values, selected: _period, onSelected: (p) => setState(() => _period = p), label: (p) => p.label),
      if (layer != MapLayer.ranks && gap != null) GapNotice(gap: gap),
      AppCard(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
        child: Column(children: [
          Stack(children: [
            Center(
              child: Semantics(
                label: switch (layer) { MapLayer.sets => t.mapLabel(_period), MapLayer.recovery => t.recoveryMapLabel, MapLayer.ranks => t.ranksMapLabel },
                child: BodyMapPair(figure: figure, colors: colors, height: height, onMuscle: open),
              ),
            ),
            if (layer == MapLayer.sets && !empty) Positioned(top: 0, right: 0, child: ShareButton(ShareKind.musculos, _period.name)),
          ]),
          const SizedBox(height: 12),
          if (empty)
            _Empty(period: _period, onWider: (p) => setState(() => _period = p))
          else ...[
            _Legend(layer),
            const SizedBox(height: 8),
            Text(layer == MapLayer.sets ? '${t.setsCaption} ${t.tapHint}' : t.tapHint, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: c.muted)),
          ],
        ]),
      ),
      if (!empty)
        switch (layer) {
          MapLayer.sets => _SetsList(sets: sets, onOpen: open),
          MapLayer.recovery => _RecoveryList(recovery: recovery, onOpen: open),
          MapLayer.ranks => _RanksList(ranks: ranks),
        },
      if (layer == MapLayer.sets && !sets.isEmpty) _BalanceCard(sets: sets),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text(
          switch (layer) { MapLayer.sets => t.setsHint, MapLayer.recovery => t.recoveryHint, MapLayer.ranks => t.ranksHint },
          style: TextStyle(fontSize: 12.5, height: 1.4, color: c.muted),
        ),
      ),
    ]);
  }
}

/// Período sin series: uno más largo o empezar a entrenar.
class _Empty extends StatelessWidget {
  const _Empty({required this.period, required this.onWider});

  final MusclePeriod period;
  final ValueChanged<MusclePeriod> onWider;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.muscles;
    return Column(children: [
      Text(t.emptyTitle(period), textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.3, color: c.fgStrong)),
      const SizedBox(height: 4),
      Text(t.emptyText, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.muted)),
      const SizedBox(height: 14),
      ButtonRow(children: [
        if (period.wider case final wider?) OutlinedButton(onPressed: () => onWider(wider), child: Text(t.widerPeriod(wider), textAlign: TextAlign.center)),
        FilledButton(onPressed: () => context.go('/fuerza'), child: Text(t.startRoutine, textAlign: TextAlign.center)),
      ]),
    ]);
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.layer);

  final MapLayer layer;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = switch (layer) {
      MapLayer.sets => [
          (bandColor(c, SetBand.low), l10n.today.bandLow),
          (bandColor(c, SetBand.medium), l10n.today.bandMedium),
          (bandColor(c, SetBand.high), l10n.muscles.bandHigh),
        ],
      MapLayer.recovery => [for (final s in RecoveryState.values) (recoveryColor(c, s), l10n.muscles.recovery(s))],
      MapLayer.ranks => [for (final r in Rank.earned) (rankTint(c, r), r.label)],
    };
    return Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 6, children: [
      for (final (color, text) in items)
        Row(mainAxisSize: MainAxisSize.min, children: [ColorDot(color), const SizedBox(width: 6), Flexible(child: Text(text, style: TextStyle(fontSize: 12.5, color: c.muted)))]),
    ]);
  }
}

class ColorDot extends StatelessWidget {
  const ColorDot(this.color, {super.key, this.size = 11});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3), border: Border.all(color: context.colors.borderStrong, width: 0.6)),
      );
}

/// Fila de la lista equivalente al mapa: color, nombre, dato y a dónde lleva.
class _Row extends StatelessWidget {
  const _Row({required this.color, required this.name, required this.value, this.detail, required this.onTap});

  final Color color;
  final String name;
  final String? detail;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TapArea(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
          child: Row(children: [
            ColorDot(color),
            const SizedBox(width: 12),
            Expanded(
              child: SideBySide(
                gap: 8,
                Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  ShortText(name, style: TextStyle(fontSize: 15, color: c.fgStrong)),
                  if (detail != null) Text(detail!, style: TextStyle(fontSize: 12.5, height: 1.3, color: c.muted)),
                ]),
                Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fg, fontFeatures: tabular)),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, size: 20, color: c.faint),
          ]),
        ),
      ),
    );
  }
}

class _SetsList extends StatelessWidget {
  const _SetsList({required this.sets, required this.onOpen});

  final MuscleSets sets;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.muscles;
    final muscles = [for (final g in muscleGroups) ...g.muscles]..sort((a, b) => sets.weekly(b).compareTo(sets.weekly(a)));
    return CardList(header: CardHeader(t.byMuscle), children: [
      for (final m in muscles)
        _Row(
          color: bandColor(c, SetBand.of(sets.weekly(m))),
          name: muscleLabel(m),
          // El hombro se reparte en tres: sin eso no se ve qué parte falta.
          detail: m != 'shoulders' || sets.muscle(m) <= 0
              ? null
              : [for (final h in ShoulderHead.values) '${t.shoulder(h)} ${_n(sets.headWeekly(h))}'].join(' · '),
          value: t.setsPerWeek(_n(sets.weekly(m))),
          onTap: () => onOpen(m),
        ),
    ]);
  }
}

class _RecoveryList extends ConsumerWidget {
  const _RecoveryList({required this.recovery, required this.onOpen});

  final Map<String, MuscleRecovery> recovery;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.muscles;
    final today = ref.watch(todayProvider);
    final states = [
      for (final g in muscleGroups)
        for (final m in g.muscles) recovery[m] ?? MuscleRecovery(muscle: m),
    ]..sort((a, b) => a.percent.compareTo(b.percent));
    return CardList(header: CardHeader(t.byMuscle), children: [
      for (final r in states)
        _Row(
          color: recoveryColor(c, r.state),
          name: muscleLabel(r.muscle),
          // El estado va bajo el nombre: al lado, los nombres largos se cortaban.
          detail: [
            t.recovery(r.state),
            if (r.feel != null)
              t.youSaid
            else if (r.state != RecoveryState.ready) ...[
              ?switch (r.cause) { final cause? => t.because(cause.describe(today)), null => null },
              t.readyIn(r.hoursLeft),
            ],
          ].join(' · '),
          value: t.percent(r.percent.round()),
          onTap: () => onOpen(r.muscle),
        ),
    ]);
  }
}

class _RanksList extends StatelessWidget {
  const _RanksList({required this.ranks});

  final Ranks ranks;

  @override
  Widget build(BuildContext context) => CardList(header: CardHeader(l10n.muscles.byPart), children: [
        for (final g in muscleGroups)
          () {
            final p = ranks.part(g.id);
            return _Row(
              color: p.rank == Rank.none ? context.colors.surface2 : rankTint(context.colors, p.rank),
              name: g.label,
              detail: p.missing == null || p.rank.next == null ? null : l10n.awards.missing(_n(p.missing!), p.rank.next!),
              value: '${p.rank.label} · ${l10n.awards.points(_n(p.score))}',
              onTap: () => context.openDetail('/progreso/logros/rango/${g.id}'),
            );
          }(),
      ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.sets});

  final MuscleSets sets;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.muscles;
    final values = [for (final g in muscleGroups) sets.partWeekly(g.id)];
    // El borde son 10 series; si alguna pasa mucho, la escala la sigue para que se vea la forma.
    final top = math.max(10.0, values.reduce(math.max) * 0.8);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t.balance, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
        const SizedBox(height: 10),
        RadarChart(
          labels: [for (final g in muscleGroups) g.label],
          values: [for (final v in values) math.min(1, v / top)],
          size: largeText(context) ? 280 : 230,
          semanticLabel: t.radarLabel([for (final (i, g) in muscleGroups.indexed) '${g.label} ${_n(values[i])}'].join(', ')),
        ),
        const SizedBox(height: 6),
        Text(t.radarHint, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: c.muted)),
        const SizedBox(height: 16),
        _Versus(leftName: t.push, left: sets.push, rightName: t.pull, right: sets.pull),
        const SizedBox(height: 16),
        _Versus(leftName: t.upper, left: sets.upper, rightName: t.lower, right: sets.lower),
      ]),
    );
  }
}

/// Dos grupos frente a frente en una sola barra, con sus series y la proporción en palabras.
class _Versus extends StatelessWidget {
  const _Versus({required this.leftName, required this.left, required this.rightName, required this.right});

  final String leftName;
  final double left;
  final String rightName;
  final double right;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final total = left + right;
    final share = total <= 0 ? 0.5 : left / total;
    final most = left >= right;
    final (big, small) = most ? (left, right) : (right, left);
    final style = TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.fg, fontFeatures: tabular);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, children: [Text('$leftName ${_n(left)}', style: style), Text('$rightName ${_n(right)}', style: style)]),
      const SizedBox(height: 6),
      ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: SizedBox(
            height: 10,
            child: Row(children: [
              if (share > 0) Expanded(flex: math.max(1, (share * 100).round()), child: ColoredBox(color: c.primary)),
              const SizedBox(width: 2),
              if (share < 1) Expanded(flex: math.max(1, ((1 - share) * 100).round()), child: ColoredBox(color: c.primary2)),
            ]),
          ),
        ),
      ),
      if (big > 0) ...[
        const SizedBox(height: 5),
        Text(
          l10n.muscles.perTen(most ? rightName : leftName, _n(small / big * 10), most ? leftName : rightName),
          style: TextStyle(fontSize: 12.5, color: c.muted),
        ),
      ],
    ]);
  }
}

/// La parte del cuerpo que lleva más tiempo sin series (R19.6). Se puede cerrar por la semana.
class GapNotice extends ConsumerWidget {
  const GapNotice({super.key, required this.gap});

  final PartGap gap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.muscles;
    final group = muscleGroups.firstWhere((g) => g.id == gap.part);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 4),
      decoration: ShapeDecoration(color: c.primarySoft, shape: smoothShape(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Padding(padding: const EdgeInsets.only(top: 3), child: Text(t.gap(group.label, gap.days), style: TextStyle(fontSize: 14, height: 1.35, color: c.fg)))),
          IconButton(tooltip: t.gapDismiss, onPressed: () => ref.read(gapDismissedProvider.notifier).dismiss(gap.week), icon: Icon(Icons.close, size: 20, color: c.muted)),
        ]),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(44, 44)),
            onPressed: () => context.openDetail('/progreso/musculos/${Uri.encodeComponent(group.muscles.first)}'),
            child: Text(t.seeExercises),
          ),
        ),
      ]),
    );
  }
}
