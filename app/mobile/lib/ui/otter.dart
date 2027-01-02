/// La nutria del logo, dibujada con vectores: una pose por parte del cuerpo y algunas para
/// el resto de los logros (R20.11). Cada dibujo vive en un cuadro de 200 × 200.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/awards/ranks.dart';

enum OtterPose { bench, pullUp, press, curl, squat, hipThrust, float, deadlift, run, cheer, eat, sleep }

/// Pose de cada parte del cuerpo ([muscleGroups]) y del rango general.
OtterPose poseOfPart(String key) => switch (key) {
      'pecho' => OtterPose.bench,
      'espalda' => OtterPose.pullUp,
      'hombros' => OtterPose.press,
      'brazos' => OtterPose.curl,
      'piernas' => OtterPose.squat,
      'gluteos' => OtterPose.hipThrust,
      'core' => OtterPose.float,
      _ => OtterPose.cheer,
    };

abstract final class _C {
  static const ink = Color(0xFF262626);
  static const body = Color(0xFF629A68);
  static const water = Color(0xFF4E8356);
  static const light = Color(0xFFB4DC9C);
  static const band = Color(0xFF93C67E);
  static const steel = Color(0xFFC9CDD1);
  static const steelDark = Color(0xFF8D949A);
  static const wood = Color(0xFF8A6B4F);
  static const night = Color(0xFF33403A);
  static const shell = Color(0xFFE7B99A);

  /// El tono claro de los rayos del fondo.
  static const ray = Color(0xFF4A6355);

  /// Piedra, distinta del acero: en 3D el acero es metal y la piedra, esmalte.
  static const stone = Color(0xFFB9AB93);
  static const stoneDark = Color(0xFF877B69);
  static const kelp = Color(0xFFB2923C);
  static const snow = Color(0xFFDDE9E1);
  static const gold = Color(0xFFE8BC4C);
}

/// Los trazos de SVG que usa el dibujo: M L H V C S Q Z y sus variantes relativas.
Path _svg(String d) {
  final path = Path();
  final tokens = RegExp(r'[A-Za-z]|-?(?:\d*\.\d+|\d+)').allMatches(d).map((m) => m[0]!).toList();
  var i = 0;
  var x = 0.0, y = 0.0, cx = 0.0, cy = 0.0;
  var command = '';
  double n() => double.parse(tokens[i++]);
  while (i < tokens.length) {
    if (RegExp(r'[A-Za-z]').hasMatch(tokens[i])) command = tokens[i++];
    final rel = command == command.toLowerCase();
    final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
    switch (command.toUpperCase()) {
      case 'M':
        x = ox + n();
        y = oy + n();
        path.moveTo(x, y);
        command = rel ? 'l' : 'L';
      case 'L':
        x = ox + n();
        y = oy + n();
        path.lineTo(x, y);
      case 'H':
        x = ox + n();
        path.lineTo(x, y);
      case 'V':
        y = oy + n();
        path.lineTo(x, y);
      case 'C':
        final x1 = ox + n(), y1 = oy + n();
        cx = ox + n();
        cy = oy + n();
        x = ox + n();
        y = oy + n();
        path.cubicTo(x1, y1, cx, cy, x, y);
      case 'S':
        final x1 = 2 * x - cx, y1 = 2 * y - cy;
        cx = ox + n();
        cy = oy + n();
        x = ox + n();
        y = oy + n();
        path.cubicTo(x1, y1, cx, cy, x, y);
      case 'Q':
        cx = ox + n();
        cy = oy + n();
        x = ox + n();
        y = oy + n();
        path.quadraticBezierTo(cx, cy, x, y);
      case 'T':
        cx = 2 * x - cx;
        cy = 2 * y - cy;
        x = ox + n();
        y = oy + n();
        path.quadraticBezierTo(cx, cy, x, y);
      case 'Z':
        path.close();
    }
  }
  return path;
}

/// Lápiz con las piezas del personaje.
class _Pen {
  _Pen(this.canvas);

  final Canvas canvas;

