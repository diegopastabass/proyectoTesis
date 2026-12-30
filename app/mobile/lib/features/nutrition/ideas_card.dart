/// Recetas y comidas de siempre que calzan con lo que falta en el día (R24.10).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/meal_providers.dart';
import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../app/today_providers.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/meals.dart';
import '../../core/nutrition/models.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'diary_meals.dart';

/// Hay algo que proponer (y la persona no ocultó el ritmo de su comida).
bool showIdeas(WidgetRef ref) => !ref.watch(localFlagProvider(UiFlag.paceHidden)) && ref.watch(mealIdeasProvider) != null;

class IdeasCard extends ConsumerWidget {
  const IdeasCard({super.key, required this.date});

  /// Hoy: solo se proponen para el día en curso.
  final String date;

  Future<void> _add(BuildContext context, WidgetRef ref, MealIdea idea, MealSlot slot) async {
    HapticFeedback.selectionClick();
    final actions = ref.read(nutritionActionsProvider);
    final saved = idea.kind == IdeaKind.saved ? ref.read(mealBookProvider).meals.where((m) => m.id == idea.id).firstOrNull : null;
    var added = const <DiaryEntry>[];
    final ok = await runGuarded(context, () async => added = saved != null ? await ref.read(mealActionsProvider).log(saved, date, slot) : await actions.addEntries(date, idea.entries));
    if (ok && context.mounted) showUndo(context, l10n.meals.added(_name(idea)), () => actions.deleteEntries(date, added).ignore(), icon: Icons.check_circle_outline);
  }

  static String _name(MealIdea i) => i.kind == IdeaKind.frequent ? mealPreview(i.entries.map((e) => e.name)) : i.name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final found = ref.watch(mealIdeasProvider);
    if (found == null) return const SizedBox.shrink();
    final c = context.colors;
    final t = l10n.meals;
    final gap = ref.watch(dayPaceProvider(date))?.gap?.key ?? MacroKey.protein;
    return CardList(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 2, 2),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.ideas, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
              Text(t.ideasFor(found.slot.label.toLowerCase()), style: TextStyle(fontSize: 12.5, color: c.muted)),
            ]),
          ),
          IconButton(
            tooltip: t.ideasInfo,
            onPressed: () => showSheet<void>(
              context,
              title: t.ideas,
              builder: (_) => PageBody(children: [Text(t.ideasWhy, style: TextStyle(fontSize: 14, height: 1.5, color: c.fg))]),
            ),
            icon: Icon(Icons.info_outline, size: 20, color: c.muted),
          ),
        ]),
      ),
      children: [
        for (final i in found.ideas)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
            child: Row(children: [
              Icon(switch (i.kind) { IdeaKind.recipe => Icons.menu_book_outlined, IdeaKind.saved => Icons.lunch_dining_outlined, IdeaKind.frequent => Icons.history }, size: 20, color: c.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ShortText(_name(i), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: c.fgStrong)),
                  Text(
                    [
                      if (i.kind == IdeaKind.recipe) t.oneServing,
                      shown.kcal
                          ? t.ideaLine(formatMacro(MacroKey.kcal, i.macros.kcal), formatNumber(i.macros[gap], maxFractionDigits: 0), gap.label.toLowerCase())
                          : l10n.tracking.nutrientFigure(formatNumber(i.macros[gap], maxFractionDigits: 0), gap.label.toLowerCase()),
                    ].join(' · '),
                    style: TextStyle(fontSize: 12.5, color: c.muted, fontFeatures: tabular),
                  ),
                ]),
              ),
              IconButton(
                tooltip: t.logNamed(_name(i)),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => _add(context, ref, i, found.slot),
                icon: Icon(Icons.add_circle, size: 28, color: c.primary),
              ),
            ]),
          ),
      ],
    );
  }
}
