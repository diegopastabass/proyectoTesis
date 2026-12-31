/// Compartir una tarjeta (R28.1, R28.2): el formato, el fondo y qué datos se ven.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/awards_providers.dart';
import '../../app/cardio_providers.dart';
import '../../app/progress_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../core/cardio/geo.dart';
import '../../core/progress/period.dart';
import '../../core/progress/summary.dart';
import '../../core/strength/muscles.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';
import '../nutrition/progress_photos.dart' show galleryProvider;
import '../progress/record_text.dart';
import 'card_face.dart';
import 'share_image.dart';

/// Abre el menú de compartir del teléfono con la imagen (en las pruebas se reemplaza).
final shareImageProvider = Provider<Future<void> Function(Uint8List png, Rect? origin)>((ref) => (png, origin) async {
      final file = File('${(await getTemporaryDirectory()).path}/nutriapp-${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(png);
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'image/png')], sharePositionOrigin: origin));
    });

/// Lo que se puede compartir; en la dirección, `/compartir/{tipo}/{id}`.
enum ShareKind {
  sesion,
  ruta,
  medalla,
  marca,
  musculos,
  resumen;

  static ShareKind? from(String? name) => values.where((k) => k.name == name).firstOrNull;
}

String sharePath(ShareKind kind, String id, {RecapCard? card}) => '/compartir/${kind.name}/${Uri.encodeComponent(id)}${card == null ? '' : '?tarjeta=${card.name}'}';

class SharePage extends ConsumerStatefulWidget {
  const SharePage({super.key, required this.kind, required this.id, this.card});

  final ShareKind kind;
  final String id;

  /// Tarjeta del resumen.
  final RecapCard? card;

  @override
  ConsumerState<SharePage> createState() => _SharePageState();
}

class _SharePageState extends ConsumerState<SharePage> {
  final _boundary = GlobalKey();
  var _format = ShareFormat.story;
  // Una ruta suele pegarse sobre una foto.
  late var _style = widget.kind == ShareKind.ruta ? ShareStyle.clear : ShareStyle.dark;
  Set<ShareField> _fields = {...defaultFields};
  Uint8List? _photo;
  bool _busy = false;

  /// null mientras carga; `missing` si ya no existe.
  ({CardFace? face, bool missing}) _face() {
    final id = widget.id;
    ({CardFace? face, bool missing}) of(CardFace? face, {bool ready = true}) => (face: face, missing: ready && face == null);
    final data = ref.watch(progressDataProvider);
    if (data == null) return (face: null, missing: false);
    switch (widget.kind) {
      case ShareKind.sesion:
        final w = data.workouts.where((w) => w.id == id).firstOrNull;
        return of(w == null ? null : workoutFace(w, _fields));
      case ShareKind.ruta:
        final a = data.cardio.where((a) => a.id == id).firstOrNull;
        if (a == null) return of(null);
        final track = ref.watch(cardioTrackProvider(id)).value;
        final segments = track == null
            ? [if (a.preview.isNotEmpty) decodePolyline(a.preview)]
            : [for (final s in track.segments) if (s.isNotEmpty) simplifyTo([for (final p in s) p.latLng], 600)];
        return of(routeFace(a, segments, _fields));
      case ShareKind.medalla:
        final medals = ref.watch(medalsProvider).value;
        final m = medals?.where((m) => m.id == id && m.earned).firstOrNull;
        return of(m == null ? null : medalFace(m, _fields), ready: medals != null);
      case ShareKind.marca:
        // "running-5000" es una distancia; lo demás, un ejercicio.
        final effort = RegExp(r'^([a-z]+)-(\d+)$').firstMatch(id);
        final d = Discipline.values.where((d) => d.name == effort?.group(1)).firstOrNull;
        final r = d == null ? bestRecord(id, data) : bestEffortRecord(d, int.parse(effort!.group(2)!), data);
        final nameOf = ref.watch(strengthDataProvider).value?.nameOf;
        return of(r == null ? null : recordFace(r, recordName(r, (id, name) => nameOf?.call(id, name) ?? name), _fields));
      case ShareKind.musculos:
        final period = MusclePeriod.values.where((p) => p.name == id).firstOrNull ?? MusclePeriod.week;
        final sets = ref.watch(periodMusclesProvider(period));
        return of(sets == null || sets.isEmpty ? null : musclesFace(sets, period));
      case ShareKind.resumen:
        final parts = id.split('_');
        final kind = PeriodKind.from(parts.first);
        if (kind == null || parts.length < 2) return of(null);
        return of(recapFace(widget.card ?? RecapCard.cover, Period.of(kind, parts[1]), fields: _fields));
    }
  }

