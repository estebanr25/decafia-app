import 'dart:async';
import 'dart:io';
import 'dart:ui' show Rect;

import 'package:decafia_app/app_info.dart';
import 'package:decafia_app/ml/detection.dart';
import 'package:decafia_app/ml/model_info.dart';
import 'package:decafia_app/models/diagnosis.dart';
import 'package:decafia_app/providers/diagnosis_provider.dart';
import 'package:decafia_app/services/database_service.dart';
import 'package:decafia_app/services/location_service.dart';
import 'package:decafia_app/services/ml_service.dart';
import 'package:decafia_app/services/photo_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class FakeAnalyzer implements ImageAnalyzer {
  FakeAnalyzer(this.result);
  MlResult result;
  int calls = 0;

  @override
  Future<MlResult> analyze(String imagePath) async {
    calls++;
    return result;
  }
}

MlSuccess success(List<Detection> detections) => MlSuccess(
  DetectionResult(detections: detections, imageWidth: 960, imageHeight: 512, preprocessMs: 120, inferenceMs: 1500),
);

const photo = 'test/fixtures/parity/ROYA_P_A_44.jpg';

/// Waits for real async work (sqflite FFI runs in another isolate).
Future<void> eventually(Future<bool> Function() condition) async {
  for (var i = 0; i < 100; i++) {
    if (await condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  fail('condition not met within 2 s');
}

void main() {
  sqfliteFfiInit();
  late Directory tmp;
  late DatabaseService db;
  late PhotoStore photos;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('decafia_provider_');
    db = DatabaseService(factory: databaseFactoryFfi, path: p.join(tmp.path, 'd.db'));
    photos = PhotoStore(baseDir: Directory(p.join(tmp.path, 'docs')));
  });

  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  DiagnosisProvider make(FakeAnalyzer ml, {Duration grace = const Duration(milliseconds: 100)}) =>
      DiagnosisProvider(db: db, photos: photos, ml: ml, locationGrace: grace);

  test('a successful analysis is saved at once with model metadata and its own photo copy', () async {
    final provider = make(
      FakeAnalyzer(
        success(const [
          Detection(cls: 0, conf: 0.84, box: Rect.fromLTRB(1, 2, 30, 40)),
          Detection(cls: 0, conf: 0.66, box: Rect.fromLTRB(100, 2, 130, 40)),
        ]),
      ),
    );
    final outcome = await provider.analyzeAndSave(photo, location: Future.value(const GeoPoint(6.47, -73.26)));

    final saved = (outcome as AnalysisSaved).diagnosis;
    expect(saved.id, isNotNull);
    expect(saved.disease, 'roya');
    expect(saved.confidence, 0.84);
    expect(saved.countsByClass, {'roya': 2});
    expect((saved.modelId, saved.modelSha), (ModelInfo.id, ModelInfo.sha256));
    expect((saved.inferenceMs, saved.appVersion), (1500, kAppVersion));
    expect((saved.latitude, saved.longitude), (6.47, -73.26));
    expect(photos.fileFor(saved.imagePath).existsSync(), isTrue);
    expect(saved.imagePath, isNot(photo), reason: 'never the picker cache path');

    expect(provider.history.single.id, saved.id);
    expect((await db.getAllDiagnoses()).single.detections, hasLength(2));
    expect(provider.state, AnalysisState.idle);
  });

  test('"Sin detecciones" is a saved result, not an error', () async {
    final provider = make(FakeAnalyzer(success(const [])));
    final saved = (await provider.analyzeAndSave(photo) as AnalysisSaved).diagnosis;
    expect(saved.disease, kNoDetection);
    expect(saved.isNoDetection, isTrue);
    expect(provider.noDetectionCount, 1);
    expect(provider.classStats, isEmpty, reason: 'no_detection is not a disease');
  });

  test('a failure saves nothing and keeps no photo', () async {
    final provider = make(FakeAnalyzer(MlFailure(MlFailureMode.timeout, 'slow')));
    final outcome = await provider.analyzeAndSave(photo);
    expect(outcome, isA<AnalysisFailed>());
    expect((outcome as AnalysisFailed).mode, MlFailureMode.timeout);
    expect(provider.history, isEmpty);
    expect(await db.getAllDiagnoses(), isEmpty);
    expect(Directory(p.join(tmp.path, 'docs', 'photos')).existsSync(), isFalse);
    expect(provider.lastFailure, MlFailureMode.timeout);
  });

  test('a slow GPS fix does not delay the result and is attached afterwards', () async {
    final provider = make(FakeAnalyzer(success(const [])));
    final fix = Completer<GeoPoint?>();
    final saved = (await provider.analyzeAndSave(photo, location: fix.future) as AnalysisSaved).diagnosis;
    expect(saved.hasLocation, isFalse);

    fix.complete(const GeoPoint(6.45, -73.22));
    await eventually(() async => (await db.getDiagnosis(saved.id!))!.hasLocation);
    expect((await db.getDiagnosis(saved.id!))!.longitude, -73.22);
    await eventually(() async => provider.byId(saved.id!)!.latitude == 6.45);
  });

  test('undo (delete) removes the row and the copied photo', () async {
    final provider = make(
      FakeAnalyzer(success(const [Detection(cls: 2, conf: 0.9, box: Rect.fromLTRB(0, 0, 10, 10))])),
    );
    final saved = (await provider.analyzeAndSave(photo) as AnalysisSaved).diagnosis;
    final file = photos.fileFor(saved.imagePath);
    await provider.deleteDiagnosis(saved);
    expect(file.existsSync(), isFalse);
    expect(provider.history, isEmpty);
    expect(await db.getAllDiagnoses(), isEmpty);
  });

  test('a late GPS fix for a diagnosis that was undone is ignored', () async {
    final provider = make(FakeAnalyzer(success(const [])));
    final fix = Completer<GeoPoint?>();
    final saved = (await provider.analyzeAndSave(photo, location: fix.future) as AnalysisSaved).diagnosis;
    await provider.deleteDiagnosis(saved);
    fix.complete(const GeoPoint(6.45, -73.22));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(await db.getAllDiagnoses(), isEmpty);
  });

  test('class stats count diagnoses per class and include legacy rows', () async {
    final provider = make(
      FakeAnalyzer(
        success(const [
          Detection(cls: 0, conf: 0.8, box: Rect.fromLTRB(0, 0, 10, 10)),
          Detection(cls: 1, conf: 0.7, box: Rect.fromLTRB(20, 0, 30, 10)),
          Detection(cls: 1, conf: 0.6, box: Rect.fromLTRB(40, 0, 50, 10)),
        ]),
      ),
    );
    await provider.analyzeAndSave(photo);
    await db.insertDiagnosis(
      Diagnosis(imagePath: '/old/cache.jpg', disease: 'roya', confidence: 0.9, timestamp: DateTime(2026, 4, 1)),
    );
    await db.insertDiagnosis(
      Diagnosis(imagePath: '/old/cache2.jpg', disease: 'sano', confidence: 0.9, timestamp: DateTime(2026, 4, 2)),
    );
    await provider.loadHistory();
    expect(provider.classStats, {'roya': 2, 'coco': 1});
    expect(provider.noDetectionCount, 1);
  });

  test('history delete with undo keeps the photo until committed, and restores the same row', () async {
    final provider = make(FakeAnalyzer(success(const [Detection(cls: 0, conf: 0.8, box: Rect.fromLTRB(1, 1, 9, 9))])));
    final saved = (await provider.analyzeAndSave(photo) as AnalysisSaved).diagnosis;
    final file = photos.fileFor(saved.imagePath);

    await provider.removeWithUndo(saved);
    expect(provider.history, isEmpty);
    expect(await db.getDiagnosis(saved.id!), isNull);
    expect(file.existsSync(), isTrue, reason: 'photo kept during the undo window');

    await provider.undoRemoval(saved);
    expect(provider.history.single.id, saved.id);
    expect((await db.getDiagnosis(saved.id!))!.detections.single.cls, 0);
    await provider.commitRemoval(saved); // restored: must not delete the photo
    expect(file.existsSync(), isTrue);

    await provider.removeWithUndo(saved);
    await provider.commitRemoval(saved);
    expect(file.existsSync(), isFalse);
  });

  test('start-up sweep removes only photos no row references', () async {
    final provider = make(FakeAnalyzer(success(const [])));
    final saved = (await provider.analyzeAndSave(photo) as AnalysisSaved).diagnosis;
    final orphan = File(p.join(tmp.path, 'docs', PhotoStore.folder, 'orphan.jpg'))..writeAsBytesSync([0xFF, 0xD8]);
    await provider.sweepOrphanPhotos();
    expect(orphan.existsSync(), isFalse);
    expect(photos.fileFor(saved.imagePath).existsSync(), isTrue);
  });

  test('stats for the last 30 days include "Sin detecciones"', () async {
    await db.insertDiagnosis(
      Diagnosis(
        imagePath: '/old/a.jpg',
        disease: 'roya',
        confidence: 0.9,
        timestamp: DateTime.now().subtract(const Duration(days: 40)),
      ),
    );
    final provider = make(FakeAnalyzer(success(const [])));
    await provider.loadHistory();
    await provider.analyzeAndSave(photo);
    final stats = provider.statsSince(DateTime.now().subtract(const Duration(days: 30)));
    expect(stats, {'roya': 0, 'coco': 0, 'minador': 0, kNoDetection: 1});
  });
}
