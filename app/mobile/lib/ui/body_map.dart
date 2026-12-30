/// Figura del cuerpo con cada músculo por separado (R18.1): masculina, femenina o neutra,
/// de frente y de espalda.
///
/// Los dibujos vienen de `assets/data/body.json` (ver `tool/body_map.py`): Ryan Graves,
/// CC BY 4.0, en la versión simplificada de muscle_mapper. El crédito se muestra en
/// Ajustes › Créditos.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/body/energy.dart';
import '../core/strength/muscles.dart';
import '../app/theme.dart';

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
}

final bodyArtProvider = FutureProvider<BodyArt>((ref) async => BodyArt.fromJson(jsonDecode(await rootBundle.loadString('assets/data/body.json')) as Map<String, dynamic>));

/// Colores de los tramos: del fondo de la tarjeta al color principal.
Color bandColor(AppColors c, SetBand band) => switch (band) {
      SetBand.none => c.surface2,
      SetBand.low => Color.lerp(c.surface2, c.primary, 0.38)!,
      SetBand.medium => Color.lerp(c.surface2, c.primary, 0.7)!,
      SetBand.high => c.primary,
    };

/// La figura de un lado, con los músculos coloreados según sus series de la semana.
/// El texto equivalente lo pone quien la usa: el dibujo solo no se lee con VoiceOver.
class BodyMap extends ConsumerWidget {
  const BodyMap({super.key, required this.figure, required this.side, required this.sets, this.height = 150});

  final BodyFigure figure;
  final BodySide side;
  final MuscleSets sets;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(bodyArtProvider).value?._views[(figure.name, side)];
    // Mientras se lee el dibujo se guarda su lugar.
    if (view == null) return SizedBox(height: height, width: height * 0.52);
    final c = context.colors;
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        width: height * view.box.width / view.box.height,
        child: RepaintBoundary(child: CustomPaint(painter: _BodyPainter(view, _colors(c), c))),
      ),
    );
  }

  Map<String, SetBand> _colors(AppColors c) => {
        for (final MapEntry(key: zone, value: muscles) in _zoneMuscles.entries)
          zone: SetBand.of(muscles.fold(0.0, (a, m) => sets.muscle(m) > a ? sets.muscle(m) : a)),
      };
}

class _BodyPainter extends CustomPainter {
  _BodyPainter(this.view, this.bands, this.colors);

  final _View view;
  final Map<String, SetBand> bands;
  final AppColors colors;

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
        ..drawPath(path, fill..color = bandColor(colors, bands[zone] ?? SetBand.none))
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
      ..drawPath(view.hair, line)
      ..restore();
  }

  @override
  bool shouldRepaint(_BodyPainter old) => old.view != view || old.colors != colors || !_sameBands(old.bands);

  bool _sameBands(Map<String, SetBand> other) => bands.entries.every((e) => other[e.key] == e.value);
}
