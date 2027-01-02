import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/cardio_providers.dart';
import '../../app/providers.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/models.dart';
import '../../app/sim_providers.dart';
import '../../app/theme.dart';
import '../../data/simulated/sim_data.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/sim_widgets.dart';
import '../../ui/widgets.dart';

const _maxPhotos = 4;

enum _Visibility {
  everyone(Icons.public),
  followers(Icons.group_outlined),
  private(Icons.lock_outline);

  const _Visibility(this.icon);

  final IconData icon;

  String get label => l10n.community.visibility(name);
}

/// CU-09: publicar una sesión, ruta o comida ya registrada.
class ComposePostPage extends ConsumerStatefulWidget {
  const ComposePostPage({super.key, this.initialKind, this.example = false});

  /// sesion, ruta o comida.
  final String? initialKind;

  /// Rellena el formulario con un ejemplo (lo usa el modo de capturas).
  final bool example;

  @override
  ConsumerState<ComposePostPage> createState() => _ComposePostPageState();
}

class _ComposePostPageState extends ConsumerState<ComposePostPage> {
  late SimPostKind _kind = switch (widget.initialKind) {
    'ruta' => SimPostKind.route,
    'comida' => SimPostKind.meal,
    'receta' => SimPostKind.recipe,
    _ => SimPostKind.workout,
  };
  late final _text = TextEditingController(text: widget.example ? l10n.community.postExample : '');
  late int _photos = widget.example && _kind != SimPostKind.route ? 2 : 0;
  late bool _declared = widget.example;
  _Visibility _visibility = _Visibility.followers;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _addPhoto() {
    if (_photos >= _maxPhotos) {
      showToast(context, l10n.community.upToPhotos(_maxPhotos), error: true);
      return;
    }
    setState(() => _photos++);
  }

