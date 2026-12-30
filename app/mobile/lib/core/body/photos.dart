/// Fotos de progreso: la pose, para comparar siempre la misma (R25.5).
library;

enum PhotoPose {
  front,
  side,
  back;

  static PhotoPose? tryParse(Object? v) => PhotoPose.values.where((p) => p.name == v).firstOrNull;
}

/// Primera y última foto de una pose: el par que se compara al abrir. Sin dos fotos de la
/// misma pose se usan todas.
({int before, int after})? defaultPair(List<PhotoPose?> poses) {
  if (poses.length < 2) return null;
  for (final pose in [PhotoPose.front, PhotoPose.side, PhotoPose.back]) {
    final at = [for (final (i, p) in poses.indexed) if (p == pose) i];
    if (at.length >= 2) return (before: at.first, after: at.last);
  }
  return (before: 0, after: poses.length - 1);
}
