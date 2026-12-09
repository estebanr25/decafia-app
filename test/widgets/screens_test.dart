import 'dart:io';

import 'package:decafia_app/copy/strings.dart';
import 'package:decafia_app/ml/detection.dart';
import 'package:decafia_app/ml/model_info.dart';
import 'package:decafia_app/models/diagnosis.dart';
import 'package:decafia_app/providers/diagnosis_provider.dart';
import 'package:decafia_app/screens/about_screen.dart';
import 'package:decafia_app/screens/guide_screen.dart';
import 'package:decafia_app/screens/history_screen.dart';
import 'package:decafia_app/screens/home_screen.dart';
import 'package:decafia_app/screens/onboarding_screen.dart';
import 'package:decafia_app/services/database_service.dart';
import 'package:decafia_app/services/photo_store.dart';
import 'package:decafia_app/services/share_service.dart';
import 'package:decafia_app/theme/app_theme.dart';
import 'package:decafia_app/widgets/diagnosis_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late Directory tmp;
  late DatabaseService db;
  late DiagnosisProvider provider;

  setUpAll(() => initializeDateFormatting('es'));

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('decafia_screens_');
    PhotoStore.instance = PhotoStore(baseDir: tmp);
    db = DatabaseService(factory: databaseFactoryFfi, path: p.join(tmp.path, 'd.db'));
    provider = DiagnosisProvider(db: db, photos: PhotoStore.instance);
  });

  tearDown(() async {
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  Widget host(Widget child) =>
      ChangeNotifierProvider.value(value: provider, child: MaterialApp(theme: AppTheme.light, home: child));

  Diagnosis v2(String notes, List<Detection> dets, {DateTime? at}) => Diagnosis(
    imagePath: 'photos/none.jpg',
    disease: dets.isEmpty ? kNoDetection : dets.first.classKey,
    confidence: dets.isEmpty ? 0 : dets.first.conf,
    timestamp: at ?? DateTime.now(),
    notes: notes,
    detections: dets,
    imageWidth: 100,
    imageHeight: 100,
    modelId: ModelInfo.id,
    inferenceMs: 1800,
  );

  Future<void> seed() async {
    await tester_insert(db, v2('lote 3', const [Detection(cls: 0, conf: 0.84, box: Rect.fromLTRB(1, 1, 9, 9))]));
    await tester_insert(db, v2('lote 7', const [Detection(cls: 1, conf: 0.91, box: Rect.fromLTRB(1, 1, 9, 9))]));
    await tester_insert(db, v2('', const []));
    await provider.loadHistory();
  }

  testWidgets('home with no analyses shows the empty states and the three classes', (tester) async {
    await tester.pumpWidget(host(HomeScreen(onSelectTab: (_) {})));
    expect(find.text(S.homeHeroTitle), findsOneWidget);
    await tester.scrollUntilVisible(find.text(S.homeEmptyTitle), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text(S.homeStatsEmpty), findsOneWidget);
    await tester.scrollUntilVisible(find.text(S.homeHeroTitle), -300, scrollable: find.byType(Scrollable).first);
    for (final name in ['Roya', 'Picudo', 'Minador']) {
      expect(find.text(name), findsWidgets);
    }
  });

  testWidgets('history filters by class and searches notes', (tester) async {
    await tester.runAsync(seed);
    await tester.pumpWidget(host(const HistoryScreen()));
    await tester.pump();
    expect(find.text(S.historyToday), findsOneWidget);
    Finder card(String notes) => find.widgetWithText(DiagnosisCard, notes);
    expect(card('lote 3'), findsOneWidget);
    expect(card('lote 7'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterChip, 'Picudo'));
    await tester.pump();
    expect(card('lote 7'), findsOneWidget);
    expect(card('lote 3'), findsNothing);

    await tester.tap(find.widgetWithText(FilterChip, S.historyAll));
    await tester.enterText(find.byType(TextField), 'lote 3');
    await tester.pump();
    expect(card('lote 3'), findsOneWidget);
    expect(card('lote 7'), findsNothing);

    await tester.tap(find.widgetWithText(FilterChip, S.noneName));
    await tester.pump();
    expect(find.text(S.historyEmptyFiltered), findsOneWidget);
  });

  testWidgets('guide: approved identities, sources with DOI, no doses', (tester) async {
    await tester.pumpWidget(host(const GuideScreen()));
    expect(find.text('Roya'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Picudo'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('Curculionidae', findRichText: true), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('doi:10.38141/cenbook-0026_25'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.scrollUntilVisible(find.text('Minador'), 300, scrollable: find.byType(Scrollable).first);
    await tester.scrollUntilVisible(find.text(S.disclaimerLong), 300, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining(RegExp(r'\d\s?(g|cc|ml)\s?/\s?L')), findsNothing);
  });

  testWidgets('about shows exactly the model card figures and the full SHA-256', (tester) async {
    await tester.pumpWidget(host(const AboutScreen()));
    await tester.scrollUntilVisible(find.text('0,871'), 300, scrollable: find.byType(Scrollable).first);
    for (final v in ['0,929', '0,734', '0,841', '0,537', '0,962', '0,795', '0,985', '0,871']) {
      expect(find.text(v), findsOneWidget, reason: v);
    }
    expect(find.text(ModelInfo.sha256), findsOneWidget);
  });

  testWidgets('onboarding: next, next, start marks it done', (tester) async {
    SharedPreferences.setMockInitialValues({});
    var done = false;
    await tester.pumpWidget(host(OnboardingScreen(onDone: () => done = true)));
    expect(find.text(S.onb1Title), findsOneWidget);
    await tester.tap(find.text(S.onbNext));
    await tester.pumpAndSettle();
    expect(find.text(S.onb2Title), findsOneWidget);
    await tester.tap(find.text(S.onbNext));
    await tester.pumpAndSettle();
    expect(find.text(S.onbSkip), findsNothing);
    await tester.tap(find.text(S.onbStart));
    await tester.pumpAndSettle();
    expect(done, isTrue);
    expect(await onboardingDone(), isTrue);
  });

  testWidgets('large text (1.6x) does not overflow home, history or guide', (tester) async {
    await tester.runAsync(seed);
    tester.view.physicalSize = const Size(360 * 3, 740 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    for (final screen in <Widget>[HomeScreen(onSelectTab: (_) {}), const HistoryScreen(), const GuideScreen()]) {
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.light,
            builder:
                (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.6)),
                  child: child!,
                ),
            home: screen,
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull, reason: screen.runtimeType.toString());
    }
  });

  test('share text: one line per class with counts, decimal comma and the disclaimer', () {
    final d = v2('', const [
      Detection(cls: 2, conf: 0.93, box: Rect.fromLTRB(0, 0, 1, 1)),
      Detection(cls: 2, conf: 0.71, box: Rect.fromLTRB(0, 0, 1, 1)),
      Detection(cls: 0, conf: 0.6, box: Rect.fromLTRB(0, 0, 1, 1)),
    ], at: DateTime(2026, 12, 9, 7, 30));
    expect(
      shareTextFor(d),
      'DECAF IA · 09/12/2026 07:30\n'
      'Minador: 2 detecciones (confianza máx. 0,93)\n'
      'Roya: 1 detección (confianza máx. 0,60)\n'
      '${S.disclaimerShort}',
    );
  });
}

// ignore: non_constant_identifier_names
Future<int> tester_insert(DatabaseService db, Diagnosis d) => db.insertDiagnosis(d);
