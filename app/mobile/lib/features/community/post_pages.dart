import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/sim_providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/macros.dart';
import '../../core/nutrition/models.dart';
import '../../core/nutrition/goals.dart';
import '../../data/simulated/sim_data.dart';
import '../../l10n/l10n.dart';
import '../../ui/sim_widgets.dart';
import '../../ui/widgets.dart';
import 'community_widgets.dart';

/// Lista de ejercicios o ingredientes de una publicación.
class _PostContent extends StatelessWidget {
  const _PostContent(this.post);

  final SimPost post;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (post.lines.isNotEmpty) {
      return CardList(header: CardHeader(l10n.nav.exercises, icon: Icons.fitness_center), children: [
        for (final l in post.lines)
          ListTile(
            dense: true,
            title: Text(l.name, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.fgStrong)),
            subtitle: Text(l.detail, style: TextStyle(fontSize: 12, color: c.muted)),
          ),
      ]);
    }
    if (post.ingredients.isNotEmpty) {
      return CardList(header: CardHeader(l10n.community.ingredients, icon: Icons.kitchen_outlined), children: [
        for (final i in post.ingredients)
          ListTile(
            dense: true,
            title: Text(i.name, style: TextStyle(fontSize: 14, color: c.fgStrong)),
            trailing: Text('${i.grams.round()} g', style: TextStyle(fontSize: 13, color: c.muted, fontFeatures: tabular)),
          ),
      ]);
    }
    return const SizedBox.shrink();
  }
}

/// CU-23: detalle de una publicación, con las acciones de agregar (CU-13, CU-08) y reportar (CU-22).
class PostDetailPage extends ConsumerWidget {
  const PostDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final post = findPost(ref, id);
    if (post == null) return Scaffold(body: EmptyState(icon: Icons.search_off, title: l10n.community.postNotFound));
    final added = ref.watch(simProvider).added.contains(id);
    final nutrition = post.kind == SimPostKind.recipe || post.kind == SimPostKind.meal;
    return Scaffold(
      appBar: AppBar(
        title: BarTitle(l10n.community.postTitle),
        actions: [
          IconButton(tooltip: l10n.community.report, onPressed: () => context.push('/comunidad/post/$id/reportar'), icon: Icon(Icons.flag_outlined, color: c.muted)),
        ],
      ),
      bottomNavigationBar: BottomActions(children: [
        FilledButton.icon(
          onPressed: added ? null : () => context.push(nutrition ? '/comunidad/post/$id/receta' : '/comunidad/post/$id/agregar'),
          icon: Icon(added ? Icons.check : Icons.add_circle_outline),
          label: Text(added ? l10n.community.alreadyIn(post.kind.destination) : post.kind.addLabel),
        ),
      ]),
      body: PageBody(children: [
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PostAuthorRow(post),
            const SizedBox(height: 12),
            Text(post.title, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
            const SizedBox(height: 6),
            Text(post.text, style: TextStyle(fontSize: 14, height: 1.4, color: c.fg)),
            if (post.photos > 0 || post.routeSeed != null) ...[const SizedBox(height: 12), PostMedia(post, height: 190)],
            if (post.stats.isNotEmpty) ...[const SizedBox(height: 12), StatRow(post.stats)],
          ]),
        ),
        _PostContent(post),
      ]),
    );
  }
}

/// CU-13: agrega una sesión o ruta a los módulos, indicando quién la creó.
class AddPostPage extends ConsumerStatefulWidget {
  const AddPostPage({super.key, required this.id, this.done = false, this.repeated = false});

  final String id;

  /// Muestran directamente el resultado (los usa el modo de capturas).
  final bool done;
  final bool repeated;

  @override
  ConsumerState<AddPostPage> createState() => _AddPostPageState();
}

