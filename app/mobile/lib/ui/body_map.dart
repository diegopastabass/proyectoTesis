/// Figura del cuerpo con cada músculo por separado (R18.1): masculina, femenina o neutra,
/// de frente y de espalda.
///
/// Los dibujos vienen de `assets/data/body.json` (ver `tool/body_map.py`): Ryan Graves,
/// CC BY 4.0, en la versión simplificada de muscle_mapper. El crédito se muestra en
/// Ajustes › Créditos.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/theme.dart';
import '../core/awards/ranks.dart';
import '../core/body/energy.dart';
import '../core/strength/muscles.dart';
import '../core/training/recovery.dart';
import 'otter.dart';

enum BodySide { front, back }

/// Zona del dibujo → músculos del catálogo que la colorean (manda el que tenga más series).
const _zoneMuscles = {
  'anterior-deltoid': ['shoulders'],
  'lateral-deltoid': ['shoulders'],
  'posterior-deltoid': ['shoulders'],
  'upper-pectoralis': ['chest'],
  'mid-lower-pectoralis': ['chest'],
  'long-head-bicep': ['biceps'],
  'short-head-bicep': ['biceps'],
  'lateral-head-triceps': ['triceps'],
  'long-head-triceps': ['triceps'],
  'medial-head-triceps': ['triceps'],
  'wrist-extensors': ['forearms'],
  'wrist-flexors': ['forearms'],
  'upper-abdominals': ['abdominals'],
  'lower-abdominals': ['abdominals'],
  'obliques': ['abdominals'],
  'lats': ['lats'],
  'upper-trapezius': ['traps'],
  'traps-middle': ['middle back'],
  'lower-trapezius': ['middle back'],
  'lowerback': ['lower back'],
  'gluteus-maximus': ['glutes'],
  'gluteus-medius': ['glutes', 'abductors'],
  'outer-quadricep': ['quadriceps'],
  'rectus-femoris': ['quadriceps'],
  'inner-quadricep': ['quadriceps'],
  'inner-thigh': ['adductors'],
  'groin': ['adductors'],
  'lateral-hamstrings': ['hamstrings'],
  'medial-hamstrings': ['hamstrings'],
  'gastrocnemius': ['calves'],
  'soleus': ['calves'],
  'neck': ['neck'],
};

class _View {
  _View(this.box, this.outline, this.hair, this.zones);

  /// Caja de la figura en unidades del dibujo.
  final Rect box;
  final Path outline;
  final Path hair;
  final Map<String, Path> zones;
}

class BodyArt {
  BodyArt._(this._views);

  factory BodyArt.fromJson(Map<String, dynamic> json) {
    final scale = (json['scale'] as num).toDouble();
    _View view(Map<String, dynamic> v) {
      final b = (v['box'] as List).cast<num>();
      return _View(
        Rect.fromLTWH(b[0].toDouble(), b[1].toDouble(), b[2].toDouble(), b[3].toDouble()),
        _path(v['outline'] as List, scale),
        _path(v['hair'] as List, scale, close: false),
        {for (final MapEntry(:key, :value) in (v['muscles'] as Map<String, dynamic>).entries) key: _path(value as List, scale)},
      );
    }

    return BodyArt._({
      for (final MapEntry(:key, :value) in (json['figures'] as Map<String, dynamic>).entries)
        for (final side in BodySide.values) (key, side): view((value as Map<String, dynamic>)[side.name] as Map<String, dynamic>),
    });
  }

  /// Cada subruta: el punto inicial y seis números por curva, relativos al punto anterior.
  static Path _path(List<dynamic> rows, double scale, {bool close = true}) {
    final path = Path();
    for (final row in rows) {
      final r = (row as List).cast<num>();
      path.moveTo(r[0] / scale, r[1] / scale);
      for (var i = 2; i + 5 < r.length; i += 6) {
        path.relativeCubicTo(r[i] / scale, r[i + 1] / scale, r[i + 2] / scale, r[i + 3] / scale, r[i + 4] / scale, r[i + 5] / scale);
      }
      if (close) path.close();
    }
    return path;
  }

  final Map<(String, BodySide), _View> _views;

  /// Solo el contorno de la figura, para la guía de las fotos.
  ({Path path, Rect box})? outline(BodyFigure figure, BodySide side) => switch (_views[(figure.name, side)]) {
        final v? => (path: v.outline, box: v.box),
        null => null,
      };
}

final bodyArtProvider = FutureProvider<BodyArt>((ref) async => BodyArt.fromJson(jsonDecode(await rootBundle.loadString('assets/data/body.json')) as Map<String, dynamic>));

/// Colores de los tramos: del fondo de la tarjeta al color principal.
Color bandColor(AppColors c, SetBand band) => switch (band) {
      SetBand.none => c.surface2,
      SetBand.low => Color.lerp(c.surface2, c.primary, 0.38)!,
      SetBand.medium => Color.lerp(c.surface2, c.primary, 0.7)!,
      SetBand.high => c.primary,
    };

