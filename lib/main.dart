import 'package:animations/animations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'copy/strings.dart';
import 'providers/diagnosis_provider.dart';
import 'screens/onboarding_screen.dart';
import 'screens/shell.dart';
import 'services/database_service.dart';
import 'services/photo_store.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  _registerFontLicenses();
  await initializeDateFormatting('es');
  await DatabaseService.instance.database; // opens and migrates SQLite
  await PhotoStore.instance.init();
  final provider = DiagnosisProvider();
  await provider.loadHistory();
  await provider.sweepOrphanPhotos();
  final showOnboarding = !await onboardingDone();
  runApp(ChangeNotifierProvider.value(value: provider, child: DecafIaApp(showOnboarding: showOnboarding)));
}

void _registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final (family, file) in const [
      ('Archivo', 'Archivo-OFL.txt'),
      ('IBM Plex Mono', 'IBMPlexMono-OFL.txt'),
      ('Source Serif 4', 'SourceSerif4-OFL.txt'),
    ]) {
      final text = await rootBundle.loadString('assets/fonts/licenses/$file');
      yield LicenseEntryWithLineBreaks([family], text);
    }
  });
}

class DecafIaApp extends StatefulWidget {
  const DecafIaApp({super.key, this.showOnboarding = false});

  final bool showOnboarding;

  @override
  State<DecafIaApp> createState() => _DecafIaAppState();
}

class _DecafIaAppState extends State<DecafIaApp> {
  late bool _onboarding = widget.showOnboarding;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: S.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light.copyWith(
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: SharedAxisPageTransitionsBuilder(
              transitionType: SharedAxisTransitionType.horizontal,
              fillColor: Color(0xFFF2F4F1),
            ),
          },
        ),
      ),
      locale: const Locale('es', 'CO'),
      supportedLocales: const [Locale('es', 'CO'), Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: _onboarding ? OnboardingScreen(onDone: () => setState(() => _onboarding = false)) : const AppShell(),
    );
  }
}