  static Paint _stroke(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true
    ..color = color;

  static Paint _fill(Color color) => Paint()
    ..isAntiAlias = true
    ..color = color;

  void path(String d, {Color? fill, Color? line = _C.ink, double w = 3}) => shape(_svg(d), fill: fill, line: line, w: w);

  void shape(Path p, {Color? fill, Color? line = _C.ink, double w = 3}) {
    if (fill != null) canvas.drawPath(p, _fill(fill));
    if (line != null && w > 0) canvas.drawPath(p, _stroke(line, w));
  }

  void circle(double x, double y, double r, Color fill, {double w = 3}) => shape(Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r)), fill: fill, w: w);

  void oval(double x, double y, double rx, double ry, Color fill, {double w = 3}) =>
      shape(Path()..addOval(Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2)), fill: fill, w: w);

  void box(double x, double y, double width, double height, double r, Color fill, {double w = 3}) =>
      shape(Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, width, height), Radius.circular(r))), fill: fill, w: w);

  void at(double x, double y, {double degrees = 0, double scale = 1, required VoidCallback draw}) {
    canvas
      ..save()
      ..translate(x, y)
      ..rotate(degrees * math.pi / 180)
      ..scale(scale);
    draw();
    canvas.restore();
  }

  /// Brazo o pierna. En una nutria van cortos y gruesos: si se alargan, parece un mono.
  void limb(List<(double, double)> pts, double w, {Color color = _C.body}) {
    final p = Path()..moveTo(pts.first.$1, pts.first.$2);
    for (final (x, y) in pts.skip(1)) {
      p.lineTo(x, y);
    }
    shape(p, line: _C.ink, w: w + 6);
    shape(p, line: color, w: w);
  }

  void paw(double x, double y, {double r = 8, double degrees = 0, Color color = _C.body}) => at(x, y, degrees: degrees, draw: () {
        circle(0, 0, r, color);
        path('M-2.6,${-r + 1.5} v4 M2.6,${-r + 1.5} v4', w: 1.8);
      });

  /// Pie palmeado, apoyado en el piso.
  void foot(double x, double y, double rx, {double degrees = 0, Color color = _C.body}) => at(x, y, degrees: degrees, draw: () {
        oval(0, 0, rx, 6, color);
        path('M${-rx * .34},1.2 v3.4 M${rx * .34},1.2 v3.4', w: 1.8);
      });

  /// Pata trasera de nutria marina: larga, plana y palmeada. El talón va en (x, y) y los
  /// dedos apuntan hacia arriba.
  void flipper(double x, double y, {double degrees = 0, double scale = 1, Color color = _C.body}) => at(x, y, degrees: degrees, scale: scale, draw: () {
        path('M-6,2 C-8,-6 -12,-14 -11,-20 C-9,-25 -5,-24 -4,-21 C-2,-27 2,-27 4,-21 C5,-24 9,-25 11,-20 C12,-14 8,-6 6,2 C3,5 -3,5 -6,2 Z', fill: color);
        path('M-4,-18 L-2.4,-9 M4,-18 L2.4,-9', w: 1.8);
      });

  /// Cola gruesa en la base que se afina; nace en (x, y) y apunta a la derecha.
  void tail(double x, double y, {double degrees = 0, double scale = 1, Color color = _C.body}) => at(x, y, degrees: degrees, scale: scale, draw: () {
        path('M0,-10 C16,-11 32,-9 46,-2 C53,2 52,9 45,10 C30,11 14,12 0,12 Z', fill: color);
      });

  void head(double x, double y, {double degrees = 0, double scale = 1, bool asleep = false}) => at(x, y, degrees: degrees, scale: scale, draw: () {
        circle(-23, -3, 6, _C.light);
        circle(23, -3, 6, _C.light);
        path('M-25,-4 C-26,14 -14,24 0,24 C14,24 26,14 25,-4 C25,-22 -25,-22 -25,-4 Z', fill: _C.light);
        path('M-13,6 C-15,19 -2,20 0,11 C2,20 15,19 13,6', w: 2.3);
        path('M-5.5,3.4 Q0,0.6 5.5,3.4 Q4.4,9.6 0,10.6 Q-4.4,9.6 -5.5,3.4 Z', fill: _C.ink, w: 1);
        if (asleep) {
          path('M-12.5,-1 q3.5,4 7,0 M5.5,-1 q3.5,4 7,0', w: 2.4);
        } else {
          oval(-9, -1, 2.9, 3.6, _C.ink, w: 0);
          oval(9, -1, 2.9, 3.6, _C.ink, w: 0);
          circle(-8, -2.4, 1, Colors.white, w: 0);
          circle(10, -2.4, 1, Colors.white, w: 0);
        }
        circle(3, -37, 6.5, _C.body);
        path('M-23,-10 C-23,-38 23,-38 23,-10 Z', fill: _C.body);
        path('M-14,-14 C-13,-29 3,-33 12,-27 C9,-22 6,-18 5,-14 Z', fill: _C.band, line: null);
        box(-26, -16, 52, 10, 5, _C.band);
      });

  /// Tronco de nutria: una columna larga, con el cuello casi tan ancho como la cabeza y la
  /// cadera más ancha que el pecho. `y` es la base del cuello y `h`, el largo.
  void torso(double x, double y, {double h = 58, double scale = 1, double degrees = 0}) => at(x, y, degrees: degrees, scale: scale, draw: () {
        path('M-19,-16 C-20,${h * .2} -30,${h * .5} -28,${h * .78} C-27,${h + 5} 27,${h + 5} 28,${h * .78} C30,${h * .5} 20,${h * .2} 19,-16 Z', fill: _C.body);
        oval(0, h * .5, 14, h * .36, _C.light, w: 0);
      });

  /// Disco de pesas en perspectiva: la cara mira hacia el eje x local y el grosor se aleja
  /// hacia atrás.
  void disc(double x, double y, double r, {double degrees = 0, double squash = 0.56, double thick = 5}) => at(x, y, degrees: degrees, draw: () {
        final face = Rect.fromCenter(center: Offset.zero, width: r * squash * 2, height: r * 2);
        shape(
          Path()
            ..arcTo(face, -math.pi / 2, math.pi, true)
            ..arcTo(face.shift(Offset(-thick, 0)), math.pi / 2, math.pi, false)
            ..close(),
          fill: _C.night,
        );
        oval(0, 0, r * squash, r, _C.steelDark, w: 2);
        oval(0, 0, r * squash * 0.62, r * 0.62, _C.steel, w: 1.6);
      });

  /// Barra vista de frente, con los discos de canto; `h` es el alto del grande. Con `pair`
  /// lleva otro más chico por dentro.
  void bar(double x1, double x2, double y, double h, {bool pair = true}) {
    path('M$x1,$y H$x2', w: 9);
    path('M$x1,$y H$x2', line: _C.steel, w: 4.6);
    box(x1 + 5.5, y - h / 2, 9, h, 3, _C.steelDark);
    box(x2 - 14.5, y - h / 2, 9, h, 3, _C.steelDark);
    if (!pair) return;
    box(x1 + 14.5, y - h * .36, 7, h * .72, 3, _C.steelDark);
    box(x2 - 21.5, y - h * .36, 7, h * .72, 3, _C.steelDark);
  }

  /// Mancuerna centrada en el mango, que es donde va la mano.
  void dumbbell(double x, double y, {double degrees = 0, double scale = 1}) => at(x, y, degrees: degrees, scale: scale, draw: () {
        path('M-16,0 H16', w: 8.6);
        path('M-16,0 H16', line: _C.steel, w: 4.6);
        box(-24, -11, 10, 22, 3, _C.steelDark);
        box(14, -11, 10, 22, 3, _C.steelDark);
      });

  /// Piso: una tarima con el fondo liso debajo.
  void platform(double y) {
    path('M0,$y H200 V210 H0 Z', fill: _C.night, line: null);
    path('M0,$y H200 V${y + 12} H0 Z', fill: _C.water, w: 2.5);
  }

  /// Agua en primer plano; `y` es la altura de la superficie.
  void waves(double y) => at(0, y, draw: () {
        path('M-4,0 C22,-8 46,6 68,0 S106,-8 124,0 S172,8 204,-2 V90 H-4 Z', fill: _C.water);
        path('M44,20 q10,-6 20,0 t20,0 M108,30 q10,-6 20,0 t20,0 M68,42 q8,-5 16,0 t16,0', line: _C.band);
      });
}

