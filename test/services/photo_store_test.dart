import 'dart:io';

import 'package:decafia_app/services/photo_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

void main() {
  late Directory tmp;
  late PhotoStore store;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('decafia_photos_');
    store = PhotoStore(baseDir: Directory(p.join(tmp.path, 'docs')));
  });

  tearDown(() async => tmp.delete(recursive: true));

  test('JPEGs are copied byte for byte under photos/ with a relative path', () async {
    final src = File('test/fixtures/parity/exif/ROYA_P_A_44_orientation6.jpg');
    final stored = await store.import(src.path);
    expect(p.isAbsolute(stored), isFalse);
    expect(p.split(stored).first, PhotoStore.folder);
    expect(await store.fileFor(stored).readAsBytes(), await src.readAsBytes(),
        reason: 'no recompression; EXIF orientation preserved');
  });

  test('other formats are converted once to an upright JPEG', () async {
    final png = img.Image(width: 30, height: 10);
    img.fill(png, color: img.ColorRgb8(200, 30, 30));
    final src = File(p.join(tmp.path, 'leaf.png'))..writeAsBytesSync(img.encodePng(png));
    final stored = await store.import(src.path);
    final bytes = await store.fileFor(stored).readAsBytes();
    expect(PhotoStore.isJpeg(bytes), isTrue);
    final back = img.decodeJpg(bytes)!;
    expect((back.width, back.height), (30, 10));
  });

  test('deleteIfOwned removes only photos the store created', () async {
    final stored = await store.import('test/fixtures/parity/ROYA_P_A_44.jpg');
    final outside = File(p.join(tmp.path, 'outside.jpg'))..writeAsBytesSync([1, 2, 3]);
    await store.deleteIfOwned(outside.path); // legacy absolute path: untouched
    await store.deleteIfOwned('../outside.jpg'); // not inside photos/: untouched
    expect(outside.existsSync(), isTrue);
    await store.deleteIfOwned(stored);
    expect(store.fileFor(stored).existsSync(), isFalse);
  });

  test('legacy absolute paths resolve unchanged', () {
    expect(store.fileFor('/data/user/0/x/cache/a.jpg').path, '/data/user/0/x/cache/a.jpg');
  });
}
