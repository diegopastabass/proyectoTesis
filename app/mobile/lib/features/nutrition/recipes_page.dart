import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/numbers.dart';
import '../../l10n/l10n.dart';
import '../../ui/macros.dart';
import '../../ui/widgets.dart';
import 'entry_sheet.dart';

class RecipesPage extends ConsumerWidget {
  const RecipesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return AsyncView(
      ref.watch(nutritionDataProvider),
      builder: (data) => PageBody(gap: 12, children: [
        SectionTitle(
          l10n.nutrition.myRecipes,
          trailing: IconButton.filled(tooltip: l10n.nutrition.newRecipe, onPressed: () => context.push('/recetas/nueva'), icon: const Icon(Icons.add)),
        ),
        if (data.recipes.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.menu_book_outlined,
              title: l10n.nutrition.noRecipes,
              message: l10n.nutrition.noRecipesHint,
            ),
          )
        else
          CardList(children: [
            for (final r in data.recipes)
              ListTile(
                onTap: () => context.push('/recetas/${r.id}'),
                leading: Icon(Icons.menu_book_outlined, color: c.primary),
                title: ShortText(r.name),
                subtitle: Wrap(spacing: 8, children: [
                  Text(l10n.nutrition.recipeLine(plainNumber(r.servings), r.ingredients.length), style: TextStyle(fontSize: 11, color: c.faint)),
                  MacroInline(r.perServing, fontSize: 11),
                ]),
                contentPadding: const EdgeInsets.only(left: 14, right: 2),
                trailing: IconButton(
                  tooltip: l10n.meals.logNamed(r.name),
                  onPressed: () => logRecipe(context, ref, r),
                  icon: Icon(Icons.add_circle, size: 28, color: c.primary),
                ),
              ),
          ]),
      ]),
    );
  }
}