/// El dibujo en dos capas: la escena, que se recorta en el disco de la medalla, y la cabeza,
/// que puede asomarse sobre el borde.
({VoidCallback scene, VoidCallback head}) _pose(_Pen p, OtterPose pose) => switch (pose) {
      OtterPose.bench => (
          // La barra va en diagonal, hacia quien mira: el disco y el brazo lejanos quedan detrás
          // del cuerpo y el disco cercano, por delante de las manos.
          scene: () {
            p
              ..path('M62,132 H146 V153 H62 Z', fill: _C.night, line: null)
              ..platform(152)
              ..box(46, 128, 92, 10, 4, _C.wood)
              ..path('M62,138 V152 M122,138 V152', w: 7)
              ..limb([(130, 118), (149, 113), (148, 142)], 18)
              ..foot(146, 147, 12)
              ..disc(84, 58, 16, degrees: 22.2, thick: 5.5)
              ..path('M83,57.6 L155,87', w: 8.6)
              ..path('M83,57.6 L155,87', line: _C.steel, w: 4.6)
              ..limb([(92, 104), (100, 67)], 15, color: _C.water)
              ..paw(100.4, 64.7, r: 8.6, degrees: 22.2, color: _C.water)
              ..path('M58,98 C76,84 118,82 138,98 C150,109 144,128 130,128 L58,128 Z', fill: _C.body)
              ..path('M116,88 C130,90 139,100 141,110 C138,115 131,112 126,107 C121,101 118,96 116,88 Z', fill: _C.light, line: null)
              ..limb([(112, 109), (121, 76)], 17)
              ..paw(121.4, 73.3, r: 9.8, degrees: 22.2)
              ..disc(155, 87, 23, degrees: 22.2, thick: 8)
              ..path('M155,87 L162,89.9', w: 9.6)
              ..path('M155,87 L162,89.9', line: _C.steel, w: 5.6);
          },
          head: () => p.head(55, 103, degrees: -12, scale: 1.02),
        ),
      OtterPose.pullUp => (
          // Arriba del recorrido: el mentón pasa la rama, que queda delante del cuello.
          scene: () {
            p
              ..waves(174)
              ..tail(108, 134, degrees: 24, scale: .8)
              ..foot(89, 149, 9.5, degrees: 76)
              ..foot(111, 149, 9.5, degrees: 104)
              ..limb([(86, 108), (71, 117), (70, 96)], 14)
              ..limb([(114, 108), (129, 117), (130, 96)], 14)
              ..torso(100, 100, h: 46, scale: .94)
              ..path('M-4,-4 H32 C28,36 30,62 38,76 C44,83 50,84 58,84 H164 C171,84 171,97 164,97 H58 C48,97 40,104 37,118 C33,140 32,176 40,210 H-4 Z', fill: _C.wood)
              ..path('M148,84 C144,70 152,62 163,62 C167,72 161,82 148,84 Z', fill: _C.band)
              ..paw(70, 90, r: 8.8)
              ..paw(130, 90, r: 8.8);
          },
          head: () => p.head(100, 61, scale: .84),
        ),
      OtterPose.press => (
          // Bloqueo arriba: los hombros suben hasta las orejas y acompañan la barra.
          scene: () {
            p
              ..platform(150)
              ..tail(114, 140, degrees: -24, scale: .8)
              ..foot(87, 153, 12)
              ..foot(113, 153, 12)
              ..bar(47.5, 152.5, 52, 25, pair: false)
              ..limb([(84, 110), (74, 57)], 17)
              ..limb([(116, 110), (126, 57)], 17)
              ..path('M78,92 C72,112 70,128 74,142 C78,153 122,153 126,142 C130,128 128,112 122,92 Z', fill: _C.body)
              ..oval(100, 126, 15, 18, _C.light, w: 0)
              ..paw(74, 52, r: 8.6)
              ..paw(126, 52, r: 8.6);
          },
          head: () => p.head(100, 93, scale: .74),
        ),
      OtterPose.curl => (
          // Curl alternado: un brazo termina de subir y el otro va a medio camino.
          scene: () {
            p
              ..platform(150)
              ..tail(112, 140, degrees: -6, scale: .8)
              ..foot(86, 153, 12.5)
              ..foot(114, 153, 12.5)
              ..limb([(86, 104), (68, 122), (60, 104)], 15)
              ..limb([(114, 104), (131, 120), (136, 121)], 15)
              ..torso(100, 84, h: 64)
              ..dumbbell(58, 99, scale: 1.05)
              ..paw(58, 98, r: 9.2)
              ..dumbbell(138, 121, scale: 1.12)
              ..paw(138, 120, r: 9.8);
          },
          head: () => p.head(100, 61, scale: .84),
        ),
      OtterPose.squat => (
          scene: () {
            p
              ..platform(148)
              ..tail(118, 136, degrees: -10, scale: .9)
              ..bar(33, 167, 94, 44)
              ..limb([(84, 108), (71, 112), (71, 98)], 13)
              ..limb([(116, 108), (129, 112), (129, 98)], 13)
              ..torso(100, 86, h: 58)
              ..limb([(84, 132), (65, 126), (64, 144)], 18)
              ..limb([(116, 132), (135, 126), (136, 144)], 18)
              ..foot(61, 149, 13.5)
              ..foot(139, 149, 13.5)
              ..paw(71, 94, r: 8.6)
              ..paw(129, 94, r: 8.6);
          },
          head: () => p.head(100, 65, scale: .88),
        ),
      OtterPose.hipThrust => (
          // La espalda en una roca de la orilla y una piedra grande en vez del disco.
          scene: () {
            p
              ..path('M60,108 H150 V151 H60 Z', fill: _C.night, line: null)
              ..platform(150)
              ..limb([(104, 108), (123, 109), (121, 140)], 15, color: _C.water)
              ..foot(123, 145, 11, color: _C.water)
              ..path('M10,151 C14,130 26,118 44,114 C60,110 74,114 79,123 C84,133 85,141 85,151 Z', fill: _C.stone)
              ..path('M34,136 C42,132 52,134 56,141', w: 2)
              ..limb([(90, 100), (99, 70)], 14, color: _C.water)
              ..path('M96,94 C90,78 96,58 116,55 C136,53 146,66 144,82 C143,90 140,95 132,98 Z', fill: _C.stoneDark)
              ..path('M114,65 C122,62 130,65 133,72', line: _C.stone, w: 3.6)
              ..paw(100, 67, r: 8.4, degrees: 40, color: _C.water)
              ..path('M44,92 C70,86 108,88 130,92 C146,98 144,120 126,122 C104,125 86,130 66,125 C52,121 44,110 44,92 Z', fill: _C.body)
              ..limb([(126, 108), (147, 111), (146, 140)], 19)
              ..foot(148, 145, 11.5)
              ..limb([(84, 112), (104, 92)], 16)
              ..paw(108, 89, r: 9.4, degrees: 45);
          },
          head: () => p.head(52, 90, degrees: -14, scale: .9),
        ),
      OtterPose.float => (
          // Hollow hold: hombros y piernas arriba, apoyada en la zona lumbar.
          scene: () {
            p
              ..limb([(116, 116), (136, 95)], 15, color: _C.water)
              ..flipper(138, 93, degrees: 42, scale: 1.05, color: _C.water)
              ..limb([(82, 92), (94, 74)], 13, color: _C.water)
              ..path('M56,86 C72,92 84,100 98,102 C112,103 122,100 130,104 C138,118 122,144 98,144 C74,144 56,126 52,106 Z', fill: _C.body)
              ..limb([(120, 121), (144, 106)], 18)
              ..flipper(146, 105, degrees: 58, scale: 1.12)
              ..path('M86,102 C80,88 88,72 106,71 C124,70 134,80 130,93 C128,101 122,105 112,106 C100,107 92,107 86,102 Z', fill: _C.stone)
              ..path('M106,79 C114,78 120,81 122,86', line: _C.snow, w: 3.6)
              ..paw(94, 73, r: 8, degrees: 20, color: _C.water)
              ..limb([(74, 113), (94, 103)], 15)
              ..paw(98, 101, r: 9.2, degrees: 60)
              ..waves(131);
          },
          head: () => p.head(57, 82, degrees: -12, scale: .88),
        ),
      OtterPose.deadlift => (
          // Mitad del recorrido, en diagonal: brazos rectos y la barra pegada a las piernas.
          scene: () {
            p
              ..platform(150)
              ..disc(57, 106.6, 15, degrees: 21.8, thick: 5)
              ..tail(134, 108, degrees: -40, scale: .8)
              ..limb([(104, 124), (92, 142)], 15, color: _C.water)
              ..foot(87, 146, 11.5, color: _C.water)
              ..limb([(126, 122), (112, 136), (112, 148)], 18)
              ..foot(107, 153, 13)
              ..path('M68,80 C86,68 112,76 132,92 C150,106 146,130 126,132 C106,134 88,124 78,110 C70,98 66,90 68,80 Z', fill: _C.body)
              ..path('M80,94 C88,92 96,96 101,104 C105,112 102,120 97,120 C88,116 80,106 80,94 Z', fill: _C.light, line: null)
              ..path('M57,106.6 L143,141', w: 8.6)
              ..path('M57,106.6 L143,141', line: _C.steel, w: 4.6)
              ..limb([(79, 92), (79, 112)], 14, color: _C.water)
              ..paw(79, 115.4, r: 8.4, degrees: 21.8, color: _C.water)
              ..limb([(114, 99), (110, 124)], 17)
              ..paw(109.6, 127.7, r: 9.6, degrees: 21.8)
              ..disc(143, 141, 22, degrees: 21.8, thick: 8)
              ..path('M143,141 L150,143.8', w: 9.6)
              ..path('M143,141 L150,143.8', line: _C.steel, w: 5.6);
          },
          head: () => p.head(82, 69, degrees: -6, scale: .9),
        ),
      OtterPose.run => (
          // Corre sobre la nieve: brazo lejano y pierna cercana adelante.
          scene: () {
            p
              ..path('M0,154 C40,148 70,156 110,152 S170,148 200,152 V210 H0 Z', fill: _C.snow)
              ..tail(96, 120, degrees: 204)
              ..limb([(98, 128), (80, 140), (59, 130)], 15, color: _C.water)
              ..foot(54, 125, 11.5, degrees: -66, color: _C.water)
              ..limb([(120, 94), (139, 104), (150, 88)], 13, color: _C.water)
              ..paw(151, 86, r: 8, degrees: 30, color: _C.water)
              ..torso(113, 82, h: 54, scale: .94, degrees: 15)
              ..limb([(108, 128), (132, 124), (138, 142)], 18)
              ..foot(145, 145, 12.5, degrees: -14)
              ..limb([(110, 99), (86, 103), (91, 120)], 15)
              ..paw(92, 122, r: 9, degrees: 170);
          },
          head: () => p.head(116.5, 63, degrees: 6, scale: .82),
        ),
      OtterPose.cheer => (
          scene: () {
            p
              ..platform(150)
              ..tail(114, 138, degrees: -24, scale: .84)
              ..foot(86, 153, 12.5)
              ..foot(114, 153, 12.5)
              ..limb([(84, 106), (59, 76)], 16)
              ..limb([(116, 106), (141, 76)], 16)
              ..torso(100, 84, h: 64)
              ..path('M87,84 L100,112 L113,84', w: 9)
              ..path('M87,84 L100,112 L113,84', line: _C.snow, w: 4.6)
              ..circle(100, 117, 10, _C.gold)
              ..paw(57, 73, r: 9.4, degrees: -30)
              ..paw(143, 73, r: 9.4, degrees: 30);
          },
          head: () => p.head(100, 61, scale: .84),
        ),
      OtterPose.eat => (
          // De espaldas en el agua y con las patas traseras hacia quien mira: golpea la almeja en
          // una piedra que usa de yunque.
          scene: () {
            p
              ..limb([(82, 102), (65, 118), (74, 117)], 15)
              ..limb([(118, 102), (135, 118), (126, 117)], 15)
              ..torso(100, 84, h: 76, scale: 1.1)
              ..oval(100, 126, 27, 13, _C.stoneDark)
              ..path('M85,133 C93,136.4 107,136.4 115,133', line: _C.stone, w: 3.6)
              ..path('M78,113 C78,91 122,91 122,113 C114,123 86,123 78,113 Z', fill: _C.shell)
              ..path('M90,114 L92,102 M100,115 V100 M110,114 L108,102', w: 2)
              ..paw(75, 114, r: 9.4, degrees: 60)
              ..paw(125, 114, r: 9.4, degrees: -60)
              ..waves(142)
              ..flipper(54, 151, degrees: -8, scale: 1.12)
              ..flipper(146, 151, degrees: 8, scale: 1.12);
          },
          head: () => p.head(100, 65, scale: .9),
        ),
      OtterPose.sleep => (
          // Duerme envuelta en algas, para que no se la lleve la corriente.
          scene: () {
            p
              ..flipper(56, 106, degrees: -56, color: _C.water)
              ..flipper(52, 117, degrees: -70)
              ..path('M140,90 C118,80 84,82 60,98 C48,108 50,130 66,138 H154 C158,122 154,102 140,90 Z', fill: _C.body)
              ..path('M124,90 C108,86 94,88 84,94 C94,104 112,104 124,90 Z', fill: _C.light, line: null)
              ..path('M52,136 C50,118 56,104 66,94 C72,91 76,89 80,88 C70,102 68,118 70,136 Z', fill: _C.kelp)
              ..path('M82,136 C78,116 84,98 94,84 C99,83 104,83 110,84 C98,100 96,118 100,136 Z', fill: _C.kelp)
              ..limb([(130, 116), (116, 105)], 13)
              ..paw(114, 103, r: 8.6, degrees: -60)
              ..waves(127)
              ..path('M36,140 C46,128 62,130 76,140 C62,150 46,150 36,140 Z', fill: _C.kelp)
              ..path('M80,146 C92,134 108,136 120,146 C108,156 92,156 80,146 Z', fill: _C.kelp)
              ..path('M104,52 h11 l-11,13 h11', line: _C.light, w: 3.6)
              ..path('M76,34 h15 l-15,17 h15', line: _C.light, w: 4);
          },
          head: () => p.head(138, 95, degrees: 14, scale: .94, asleep: true),
        ),
    };

