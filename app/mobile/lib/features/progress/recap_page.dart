/// El resumen de una semana, un mes o un año, tarjeta por tarjeta (R27.3, R27.4, CU-43), y la
/// colección con todos.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/body_providers.dart';
import '../../app/privacy.dart';
import '../../app/progress_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/progress/period.dart';
import '../../core/progress/summary.dart' show topPart;
import '../../l10n/l10n.dart';
import '../../ui/otter.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import '../share/card_face.dart';
import '../share/share_image.dart';
import '../share/share_page.dart';

class RecapPage extends ConsumerStatefulWidget {
  const RecapPage({super.key, required this.period});

  final Period period;

  @override
  ConsumerState<RecapPage> createState() => _RecapPageState();
}

class _RecapPageState extends ConsumerState<RecapPage> {
  final _pages = PageController();
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // Abrirlo basta para dejar de avisar.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(seenRecapsProvider.notifier).add(widget.period);
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int index) => Motion.reduced(context) ? _pages.jumpToPage(index) : _pages.animateToPage(index, duration: Motion.standardDuration, curve: Motion.standard);

  @override
  Widget build(BuildContext context) {
    final t = l10n.progress;
    final data = ref.watch(progressDataProvider);
    if (data == null) return const Scaffold(body: LoadingView());
    final cards = recapCards(widget.period, data, weightVisible: shown.weight);
    if (cards.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: BarTitle(t.yours(widget.period))),
        body: PageBody(children: [AppCard(child: EmptyState(icon: Icons.auto_awesome, title: t.emptyRecap, message: t.emptyRecapHint))]),
      );
    }
    final index = _index.clamp(0, cards.length - 1);
    final faces = [for (final card in cards) recapFace(card, widget.period)];
    final last = index == cards.length - 1;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: faceThemes[Brightness.dark]!,
        child: Builder(builder: (context) {
          final c = context.colors;
          return Scaffold(
            body: AnimatedContainer(
              duration: Motion.reduced(context) ? Duration.zero : Motion.standardDuration,
              decoration: BoxDecoration(gradient: faceGradient(c, faces[index].tone)),
              child: SafeArea(
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
                    child: Row(children: [
                      Expanded(
                        child: Semantics(
                          label: t.card(index + 1, cards.length),
                          child: Row(children: [
                            for (var i = 0; i < cards.length; i++)
                              Expanded(
                                child: Container(
                                  height: 4,
                                  margin: const EdgeInsets.symmetric(horizontal: 2),
                                  decoration: BoxDecoration(color: c.fgStrong.withValues(alpha: i <= index ? 0.95 : 0.25), borderRadius: BorderRadius.circular(2)),
                                ),
                              ),
                          ]),
                        ),
                      ),
                      IconButton(tooltip: l10n.nav.close, onPressed: () => context.canPop() ? context.pop() : context.go('/progreso'), icon: const Icon(Icons.close)),
                    ]),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _pages,
                      itemCount: cards.length,
                      onPageChanged: (i) => setState(() => _index = i),
                      itemBuilder: (context, i) => LayoutBuilder(
                        builder: (context, box) => SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minHeight: box.maxHeight - 24),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 420),
                                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                  FaceColumn(faces[i]),
                                  if (cards[i] == RecapCard.next) ..._actions(context),
                                ]),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                    child: ButtonRow(children: [
                      // Lo que sigue es para la persona, no para compartir.
                      if (cards[index] != RecapCard.next)
                        OutlinedButton.icon(
                          onPressed: () => context.push(sharePath(ShareKind.resumen, '${widget.period.kind.name}_${widget.period.from}', card: cards[index])),
                          icon: const Icon(Icons.ios_share, size: 19),
                          label: Text(t.share),
                        ),
                      FilledButton(
                        onPressed: () => last ? (context.canPop() ? context.pop() : context.go('/progreso')) : _go(index + 1),
                        child: Text(last ? t.done : t.nextCard),
                      ),
                    ]),
                  ),
                ]),
              ),
            ),
          );
        }),
      ),
    );
  }

  List<Widget> _actions(BuildContext context) {
    final t = l10n.progress;
    // La revisión de las metas es de la semana que acaba de cerrar.
    final review = widget.period == Period.of(PeriodKind.week, ref.watch(todayProvider)).previous && ref.watch(reviewPendingProvider);
    return [
      const SizedBox(height: 22),
      if (ref.watch(weeklyPlanProvider).value != null) TextButton(onPressed: () => context.pushReplacement('/semana'), child: Text(t.seeWeek)),
      if (review) TextButton(onPressed: () => context.pushReplacement('/progreso/revision'), child: Text(t.reviewGoals)),
    ];
  }
}

