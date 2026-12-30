import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/painting.dart';

/// Foto sacada en una ruta (R26.11): la imagen y cuántos segundos llevaba la salida.
class RoutePhoto {
  const RoutePhoto({required this.id, required this.activityId, required this.atS, required this.image});

  final String id;
  final String activityId;

  /// Segundos desde el inicio: con la ruta se sabe el lugar.
  final int atS;
  final ImageProvider image;
}

/// Fotos de las rutas. Como las de progreso, viven solo en el teléfono.
abstract interface class RoutePhotoStore {
  /// En el orden de la ruta.
  Future<List<RoutePhoto>> list(String activityId);
  Future<void> add(String activityId, int atS, Uint8List bytes);
  Future<void> remove(RoutePhoto photo);

  /// Todas las de una actividad (al borrarla).
  Future<void> clear(String activityId);
}

/// Archivos JPEG: `{actividad}/{segundos}_{ms}.jpg`.
class FileRoutePhotoStore implements RoutePhotoStore {
  FileRoutePhotoStore(this.dir);

  final Directory dir;

  static final _name = RegExp(r'^(\d+)_\d+\.jpg$');

  Directory _of(String activityId) => Directory('${dir.path}/$activityId');

  @override
  Future<List<RoutePhoto>> list(String activityId) async {
    final folder = _of(activityId);
    if (!await folder.exists()) return const [];
    final out = <RoutePhoto>[];
    await for (final f in folder.list()) {
      if (f is! File) continue;
      final name = f.uri.pathSegments.last;
      final m = _name.firstMatch(name);
      if (m != null) out.add(RoutePhoto(id: name, activityId: activityId, atS: int.parse(m.group(1)!), image: FileImage(f)));
    }
    return out..sort((a, b) => a.atS != b.atS ? a.atS.compareTo(b.atS) : a.id.compareTo(b.id));
  }

  @override
  Future<void> add(String activityId, int atS, Uint8List bytes) async {
    final folder = await _of(activityId).create(recursive: true);
    await File('${folder.path}/${atS}_${DateTime.now().millisecondsSinceEpoch}.jpg').writeAsBytes(bytes, flush: true);
  }

  @override
  Future<void> remove(RoutePhoto photo) async {
    final f = File('${_of(photo.activityId).path}/${photo.id}');
    if (await f.exists()) await f.delete();
  }

  @override
  Future<void> clear(String activityId) async {
    final folder = _of(activityId);
    if (await folder.exists()) await folder.delete(recursive: true);
  }
}

/// En memoria: modo demostración y pruebas.
class MemoryRoutePhotoStore implements RoutePhotoStore {
  final _photos = <RoutePhoto>[];
  int _seq = 0;

  @override
  Future<List<RoutePhoto>> list(String activityId) async => [for (final p in _photos) if (p.activityId == activityId) p]..sort((a, b) => a.atS.compareTo(b.atS));

  @override
  Future<void> add(String activityId, int atS, Uint8List bytes) async =>
      _photos.add(RoutePhoto(id: '${atS}_${++_seq}.jpg', activityId: activityId, atS: atS, image: MemoryImage(bytes)));

  @override
  Future<void> remove(RoutePhoto photo) async => _photos.removeWhere((p) => p.id == photo.id && p.activityId == photo.activityId);

  @override
  Future<void> clear(String activityId) async => _photos.removeWhere((p) => p.activityId == activityId);
}