/// De dónde nacen los rayos del fondo: un punto tapado por la nutria, para que no se vea
/// dónde se juntan. Los mismos valores van en `RAY_ORIGIN` de tool/medals/medal_mesh.py.
const _rayOrigin = {
  OtterPose.bench: Offset(100, 106),
  OtterPose.pullUp: Offset(100, 116),
  OtterPose.press: Offset(100, 124),
  OtterPose.curl: Offset(100, 106),
  OtterPose.squat: Offset(100, 112),
  OtterPose.hipThrust: Offset(100, 102),
  OtterPose.float: Offset(96, 108),
  OtterPose.deadlift: Offset(98, 96),
  OtterPose.run: Offset(104, 102),
  OtterPose.cheer: Offset(100, 110),
  OtterPose.eat: Offset(100, 102),
  OtterPose.sleep: Offset(104, 102),
};

/// La nutria sola, sin medalla: estados vacíos y descansos.
class Otter extends StatelessWidget {
  const Otter(this.pose, {super.key, this.size = 120});

  final OtterPose pose;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: RepaintBoundary(child: CustomPaint(size: Size.square(size), painter: _ScenePainter(pose))),
      );
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.pose);

  final OtterPose pose;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 200);
    final parts = _pose(_Pen(canvas), pose);
    canvas
      ..save()
      ..clipPath(Path()..addOval(const Rect.fromLTRB(8, 8, 192, 192)))
      ..drawColor(_C.night, BlendMode.srcOver);
    parts.scene();
    canvas.restore();
    parts.head();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.pose != pose;
}

