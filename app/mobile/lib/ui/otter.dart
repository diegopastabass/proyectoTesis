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

  void limb(List<(double, double)> pts, [double w = 13]) {
    final p = Path()..moveTo(pts.first.$1, pts.first.$2);
    for (final (x, y) in pts.skip(1)) {
      p.lineTo(x, y);
    }
    shape(p, line: _C.ink, w: w + 6);
    shape(p, line: _C.body, w: w);
  }

  void paw(double x, double y, {double r = 8, double degrees = 0}) => at(x, y, degrees: degrees, draw: () {
        circle(0, 0, r, _C.body);
        path('M-2.6,${-r + 1.5} v4 M2.6,${-r + 1.5} v4', w: 1.8);
      });

  void foot(double x, double y, [double rx = 12]) => oval(x, y, rx, 6, _C.body);

  void tail(String d) {
    path(d, w: 19);
    path(d, line: _C.body, w: 13);
  }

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

  void torso(double x, double y, {double h = 58, double scale = 1}) => at(x, y, scale: scale, draw: () {
        path('M-18,0 C-27,${h * .35} -29,${h * .8} -17,$h C-8,${h + 6} 8,${h + 6} 17,$h C29,${h * .8} 27,${h * .35} 18,0 Z', fill: _C.body);
        oval(0, h * .56, 14.5, h * .36, _C.light, w: 0);
      });

  void plate(double x, double y, [double r = 21]) {
    circle(x, y, r, _C.steelDark);
    circle(x, y, r * .62, _C.steel, w: 2);
    circle(x, y, 4, _C.ink, w: 0);
  }

  void bar(double x1, double x2, double y, {double h = 34, double w = 9}) {
    path('M$x1,$y H$x2', w: w);
    path('M$x1,$y H$x2', line: _C.steel, w: w - 5);
    if (h <= 0) return;
    for (final (s, x) in [(1, x1 + 10), (-1, x2 - 10)]) {
      box(x - 4.5, y - h / 2, 9, h, 3, _C.steelDark);
      box(x + s * 11 - 3.5, y - h * .36, 7, h * .72, 3, _C.steelDark);
    }
  }

  void dumbbell(double x, double y) {
    path('M${x - 14},$y H${x + 14}', w: 8);
    path('M${x - 14},$y H${x + 14}', line: _C.steel, w: 3.4);
    box(x - 21, y - 10, 9, 20, 3, _C.steelDark);
    box(x + 12, y - 10, 9, 20, 3, _C.steelDark);
  }

  void floor(double y) {
    canvas.drawRect(Rect.fromLTRB(10, y, 190, 200), _fill(_C.water.withValues(alpha: 0.55)));
    path('M10,$y H190', w: 2.5);
  }

  void waves() {
    path('M10,122 C30,114 48,128 68,122 S106,114 124,122 S162,130 190,120 V200 H10 Z', fill: _C.water, line: null);
    path('M20,124 C34,116 50,128 68,122 S106,114 124,122 S158,130 180,122');
    path('M46,142 q10,-6 20,0 t20,0 M106,152 q10,-6 20,0 t20,0 M70,164 q8,-5 16,0 t16,0', line: _C.band);
  }

  /// De pie, con las piernas y la cola: la base de varias poses.
  void standing(double top, double h) {
    floor(160);
    tail('M112,146 C128,154 138,154 146,146');
    limb([(89, 136), (86, 158)], 14);
    limb([(111, 136), (114, 158)], 14);
    torso(100, top, h: h);
  }
}

