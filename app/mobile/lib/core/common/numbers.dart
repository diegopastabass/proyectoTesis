/// Redondeos y formatos numéricos compartidos (compatibles con la versión web). Los
/// separadores dependen del idioma: "12.500,5" en español y "12,500.5" en inglés.
library;

import '../../l10n/l10n.dart';

/// `Math.round` de JavaScript: las mitades suben hacia +∞ (también en negativos).
int jsRound(num n) => (n + 0.5).floor();

double round1(num n) => jsRound(n * 10) / 10;

double round2(num n) => jsRound(n * 100) / 100;

/// Texto plano sin ".0" sobrante: 100.0 → "100", 52.5 → "52.5".
String plain(num n) => n == n.truncate() ? n.truncate().toString() : n.toString();

/// Igual que [plain] pero con el decimal del idioma, para mostrar y editar ("52,5"). Los
/// restos de la aritmética no se ven: 82.28999999999999 es "82,29".
String plainNumber(num? n) => n == null ? '' : plain(jsRound(n * 1000) / 1000).replaceAll('.', l10n.format.decimal);

/// Convierte texto a número: acepta coma o punto decimal en los dos idiomas. Devuelve
/// null si no es válido.
double? parseNum(String s) {
  final t = s.trim().replaceFirst(',', '.');
  if (t.isEmpty) return null;
  final n = double.tryParse(t);
  return n != null && n.isFinite ? n : null;
}

double numOr(String s, double fallback) => parseNum(s) ?? fallback;

/// Número con los separadores del idioma (en español, los miles desde 5 dígitos, como ICU).
String formatNumber(num n, {int maxFractionDigits = 1}) {
  final f = l10n.format;
  final negative = n < 0;
  var factor = 1;
  for (var i = 0; i < maxFractionDigits; i++) {
    factor *= 10;
  }
  final scaled = jsRound(n.abs() * factor);
  final intPart = scaled ~/ factor;
  var frac = (scaled % factor).toString().padLeft(maxFractionDigits, '0');
  while (frac.endsWith('0')) {
    frac = frac.substring(0, frac.length - 1);
  }
  var digits = intPart.toString();
  if (digits.length >= f.groupFrom) {
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(f.thousands);
      out.write(digits[i]);
    }
    digits = out.toString();
  }
  final sign = negative && (intPart > 0 || frac.isNotEmpty) ? '-' : '';
  return frac.isEmpty || maxFractionDigits == 0 ? '$sign$digits' : '$sign$digits${f.decimal}$frac';
}

/// Número compacto para ejes: 12.500 → "12,5 mil", o "12.5k" en inglés.
String compactNumber(num n) {
  final a = n.abs();
  if (a >= 1000000) return l10n.format.millionsShort(formatNumber(n / 1000000, maxFractionDigits: 1));
  // Bajo 10 mil se usan dos decimales para no repetir marcas del eje (1,1 / 1,15 / 1,2 mil).
  if (a >= 1000) return l10n.format.thousandsShort(formatNumber(n / 1000, maxFractionDigits: a < 10000 ? 2 : 1));
  return formatNumber(n, maxFractionDigits: 1);
}

/// Duración en minutos: "52 min", "1 h 5 min".
String formatDuration(int min) {
  if (min < 60) return '$min min';
  final h = min ~/ 60;
  final m = min % 60;
  return m > 0 ? '$h h $m min' : '$h h';
}

/// Con decimales fijos, en el idioma de la app: "1,30".
String formatFixed(num v, int decimals) => v.toStringAsFixed(decimals).replaceAll('.', l10n.format.decimal);
