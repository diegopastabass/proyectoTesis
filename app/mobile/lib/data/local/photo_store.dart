import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/painting.dart';

import '../../core/body/photos.dart';

/// Foto de progreso: la imagen y el día en que se sacó.
class ProgressPhoto {
  const ProgressPhoto({required this.id, required this.date, required this.image, this.pose, this.bytes});

  final String id;

  /// YYYY-MM-DD.
  final String date;
  final ImageProvider image;

  /// null en las fotos anteriores a las poses.
  final PhotoPose? pose;

  /// Bytes, si ya están en memoria (para "Deshacer" al borrar).
  final Uint8List? bytes;
}

/// Fotos de progreso. Viven solo en el teléfono: son privadas y no se suben a la
/// nube (tampoco a Firebase).
abstract interface class ProgressPhotoStore {
  /// De la más antigua a la más reciente.
  Future<List<ProgressPhoto>> list();
  Future<void> add(String date, Uint8List bytes, {PhotoPose? pose});
  Future<void> setPose(String id, PhotoPose pose);
  Future<Uint8List?> read(String id);
  Future<void> remove(String id);
}

/// Archivos JPEG en la carpeta de la app: `{fecha}_{ms}_{pose}.jpg`.
class FileProgressPhotoStore implements ProgressPhotoStore {
  FileProgressPhotoStore(this.dir);

  final Directory dir;

  static final _name = RegExp(r'^(\d{4}-\d{2}-\d{2})_(\d+)(?:_(\w+))?\.jpg$');

  @override
  Future<List<ProgressPhoto>> list() async {
    if (!await dir.exists()) return const [];
    final out = <ProgressPhoto>[];
    await for (final f in dir.list()) {
      if (f is! File) continue;
      final m = _name.firstMatch(f.uri.pathSegments.last);
      if (m == null) continue;
      out.add(ProgressPhoto(id: f.uri.pathSegments.last, date: m.group(1)!, image: FileImage(f), pose: PhotoPose.tryParse(m.group(3))));
    }
    return out..sort((a, b) => a.id.compareTo(b.id));
  }

  static String _suffix(PhotoPose? pose) => pose == null ? '' : '_${pose.name}';

  @override
  Future<void> add(String date, Uint8List bytes, {PhotoPose? pose}) async {
    await dir.create(recursive: true);
    await File('${dir.path}/${date}_${DateTime.now().millisecondsSinceEpoch}${_suffix(pose)}.jpg').writeAsBytes(bytes, flush: true);
  }

  @override
  Future<void> setPose(String id, PhotoPose pose) async {
    final m = _name.firstMatch(id);
    final f = _file(id);
    if (m == null || !await f.exists()) return;
    await f.rename('${dir.path}/${m.group(1)}_${m.group(2)}${_suffix(pose)}.jpg');
  }

  File _file(String id) => File('${dir.path}/$id');

  @override
  Future<Uint8List?> read(String id) async => await _file(id).exists() ? _file(id).readAsBytes() : null;

  @override
  Future<void> remove(String id) async {
    final f = _file(id);
    if (await f.exists()) await f.delete();
  }
}

/// En memoria: modo demostración y pruebas.
class MemoryProgressPhotoStore implements ProgressPhotoStore {
  final _photos = <String, (String, Uint8List, PhotoPose?)>{};
  int _seq = 0;

  @override
  Future<List<ProgressPhoto>> list() async => [
        for (final e in _photos.entries) ProgressPhoto(id: e.key, date: e.value.$1, image: MemoryImage(e.value.$2), pose: e.value.$3, bytes: e.value.$2),
      ]..sort((a, b) => a.id.compareTo(b.id));

  @override
  Future<void> add(String date, Uint8List bytes, {PhotoPose? pose}) async => _photos['${date}_${(++_seq).toString().padLeft(6, '0')}'] = (date, bytes, pose);

  @override
  Future<void> setPose(String id, PhotoPose pose) async {
    if (_photos[id] case (final date, final bytes, _)) _photos[id] = (date, bytes, pose);
  }

  @override
  Future<Uint8List?> read(String id) async => _photos[id]?.$2;

  @override
  Future<void> remove(String id) async => _photos.remove(id);
}
