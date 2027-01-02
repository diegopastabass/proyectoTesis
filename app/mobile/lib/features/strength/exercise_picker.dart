/// Buscar y elegir ejercicios (R22.5): uno o varios a la vez, con filtros por músculo,
/// equipo, recientes, favoritos y propios.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/strength_providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/strength/alternatives.dart';
import '../../core/strength/catalog.dart';
import '../../core/strength/models.dart';
import '../../core/strength/programs.dart' show Equipment;
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import 'exercise_form.dart';
import 'exercise_widgets.dart';

/// Lo que se está buscando.
class ExerciseFilter {
  const ExerciseFilter({this.source = ExerciseSource.all, this.group, this.equipment});

  final ExerciseSource source;

  /// Parte del cuerpo y equipo; null = todos.
  final String? group;
  final String? equipment;

  ExerciseFilter copyWith({ExerciseSource? source, String? Function()? group, String? Function()? equipment}) =>
      ExerciseFilter(source: source ?? this.source, group: group == null ? this.group : group(), equipment: equipment == null ? this.equipment : equipment());
}

/// Resultados del filtro. Sin texto, los recientes van del último usado hacia atrás.
List<Exercise> filterExercises(ExerciseCatalog catalog, ExerciseFilter f, {required String query, required Set<String> favorites, required List<String> recent, int limit = 60}) {
  final position = {for (final (i, id) in recent.indexed) id: i};
  bool matches(Exercise e) =>
      (f.equipment == null || (e.equipment ?? 'body only') == f.equipment) &&
      switch (f.source) {
        ExerciseSource.all => true,
        ExerciseSource.recent => position.containsKey(e.id),
        ExerciseSource.favorites => favorites.contains(e.id),
        ExerciseSource.own => e.custom,
      };
  final byUse = f.source == ExerciseSource.recent && query.trim().isEmpty;
  final list = catalog.index.search(query: query, group: f.group, limit: byUse ? 1000 : limit, where: matches);
  if (!byUse) return list;
  return (list..sort((a, b) => position[a.id]!.compareTo(position[b.id]!))).take(limit).toList();
}

/// Buscador con sus filtros.
class ExerciseFilters extends StatelessWidget {
  const ExerciseFilters({super.key, required this.controller, required this.filter, required this.onChanged, required this.onFilter, this.autofocus = false});

  final TextEditingController controller;
  final ExerciseFilter filter;
  final VoidCallback onChanged;
  final ValueChanged<ExerciseFilter> onFilter;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.gym;
    final equipment = l10n.terms.equipment;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: TextField(
            controller: controller,
            autofocus: autofocus,
            onChanged: (_) => onChanged(),
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: l10n.strength.searchExercise),
          ),
        ),
        const SizedBox(width: 6),
        Semantics(container: true, button: true, child: PopupMenuButton<String>(
          tooltip: t.filterEquipment,
          // '' = cualquiera (null cierra el menú sin elegir).
          onSelected: (v) => onFilter(filter.copyWith(equipment: () => v.isEmpty ? null : v)),
          itemBuilder: (_) => [
            for (final e in {'': t.anyEquipment, ...equipment}.entries)
              if (e.key != 'foam roll')
                PopupMenuItem(
                  value: e.key,
                  child: Row(children: [
                    Expanded(child: Text(e.value)),
                    if ((filter.equipment ?? '') == e.key) Icon(Icons.check, size: 18, color: c.primary),
                  ]),
                ),
          ],
          child: Container(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: ShapeDecoration(color: filter.equipment == null ? c.surface2.withValues(alpha: 0.7) : c.primary, shape: smoothShape(14)),
            child: Icon(Icons.tune, size: 20, color: filter.equipment == null ? c.fg : c.onPrimary),
          ),
        )),
      ]),
      const SizedBox(height: 8),
      ChoicePills<ExerciseSource>(
        scrollable: true,
        options: ExerciseSource.values,
        selected: filter.source,
        onSelected: (s) => onFilter(filter.copyWith(source: s)),
        label: t.source,
      ),
      const SizedBox(height: 8),
      ChoicePills<String?>(
        scrollable: true,
        options: [null, ...muscleGroups.map((g) => g.id)],
        selected: filter.group,
        onSelected: (g) => onFilter(filter.copyWith(group: () => g)),
        label: (id) => id == null ? t.anyMuscle : muscleGroups.firstWhere((g) => g.id == id).label,
      ),
      if (filter.equipment != null)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => onFilter(filter.copyWith(equipment: () => null)),
            icon: const Icon(Icons.close, size: 16),
            label: Text(t.onlyWith(equipment[filter.equipment] ?? filter.equipment!)),
          ),
        ),
    ]);
  }
}

