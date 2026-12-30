import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/sim_providers.dart';
import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../data/simulated/sim_data.dart';
import '../../l10n/l10n.dart';
import '../../ui/sim_widgets.dart';
import '../../ui/widgets.dart';
import 'community_widgets.dart';

/// CU-23: publicaciones recientes de las personas que el usuario sigue.
class WallPage extends ConsumerWidget {
  const WallPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sim = ref.watch(simProvider);
    final posts = simPosts.where((p) => sim.followed.contains(p.authorId) && !sim.reported.contains(p.id)).toList();
    return PageBody(children: [
      SectionTitle(
        l10n.community.yourFeed,
        trailing: FilledButton.icon(
          onPressed: () => context.push('/comunidad/publicar'),
          style: FilledButton.styleFrom(minimumSize: const Size(64, 38)),
          icon: const Icon(Icons.add, size: 18),
          label: Text(l10n.community.post, style: const TextStyle(fontSize: 14)),
        ),
      ),
      for (final p in sim.published) PostCard(post: p, me: true),
      if (posts.isEmpty && sim.published.isEmpty)
        AppCard(
          child: Column(children: [
            EmptyState(icon: Icons.groups_outlined, title: l10n.community.emptyFeed, message: l10n.community.emptyFeedHint),
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: FilledButton(onPressed: () => context.go('/comunidad/buscar'), child: Text(l10n.community.findPeople)),
            ),
          ]),
        ),
      for (final p in posts) PostCard(post: p),
    ]);
  }
}

/// CU-14: buscador de personas.
class SearchPeoplePage extends ConsumerStatefulWidget {
  const SearchPeoplePage({super.key, this.initialQuery});

  final String? initialQuery;

  @override
  ConsumerState<SearchPeoplePage> createState() => _SearchPeoplePageState();
}

class _SearchPeoplePageState extends ConsumerState<SearchPeoplePage> {
  late final _q = TextEditingController(text: widget.initialQuery ?? '');

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final query = _q.text.trim().toLowerCase();
    final found = simUsers.where((u) => query.isEmpty || u.name.toLowerCase().contains(query) || u.handle.contains(query) || u.sport.toLowerCase().contains(query)).toList();
    return PageBody(children: [
      TextField(
        controller: _q,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(hintText: l10n.community.searchPeople, prefixIcon: const Icon(Icons.search)),
      ),
      if (found.isEmpty)
        AppCard(child: EmptyState(icon: Icons.person_search_outlined, title: l10n.community.nobodyFound, message: l10n.community.nobodyFoundHint(l10n.terms.discipline(Discipline.cycling).toLowerCase())))
      else
        CardList(
          header: CardHeader(query.isEmpty ? l10n.community.suggestedPeople : l10n.community.results),
          children: [
            for (final u in found)
              ListTile(
                onTap: () => context.push('/comunidad/usuario/${u.id}'),
                leading: SimAvatar(u),
                title: Text(u.name, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
                subtitle: Text(l10n.community.userLine(u.sport, u.followers), style: TextStyle(fontSize: 12, color: c.muted)),
                trailing: FollowButton(u.id),
              ),
          ],
        ),
    ]);
  }
}

/// CU-14: perfil de otra persona.
class UserProfilePage extends ConsumerWidget {
  const UserProfilePage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final u = simUser(id);
    final following = ref.watch(simProvider).followed.contains(id);
    final posts = simPosts.where((p) => p.authorId == id).toList();
    return Scaffold(
      appBar: AppBar(title: BarTitle(u.handle)),
      body: PageBody(children: [
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            SimAvatar(u, radius: 38),
            const SizedBox(height: 10),
            Text(u.name, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
            Text(u.sport, style: TextStyle(fontSize: 13, color: c.primary, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(u.bio, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.35, color: c.fg)),
            const SizedBox(height: 14),
            Row(children: [
              _Count('${posts.length}', l10n.community.posts),
              _Count('${u.followers + (following ? 1 : 0)}', l10n.community.followers),
              _Count('${u.following}', l10n.community.following),
            ]),
            const SizedBox(height: 14),
            SizedBox(width: double.infinity, child: FollowButton(id, expanded: true)),
          ]),
        ),
        if (following)
          for (final p in posts) PostCard(post: p)
        else
          InfoNote(icon: Icons.lock_outline, text: l10n.community.followToSee),
      ]),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Expanded(
      child: Column(children: [
        Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.fgStrong, fontFeatures: tabular)),
        Text(label, style: TextStyle(fontSize: 11, color: c.muted)),
      ]),
    );
  }
}

/// Perfil propio dentro de la comunidad.
class MyCommunityProfilePage extends ConsumerWidget {
  const MyCommunityProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final sim = ref.watch(simProvider);
    return PageBody(children: [
      AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          CircleAvatar(radius: 34, backgroundColor: c.primarySoft, child: Icon(Icons.person, size: 34, color: c.primary)),
          const SizedBox(height: 10),
          Text(l10n.common.demoUser, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.fgStrong)),
          const SizedBox(height: 14),
          Row(children: [
            _Count('${sim.published.length}', l10n.community.posts),
            _Count('12', l10n.community.followers),
            _Count('${sim.followed.length}', l10n.community.following),
          ]),
        ]),
      ),
      if (sim.published.isEmpty)
        AppCard(child: EmptyState(icon: Icons.post_add, title: l10n.community.noPosts, message: l10n.community.noPostsHint))
      else
        for (final p in sim.published) PostCard(post: p, me: true),
    ]);
  }
}