class _AddPostPageState extends ConsumerState<AddPostPage> {
  late bool _justAdded = widget.done;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final post = findPost(ref, widget.id);
    if (post == null) return Scaffold(body: EmptyState(icon: Icons.search_off, title: l10n.community.postNotFound));
    final author = simUser(post.authorId);
    final repeated = widget.repeated || (!_justAdded && ref.watch(simProvider).added.contains(widget.id));
    return Scaffold(
      appBar: AppBar(title: BarTitle(post.kind.addLabel)),
      bottomNavigationBar: BottomActions(children: [
        if (_justAdded || repeated)
          FilledButton(onPressed: () => context.go(post.kind == SimPostKind.route ? '/cardio' : '/fuerza'), child: Text(l10n.community.goTo(post.kind.destination)))
        else ...[
          FilledButton(
            onPressed: () {
              ref.read(simProvider.notifier).add(widget.id);
              setState(() => _justAdded = true);
            },
            child: Text(post.kind.addLabel),
          ),
          OutlinedButton(onPressed: () => context.backOr('/comunidad'), child: Text(l10n.common.cancel)),
        ],
      ]),
      body: PageBody(children: [
        if (_justAdded) InfoNote(icon: Icons.check_circle, color: c.success, title: l10n.community.itWasAdded, text: l10n.community.addedHint(post.kind.destination)),
        if (repeated) InfoNote(icon: Icons.info_outline, color: c.warning, title: l10n.community.alreadyAdded, text: l10n.community.alreadyAddedHint(post.kind.destination)),
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(post.title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.3, color: c.fgStrong)),
            const SizedBox(height: 8),
            Row(children: [
              SimAvatar(author, radius: 13),
              const SizedBox(width: 8),
              Expanded(child: Text(l10n.community.createdBy(author.name), style: TextStyle(fontSize: 13, color: c.muted))),
            ]),
            if (post.routeSeed != null) ...[const SizedBox(height: 12), SimRoutePreview(seed: post.routeSeed!, height: 180)],
            if (post.stats.isNotEmpty) ...[const SizedBox(height: 12), StatRow(post.stats)],
          ]),
        ),
        _PostContent(post),
      ]),
    );
  }
}

/// Comidas que quedan en el día (regla de ejemplo).
const _mealsLeft = 2;

/// CU-08: agrega una receta ajustando los ingredientes a lo que falta comer hoy.
class AddRecipePage extends ConsumerStatefulWidget {
  const AddRecipePage({super.key, required this.id, this.done = false, this.goalsMet = false});

  final String id;
  final bool done;

  /// Fuerza el curso alterno "ya cumplió sus metas" (lo usa el modo de capturas).
  final bool goalsMet;

  @override
  ConsumerState<AddRecipePage> createState() => _AddRecipePageState();
}

class _AddRecipePageState extends ConsumerState<AddRecipePage> {
  double? _factor;
  late bool _saved = widget.done;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final post = findPost(ref, widget.id);
    if (post == null || post.macros == null) return Scaffold(body: EmptyState(icon: Icons.search_off, title: l10n.community.recipeNotFound));
    final author = simUser(post.authorId);
    final goals = ref.watch(dayGoalsProvider(todayKey())) ?? defaultGoals;
    final today = todayKey();
    final totals = sumMacros((ref.watch(dayEntriesProvider(today)).value ?? const <DiaryEntry>[]).map((e) => e.macros));
    double remaining(MacroKey k) {
      final r = goals.range(k);
      return ((r.min + r.max) / 2 - totals[k]).clamp(0, double.infinity).toDouble();
    }

    final left = remaining(MacroKey.kcal);
    final metGoals = widget.goalsMet || left < 150;
    // Se mantienen las proporciones: todos los ingredientes usan el mismo factor.
    final suggested = metGoals ? 1.0 : ((left / _mealsLeft / post.macros!.kcal * 20).round() / 20).clamp(0.5, 1.5).toDouble();
    final factor = _factor ?? suggested;
    final adjusted = post.macros!.times(factor);

