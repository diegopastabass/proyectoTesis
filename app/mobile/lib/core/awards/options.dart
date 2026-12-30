/// Lo que la persona eligió sobre rangos, medallas y racha (R20.9, R20.10), y lo que ya se
/// le celebró.
library;

import 'dart:math' as math;

import 'ranks.dart';

class AwardOptions {
  const AwardOptions({this.showRanks = true, this.showStreak = true, this.pauses = const [], this.seen});

  factory AwardOptions.fromMap(Map<String, dynamic> m) => AwardOptions(
        showRanks: m['showRanks'] != false,
        showStreak: m['showStreak'] != false,
        pauses: [for (final p in m['pauses'] is List ? m['pauses'] as List : const []) ?RankPause.fromMap(p)],
        seen: m['seen'] is Map
            ? {
                for (final MapEntry(:key, :value) in (m['seen'] as Map).entries)
                  if (key is String && value is num) key: value.toInt().clamp(0, Rank.values.length - 1),
              }
            : null,
      );

  final bool showRanks;
  final bool showStreak;

  /// Pausas por lesión o vacaciones, de la más antigua a la más reciente.
  final List<RankPause> pauses;

  /// El rango más alto ya visto de cada parte; null = nunca abrió la pantalla ni terminó
  /// una sesión desde que existen los rangos.
  final Map<String, int>? seen;

  /// La pausa que sigue abierta.
  RankPause? get openPause => pauses.where((p) => p.to == null).firstOrNull;

  AwardOptions copyWith({bool? showRanks, bool? showStreak, List<RankPause>? pauses, Map<String, int>? seen}) => AwardOptions(
        showRanks: showRanks ?? this.showRanks,
        showStreak: showStreak ?? this.showStreak,
        pauses: pauses ?? this.pauses,
        seen: seen ?? this.seen,
      );

  AwardOptions paused(String today) => openPause != null ? this : copyWith(pauses: [...pauses, RankPause(from: today)]);

  /// Cierra la pausa. Una que empezó y terminó el mismo día se descarta.
  AwardOptions resumed(String today) => copyWith(pauses: [
        for (final p in pauses)
          if (p.to != null) p else if (p.from.compareTo(today) < 0) RankPause(from: p.from, to: today),
      ]);

  /// Recuerda lo celebrado. Nunca baja: volver a un rango que ya se tuvo no es nuevo.
  AwardOptions withSeen(Map<String, int> now) => copyWith(seen: {
        ...?seen,
        for (final e in now.entries) e.key: math.max(e.value, seen?[e.key] ?? 0),
      });

  Map<String, dynamic> toMap() => {
        'showRanks': showRanks,
        'showStreak': showStreak,
        'pauses': [for (final p in pauses) p.toMap()],
        'seen': ?seen,
      };
}
