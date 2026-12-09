// Renders key screens with the bundled fonts to build/screens/*.png for a
// visual check. Not part of the normal suite: run with
//   SCREENSHOTS=1 flutter test test/screenshots
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:decafia_app/content/leaf_classes.dart';
import 'package:decafia_app/ml/detection.dart';
import 'package:decafia_app/ml/model_info.dart';
import 'package:decafia_app/models/diagnosis.dart';
import 'package:decafia_app/providers/diagnosis_provider.dart';
import 'package:decafia_app/screens/about_screen.dart';
import 'package:decafia_app/screens/guide_screen.dart';
import 'package:decafia_app/screens/history_screen.dart';
import 'package:decafia_app/screens/home_screen.dart';
import 'package:decafia_app/screens/onboarding_screen.dart';
import 'package:decafia_app/screens/photo_viewer_screen.dart';
import 'package:decafia_app/screens/result_screen.dart';
import 'package:decafia_app/services/database_service.dart';
import 'package:decafia_app/services/photo_store.dart';
import 'package:decafia_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _enabled = Platform.environment['SCREENSHOTS'] == '1';

Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await loader.load();
  }

  await family('Archivo', [
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) 'assets/fonts/Archivo-$w.ttf',
  ]);
  await family('ArchivoDisplay', ['assets/fonts/ArchivoDisplay-Bold.ttf', 'assets/fonts/ArchivoDisplay-ExtraBold.ttf']);
  await family('IBMPlexMono', ['assets/fonts/IBMPlexMono-Regular.ttf', 'assets/fonts/IBMPlexMono-Medium.ttf']);
  await family('SourceSerif4', ['assets/fonts/SourceSerif4-Italic.ttf']);
  // Walk up from the test runner binary to the Flutter SDK's material fonts.
  var dir = File(Platform.resolvedExecutable).parent;
  while (!File('${dir.path}/material_fonts/MaterialIcons-Regular.otf').existsSync() && dir.parent.path != dir.path) {
    dir = dir.parent;
  }
  await family('MaterialIcons', ['${dir.path}/material_fonts/MaterialIcons-Regular.otf']);
}

void main() {
  sqfliteFfiInit();
  late Directory tmp;
  late DatabaseService db;
  late DiagnosisProvider provider;
  late Diagnosis coco;

  setUpAll(() async {
    if (!_enabled) return;
    await _loadFonts();
    await initializeDateFormatting('es');
    Directory('build/screens').createSync(recursive: true);
  });

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('decafia_shots_');
    PhotoStore.instance = PhotoStore(baseDir: tmp);
    db = DatabaseService(factory: databaseFactoryFfi, path: p.join(tmp.path, 'd.db'));
    provider = DiagnosisProvider(db: db, photos: PhotoStore.instance);
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  Future<Diagnosis> addFixture(String name, {String notes = '', Duration ago = Duration.zero}) async {
    final json = jsonDecode(File('test/fixtures/parity/$name.json').readAsStringSync()) as Map<String, dynamic>;
    final dir = Directory(p.join(tmp.path, PhotoStore.folder))..createSync(recursive: true);
    File('test/fixtures/parity/$name.jpg').copySync(p.join(dir.path, '$name.jpg'));
    final dets = [
      for (final b in (json['boxes'] as List).cast<Map<String, dynamic>>())
        Detection(
          cls: b['cls'] as int,
          conf: (b['conf'] as num).toDouble(),
          box: Rect.fromLTRB(
            (b['x1'] as num).toDouble(),
            (b['y1'] as num).toDouble(),
            (b['x2'] as num).toDouble(),
            (b['y2'] as num).toDouble(),
          ),
        ),
    ]..sort((a, b) => b.conf.compareTo(a.conf));
    final d = Diagnosis(
      imagePath: p.join(PhotoStore.folder, '$name.jpg'),
      disease: dets.isEmpty ? kNoDetection : dets.first.classKey,
      confidence: dets.isEmpty ? 0 : dets.first.conf,
      timestamp: DateTime.now().subtract(ago),
      notes: notes,
      detections: dets,
      imageWidth: json['width'] as int,
      imageHeight: json['height'] as int,
      modelId: ModelInfo.id,
      inferenceMs: 2140,
      latitude: 6.4685,
      longitude: -73.2593,
    );
    return d.copyWith(id: await db.insertDiagnosis(d));
  }

  Future<void> seed() async {
    await addFixture('MINADOR_15', notes: 'Lote La Cumbre', ago: const Duration(days: 2));
    await addFixture('ROYA_MA_20', notes: 'Lote 3, cerca de la quebrada', ago: const Duration(days: 1, hours: 2));
    await addFixture('SANAS_SOCORRO_109', ago: const Duration(hours: 3));
    coco = await addFixture('COCO_M_A_16', notes: 'Lote 7', ago: const Duration(minutes: 20));
    await provider.loadHistory();
  }

  Future<void> shoot(WidgetTester tester, String name, Widget screen, {List<String> precache = const []}) async {
    tester.view.physicalSize = const Size(393 * 2.5, 852 * 2.5);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    Widget app(Widget home) => ChangeNotifierProvider.value(
      value: provider,
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: AppTheme.light, home: home),
      ),
    );
    // Decode images outside fake async first; a load started inside the
    // fake zone would never complete while we wait in runAsync.
    await tester.pumpWidget(app(const SizedBox()));
    await tester.runAsync(() async {
      final ctx = key.currentContext!;
      for (final path in precache) {
        await precacheImage(FileImage(File(path)), ctx);
        await precacheImage(ResizeImage(FileImage(File(path)), width: 192), ctx);
      }
      for (final c in kLeafClasses) {
        await precacheImage(AssetImage(c.photoAsset), ctx);
        await precacheImage(ResizeImage(AssetImage(c.photoAsset), width: 360), ctx);
      }
    });
    await tester.pumpWidget(app(screen));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('build/screens/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  String photo(String name) => p.join(tmp.path, PhotoStore.folder, '$name.jpg');

  testWidgets('01 onboarding', (t) => shoot(t, '01_onboarding', OnboardingScreen(onDone: () {})), skip: !_enabled);

  testWidgets('02 home', (t) async {
    await t.runAsync(seed);
    await shoot(
      t,
      '02_home',
      HomeScreen(onSelectTab: (_) {}),
      precache: [
        for (final n in ['COCO_M_A_16', 'SANAS_SOCORRO_109', 'ROYA_MA_20']) photo(n),
      ],
    );
  }, skip: !_enabled);

  testWidgets('03 result', (t) async {
    await t.runAsync(seed);
    await shoot(t, '03_result', ResultScreen(diagnosis: coco), precache: [photo('COCO_M_A_16')]);
  }, skip: !_enabled);

  testWidgets('04 viewer', (t) async {
    await t.runAsync(seed);
    await shoot(t, '04_viewer', PhotoViewerScreen(diagnosis: coco), precache: [photo('COCO_M_A_16')]);
  }, skip: !_enabled);

  testWidgets('05 history', (t) async {
    await t.runAsync(seed);
    await shoot(
      t,
      '05_history',
      const HistoryScreen(),
      precache: [
        for (final n in ['COCO_M_A_16', 'SANAS_SOCORRO_109', 'ROYA_MA_20', 'MINADOR_15']) photo(n),
      ],
    );
  }, skip: !_enabled);

  testWidgets('06 guide', (t) => shoot(t, '06_guide', const GuideScreen()), skip: !_enabled);

  testWidgets('07 about', (t) => shoot(t, '07_about', const AboutScreen()), skip: !_enabled);
}