    return Scaffold(
      appBar: AppBar(title: BarTitle(l10n.community.addRecipe)),
      bottomNavigationBar: BottomActions(children: [
        if (_saved)
          FilledButton(onPressed: () => context.go('/recetas'), child: Text(l10n.community.seeMyRecipes))
        else ...[
          FilledButton(
            onPressed: () {
              ref.read(simProvider.notifier).add(widget.id);
              setState(() => _saved = true);
            },
            child: Text(l10n.community.addToNutrition),
          ),
        ],
      ]),
      body: PageBody(children: [
        if (_saved)
          InfoNote(icon: Icons.check_circle, color: c.success, title: l10n.community.recipeAdded, text: l10n.community.recipeAddedHint(author.name)),
        Row(children: [
          SimPhoto(icon: Icons.menu_book_outlined, tone: 1, height: 64, width: 64, radius: 12),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(post.title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: -0.3, color: c.fgStrong)),
              Text(l10n.community.recipeBy(author.name), style: TextStyle(fontSize: 13, color: c.muted)),
            ]),
          ),
        ]),
        if (metGoals)
          InfoNote(icon: Icons.emoji_events_outlined, color: c.warning, title: l10n.community.goalsMet, text: l10n.community.goalsMetHint)
        else
          AppCard(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l10n.community.leftToday, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
              const SizedBox(height: 8),
              StatRow([
                SimStat(l10n.common.calories, '${left.round()} kcal'),
                SimStat(l10n.common.protein, '${remaining(MacroKey.protein).round()} g'),
                SimStat(l10n.common.carbs, '${remaining(MacroKey.carbs).round()} g'),
              ]),
              const SizedBox(height: 8),
              Text(l10n.community.splitAcross(_mealsLeft), style: TextStyle(fontSize: 12, color: c.faint)),
            ]),
          ),
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(l10n.community.adjustedServing, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong))),
              Text('× ${formatFixed(factor, 2)}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.primary, fontFeatures: tabular)),
            ]),
            Slider(value: factor, min: 0.5, max: 1.5, divisions: 20, onChanged: _saved ? null : (v) => setState(() => _factor = v)),
            StatRow([
              SimStat(l10n.common.calories, '${adjusted.kcal.round()} kcal'),
              SimStat(l10n.common.protein, '${adjusted.protein.round()} g'),
              SimStat(l10n.common.carbs, '${adjusted.carbs.round()} g'),
              SimStat(l10n.common.fat, '${adjusted.fat.round()} g'),
            ]),
          ]),
        ),
        CardList(header: CardHeader(l10n.community.adjustedIngredients, icon: Icons.kitchen_outlined), children: [
          for (final i in post.ingredients)
            ListTile(
              dense: true,
              title: Text(i.name, style: TextStyle(fontSize: 14, color: c.fgStrong)),
              subtitle: Text(l10n.community.originalGrams(i.grams.round()), style: TextStyle(fontSize: 12, color: c.faint)),
              trailing: Text('${(i.grams * factor).round()} g', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.fgStrong, fontFeatures: tabular)),
            ),
        ]),
      ]),
    );
  }
}

/// CU-22: reportar una publicación.
class ReportPostPage extends ConsumerStatefulWidget {
  const ReportPostPage({super.key, required this.id, this.done = false, this.selected});

  final String id;
  final bool done;
  final int? selected;

  @override
  ConsumerState<ReportPostPage> createState() => _ReportPostPageState();
}

class _ReportPostPageState extends ConsumerState<ReportPostPage> {
  late int? _motive = widget.selected;
  late bool _sent = widget.done;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final post = findPost(ref, widget.id);
    if (post == null) return Scaffold(body: EmptyState(icon: Icons.search_off, title: l10n.community.postNotFound));
    final repeated = !_sent && ref.watch(simProvider).reported.contains(widget.id);
    return Scaffold(
      appBar: AppBar(title: BarTitle(l10n.community.reportPost)),
      bottomNavigationBar: BottomActions(children: [
        if (_sent || repeated)
          FilledButton(onPressed: () => context.go('/comunidad'), child: Text(l10n.community.backToFeed))
        else ...[
          FilledButton(
            onPressed: _motive == null
                ? null
                : () {
                    ref.read(simProvider.notifier).report(widget.id);
                    setState(() => _sent = true);
                  },
            child: Text(l10n.community.sendReport),
          ),
          OutlinedButton(onPressed: () => context.backOr('/comunidad'), child: Text(l10n.common.cancel)),
        ],
      ]),
      body: PageBody(children: [
        if (_sent)
          InfoNote(icon: Icons.check_circle, color: c.success, title: l10n.community.thanks, text: l10n.community.thanksHint)
        else if (repeated)
          InfoNote(icon: Icons.info_outline, color: c.warning, title: l10n.community.alreadyReported, text: l10n.community.alreadyReportedHint)
        else ...[
          AppCard(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              SimAvatar(simUser(post.authorId)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ShortText(post.title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
                  Text(l10n.community.by(simUser(post.authorId).name), style: TextStyle(fontSize: 12, color: c.muted)),
                ]),
              ),
            ]),
          ),
          SectionTitle(l10n.community.whatReason),
          CardList(children: [
            for (final (i, (title, hint)) in l10n.community.motives.indexed)
              OptionTile(title: title, subtitle: hint, selected: _motive == i, onTap: () => setState(() => _motive = i)),
          ]),
          Text(l10n.community.anonymous, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.muted)),
        ],
      ]),
    );
  }
}