/// Todos los resúmenes: los años y los meses como tarjetas para coleccionar, y las semanas en
/// una lista.
class RecapsPage extends ConsumerStatefulWidget {
  const RecapsPage({super.key});

  @override
  ConsumerState<RecapsPage> createState() => _RecapsPageState();
}

class _RecapsPageState extends ConsumerState<RecapsPage> {
  int _months = 6;

  @override
  Widget build(BuildContext context) {
    final t = l10n.progress;
    final data = ref.watch(progressDataProvider);
    final today = ref.watch(todayProvider);
    final first = data?.first;
    List<Period> since(PeriodKind kind, int most) {
      final out = <Period>[];
      for (var p = Period.of(kind, today); out.length < most && p.to.compareTo(first!) >= 0; p = p.previous) {
        if (ref.watch(periodStatsProvider(p))?.empty == false) out.add(p);
      }
      return out;
    }

    return Scaffold(
      appBar: AppBar(title: BarTitle(t.recaps)),
      body: data == null
          ? const LoadingView()
          : first == null
              ? PageBody(children: [AppCard(child: EmptyState(icon: Icons.auto_awesome, title: t.emptyRecap, message: t.emptyRecapHint))])
              : PageBody(children: [
                  for (final (kind, most) in [(PeriodKind.year, 10), (PeriodKind.month, _months)])
                    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      SectionTitle(t.kind(kind)),
                      const SizedBox(height: 8),
                      TileGrid(children: [for (final p in since(kind, most)) _Collectible(p)]),
                      if (kind == PeriodKind.month && since(kind, most + 1).length > most)
                        TextButton(onPressed: () => setState(() => _months += 12), child: Text(t.moreMonths)),
                    ]),
                  CardList(header: CardHeader(t.kind(PeriodKind.week)), children: [for (final p in since(PeriodKind.week, 12)) _WeekRow(p)]),
                ]),
    );
  }
}

/// Un mes o un año de la colección: su color, lo que más se trabajó y cuánto.
class _Collectible extends ConsumerWidget {
  const _Collectible(this.period);

  final Period period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = l10n.progress;
    final today = ref.watch(todayProvider);
    final s = ref.watch(periodStatsProvider(period))!;
    // La nutria hace lo que más se entrenó ese mes.
    final top = topPart(ref.watch(progressDataProvider)!.muscles(period));
    // Cada mes con su color, siempre el mismo.
    final tone = period.kind == PeriodKind.year ? FaceTone.yellow : FaceTone.values[fromDateKey(period.from).month % FaceTone.values.length];
    final line = s.trained ? t.sessions(s.sessions) : t.daysLogged(s.loggedDays);
    return Theme(
      data: faceThemes[Brightness.dark]!,
      child: Builder(builder: (context) {
        final c = context.colors;
        return Pressable(
          child: Material(
            shape: smoothShape(18),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: BoxDecoration(gradient: faceGradient(c, tone)),
              child: TapArea(
                onTap: () => context.push(recapPath(period)),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ExcludeSemantics(child: Otter(top != null ? poseOfPart(top) : (s.outings > 0 ? OtterPose.run : OtterPose.eat), size: 76)),
                    const SizedBox(height: 10),
                    Text(capitalize(t.periodName(period)), style: TextStyle(fontSize: 15.5, height: 1.2, fontWeight: FontWeight.w700, color: c.fgStrong)),
                    Text([line, if (!period.closed(today)) t.soFar].join(' '), style: TextStyle(fontSize: 13, height: 1.3, color: c.fg)),
                  ]),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _WeekRow extends ConsumerWidget {
  const _WeekRow(this.period);

  final Period period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.progress;
    final s = ref.watch(periodStatsProvider(period))!;
    return ListTile(
      onTap: () => context.push(recapPath(period)),
      title: Text(t.periodName(period), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: c.fgStrong)),
      subtitle: Text(
        [if (s.trained) '${t.sessions(s.sessions)} · ${formatDuration(s.minutes)}' else t.daysLogged(s.loggedDays), if (!period.closed(ref.watch(todayProvider))) t.soFar].join(' · '),
        style: TextStyle(fontSize: 13, color: c.muted),
      ),
      trailing: Icon(Icons.chevron_right, color: c.faint),
    );
  }
}

/// En «Hoy»: el período que acaba de cerrar.
class RecapCardInvite extends ConsumerWidget {
  const RecapCardInvite(this.period, {super.key});

  final Period period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.progress;
    return AppCard(
      onTap: () => context.push(recapPath(period)),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(children: [
        const GradientIcon(Icons.auto_awesome, size: 42),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t.yours(period), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
            Text(t.recapReady, style: TextStyle(fontSize: 13, height: 1.3, color: c.muted)),
          ]),
        ),
        Icon(Icons.chevron_right, color: c.faint),
      ]),
    );
  }
}
