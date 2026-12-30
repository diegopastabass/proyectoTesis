import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Gráfico de radar: un eje por parte del cuerpo. `values` va de 0 a 1.
class RadarChart extends StatelessWidget {
  const RadarChart({super.key, required this.labels, required this.values, this.size = 230, required this.semanticLabel});

  final List<String> labels;
  final List<double> values;
  final double size;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
        label: semanticLabel,
        excludeSemantics: true,
        child: SizedBox(
          height: size,
          width: double.infinity,
          child: CustomPaint(painter: _RadarPainter(labels, values, context.colors, MediaQuery.textScalerOf(context), DefaultTextStyle.of(context).style)),
        ),
      );
}

class _RadarPainter extends CustomPainter {
  _RadarPainter(this.labels, this.values, this.colors, this.scaler, this.base);

  final List<String> labels;
  final List<double> values;
  final AppColors colors;
  final TextScaler scaler;
  final TextStyle base;

  @override
  void paint(Canvas canvas, Size size) {
    final n = labels.length;
    final texts = [
      for (final l in labels)
        TextPainter(text: TextSpan(text: l, style: base.copyWith(fontSize: 12, fontWeight: FontWeight.w500, color: colors.muted)), textDirection: TextDirection.ltr, textScaler: scaler, maxLines: 1)..layout(),
    ];
    final center = Offset(size.width / 2, size.height / 2 + 4);
    final widest = texts.map((t) => t.width).reduce(math.max);
    final r = math.max(30.0, math.min(size.height / 2 - texts.first.height - 8, size.width / 2 - widest - 8));
    Offset at(int i, double v) {
      final a = -math.pi / 2 + 2 * math.pi * i / n;
      return center + Offset(math.cos(a), math.sin(a)) * r * v;
    }

    Path ring(double Function(int i) v) => Path()..addPolygon([for (var i = 0; i < n; i++) at(i, v(i))], true);
    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = colors.border;
    for (final v in const [0.25, 0.5, 0.75, 1.0]) {
      canvas.drawPath(ring((_) => v), grid);
    }
    for (var i = 0; i < n; i++) {
      canvas.drawLine(center, at(i, 1), grid);
    }
    final shape = ring((i) => values[i].clamp(0.03, 1).toDouble());
    canvas
      ..drawPath(shape, Paint()..color = colors.primary.withValues(alpha: 0.28))
      ..drawPath(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeJoin = StrokeJoin.round
          ..color = colors.primary,
      );
    for (var i = 0; i < n; i++) {
      canvas.drawCircle(at(i, values[i].clamp(0.03, 1).toDouble()), 3.2, Paint()..color = colors.primary);
      final p = at(i, 1), t = texts[i];
      final dx = p.dx - center.dx;
      final x = dx.abs() < 6 ? p.dx - t.width / 2 : (dx > 0 ? p.dx + 6 : p.dx - 6 - t.width);
      final y = p.dy < center.dy - r * 0.9 ? p.dy - t.height - 4 : (p.dy > center.dy + r * 0.8 ? p.dy + 2 : p.dy - t.height / 2);
      t.paint(canvas, Offset(x.clamp(0, math.max(0, size.width - t.width)), y));
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) => old.values != values || old.labels != labels || old.colors != colors || old.scaler != scaler;
}