/// Material del borde de cada rango.
const _metal = {
  Rank.none: (Color(0xFF7C7468), Color(0xFF5B5149)),
  Rank.bronze: (Color(0xFFC98F5D), Color(0xFF9A6236)),
  Rank.silver: (Color(0xFFCDD2D6), Color(0xFF8F979D)),
  Rank.gold: (Color(0xFFE8BC4C), Color(0xFFB07F16)),
  Rank.platinum: (Color(0xFFB9D3DA), Color(0xFF6E98A5)),
  Rank.diamond: (Color(0xFF8FDDEE), Color(0xFF3E9DB6)),
  Rank.elite: (Color(0xFFB4DC9C), Color(0xFF2F7F7A)),
};

/// Color de un rango fuera de la medalla: barras, puntos y el mapa del cuerpo. En claro va
/// más oscuro, porque la plata y el platino se pierden sobre la tarjeta.
Color rankTint(AppColors c, Rank r) => c != AppColors.light ? _metal[r]!.$1 : Color.lerp(_metal[r]!.$1, _metal[r]!.$2, 0.6)!;

/// Medalla: el dibujo en un disco y el borde del rango, con un punto por nivel para quien
/// no distingue los colores. `badge` reemplaza los puntos por un texto corto ("10K").
///
/// Con `locked` se ve sin color: todavía no se gana.
class MedalView extends StatelessWidget {
  const MedalView({super.key, required this.pose, required this.rank, this.badge, this.size = 84, this.locked = false});

