/// Fotos de una ruta (R26.11): se sacan al grabar o se agregan después, y se ven en el mapa.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/cardio_providers.dart';
import '../../app/pages.dart';
import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../core/cardio/geo.dart';
import '../../core/cardio/route_color.dart';
import '../../data/local/route_photos.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';
import '../nutrition/progress_photos.dart' show galleryProvider;
import 'cardio_widgets.dart';

/// Abre la cámara (en las pruebas se reemplaza).
final routeCameraProvider = Provider<Future<Uint8List?> Function()>((ref) => () async {
      final file = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1440, maxHeight: 1440, imageQuality: 85, requestFullMetadata: false);
      return file?.readAsBytes();
    });

/// La foto, o null si se canceló o no hay cámara (y lo avisa).
Future<Uint8List?> takeRoutePhoto(BuildContext context, WidgetRef ref) async {
  try {
    return await ref.read(routeCameraProvider)();
  } on Object {
    if (context.mounted) showToast(context, l10n.route.noCamera, error: true);
    return null;
  }
}

/// Kilómetros recorridos en un momento de la ruta.
double kmAt(CardioTrack track, int t) {
  var m = 0.0;
  for (final seg in track.segments) {
    for (var i = 1; i < seg.length; i++) {
      if (seg[i].t > t) return m / 1000;
      m += haversine(seg[i - 1].lat, seg[i - 1].lng, seg[i].lat, seg[i].lng);
    }
  }
  return m / 1000;
}

/// Tira de fotos en el detalle, con el botón para agregar.
class RoutePhotosCard extends ConsumerWidget {
  const RoutePhotosCard({super.key, required this.activity, required this.track});

  final CardioActivity activity;
  final CardioTrack track;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final camera = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      builder: (sheet) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ListTile(leading: Icon(Icons.photo_camera_outlined, color: sheet.colors.primary), title: Text(l10n.route.fromCamera), onTap: () => Navigator.pop(sheet, true)),
        ListTile(leading: Icon(Icons.photo_library_outlined, color: sheet.colors.primary), title: Text(l10n.route.fromGallery), onTap: () => Navigator.pop(sheet, false)),
        const SizedBox(height: 8),
      ]),
    );
    if (camera == null || !context.mounted) return;
    final bytes = camera ? await takeRoutePhoto(context, ref) : await ref.read(galleryProvider)();
    if (bytes == null || !context.mounted) return;
    final share = await showSheet<double>(context, title: l10n.route.whereOnRoute, builder: (_) => _PlacePhoto(track: track, bytes: bytes));
    if (share == null || !context.mounted) return;
    final atS = math.max(0, (timeAtShare(track, share) - activity.startedAt) ~/ 1000);
    await runGuarded(context, () async {
      await ref.read(routePhotoStoreProvider)?.add(activity.id, atS, bytes);
      ref.invalidate(routePhotosProvider(activity.id));
    }, success: l10n.route.photoSaved);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.route;
    final photos = ref.watch(routePhotosProvider(activity.id)).value ?? const <RoutePhoto>[];
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.photo_camera_outlined, size: 20, color: c.primary),
          const SizedBox(width: 10),
          Expanded(
            child: SideBySide(
              Text(t.photos, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
              TextButton.icon(onPressed: () => _add(context, ref), icon: const Icon(Icons.add_a_photo_outlined, size: 18), label: Text(t.addPhoto)),
            ),
          ),
        ]),
        if (photos.isNotEmpty) ...[
          SizedBox(
            height: 120,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: photos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) => Semantics(
                container: true,
                button: true,
                label: t.photoAt(formatKm(kmAt(track, activity.startedAt + photos[i].atS * 1000) * 1000)),
                excludeSemantics: true,
                onTap: () => openRoutePhoto(context, activity, track, photos, i),
                child: GestureDetector(
                  onTap: () => openRoutePhoto(context, activity, track, photos, i),
                  child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image(image: ResizeImage(photos[i].image, width: 360), width: 120, height: 120, fit: BoxFit.cover)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Text(t.photosPrivate, style: TextStyle(fontSize: 12.5, color: c.muted)),
      ]),
    );
  }
}

void openRoutePhoto(BuildContext context, CardioActivity activity, CardioTrack track, List<RoutePhoto> photos, int index) =>
    Navigator.of(context, rootNavigator: true).push(AppPageRoute<void>(_RoutePhotoViewer(activity: activity, track: track, photos: photos, initial: index)));

/// Dónde se sacó una foto de la galería: se desliza por la ruta y el mapa muestra el lugar.
class _PlacePhoto extends StatefulWidget {
  const _PlacePhoto({required this.track, required this.bytes});

  final CardioTrack track;
  final Uint8List bytes;

  @override
  State<_PlacePhoto> createState() => _PlacePhotoState();
}

class _PlacePhotoState extends State<_PlacePhoto> {
  double _share = 0.5;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final track = widget.track;
    final at = timeAtShare(track, _share);
    final place = l10n.route.photoAt(formatKm(kmAt(track, at) * 1000));
    return PageBody(gap: 12, children: [
      RouteMap(segments: [for (final s in track.segments) [for (final p in s) p.latLng]], current: positionAt(track, at), height: 260),
      Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.memory(widget.bytes, width: 64, height: 64, fit: BoxFit.cover, cacheWidth: 192)),
        const SizedBox(width: 12),
        Expanded(child: Text(place, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.fgStrong, fontFeatures: tabular))),
      ]),
      Slider(value: _share, onChanged: (v) => setState(() => _share = v), semanticFormatterCallback: (v) => l10n.route.photoAt(formatKm(kmAt(track, timeAtShare(track, v)) * 1000))),
      FilledButton(onPressed: () => Navigator.pop(context, _share), child: Text(l10n.route.placeHere)),
    ]);
  }
}

class _RoutePhotoViewer extends ConsumerStatefulWidget {
  const _RoutePhotoViewer({required this.activity, required this.track, required this.photos, required this.initial});

  final CardioActivity activity;
  final CardioTrack track;
  final List<RoutePhoto> photos;
  final int initial;

  @override
  ConsumerState<_RoutePhotoViewer> createState() => _RoutePhotoViewerState();
}

class _RoutePhotoViewerState extends ConsumerState<_RoutePhotoViewer> {
  late final _pages = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (!await confirm(context, l10n.route.deletePhotoAsk, accept: l10n.common.delete, destructive: true) || !mounted) return;
    final photo = widget.photos[_index];
    final ok = await runGuarded(context, () async {
      await ref.read(routePhotoStoreProvider)?.remove(photo);
      ref.invalidate(routePhotosProvider(widget.activity.id));
    }, success: l10n.route.photoDeleted);
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photos[_index];
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: BarTitle(l10n.route.photoAt(formatKm(kmAt(widget.track, widget.activity.startedAt + photo.atS * 1000) * 1000))),
        actions: [IconButton(tooltip: l10n.common.delete, onPressed: _delete, icon: const Icon(Icons.delete_outline))],
      ),
      body: PageView(
        controller: _pages,
        onPageChanged: (i) => setState(() => _index = i),
        children: [for (final p in widget.photos) InteractiveViewer(child: Center(child: Image(image: p.image, fit: BoxFit.contain)))],
      ),
    );
  }
}
