import 'dart:io';
import 'dart:ui' show Rect;

import 'package:decafia_app/ml/detection.dart';
import 'package:decafia_app/models/diagnosis.dart';
import 'package:decafia_app/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Exact v1 schema shipped in app 1.0.0 (lib/services/database_service.dart @ main).
const _v1Schema = '''
  CREATE TABLE diagnoses (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    imagePath TEXT NOT NULL,
    disease TEXT NOT NULL,
    confidence REAL NOT NULL,
    latitude REAL,
    longitude REAL,
    timestamp TEXT NOT NULL,
    notes TEXT NOT NULL DEFAULT ''
  )
''';

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;
  late Directory tmp;
  late String path;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('decafia_db_');
    path = '${tmp.path}/decafia.db';
  });

  tearDown(() async => tmp.delete(recursive: true));

  Future<void> seedV1() async {
    final db = await factory.openDatabase(path,
        options: OpenDatabaseOptions(version: 1, onCreate: (db, _) => db.execute(_v1Schema)));
    // What the old app could have stored: a 'roya' row with the El Socorro
    // fallback point, a 'sano' row (old 4-class model) and a no-detection row.
    await db.insert('diagnoses', {
      'imagePath': '/data/user/0/com.decafia.decafia_app/cache/image_picker123.jpg',
      'disease': 'roya', 'confidence': 0.91, 'latitude': kLegacyFallbackLat,
      'longitude': kLegacyFallbackLon, 'timestamp': '2026-04-10T09:30:00.000', 'notes': 'lote 3',
    });
    await db.insert('diagnoses', {
      'imagePath': '/cache/b.jpg', 'disease': 'sano', 'confidence': 0.88,
      'latitude': 6.47, 'longitude': -73.26, 'timestamp': '2026-04-11T10:00:00.000', 'notes': '',
    });
    await db.insert('diagnoses', {
      'imagePath': '/cache/c.jpg', 'disease': 'no_detection', 'confidence': 0.0,
      'latitude': null, 'longitude': null, 'timestamp': '2026-09-12T08:00:00.000', 'notes': '',
    });
    await db.close();
  }

  test('v1 -> v2 keeps every legacy row and marks it legacy_v0', () async {
    await seedV1();
    final service = DatabaseService(factory: factory, path: path);
    final db = await service.database;
    expect(await db.getVersion(), DatabaseService.schemaVersion);

    final columns = (await db.rawQuery('PRAGMA table_info(diagnoses)')).map((r) => r['name']).toSet();
    expect(columns, containsAll(['detections', 'imageWidth', 'imageHeight', 'modelId', 'modelSha', 'inferenceMs', 'appVersion']));

    final rows = await service.getAllDiagnoses();
    expect(rows, hasLength(3));
    for (final d in rows) {
      expect(d.modelId, kLegacyModelId);
      expect(d.isLegacy, isTrue);
      expect(d.detections, isEmpty);
    }
    final roya = rows.firstWhere((d) => d.disease == 'roya');
    expect(roya.notes, 'lote 3');
    expect(roya.confidence, 0.91);
    expect(roya.hasLegacyFallbackLocation, isTrue);
    expect(roya.countsByClass, {'roya': 1});
    expect(roya.isNoDetection, isFalse);

    final sano = rows.firstWhere((d) => d.disease == 'sano');
    expect(sano.isNoDetection, isTrue, reason: 'healthy is not a model class');
    expect(sano.displayKey, kNoDetection);
    expect(sano.hasLegacyFallbackLocation, isFalse);
    expect(await service.countFallbackCoordinateRows(), 1);
    await service.close();
  });

  test('fresh install creates v2 and round-trips a new diagnosis', () async {
    final service = DatabaseService(factory: factory, path: path);
    final d = Diagnosis(
      imagePath: 'photos/1.jpg',
      disease: 'coco',
      confidence: 0.87,
      timestamp: DateTime(2026, 12, 7, 11, 30),
      detections: const [
        Detection(cls: 1, conf: 0.87, box: Rect.fromLTRB(10, 20, 110, 220)),
        Detection(cls: 1, conf: 0.61, box: Rect.fromLTRB(300, 40, 360, 90)),
        Detection(cls: 0, conf: 0.55, box: Rect.fromLTRB(5, 5, 15, 15)),
      ],
      imageWidth: 960,
      imageHeight: 704,
      modelId: 'decafia_grouped_v1',
      modelSha: '3fe3e5d9',
      inferenceMs: 1840,
      appVersion: '1.0.0+1',
    );
    final id = await service.insertDiagnosis(d);
    final back = (await service.getDiagnosis(id))!;
    expect(back.isLegacy, isFalse);
    expect(back.detections, hasLength(3));
    expect(back.detections.first.box, const Rect.fromLTRB(10, 20, 110, 220));
    expect(back.countsByClass, {'coco': 2, 'roya': 1});
    expect(back.maxConfByClass.keys.first, 'coco');
    expect((back.imageWidth, back.imageHeight, back.inferenceMs), (960, 704, 1840));

    await service.updateNotes(id, 'cerca a la quebrada');
    await service.updateLocation(id, 6.47, -73.26);
    final edited = (await service.getDiagnosis(id))!;
    expect(edited.notes, 'cerca a la quebrada');
    expect(edited.hasLocation, isTrue);

    await service.deleteDiagnosis(id);
    expect(await service.getAllDiagnoses(), isEmpty);
    await service.close();
  });

  test('a v1 database reopened twice is migrated only once', () async {
    await seedV1();
    final a = DatabaseService(factory: factory, path: path);
    await a.getAllDiagnoses();
    await a.close();
    final b = DatabaseService(factory: factory, path: path);
    expect(await b.getAllDiagnoses(), hasLength(3));
    await b.close();
  });
}
