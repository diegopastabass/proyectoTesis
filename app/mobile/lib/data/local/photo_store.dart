import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/painting.dart';

/// Foto de progreso: la imagen y el día en que se sacó.
class ProgressPhoto {
  const ProgressPhoto({required this.id, required this.date, required this.image, this.bytes});

  final String id;

  /// YYYY-MM-DD.
  final String date;
  final ImageProvider image;

  /// Bytes, si ya están en memoria (para "Deshacer" al borrar).
  final Uint8List? bytes;
}

/// Fotos de progreso. Viven solo en el teléfono: son privadas y no se suben a la
/// nube (tampoco a Firebase).
abstract interface class ProgressPhotoStore {
  /// De la más antigua a la más reciente.
  Future<List<ProgressPhoto>> list();
  Future<void> add(String date, Uint8List bytes);
  Future<Uint8List?> read(String id);
  Future<void> remove(String id);
}

/// Archivos JPEG en la carpeta de la app: `{fecha}_{ms}.jpg`.
class FileProgressPhotoStore implements ProgressPhotoStore {
  FileProgressPhotoStore(this.dir);

  final Directory dir;

  static final _name = RegExp(r'^(\d{4}-\d{2}-\d{2})_(\d+)\.jpg$');

  @override
  Future<List<ProgressPhoto>> list() async {
    if (!await dir.exists()) return const [];
    final out = <ProgressPhoto>[];
    await for (final f in dir.list()) {
      if (f is! File) continue;
      final m = _name.firstMatch(f.uri.pathSegments.last);
      if (m == null) continue;
      out.add(ProgressPhoto(id: f.uri.pathSegments.last, date: m.group(1)!, image: FileImage(f)));
    }
    return out..sort((a, b) => a.id.compareTo(b.id));
  }

  @override
  Future<void> add(String date, Uint8List bytes) async {
    await dir.create(recursive: true);
    await File('${dir.path}/${date}_${DateTime.now().millisecondsSinceEpoch}.jpg').writeAsBytes(bytes, flush: true);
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
  final _photos = <String, (String, Uint8List)>{};
  int _seq = 0;

  @override
  Future<List<ProgressPhoto>> list() async => [
        for (final e in _photos.entries) ProgressPhoto(id: e.key, date: e.value.$1, image: MemoryImage(e.value.$2), bytes: e.value.$2),
      ]..sort((a, b) => a.id.compareTo(b.id));

  @override
  Future<void> add(String date, Uint8List bytes) async => _photos['${date}_${(++_seq).toString().padLeft(6, '0')}'] = (date, bytes);

  @override
  Future<Uint8List?> read(String id) async => _photos[id]?.$2;

  @override
  Future<void> remove(String id) async => _photos.remove(id);
}
