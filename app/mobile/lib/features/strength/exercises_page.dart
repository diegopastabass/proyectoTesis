import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart';
import '../../app/strength_providers.dart';
import '../../app/theme.dart';
import '../../core/strength/stats.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';
import 'exercise_form.dart';
import 'exercise_picker.dart';
import 'exercise_widgets.dart';

const _page = 60;

/// Catálogo de ejercicios con búsqueda y filtro por grupo muscular.
class ExercisesPage extends ConsumerStatefulWidget {
  const ExercisesPage({super.key});

  @override
  ConsumerState<ExercisesPage> createState() => _ExercisesPageState();
}

class _ExercisesPageState extends ConsumerState<ExercisesPage> {
  final _query = TextEditingController();
  ExerciseFilter _filter = const ExerciseFilter();
  int _limit = _page;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final created = await showExerciseForm(context, name: _query.text.trim());
    if (created != null && mounted) context.push('/fuerza/ejercicios/${Uri.encodeComponent(created.id)}');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final workouts = ref.watch(workoutsProvider).value ?? const [];
    final sessions = {for (final f in exerciseFrequency(workouts)) f.exerciseId: f.sessions};

    return AsyncView(ref.watch(exercisesProvider), loadingText: l10n.strength.loadingCatalog, builder: (catalog) {
      final results = filterExercises(
        catalog,
        _filter,
        query: _query.text,
        favorites: ref.watch(exercisePrefsProvider).favorites,
        recent: ref.watch(recentExercisesProvider),
        limit: _limit,
      );
      return PageBody(gap: 12, children: [
        SectionTitle(l10n.nav.exercises, trailing: IconButton.filled(tooltip: l10n.strength.createExercise, onPressed: _create, icon: const Icon(Icons.add))),
        ExerciseFilters(
          controller: _query,
          filter: _filter,
          onChanged: () => setState(() => _limit = _page),
          onFilter: (f) => setState(() {
            _filter = f;
            _limit = _page;
          }),
        ),
        if (results.isEmpty)
          Text(l10n.gym.emptySource(_filter.source), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: c.muted))
        else
          CardList(children: [
            for (final e in results)
              ListTile(
                onTap: () => context.push('/fuerza/ejercicios/${Uri.encodeComponent(e.id)}'),
                leading: ExerciseThumb(e),
                title: ExerciseRowInfo(e),
                trailing: sessions[e.id] == null
                    ? null
                    : Tooltip(
                        message: l10n.strength.timesDone,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: c.primarySoft, borderRadius: BorderRadius.circular(10)),
                          child: Text('${sessions[e.id]}×', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: c.primary)),
                        ),
                      ),
              ),
          ]),
        if (results.length == _limit)
          Center(child: TextButton.icon(onPressed: () => setState(() => _limit += _page), icon: const Icon(Icons.expand_more), label: Text(l10n.strength.showMore))),
        Wrap(children: [
          Text(l10n.strength.catalogCredit(catalog.exercises.length), style: TextStyle(fontSize: 11, color: c.faint)),
          Semantics(
            container: true,
            link: true,
            child: GestureDetector(
              onTap: () => launchUrl(Uri.parse('https://github.com/yuhonas/free-exercise-db'), mode: LaunchMode.externalApplication),
              child: Text('free-exercise-db', style: TextStyle(fontSize: 11, color: c.primary, decoration: TextDecoration.underline)),
            ),
          ),
          Text(
            l10n.strength.catalogNames,
            style: TextStyle(fontSize: 11, color: c.faint),
          ),
        ]),
      ]);
    });
  }
}
