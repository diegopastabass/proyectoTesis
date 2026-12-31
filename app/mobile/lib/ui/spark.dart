import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Línea chica de una tendencia, sin ejes: el número y el cambio van al lado, en texto. Los
/// valores que faltan cortan la línea.
class SparkLine extends StatelessWidget {
  const SparkLine(this.values, {super.key, this.height = 40, this.color, this.underBars = false});

  final List<double?> values;
  final double height;
  final Color? color;

  /// Pone cada punto en el centro de su barra, para alinearla con un `WeekBars`.
  final bool underBars;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ExcludeSemantics(child: CustomPaint(size: Size(double.infinity, height), painter: _SparkPainter(values, color ?? c.primary, c.card, underBars)));
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color, this.surface, this.underBars);

  final List<double?> values;
  final Color color;
  final Color surface;
  final bool underBars;

  @override
  void paint(Canvas canvas, Size size) {
    final known = values.nonNulls.toList();
    if (known.isEmpty) return;
    final low = known.reduce((a, b) => a < b ? a : b), high = known.reduce((a, b) => a > b ? a : b);
    // Un cambio mínimo no debe verse como una montaña: al menos un 1 % de alto.
    final span = (high - low) < high.abs() * 0.01 ? high.abs() * 0.01 + 1e-9 : high - low;
    const pad = 5.0;
    final step = underBars ? size.width / values.length : (values.length < 2 ? 0.0 : (size.width - 2 * pad) / (values.length - 1));
    final start = underBars ? step / 2 : pad;
    Offset at(int i, double v) => Offset(start + step * i, size.height - pad - (v - (low + high) / 2 + span / 2) / span * (size.height - 2 * pad));
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path();
    var open = false;
    Offset? last;
    for (final (i, v) in values.indexed) {
      if (v == null) {
        open = false;
        continue;
      }
      last = at(i, v);
      open ? path.lineTo(last.dx, last.dy) : path.moveTo(last.dx, last.dy);
      open = true;
    }
    canvas.drawPath(path, line);
    if (last != null) {
      canvas
        ..drawCircle(last, 5, Paint()..color = surface)
        ..drawCircle(last, 3.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.values != values || old.color != color || old.surface != surface;
}
