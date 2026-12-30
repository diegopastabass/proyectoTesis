// RNF-18: el texto se lee con un contraste de al menos 4,5:1 (WCAG AA) en los dos temas.
import 'package:asistente_deportivo/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

void main() {
  for (final (name, c) in [('oscuro', AppColors.dark), ('claro', AppColors.light)]) {
    test('tema $name: texto sobre el fondo, las tarjetas y los campos', () {
      final backgrounds = {
        'fondo': c.canvas,
        'tarjeta': c.card,
        'campo': Color.alphaBlend(c.surface2.withValues(alpha: 0.7), c.card),
      };
      final texts = {
        'fg': c.fg, 'fgStrong': c.fgStrong, 'muted': c.muted, 'faint': c.faint, 'primary': c.primary,
        'success': c.success, 'warning': c.warning, 'danger': c.danger,
        'kcal': c.kcal, 'protein': c.protein, 'carbs': c.carbs, 'fat': c.fat, 'fiber': c.fiber,
      };
      for (final b in backgrounds.entries) {
        for (final t in texts.entries) {
          expect(_contrast(t.value, b.value), greaterThanOrEqualTo(4.5), reason: '${t.key} sobre ${b.key}');
        }
      }
      expect(_contrast(c.onPrimary, c.primary), greaterThanOrEqualTo(4.5), reason: 'texto de los botones');
    });
  }
}
