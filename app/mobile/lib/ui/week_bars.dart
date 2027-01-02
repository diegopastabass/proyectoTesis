import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Una barra por semana (o por día, o por mes), de la más antigua a la actual, que se
/// destaca. Las líneas de referencia son opcionales. El texto equivalente va en `label`.
/// Con `onSelect`, tocar una barra la elige; con VoiceOver se recorren deslizando arriba y abajo.
/// `tracks` dibuja detrás de cada barra lo que se había planificado, más claro.
class WeekBars extends StatelessWidget {
  const WeekBars({super.key, required this.values, required this.label, this.references = const [], this.names = const [], this.height = 120, this.color, this.highlightLast = true, this.selected, this.onSelect, this.tracks = const [], this.flag});

  final List<double> values;

  /// Para VoiceOver.
  final String label;
  final List<double> references;

  /// Rótulos bajo las barras; vacío o del mismo largo que `values` ('' = sin rótulo).
  final List<String> names;
  final double height;
  final Color? color;
  final bool highlightLast;

  /// Barra elegida; null = la última.
  final int? selected;
  final ValueChanged<int>? onSelect;

  /// Lo planificado, del mismo largo que `values`.
  final List<double> tracks;

  /// Barra que lleva una bandera: la semana de la meta.
  final int? flag;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final select = onSelect;
    final chart = _chart(context, c);
    if (select == null) return chart;
    final at = selected ?? values.length - 1;
    return Semantics(
      container: true,
      onIncrease: at < values.length - 1 ? () => select(at + 1) : null,
      onDecrease: at > 0 ? () => select(at - 1) : null,
      child: LayoutBuilder(
        builder: (context, box) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          // VoiceOver pasa de una barra a otra deslizando hacia arriba o abajo.
          excludeFromSemantics: true,
          onTapDown: (d) => select((d.localPosition.dx / box.maxWidth * values.length).floor().clamp(0, values.length - 1)),
          child: chart,
        ),
      ),
    );
  }

  Widget _chart(BuildContext context, AppColors c) {
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: SizedBox(
        height: height + (names.isEmpty ? 0 : MediaQuery.textScalerOf(context).scale(16)),
        width: double.infinity,
        child: CustomPaint(painter: _BarsPainter(values, references, names, c, color ?? c.primary, highlightLast, selected, height, MediaQuery.textScalerOf(context), DefaultTextStyle.of(context).style, tracks, flag)),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.values, this.references, this.names, this.colors, this.color, this.highlightLast, this.selected, this.height, this.scaler, this.base, this.tracks, this.flag);

  final List<double> values;
  final List<double> references;
  final List<String> names;
  final AppColors colors;
  final Color color;
  final bool highlightLast;
  final int? selected;
  final double height;
  final TextScaler scaler;
  final TextStyle base;
  final List<double> tracks;
  final int? flag;

  TextPainter _text(String s, Color color) => TextPainter(
        text: TextSpan(text: s, style: base.copyWith(fontSize: 11, color: color)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final top = math.max([...values, ...references, ...tracks, 1.0].reduce(math.max) * 1.08, 0.01);
    final marks = [for (final r in references) _text(r == r.roundToDouble() ? '${r.toInt()}' : '$r', colors.faint)];
    final right = marks.isEmpty ? 0.0 : marks.map((m) => m.width).reduce(math.max) + 6;
    final width = size.width - right;
    final step = width / values.length;
    final bar = math.min(step * 0.7, 26.0);
    double y(double v) => height - height * v / top;

    final line = Paint()
      ..color = colors.border
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, height), Offset(width, height), line);
    for (final (i, r) in references.indexed) {
      for (var x = 0.0; x < width; x += 7) {
        canvas.drawLine(Offset(x, y(r)), Offset(math.min(x + 4, width), y(r)), line);
      }
      marks[i].paint(canvas, Offset(width + 6, y(r) - marks[i].height / 2));
    }
    RRect shape(double x, double v) => RRect.fromRectAndCorners(Rect.fromLTRB(x, y(v), x + bar, height), topLeft: Radius.circular(math.min(5, bar / 2)), topRight: Radius.circular(math.min(5, bar / 2)));
    for (final (i, v) in values.indexed) {
      final x = step * i + (step - bar) / 2;
      final current = highlightLast && i == (selected ?? values.length - 1);
      if (i < tracks.length && tracks[i] > 0) {
        final track = shape(x, tracks[i]);
        canvas
          ..drawRRect(track, Paint()..color = color.withValues(alpha: current ? 0.4 : 0.2))
          ..drawRRect(
            track.deflate(0.5),
            Paint()
              ..style = PaintingStyle.stroke
              ..color = color.withValues(alpha: current ? 1 : 0.55),
          );
      }
      if (v > 0) canvas.drawRRect(shape(x, v), Paint()..color = current || !highlightLast || tracks.isNotEmpty ? color : color.withValues(alpha: 0.5));
      if (i == flag) {
        final mark = TextPainter(
          text: TextSpan(text: String.fromCharCode(Icons.flag_rounded.codePoint), style: TextStyle(fontSize: 16, fontFamily: Icons.flag_rounded.fontFamily, color: colors.fgStrong)),
          textDirection: TextDirection.ltr,
        )..layout();
        final over = math.min(y(v), i < tracks.length ? y(tracks[i]) : height);
        mark.paint(canvas, Offset((x + bar / 2 - mark.width / 2).clamp(0, math.max(0, width - mark.width)), math.max(0, over - mark.height - 2)));
      }
      if (i < names.length && names[i].isNotEmpty) {
        final t = _text(names[i], current ? colors.fg : colors.faint);
        t.paint(canvas, Offset((x + bar / 2 - t.width / 2).clamp(0, math.max(0, width - t.width)), height + 3));
      }
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.values != values || old.colors != colors || old.names != names || old.scaler != scaler || old.selected != selected || old.tracks != tracks || old.flag != flag;
}
