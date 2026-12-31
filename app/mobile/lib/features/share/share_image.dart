/// La imagen que se comparte: 1080 × 1920 para historias o 1080 × 1080 (R28.1). Sin publicidad,
/// con el logo chico al pie (R28.3).
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import 'card_face.dart';

enum ShareFormat {
  story(Size(360, 640)),
  square(Size(360, 360));

  const ShareFormat(this.size);

  /// Tamaño lógico; se exporta a 1080 px de ancho.
  final Size size;

  String get label => switch (this) { story => l10n.progress.story, square => l10n.progress.square };
}

enum ShareStyle {
  dark,
  paper,

  /// Sin fondo, para pegarla sobre una foto.
  clear,

  /// Sobre una foto que elige la persona.
  photo;

  String get label => switch (this) {
        dark => l10n.progress.styleDark,
        paper => l10n.progress.stylePaper,
        clear => l10n.progress.styleClear,
        photo => l10n.progress.stylePhoto,
      };
}

final faceThemes = {for (final b in Brightness.values) b: buildTheme(b)};

/// Sobre una foto los textos secundarios van tan claros como los demás.
final _overPhoto = faceThemes[Brightness.dark]!.copyWith(extensions: [AppColors.dark.copyWith(muted: AppColors.dark.fg, faint: AppColors.dark.fg)]);

/// Fondo de una tarjeta: su color arriba, que se apaga hacia abajo.
LinearGradient faceGradient(AppColors c, FaceTone tone) => LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color.lerp(c.canvas, tone.of(c), c == AppColors.light ? 0.26 : 0.34)!, c.canvas],
      stops: const [0, 0.72],
    );

/// El encabezado y el contenido de una tarjeta, centrados.
class FaceColumn extends StatelessWidget {
  const FaceColumn(this.face, {super.key, this.plain = false});

  final CardFace face;

  /// Sin el color de la tarjeta: sobre una foto no se distinguiría.
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(face.eyebrow, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.3, fontWeight: FontWeight.w600, color: plain ? c.fgStrong : face.tone.of(c))),
      const SizedBox(height: 2),
      Text(face.title, textAlign: TextAlign.center, style: TextStyle(fontSize: 27, height: 1.15, fontWeight: FontWeight.w800, letterSpacing: -0.8, color: c.fgStrong)),
      const SizedBox(height: 22),
      face.body,
    ]);
  }
}

class ShareImage extends StatelessWidget {
  const ShareImage({super.key, required this.face, required this.format, required this.style, this.photo});

  final CardFace face;
  final ShareFormat format;
  final ShareStyle style;
  final Uint8List? photo;

  @override
  Widget build(BuildContext context) {
    final story = format == ShareFormat.story;
    final overPhoto = style == ShareStyle.clear || style == ShareStyle.photo;
    // Es una imagen de tamaño fijo: no sigue la letra del teléfono.
    return MediaQuery.withNoTextScaling(
      child: Theme(
        data: overPhoto ? _overPhoto : faceThemes[style == ShareStyle.paper ? Brightness.light : Brightness.dark]!,
        child: Builder(builder: (context) {
          final c = context.colors;
          final content = Padding(
            padding: EdgeInsets.fromLTRB(28, story ? 44 : 20, 28, story ? 30 : 14),
            child: Column(children: [
              Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: 304, child: FaceColumn(face, plain: overPhoto))))),
              SizedBox(height: story ? 20 : 8),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Image.asset('assets/branding/logo.png', width: 20, height: 20),
                const SizedBox(width: 6),
                Text('NutriApp', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.muted)),
              ]),
            ]),
          );
          // Sobre una foto, una sombra bajo todo lo dibujado lo separa del fondo.
          final shaded = overPhoto
              ? Stack(children: [
                  ImageFiltered(
                    imageFilter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                    child: ColorFiltered(colorFilter: const ColorFilter.mode(Color(0xAA000000), BlendMode.srcIn), child: content),
                  ),
                  content,
                ])
              : content;
          return SizedBox.fromSize(
            size: format.size,
            child: Material(
              type: MaterialType.transparency,
              child: Stack(fit: StackFit.expand, children: [
                if (style == ShareStyle.photo && photo != null) ...[
                  Image.memory(photo!, fit: BoxFit.cover, gaplessPlayback: true),
                  const ColoredBox(color: Color(0x73000000)),
                ] else if (style != ShareStyle.clear)
                  DecoratedBox(decoration: BoxDecoration(gradient: faceGradient(c, face.tone))),
                shaded,
              ]),
            ),
          );
        }),
      ),
    );
  }
}