/// Estrella para tener a mano un ejercicio.
class FavoriteButton extends ConsumerWidget {
  const FavoriteButton(this.exercise, {super.key});

  final Exercise exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(exercisePrefsProvider.select((p) => p.favorites.contains(exercise.id)));
    return IconButton(
      tooltip: on ? l10n.gym.unfavorite(exercise.name) : l10n.gym.favorite(exercise.name),
      onPressed: () {
        HapticFeedback.selectionClick();
        runGuarded(context, () => ref.read(gymActionsProvider).toggleFavorite(exercise.id));
      },
      icon: Icon(on ? Icons.star_rounded : Icons.star_outline_rounded, color: on ? context.colors.warning : context.colors.faint),
    );
  }
}

/// Hoja para elegir un ejercicio del catálogo o crear uno propio.
Future<Exercise?> pickExercise(BuildContext context, {List<String> selected = const [], String? title, String query = ''}) async =>
    (await showSheet<List<Exercise>>(context, title: title ?? l10n.gym.chooseExercise, builder: (_) => _ExercisePicker(selected: selected, multiple: false, query: query)))?.firstOrNull;

/// La misma hoja para agregar varios de una vez.
Future<List<Exercise>?> pickExercises(BuildContext context, {List<String> selected = const []}) =>
    showSheet<List<Exercise>>(context, title: l10n.gym.addExercises, builder: (_) => _ExercisePicker(selected: selected, multiple: true));

class _ExercisePicker extends ConsumerStatefulWidget {
  const _ExercisePicker({required this.selected, required this.multiple, this.query = ''});

  /// Los que ya están en la rutina o en la sesión.
  final List<String> selected;
  final bool multiple;
  final String query;

  @override
  ConsumerState<_ExercisePicker> createState() => _ExercisePickerState();
}

class _ExercisePickerState extends ConsumerState<_ExercisePicker> {
  late final _query = TextEditingController(text: widget.query);
  ExerciseFilter _filter = const ExerciseFilter();
  bool _creating = false;

  /// En el orden en que se marcaron: así quedan en la lista.
  final _chosen = <Exercise>[];

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _tap(Exercise e) {
    if (!widget.multiple) {
      Navigator.pop(context, [e]);
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _chosen.any((x) => x.id == e.id) ? _chosen.removeWhere((x) => x.id == e.id) : _chosen.add(e));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_creating) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: CustomExerciseForm(
          initialName: _query.text.trim(),
          onCancel: () => setState(() => _creating = false),
          onSaved: (e) {
            if (!widget.multiple) return Navigator.pop(context, [e]);
            setState(() {
              _creating = false;
              _chosen.add(e);
            });
          },
        ),
      );
    }
    return AsyncView(ref.watch(exercisesProvider), loadingText: l10n.strength.loadingCatalog, builder: (catalog) {
      final results = filterExercises(
        catalog,
        _filter,
        query: _query.text,
        favorites: ref.watch(exercisePrefsProvider).favorites,
        recent: ref.watch(recentExercisesProvider),
      );
      final n = _chosen.length;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ExerciseFilters(
            controller: _query,
            filter: _filter,
            autofocus: true,
            onChanged: () => setState(() {}),
            onFilter: (f) => setState(() => _filter = f),
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: results.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(l10n.gym.emptySource(_filter.source), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: c.muted)),
                  ),
                )
              : ListView.builder(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: results.length,
                  itemBuilder: (context, i) {
                    final e = results[i];
                    final on = _chosen.any((x) => x.id == e.id);
                    return ListTile(
                      onTap: () => _tap(e),
                      selected: on,
                      leading: ExerciseThumb(e),
                      title: ExerciseRowInfo(e, already: widget.selected.contains(e.id)),
                      contentPadding: const EdgeInsets.only(left: 14, right: 4),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        FavoriteButton(e),
                        if (widget.multiple)
                          Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: Icon(on ? Icons.check_circle : Icons.add_circle_outline, color: on ? c.primary : c.faint, semanticLabel: on ? l10n.gym.chosen : null),
                          ),
                      ]),
                    );
                  },
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: n > 0
                ? FilledButton(onPressed: () => Navigator.pop(context, _chosen), child: Text(l10n.gym.addN(n)))
                : OutlinedButton.icon(onPressed: () => setState(() => _creating = true), icon: const Icon(Icons.add), label: Text(l10n.strength.createExerciseTitle)),
          ),
        ),
      ]);
    });
  }
}