/// El dibujo en dos capas: la escena, que se recorta en el disco de la medalla, y la cabeza,
/// que puede asomarse sobre el borde.
({VoidCallback scene, VoidCallback head}) _pose(_Pen p, OtterPose pose) => switch (pose) {
      OtterPose.bench => (
          scene: () {
            p
              ..floor(150)
              ..box(40, 120, 98, 10, 4, _C.wood)
              ..path('M54,130 V150 M124,130 V150', w: 7)
              ..limb([(126, 112), (146, 98), (150, 144)])
              ..foot(155, 147)
              ..path('M62,98 C80,88 114,88 132,102 C140,112 134,122 122,122 L62,122 Z', fill: _C.body)
              ..path('M96,97 C104,92 112,93 121,99 C114,103 104,103 96,97 Z', fill: _C.light, line: null)
              ..limb([(76, 106), (78, 64)])
              ..limb([(92, 106), (94, 64)])
              ..plate(86, 52, 25)
              ..paw(78, 64)
              ..paw(94, 64);
          },
          head: () => p.head(46, 102, degrees: -14, scale: .84),
        ),
      OtterPose.pullUp => (
          scene: () {
            p
              ..tail('M108,138 C122,150 130,152 138,146')
              ..limb([(90, 128), (84, 152), (98, 164)], 12)
              ..limb([(110, 128), (116, 152), (102, 164)], 12)
              ..torso(100, 80, h: 56)
              ..bar(22, 178, 74, h: 0, w: 11)
              ..limb([(82, 88), (54, 104), (58, 76)])
              ..limb([(118, 88), (146, 104), (142, 76)])
              ..paw(58, 72)
              ..paw(142, 72);
          },
          head: () => p.head(100, 52),
        ),
      OtterPose.press => (
          scene: () {
            p
              ..standing(94, 54)
              ..bar(40, 160, 48, h: 32)
              ..limb([(82, 102), (58, 88), (70, 52)])
              ..limb([(118, 102), (142, 88), (130, 52)])
              ..paw(70, 48)
              ..paw(130, 48);
          },
          head: () => p.head(100, 86, scale: .92),
        ),
      OtterPose.curl => (
          scene: () {
            p
              ..standing(82, 62)
              ..limb([(82, 94), (57, 122), (52, 88)], 15)
              ..limb([(118, 94), (143, 122), (148, 88)], 15)
              ..dumbbell(50, 80)
              ..dumbbell(150, 80)
              ..paw(52, 84)
              ..paw(148, 84);
          },
          head: () => p.head(100, 62),
        ),
      OtterPose.squat => (
          scene: () {
            p
              ..floor(160)
              ..tail('M100,136 C118,150 128,150 134,144')
              ..bar(26, 174, 92, h: 36)
              ..limb([(88, 128), (56, 126), (60, 154)], 15)
              ..limb([(112, 128), (144, 126), (140, 154)], 15)
              ..foot(57, 157)
              ..foot(143, 157)
              ..torso(100, 86, h: 50, scale: 1.08)
              ..limb([(82, 98), (60, 112), (56, 92)], 12)
              ..limb([(118, 98), (140, 112), (144, 92)], 12)
              ..paw(56, 88)
              ..paw(144, 88);
          },
          head: () => p.head(100, 68, scale: .98),
        ),
      OtterPose.hipThrust => (
          scene: () {
            p
              ..floor(152)
              ..box(26, 110, 42, 42, 5, _C.wood)
              ..path('M26,122 H68', w: 2)
              ..path('M56,92 C78,84 106,80 122,86 C132,94 128,110 114,110 C92,108 76,112 58,110 Z', fill: _C.body)
              ..path('M70,90 C86,85 102,83 114,87 C104,94 84,96 70,90 Z', fill: _C.light, line: null)
              ..limb([(118, 98), (150, 98), (150, 146)], 15)
              ..foot(155, 150, 13)
              ..plate(116, 72, 22)
              ..limb([(76, 102), (98, 92), (108, 76)], 11)
              ..paw(110, 74);
          },
          head: () => p.head(46, 82, degrees: -10, scale: .88),
        ),
      OtterPose.float || OtterPose.sleep => (
          scene: () {
            final asleep = pose == OtterPose.sleep;
            p
              ..path('M10,112 C30,104 46,118 66,112 S104,104 122,112 S160,120 190,110 V200 H10 Z', fill: _C.water.withValues(alpha: 0.55), line: null)
              ..limb([(140, 98), (160, 80)])
              ..paw(163, 77, r: 9, degrees: 40)
              ..limb([(132, 104), (154, 98)])
              ..paw(158, 96, r: 9, degrees: 60)
              ..path('M58,92 C84,80 124,82 144,98 C140,122 84,128 62,116 Z', fill: _C.body)
              ..path('M72,94 C92,84 118,86 132,97 C116,106 88,106 72,94 Z', fill: _C.light, line: null);
            if (!asleep) {
              p
                ..oval(100, 84, 15, 10, _C.steelDark)
                ..path('M92,81 q6,-4 12,-2', line: _C.steel, w: 2.4);
            }
            p
              ..limb([(74, 102), (88, asleep ? 94 : 88)], 11)
              ..limb([(122, 106), (asleep ? 108 : 114, asleep ? 95 : 88)], 11)
              ..paw(asleep ? 91 : 88, asleep ? 93 : 86, r: 7.5, degrees: 20)
              ..paw(asleep ? 106 : 113, asleep ? 94 : 86, r: 7.5, degrees: -20)
              ..waves();
            if (asleep) {
              // Las zetas del sueño.
              p
                ..path('M84,52 h10 l-10,12 h10', line: _C.light, w: 3)
                ..path('M106,34 h13 l-13,15 h13', line: _C.light, w: 3.4);
            }
          },
          head: () => p.head(48, 84, degrees: -12, scale: .92, asleep: pose == OtterPose.sleep),
        ),
      OtterPose.deadlift => (
          scene: () {
            p
              ..standing(80, 62)
              ..bar(24, 176, 134, h: 44)
              ..limb([(82, 92), (68, 112), (70, 130)])
              ..limb([(118, 92), (132, 112), (130, 130)])
              ..paw(70, 134)
              ..paw(130, 134);
          },
          head: () => p.head(100, 60),
        ),
      OtterPose.run => (
          scene: () {
            p
              ..floor(158)
              ..path('M24,96 h22 M18,114 h20 M28,132 h16', line: _C.band)
              ..tail('M84,118 C68,126 56,122 50,112')
              ..limb([(92, 122), (74, 138), (54, 132)], 14)
              ..paw(52, 130, r: 9, degrees: -100)
              ..limb([(112, 72), (90, 84), (84, 104)], 12)
              ..at(104, 76, degrees: 12, draw: () => p.torso(0, 0, h: 52))
              ..limb([(102, 124), (128, 128), (126, 152)], 14)
              ..foot(131, 154)
              ..limb([(114, 86), (128, 104), (148, 94)], 12)
              ..paw(150, 92, degrees: 40);
          },
          head: () => p.head(116, 58, degrees: 6, scale: .96),
        ),
      OtterPose.cheer => (
          scene: () {
            p
              ..standing(86, 60)
              ..limb([(82, 98), (58, 84), (50, 52)], 14)
              ..limb([(118, 98), (142, 84), (150, 52)], 14)
              ..paw(49, 47, degrees: -14)
              ..paw(151, 47, degrees: 14)
              ..path('M30,74 l-8,-4 M28,90 h-9 M170,74 l8,-4 M172,90 h9', line: _C.band);
          },
          head: () => p.head(100, 66),
        ),
      OtterPose.eat => (
          scene: () {
            p
              ..standing(86, 60)
              ..limb([(82, 100), (64, 122), (88, 122)], 13)
              ..limb([(118, 100), (136, 122), (112, 122)], 13)
              // Una almeja, su plato favorito.
              ..path('M82,118 C82,102 118,102 118,118 C112,127 88,127 82,118 Z', fill: _C.shell)
              ..path('M91,117 L94,109 M100,118 V107 M109,117 L106,109', w: 2)
              ..paw(84, 121)
              ..paw(116, 121);
          },
          head: () => p.head(100, 64),
        ),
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