/// Color de cada estado de recuperación.
Color recoveryColor(AppColors c, RecoveryState state) => switch (state) {
      RecoveryState.ready => Color.lerp(c.surface2, c.primary, 0.75)!,
      RecoveryState.half => c.warning,
      RecoveryState.tired => c.danger,
    };

/// Parte del hombro de cada zona del dibujo.
const _headZones = {
  'anterior-deltoid': ShoulderHead.front,
  'lateral-deltoid': ShoulderHead.side,
  'posterior-deltoid': ShoulderHead.rear,
};

/// Colores de cada zona según las series por semana (R18.6).
Map<String, Color> setColors(AppColors c, MuscleSets sets) => {
      for (final MapEntry(key: zone, value: muscles) in _zoneMuscles.entries)
        zone: bandColor(c, SetBand.of(_headZones[zone] == null ? muscles.map(sets.weekly).reduce(math.max) : sets.headWeekly(_headZones[zone]!))),
    };

/// Series que le tocan a una zona del dibujo.
double _zoneSets(MuscleSets sets, String zone) =>
    _headZones[zone] == null ? (_zoneMuscles[zone] ?? const <String>[]).map(sets.muscle).fold(0.0, math.max) : sets.head(_headZones[zone]!);

/// Colores de una sesión, una rutina o un ejercicio: del que menos trabaja al que más.
/// Los tramos por semana no sirven aquí, porque una sola sesión casi nunca llega a diez.
Map<String, Color> shareColors(AppColors c, MuscleSets sets) {
  final top = sets.muscles.values.fold(0.0, math.max);
  Color color(double v) => bandColor(c, top <= 0 || v <= 0 ? SetBand.none : (v >= top * 0.66 ? SetBand.high : (v >= top * 0.33 ? SetBand.medium : SetBand.low)));
  return {for (final zone in _zoneMuscles.keys) zone: color(_zoneSets(sets, zone))};
}

/// Colores según la recuperación. Un músculo que no aparece está descansado.
Map<String, Color> recoveryColors(AppColors c, Map<String, MuscleRecovery> recovery) => {
      for (final MapEntry(key: zone, value: muscles) in _zoneMuscles.entries)
        zone: recoveryColor(c, RecoveryState.of(muscles.map((m) => recovery[m]?.percent ?? 100).reduce(math.min))),
    };

/// Colores según el rango de la parte del cuerpo a la que pertenece cada músculo.
Map<String, Color> rankColors(AppColors c, Ranks ranks) => {
      for (final MapEntry(key: zone, value: muscles) in _zoneMuscles.entries)
        zone: switch (partOfMuscle(muscles.first)) {
          final part? when ranks.part(part.id).rank != Rank.none => rankTint(c, ranks.part(part.id).rank),
          _ => c.surface2,
        },
    };

/// Un solo músculo pintado.
Map<String, Color> singleMuscleColors(String muscle, Color color) => {
      for (final MapEntry(key: zone, value: muscles) in _zoneMuscles.entries)
        if (muscles.contains(muscle)) zone: color,
    };

/// La figura de un lado, con los músculos coloreados. El texto equivalente lo pone quien
/// la usa: el dibujo solo no se lee con VoiceOver.
///
/// Los colores vienen de [setColors], [recoveryColors] o [rankColors]; `sets` es el atajo
/// para el mapa de series.
class BodyMap extends ConsumerWidget {
  const BodyMap({super.key, required this.figure, required this.side, this.sets, this.colors, this.height = 150, this.onMuscle, this.selected}) : assert(sets != null || colors != null);

  final BodyFigure figure;
  final BodySide side;
  final MuscleSets? sets;
  final Map<String, Color>? colors;
  final double height;

  /// Al tocar un músculo. Un toque cerca también vale: los músculos chicos son difíciles de acertar.
  final ValueChanged<String>? onMuscle;

  /// Músculo que se destaca con un borde.
  final String? selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(bodyArtProvider).value?._views[(figure.name, side)];
    // Mientras se lee el dibujo se guarda su lugar.
    if (view == null) return SizedBox(height: height, width: height * 0.52);
    final c = context.colors;
    final map = SizedBox(
      height: height,
      width: height * view.box.width / view.box.height,
      child: RepaintBoundary(child: CustomPaint(painter: _BodyPainter(view, colors ?? setColors(c, sets!), c, selected))),
    );
    return ExcludeSemantics(
      child: onMuscle == null
          ? map
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                final muscle = _muscleAt(view, d.localPosition);
                if (muscle != null) onMuscle!(muscle);
              },
              child: map,
            ),
    );
  }

  /// El músculo bajo el dedo o el más cercano a menos de 16 puntos.
  String? _muscleAt(_View view, Offset touch) {
    final scale = height / view.box.height;
    Offset at(Offset p) => Offset(p.dx / scale + view.box.left, p.dy / scale + view.box.top);
    String? hit(Offset p) => view.zones.entries.where((z) => _zoneMuscles.containsKey(z.key) && z.value.contains(at(p))).lastOrNull?.key;
    for (var r = 0.0; r <= 16; r += 4) {
      for (var a = 0; a < (r == 0 ? 1 : 12); a++) {
        final zone = hit(touch + Offset.fromDirection(a * math.pi / 6, r));
        if (zone != null) return _zoneMuscles[zone]!.first;
      }
    }
    return null;
  }
}

