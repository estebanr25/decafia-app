import 'dart:io';

import 'package:decafia_app/ml/detection.dart';
import 'package:decafia_app/models/diagnosis.dart';
import 'package:decafia_app/providers/diagnosis_provider.dart';
import 'package:decafia_app/screens/result_screen.dart';
import 'package:decafia_app/services/database_service.dart';
import 'package:decafia_app/services/photo_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late Directory tmp;
  late DiagnosisProvider provider;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('decafia_ui_');
    PhotoStore.instance = PhotoStore(baseDir: tmp);
    provider = DiagnosisProvider(
      db: DatabaseService(factory: databaseFactoryFfi, path: p.join(tmp.path, 'd.db')),
      photos: PhotoStore.instance,
    );
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  Widget host(Diagnosis d, {bool isNew = false}) => ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(home: ResultScreen(diagnosis: d, isNew: isNew)),
      );

  Diagnosis v2(List<Detection> detections) => Diagnosis(
        id: 1,
        imagePath: 'photos/missing.jpg',
        disease: detections.isEmpty ? kNoDetection : detections.first.classKey,
        confidence: detections.isEmpty ? 0 : detections.first.conf,
        timestamp: DateTime(2026, 12, 7, 9, 5),
        detections: detections,
        modelId: 'decafia_grouped_v1',
        inferenceMs: 2100,
      );

  testWidgets('new result with detections: counts, confidence, undo, no save button', (tester) async {
    await tester.pumpWidget(host(
        v2(const [
          Detection(cls: 1, conf: 0.87, box: Rect.fromLTRB(0, 0, 10, 10)),
          Detection(cls: 1, conf: 0.70, box: Rect.fromLTRB(20, 0, 30, 10)),
          Detection(cls: 0, conf: 0.55, box: Rect.fromLTRB(40, 0, 50, 10)),
        ]),
        isNew: true));
    await tester.pump();
    expect(find.text('2 detecciones'), findsOneWidget);
    expect(find.text('1 detección'), findsOneWidget);
    expect(find.text('0,87'), findsOneWidget);
    expect(find.text('Deshacer'), findsOneWidget);
    expect(find.textContaining('Guardar diagnóstico'), findsNothing);
    expect(find.textContaining('Probabilidad'), findsNothing);
    expect(find.text('La foto ya no está disponible.'), findsOneWidget);
    expect(find.text('Herramienta de apoyo. No reemplaza la revisión de un técnico.'), findsOneWidget);
  });

  testWidgets('no detections is a first-class result', (tester) async {
    await tester.pumpWidget(host(v2(const [])));
    expect(find.text('Sin detecciones'), findsOneWidget);
    expect(find.textContaining('Planta sana'), findsNothing);
    expect(find.textContaining('no confirma que la planta esté sana'), findsOneWidget);
    expect(find.text('Deshacer'), findsNothing);
  });

  testWidgets('legacy rows show the "modelo anterior" badge and no fake counts', (tester) async {
    await tester.pumpWidget(host(Diagnosis(
      id: 2,
      imagePath: '/old/cache.jpg',
      disease: 'sano',
      confidence: 0.9,
      timestamp: DateTime(2026, 4, 1),
      latitude: kLegacyFallbackLat,
      longitude: kLegacyFallbackLon,
    )));
    expect(find.text('modelo anterior'), findsOneWidget);
    expect(find.text('Sin detecciones'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^\d+ detecci')), findsNothing);
    await tester.scrollUntilVisible(find.text('Ubicación no real'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Ubicación no real'), findsOneWidget);
  });
}