  final OtterPose pose;
  final Rank rank;
  final String? badge;
  final double size;
  final bool locked;

  /// Escala de grises que conserva la luz de cada color.
  static const _grey = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 0.55, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final painted = CustomPaint(size: Size.square(size), painter: _MedalPainter(pose, rank, badge, DefaultTextStyle.of(context).style.fontFamily));
    return ExcludeSemantics(child: RepaintBoundary(child: locked ? ColorFiltered(colorFilter: _grey, child: painted) : painted));
  }
}

class _MedalPainter extends CustomPainter {
  const _MedalPainter(this.pose, this.rank, this.badge, this.font);

  final OtterPose pose;
  final Rank rank;
  final String? badge;
  final String? font;

  static Path _star(int n, double r1, double r2) {
    final p = Path();
    for (var i = 0; i < n * 2; i++) {
      final a = math.pi * i / n;
      final r = i.isEven ? r1 : r2;
      final at = Offset(100 + r * math.sin(a), 100 - r * math.cos(a));
      i == 0 ? p.moveTo(at.dx, at.dy) : p.lineTo(at.dx, at.dy);
    }
    return p..close();
  }

  static Offset _around(double degrees, double r) => Offset(100 + r * math.sin(degrees * math.pi / 180), 100 - r * math.cos(degrees * math.pi / 180));