/// Frente y espalda, juntas.
class BodyMapPair extends StatelessWidget {
  const BodyMapPair({super.key, required this.figure, this.sets, this.colors, this.height = 120, this.onMuscle, this.selected});

  final BodyFigure figure;
  final MuscleSets? sets;
  final Map<String, Color>? colors;
  final double height;
  final ValueChanged<String>? onMuscle;
  final String? selected;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final side in BodySide.values) ...[
            if (side != BodySide.values.first) SizedBox(width: height * 0.06),
            BodyMap(figure: figure, side: side, sets: sets, colors: colors, height: height, onMuscle: onMuscle, selected: selected),
          ],
        ]),
      );
}

/// Miniatura cuadrada: el lado del cuerpo que más trabaja y, de él, solo la zona exigida.
/// En una lista se reconoce de un vistazo, donde la figura entera sería ilegible.
class BodyThumb extends ConsumerWidget {
  const BodyThumb({super.key, required this.figure, required this.sets, this.size = 56});

  final BodyFigure figure;
  final MuscleSets sets;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final art = ref.watch(bodyArtProvider).value;
    if (art == null || sets.isEmpty) return SizedBox.square(dimension: size);
    final c = context.colors;
    double work(_View v) => {for (final z in v.zones.keys) (_zoneMuscles[z]?.first, _headZones[z]): _zoneSets(sets, z)}.values.fold(0.0, (a, n) => a + n);
    final front = art._views[(figure.name, BodySide.front)]!, back = art._views[(figure.name, BodySide.back)]!;
    final view = work(back) > work(front) ? back : front;
    return SizedBox.square(
      dimension: size,
      child: RepaintBoundary(child: CustomPaint(painter: _ThumbPainter(view, shareColors(c, sets), c, _focus(view)))),
    );
  }

  /// Cuadrado que encierra lo que más trabaja, sin acercarse tanto que no se entienda.
  Rect _focus(_View view) {
    final top = view.zones.keys.fold(0.0, (m, z) => math.max(m, _zoneSets(sets, z)));
    final worked = [for (final MapEntry(key: zone, value: path) in view.zones.entries) if (top > 0 && _zoneSets(sets, zone) >= top * 0.5) path.getBounds()];
    if (worked.isEmpty) return Rect.fromCenter(center: view.box.center, width: view.box.height, height: view.box.height);
    final box = worked.reduce((a, b) => a.expandToInclude(b));
    final side = math.min(view.box.height, math.max(view.box.height * 0.36, math.max(box.width, box.height) * 1.18));
    final half = side / 2;
    final y = side >= view.box.height ? view.box.center.dy : box.center.dy.clamp(view.box.top + half, view.box.bottom - half);
    return Rect.fromCenter(center: Offset(view.box.center.dx, y), width: side, height: side);
  }
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.view, this.zones, this.colors, this.focus);

  final _View view;
  final Map<String, Color> zones;
  final AppColors colors;
  final Rect focus;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / focus.width;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate((view.box.left - focus.left) * scale, (view.box.top - focus.top) * scale);
    _BodyPainter(view, zones, colors, null).paint(canvas, view.box.size * scale);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ThumbPainter old) => old.view != view || old.colors != colors || old.focus != focus || !mapEquals(old.zones, zones);
}

class _BodyPainter extends CustomPainter {
  _BodyPainter(this.view, this.zones, this.colors, this.selected);

  final _View view;
  final Map<String, Color> zones;
  final AppColors colors;
  final String? selected;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.height / view.box.height;
    canvas
      ..save()
      ..scale(scale)
      ..translate(-view.box.left, -view.box.top);
    final fill = Paint()..isAntiAlias = true;
    // Separación entre músculos, del color de la tarjeta y del mismo grosor en pantalla
    // sin importar el tamaño de la figura.
    final gap = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8 / scale
      ..strokeJoin = StrokeJoin.round
      ..color = colors.card;
    canvas.drawPath(view.outline, fill..color = colors.surface2);
    for (final MapEntry(key: zone, value: path) in view.zones.entries) {
      canvas
        ..drawPath(path, fill..color = zones[zone] ?? colors.surface2)
        ..drawPath(path, gap);
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1 / scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = colors.borderStrong;
    canvas
      ..drawPath(view.outline, line)
      ..drawPath(view.hair, line);
    if (selected != null) {
      final mark = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 / scale
        ..strokeJoin = StrokeJoin.round
        ..color = colors.fgStrong;
      for (final MapEntry(key: zone, value: path) in view.zones.entries) {
        if (_zoneMuscles[zone]?.contains(selected) ?? false) canvas.drawPath(path, mark);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BodyPainter old) => old.view != view || old.colors != colors || old.selected != selected || !mapEquals(old.zones, zones);
}