  Future<void> _pick(ShareStyle style) async {
    if (style != ShareStyle.photo) return setState(() => _style = style);
    if (_style == ShareStyle.photo || _photo == null) {
      Uint8List? photo;
      await runGuarded(context, () async => photo = await ref.read(galleryProvider)());
      if (photo == null || !mounted) return;
      _photo = photo;
    }
    setState(() => _style = style);
  }

  Future<void> _share() async {
    if (kIsWeb) return showToast(context, l10n.cardio.shareOnIphone);
    setState(() => _busy = true);
    // El iPad necesita saber desde dónde abrir el menú para compartir.
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    await runGuarded(context, () async {
      final boundary = _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1080 / _format.size.width);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await ref.read(shareImageProvider)(png!.buffer.asUint8List(), origin);
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.progress;
    final (:face, :missing) = _face();
    return Scaffold(
      appBar: AppBar(title: BarTitle(t.shareImage)),
      body: face == null
          ? (missing ? PageBody(children: [AppCard(child: EmptyState(icon: Icons.image_not_supported_outlined, title: t.notFound))]) : const LoadingView())
          : PageBody(gap: 14, children: [
              Center(
                // El borde es solo de la vista previa: el estilo claro es del color del fondo.
                child: Container(
                  foregroundDecoration: BoxDecoration(border: Border.all(color: c.border), borderRadius: BorderRadius.circular(18)),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(18)),
                  child: SizedBox(
                    height: _format == ShareFormat.story ? 430 : 310,
                    child: AspectRatio(
                      aspectRatio: _format.size.aspectRatio,
                      child: Stack(fit: StackFit.expand, children: [
                        // Damero para mostrar qué parte es transparente (no sale en la imagen).
                        if (_style == ShareStyle.clear) CustomPaint(painter: _Checkerboard(c.faint, c.muted)),
                        FittedBox(
                          child: RepaintBoundary(
                            key: _boundary,
                            child: ShareImage(face: face, format: _format, style: _style, photo: _photo),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
              AppSegmented<ShareFormat>(value: _format, segments: {for (final f in ShareFormat.values) f: Text(f.label)}, onChanged: (f) => setState(() => _format = f)),
              ChoicePills<ShareStyle>(
                options: ShareStyle.values,
                selected: _style,
                onSelected: _pick,
                label: (s) => s == ShareStyle.photo && _style == ShareStyle.photo ? t.changePhoto : s.label,
              ),
              if (face.fields.isNotEmpty)
                CardList(header: CardHeader(t.show), children: [
                  for (final f in ShareField.values)
                    if (face.fields.contains(f))
                      SwitchListTile.adaptive(
                        dense: true,
                        contentPadding: const EdgeInsets.fromLTRB(14, 0, 8, 0),
                        value: _fields.contains(f),
                        onChanged: (on) => setState(() => _fields = on ? {..._fields, f} : ({..._fields}..remove(f))),
                        title: Text(f.label, style: TextStyle(fontSize: 15, color: c.fgStrong)),
                      ),
                ]),
              FilledButton.icon(onPressed: _busy ? null : _share, icon: const Icon(Icons.ios_share), label: Text(t.share)),
              if (face.fields.any((f) => f.private)) Text(t.privateHint, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.4, color: c.muted)),
            ]),
    );
  }
}

class _Checkerboard extends CustomPainter {
  _Checkerboard(this.a, this.b);

  final Color a;
  final Color b;

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 14.0;
    final pa = Paint()..color = a.withValues(alpha: 0.55);
    final pb = Paint()..color = b.withValues(alpha: 0.7);
    for (var y = 0.0; y < size.height; y += cell) {
      for (var x = 0.0; x < size.width; x += cell) {
        canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), ((x + y) / cell).round().isEven ? pa : pb);
      }
    }
  }

  @override
  bool shouldRepaint(_Checkerboard old) => old.a != a || old.b != b;
}

/// Botón de compartir de una barra o una tarjeta.
class ShareButton extends StatelessWidget {
  const ShareButton(this.kind, this.id, {super.key, this.quiet = false});

  final ShareKind kind;
  final String id;

  /// Más chico y apagado, dentro de una lista.
  final bool quiet;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: l10n.progress.share,
        iconSize: quiet ? 19 : null,
        color: quiet ? context.colors.muted : null,
        padding: quiet ? EdgeInsets.zero : null,
        onPressed: () => context.push(sharePath(kind, id)),
        icon: const Icon(Icons.ios_share),
      );
}