  /// 26 rayos parejos que alternan el color del fondo, ya pintado, con uno más claro.
  void _rays(Canvas canvas) {
    final from = _rayOrigin[pose]!;
    const count = 26;
    Offset edge(double k) => from + Offset.fromDirection(2 * math.pi * k / count - math.pi / 2, 200);
    final light = Path();
    for (var k = 1; k < count; k += 2) {
      light.addPolygon([from, edge(k + 0.5), edge(k + 1.5)], true);
    }
    canvas.drawPath(light, _Pen._fill(_C.ray));
  }

  void _frame(Canvas canvas, _Pen pen) {
    final (main, dark) = _metal[rank]!;
    Paint ring() => _Pen._stroke(dark, 1.8);
    switch (rank) {
      case Rank.none || Rank.bronze:
        pen.circle(100, 100, 95, main);
      case Rank.silver:
        pen.circle(100, 100, 95, main);
        canvas.drawCircle(const Offset(100, 100), 90.5, ring());
      case Rank.gold:
        pen.shape(_star(30, 97.5, 92.5), fill: main);
      case Rank.platinum:
        pen.shape(_star(18, 98, 92), fill: main);
        canvas.drawCircle(const Offset(100, 100), 89.5, ring());
      case Rank.diamond:
        pen.shape(_star(6, 99, 95.6), fill: main);
        for (var k = 0; k < 12; k += 2) {
          final a = _around(30.0 * k, 94), b = _around(30.0 * k + 15, 94);
          canvas.drawPath(Path()..addPolygon([const Offset(100, 100), a, b], true), _Pen._fill(Colors.white.withValues(alpha: 0.55)));
        }
      case Rank.elite:
        final shape = _star(12, 100, 90);
        canvas.drawPath(
          shape,
          Paint()
            ..isAntiAlias = true
            ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFD8F0B8), Color(0xFF7FC08A), Color(0xFF2F7F7A)])
                .createShader(const Rect.fromLTWH(0, 0, 200, 200)),
        );
        canvas.drawPath(shape, _Pen._stroke(_C.ink, 3));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 200);
    final pen = _Pen(canvas);
    final parts = _pose(pen, pose);
    _frame(canvas, pen);
    canvas.drawCircle(const Offset(100, 100), 82, _Pen._fill(_C.night));
    canvas
      ..save()
      ..clipPath(Path()..addOval(Rect.fromCircle(center: const Offset(100, 100), radius: 79.5)));
    _rays(canvas);
    parts.scene();
    canvas.restore();
    canvas.drawCircle(const Offset(100, 100), 81, _Pen._stroke(_C.ink, 3));
    if (badge == null) {
      final n = rank.index;
      for (var k = 0; k < n; k++) {
        canvas.drawCircle(_around(180 + (k - (n - 1) / 2) * 8.4, 88.6), 2.9, _Pen._fill(_C.ink));
      }
    }
    parts.head();
    if (badge case final text?) {
      final (main, _) = _metal[rank]!;
      final label = TextPainter(
        text: TextSpan(text: text, style: TextStyle(fontFamily: font, fontSize: 25, fontWeight: FontWeight.w800, letterSpacing: -0.5, height: 1, color: _C.ink)),
        textDirection: TextDirection.ltr,
      )..layout();
      final width = math.max(48.0, label.width + 22);
      pen.box(100 - width / 2, 160, width, 34, 12, main);
      label.paint(canvas, Offset(100 - label.width / 2, 177 - label.height / 2));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MedalPainter old) => old.pose != pose || old.rank != rank || old.badge != badge || old.font != font;
}
