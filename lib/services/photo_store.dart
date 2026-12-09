import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Owns the photos of saved diagnoses.
///
/// `image_picker` returns files in a cache folder that Android may wipe, so
/// every analysed photo is copied into `<app documents>/photos/` and the
/// diagnosis stores the *relative* path (`photos/<name>.jpg`). JPEGs are
/// copied byte for byte (no recompression; EXIF orientation preserved); other
/// formats are converted once to JPEG with the orientation applied.
class PhotoStore {
  PhotoStore({Directory? baseDir}) : _baseDir = baseDir;

  /// Shared store. Replaceable in tests (`PhotoStore.instance = PhotoStore(baseDir: tmp)`).
  static PhotoStore instance = PhotoStore();
  static const String folder = 'photos';

  Directory? _baseDir;
  final _random = math.Random();

  /// Resolves the app documents directory once, so [fileFor] is synchronous.
  Future<void> init() async {
    _baseDir ??= await getApplicationDocumentsDirectory();
  }

  Directory get _base {
    final dir = _baseDir;
    if (dir == null) throw StateError('PhotoStore.init() was not awaited');
    return dir;
  }

  /// File for a stored path: relative paths live under the documents
  /// directory; absolute paths are legacy rows and are returned unchanged.
  File fileFor(String storedPath) => p.isAbsolute(storedPath) ? File(storedPath) : File(p.join(_base.path, storedPath));

  /// Copies [sourcePath] into the photo folder and returns the stored path.
  Future<String> import(String sourcePath) async {
    await init();
    final bytes = await File(sourcePath).readAsBytes();
    final jpeg = isJpeg(bytes) ? bytes : await compute(_toJpeg, bytes);
    final dir = Directory(p.join(_base.path, folder));
    await dir.create(recursive: true);
    final name =
        '${DateTime.now().millisecondsSinceEpoch}_'
        '${_random.nextInt(1 << 32).toRadixString(16).padLeft(8, '0')}.jpg';
    await File(p.join(dir.path, name)).writeAsBytes(jpeg, flush: true);
    return p.join(folder, name);
  }

  /// Deletes photos in the app folder that no saved row references (left by
  /// a delete whose undo window was cut short by closing the app). Only call
  /// when no analysis is in flight, e.g. at start-up.
  Future<int> sweepOrphans(Set<String> referenced) async {
    await init();
    final dir = Directory(p.join(_base.path, folder));
    if (!await dir.exists()) return 0;
    var removed = 0;
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final stored = p.join(folder, p.basename(entity.path));
      if (!referenced.contains(stored)) {
        await entity.delete();
        removed++;
      }
    }
    return removed;
  }

  /// Deletes the photo only if this store created it (relative path inside
  /// the photo folder). Legacy absolute paths are never touched.
  Future<void> deleteIfOwned(String storedPath) async {
    if (p.isAbsolute(storedPath) || !p.isWithin(folder, storedPath)) return;
    final file = fileFor(storedPath);
    if (await file.exists()) await file.delete();
  }

  static bool isJpeg(Uint8List bytes) => bytes.length > 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
}

Uint8List _toJpeg(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException('Unsupported image format');
  return img.encodeJpg(img.bakeOrientation(decoded), quality: 92);
}
