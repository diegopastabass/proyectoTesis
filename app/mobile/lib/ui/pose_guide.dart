/// Silueta para repetir la misma pose en las fotos de progreso (R25.5): de frente y de
/// espalda usa la figura del mapa de músculos; de lado, un perfil simple.
library;

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/theme.dart';
import '../core/body/energy.dart';
import '../core/body/photos.dart';
import 'body_map.dart';

/// Perfil mirando a la derecha, en una caja de 100 × 250.
Path _sideOutline() => Path()
  // Cabeza, de la nuca a la cara.
  ..moveTo(43, 33)
  ..cubicTo(35, 29, 33, 14, 41, 7)
  ..cubicTo(49, 0, 62, 2, 64, 12)
  ..cubicTo(65, 15, 66, 18, 69, 21)
  ..cubicTo(68, 23, 66, 23, 66, 25)
  ..cubicTo(67, 30, 64, 32, 58, 32)
  // Cuello, pecho y abdomen.
  ..cubicTo(56, 35, 57, 38, 60, 41)
  ..cubicTo(68, 46, 73, 55, 72, 63)
  ..cubicTo(71, 72, 66, 78, 66, 88)
  ..cubicTo(66, 98, 68, 106, 67, 116)
  // Pierna por delante.
  ..cubicTo(68, 132, 68, 150, 62, 166)
  ..cubicTo(61, 172, 62, 178, 60, 186)
  ..cubicTo(59, 202, 56, 218, 55, 232)
  ..cubicTo(60, 236, 68, 239, 74, 243)
  ..cubicTo(74, 246, 72, 247, 69, 247)
  ..lineTo(45, 247)
  ..cubicTo(42, 245, 42, 239, 44, 233)
  // Pierna por detrás.
  ..cubicTo(43, 222, 37, 208, 39, 194)
  ..cubicTo(40, 186, 44, 180, 43, 170)
  ..cubicTo(40, 156, 34, 142, 33, 128)
  ..cubicTo(30, 116, 34, 106, 41, 96)
  // Espalda.
  ..cubicTo(43, 86, 39, 76, 36, 66)
  ..cubicTo(33, 54, 38, 45, 44, 40)
  ..cubicTo(46, 38, 45, 35, 43, 33)
  ..close()
  // Brazo.
  ..moveTo(47, 49)
  ..cubicTo(43, 62, 46, 78, 49, 90)
  ..cubicTo(51, 102, 54, 112, 57, 124)
  ..cubicTo(58, 130, 64, 130, 63, 124)
  ..cubicTo(62, 112, 59, 100, 58, 90)
  ..cubicTo(59, 76, 59, 62, 56, 51);

({Path path, Rect box})? _outline(BodyArt art, PhotoPose pose, BodyFigure figure) => switch (pose) {
      PhotoPose.front => art.outline(figure, BodySide.front),
      PhotoPose.back => art.outline(figure, BodySide.back),
      PhotoPose.side => (path: _sideOutline(), box: const Rect.fromLTWH(0, 0, 100, 250)),
    };

/// Dibuja el contorno centrado, con un borde oscuro debajo para que se lea sobre cualquier foto.
void _paint(Canvas canvas, Size size, ({Path path, Rect box}) o, Color color, {required double stroke, bool shadow = true}) {
  final scale = (size.height * 0.88 / o.box.height).clamp(0.0, size.width * 0.96 / o.box.width);
  canvas
    ..save()
    ..translate((size.width - o.box.width * scale) / 2 - o.box.left * scale, (size.height - o.box.height * scale) / 2 - o.box.top * scale)
    ..scale(scale);
  Paint line(Color c, double width) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = width / scale
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;
  if (shadow) canvas.drawPath(o.path, line(Colors.black54, stroke * 2.2));
  canvas
    ..drawPath(o.path, line(color, stroke))
    ..restore();
}

class _GuidePainter extends CustomPainter {
  _GuidePainter(this.outline, this.color, {required this.shadow});

  final ({Path path, Rect box}) outline;
  final Color color;
  final bool shadow;

  @override
  void paint(Canvas canvas, Size size) => _paint(canvas, size, outline, color, stroke: shadow ? 2.5 : 1.6, shadow: shadow);

  @override
  bool shouldRepaint(_GuidePainter old) => old.outline != outline || old.color != color || old.shadow != shadow;
}

/// La silueta de una pose, del tamaño que le den. `onPhoto`: sobre una foto, en blanco con
/// borde oscuro.
class PoseGuide extends ConsumerWidget {
  const PoseGuide({super.key, required this.pose, required this.figure, this.onPhoto = false});

  final PhotoPose pose;
  final BodyFigure figure;
  final bool onPhoto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final art = ref.watch(bodyArtProvider).value;
    final outline = art == null ? null : _outline(art, pose, figure);
    if (outline == null) return const SizedBox.expand();
    return ExcludeSemantics(
      child: CustomPaint(size: Size.infinite, painter: _GuidePainter(outline, onPhoto ? Colors.white : context.colors.muted, shadow: onPhoto)),
    );
  }
}

/// La misma silueta como imagen, para ponerla sobre la cámara (3:4, igual que la foto).
Future<Uint8List?> poseGuidePng(BodyArt art, PhotoPose pose, BodyFigure figure) async {
  final outline = _outline(art, pose, figure);
  if (outline == null) return null;
  const size = Size(900, 1200);
  final recorder = ui.PictureRecorder();
  _paint(Canvas(recorder), size, outline, Colors.white, stroke: 6);
  final image = await recorder.endRecording().toImage(size.width.round(), size.height.round());
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.png))?.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}