/// Equipo del catálogo que se puede usar con lo que indicó en su perfil.
Set<String>? equipmentOf(Equipment? e) => switch (e) {
      null || Equipment.gym => null,
      Equipment.dumbbells => const {'dumbbell', 'kettlebells', 'bands', 'exercise ball'},
      Equipment.bodyweight => const {'bands'},
    };

/// Elige con qué reemplazar un ejercicio (R22.4): primero los que trabajan lo mismo con el
/// equipo disponible.
Future<Exercise?> pickReplacement(BuildContext context, WidgetRef ref, Exercise exercise, {Set<String> exclude = const {}}) async {
  // null = cerró la hoja; `(null)` = quiere buscar en todo el catálogo.
  final answer = await showSheet<({Exercise? exercise})>(context, title: l10n.gym.replaceTitle, builder: (_) => _Replacements(exercise: exercise, exclude: exclude));
  if (answer == null || answer.exercise != null || !context.mounted) return answer?.exercise;
  return pickExercise(context, selected: exclude.toList(), title: l10n.gym.replaceTitle);
}

class _Replacements extends ConsumerWidget {
  const _Replacements({required this.exercise, required this.exclude});

  final Exercise exercise;
  final Set<String> exclude;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final catalog = ref.watch(exercisesProvider).value?.exercises ?? const <Exercise>[];
    final equipment = equipmentOf(ref.watch(athleteProfileProvider).value?.equipment);
    final list = alternativesFor(
      exercise,
      catalog,
      workouts: ref.watch(workoutsProvider).value ?? const [],
      equipment: equipment,
      exclude: exclude,
      favorites: ref.watch(exercisePrefsProvider).favorites,
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Text(l10n.gym.replaceHint(exercise.name, exercise.primary.map(muscleLabel).join(', ')), style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
      ),
      Expanded(
        child: list.isEmpty
            ? Center(child: Text(l10n.gym.noAlternatives, style: TextStyle(fontSize: 13, color: c.muted)))
            : ListView(children: [for (final a in list) AlternativeTile(a, onTap: () => Navigator.pop(context, (exercise: a.exercise)))]),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: OutlinedButton.icon(onPressed: () => Navigator.pop(context, (exercise: null)), icon: const Icon(Icons.search), label: Text(l10n.gym.searchCatalog)),
        ),
      ),
    ]);
  }
}

/// Una alternativa, con cuándo se hizo por última vez.
class AlternativeTile extends StatelessWidget {
  const AlternativeTile(this.alternative, {super.key, required this.onTap});

  final Alternative alternative;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final a = alternative;
    final last = a.lastAt == 0 ? null : DateTime.fromMillisecondsSinceEpoch(a.lastAt);
    return ListTile(
      onTap: onTap,
      leading: ExerciseThumb(a.exercise),
      title: ExerciseRowInfo(a.exercise),
      subtitle: last == null ? null : Text(l10n.strength.lastTime(relativeDay(toDateKey(last))), style: TextStyle(fontSize: 11, color: c.primary)),
      trailing: Icon(Icons.chevron_right, color: c.faint),
    );
  }
}