  void _publish(String title, {Recipe? recipe}) {
    final foods = ref.read(foodsProvider).value ?? const <Food>[];
    final names = {for (final f in foods) f.id: f.name};
    ref.read(simProvider.notifier).publish(SimPost(
          id: 'mine-${DateTime.now().millisecondsSinceEpoch}',
          authorId: 'me',
          kind: _kind,
          title: title,
          text: _text.text.trim(),
          when: l10n.community.nowVisibility(_visibility.label),
          photos: _photos,
          routeSeed: _kind == SimPostKind.route ? 2 : null,
          // Una receta lleva sus ingredientes y lo que aporta cada porción.
          ingredients: [if (recipe != null) for (final i in recipe.ingredients) SimIngredient(names[i.foodId] ?? l10n.community.food, i.grams)],
          macros: recipe == null ? null : SimMacros(recipe.perServing.kcal, recipe.perServing.protein, recipe.perServing.carbs, recipe.perServing.fat),
          stats: recipe == null
              ? const []
              : [
                  SimStat(l10n.common.calories, '${recipe.perServing.kcal.round()} kcal'),
                  SimStat(l10n.common.protein, '${recipe.perServing.protein.round()} g'),
                  SimStat(l10n.common.servings, plainNumber(recipe.servings)),
                ],
        ));
    showToast(context, l10n.community.postShared);
    context.go('/comunidad');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final workouts = ref.watch(workoutsProvider).value ?? const [];
    final routes = ref.watch(cardioActivitiesProvider).value ?? const [];
    final recipes = ref.watch(recipesProvider).value ?? const <Recipe>[];
    final (recordTitle, recordDetail) = switch (_kind) {
      SimPostKind.recipe => recipes.isEmpty
          ? (l10n.community.noRecipes, l10n.community.createRecipe)
          : (recipes.first.name, l10n.community.recipeSummary(plainNumber(recipes.first.servings), recipes.first.ingredients.length, recipes.first.servings)),
      SimPostKind.route => routes.isEmpty ? (l10n.community.noRoutes, '') : (routes.first.title, capitalize(weekdayDate(routes.first.date))),
      SimPostKind.meal => (l10n.community.todaysLunch, l10n.community.chickenAndRice),
      _ => workouts.isEmpty ? (l10n.community.noSessions, '') : (workouts.first.name, capitalize(weekdayDate(workouts.first.date))),
    };
    final canPublish = _text.text.trim().isNotEmpty && (_photos == 0 || _declared) && (_kind != SimPostKind.recipe || recipes.isNotEmpty);

    return Scaffold(
      appBar: AppBar(title: BarTitle(l10n.community.newPost)),
      bottomNavigationBar: BottomActions(children: [
        FilledButton(onPressed: canPublish ? () => _publish(recordTitle, recipe: _kind == SimPostKind.recipe ? recipes.first : null) : null, child: Text(l10n.community.post)),
      ]),
      body: PageBody(children: [
        AppSegmented<SimPostKind>(
          value: _kind,
          segments: {
            SimPostKind.workout: Text(l10n.community.session),
            SimPostKind.route: Text(l10n.community.route),
            SimPostKind.meal: Text(l10n.community.meal),
            SimPostKind.recipe: Text(l10n.community.recipe),
          },
          onChanged: (k) => setState(() => _kind = k),
        ),
        AppCard(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            GradientIcon(switch (_kind) {
              SimPostKind.route => Icons.route_outlined,
              SimPostKind.meal => Icons.restaurant,
              SimPostKind.recipe => Icons.menu_book_outlined,
              _ => Icons.fitness_center,
            }),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(recordTitle, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
                Text(recordDetail, style: TextStyle(fontSize: 12, color: c.muted)),
              ]),
            ),
            TextButton(onPressed: () {}, child: Text(l10n.common.change)),
          ]),
        ),
        if (_kind == SimPostKind.route) ...[
          const SimRoutePreview(seed: 2, height: 150),
          InfoNote(icon: Icons.shield_outlined, text: l10n.community.routeEndsHidden, color: c.fiber),
        ],
        TextField(
          controller: _text,
          onChanged: (_) => setState(() {}),
          minLines: 3,
          maxLines: 6,
          decoration: InputDecoration(hintText: l10n.community.tellThem),
        ),
        AppCard(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(l10n.community.photos, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong))),
              Text(l10n.community.nOfMax(_photos, _maxPhotos), style: TextStyle(fontSize: 12, color: c.muted, fontFeatures: tabular)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              for (var i = 0; i < _maxPhotos; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: i < _photos
                      ? Semantics(
                          container: true,
                          button: true,
                          label: l10n.community.removePhoto(i + 1),
                          child: GestureDetector(onTap: () => setState(() => _photos--), child: SimPhoto(icon: Icons.photo_outlined, tone: i, height: 66, radius: 10)),
                        )
                      : i == _photos
                          ? Semantics(
                              container: true,
                              button: true,
                              label: l10n.community.addPhoto,
                              child: GestureDetector(
                                onTap: _addPhoto,
                                child: Container(
                                  height: 66,
                                  decoration: ShapeDecoration(color: c.surface2.withValues(alpha: 0.7), shape: smoothShape(10)),
                                  child: Icon(Icons.add_a_photo_outlined, color: c.muted),
                                ),
                              ),
                            )
                          : Container(height: 66, decoration: ShapeDecoration(color: c.surface2.withValues(alpha: 0.3), shape: smoothShape(10))),
                ),
              ],
            ]),
            if (_photos > 0) ...[
              const SizedBox(height: 6),
              CheckboxListTile(
                value: _declared,
                onChanged: (v) => setState(() => _declared = v ?? false),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                title: Text(l10n.community.photosAreMine, style: TextStyle(fontSize: 13, color: c.fg)),
              ),
              Text(l10n.community.photosHint, style: TextStyle(fontSize: 11, color: c.faint)),
            ],
          ]),
        ),
        Text(l10n.community.whoCanSee, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
        AppSegmented<_Visibility>(
          value: _visibility,
          segments: {
            for (final v in _Visibility.values) v: Row(mainAxisSize: MainAxisSize.min, children: [Icon(v.icon), const SizedBox(width: 4), Text(v.label)]),
          },
          onChanged: (v) => setState(() => _visibility = v),
        ),
      ]),
    );
  }
}
