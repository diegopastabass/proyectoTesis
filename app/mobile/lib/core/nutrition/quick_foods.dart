/// Alimentos para registrar de un toque: los recientes y los favoritos (lógica pura).
///
/// Se recuerda la última cantidad usada de cada uno: quien desayuna siempre lo
/// mismo lo agrega sin escribir.
library;

import 'models.dart';

class QuickFood {
  const QuickFood({required this.kind, required this.refId, required this.name, required this.grams, this.uses = 1, this.lastAt = 0});

  factory QuickFood.fromJson(Map<String, dynamic> j) => QuickFood(
        kind: j['kind'] == 'recipe' ? EntryKind.recipe : EntryKind.food,
        refId: j['refId'] as String? ?? '',
        name: j['name'] as String? ?? '',
        grams: (j['grams'] as num?)?.toDouble() ?? 100,
        uses: (j['uses'] as num?)?.toInt() ?? 1,
        lastAt: (j['lastAt'] as num?)?.toInt() ?? 0,
      );

  final EntryKind kind;
  final String refId;
  final String name;

  /// Última cantidad registrada.
  final double grams;
  final int uses;

  /// Última vez que se registró (ms).
  final int lastAt;

  String get key => '${kind.name}:$refId';

  QuickFood named(String name) => QuickFood(kind: kind, refId: refId, name: name, grams: grams, uses: uses, lastAt: lastAt);

  Map<String, dynamic> toJson() => {'kind': kind.name, 'refId': refId, 'name': name, 'grams': grams, 'uses': uses, 'lastAt': lastAt};
}

/// Cuántos recientes se recuerdan.
const maxRecentFoods = 24;

/// Suma lo recién registrado a los recientes: sube al primer lugar con su cantidad nueva.
List<QuickFood> recordRecentFoods(List<QuickFood> recent, List<NewDiaryEntry> entries, int now) {
  final byKey = {for (final q in recent) q.key: q};
  for (final e in entries) {
    if (e.refId.isEmpty) continue;
    final key = '${e.kind.name}:${e.refId}';
    final old = byKey[key];
    byKey[key] = QuickFood(kind: e.kind, refId: e.refId, name: e.name, grams: e.grams, uses: (old?.uses ?? 0) + 1, lastAt: now);
  }
  return (byKey.values.toList()..sort((a, b) => b.lastAt.compareTo(a.lastAt))).take(maxRecentFoods).toList();
}

/// Lo que se ha comido en días anteriores (del más reciente al más antiguo), como recientes:
/// sirve en un teléfono nuevo, o si se registró desde la web.
List<QuickFood> foodsOfDays(Iterable<List<DiaryEntry>> days) {
  final byKey = <String, QuickFood>{};
  for (final day in days) {
    final counted = <String>{};
    for (final e in day) {
      if (e.fromRoute || e.refId.isEmpty) continue;
      final key = '${e.kind.name}:${e.refId}';
      if (!counted.add(key)) continue;
      final old = byKey[key];
      // Con la cantidad de la última vez, que es la primera que se ve.
      byKey[key] = QuickFood(kind: e.kind, refId: e.refId, name: e.name, grams: old?.grams ?? e.grams, uses: (old?.uses ?? 0) + 1, lastAt: old?.lastAt ?? e.createdAt);
    }
  }
  return (byKey.values.toList()..sort((a, b) => b.uses != a.uses ? b.uses.compareTo(a.uses) : b.lastAt.compareTo(a.lastAt))).take(maxRecentFoods).toList();
}

/// Los recientes de este teléfono y, después, lo aprendido de los días anteriores.
List<QuickFood> mergeRecents(List<QuickFood> recent, List<QuickFood> learned) {
  final known = {for (final q in recent) q.key};
  return [...recent, for (final q in learned) if (!known.contains(q.key)) q].take(maxRecentFoods).toList();
}

/// Agrega o quita un favorito (se guarda con la cantidad de ese momento).
List<QuickFood> toggleFavoriteFood(List<QuickFood> favorites, QuickFood food) =>
    favorites.any((f) => f.key == food.key) ? favorites.where((f) => f.key != food.key).toList() : [...favorites, food];

/// Recientes que no son favoritos (los favoritos ya se muestran aparte).
List<QuickFood> recentsWithoutFavorites(List<QuickFood> recent, List<QuickFood> favorites) {
  final fav = {for (final f in favorites) f.key};
  return recent.where((r) => !fav.contains(r.key)).toList();
}
