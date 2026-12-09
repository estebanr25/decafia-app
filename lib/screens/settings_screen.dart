import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart' show openAppSettings;
import 'package:provider/provider.dart';

import '../app_info.dart';
import '../copy/strings.dart';
import '../ml/model_info.dart';
import '../providers/diagnosis_provider.dart';
import '../services/location_service.dart';
import '../services/ml_service.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/location_permission.dart';
import 'about_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with WidgetsBindingObserver {
  LocationAccess? _access;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshAccess();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from the system settings: the permission may have changed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshAccess();
  }

  Future<void> _refreshAccess() async {
    final a = await LocationService.access();
    if (mounted) setState(() => _access = a);
  }

  Future<void> _activateLocation() async {
    if (_access == LocationAccess.deniedForever) {
      await openAppSettings();
      return;
    }
    await locationAllowedOnRequest(context);
    await _refreshAccess();
  }

  Future<void> _clear(DiagnosisProvider provider) async {
    final n = provider.history.length;
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text(S.historyClearTitle),
            content: Text(S.historyClearBody(n)),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text(S.cancel)),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Tokens.danger),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text(S.historyClearConfirm),
              ),
            ],
          ),
    );
    if (ok != true) return;
    await provider.clearHistory();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(S.historyCleared)));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DiagnosisProvider>();
    final count = provider.history.length;
    final ml = MlService.instance;
    final (modelIcon, modelStatus) =
        ml.initFailure != null
            ? (Icons.error_outline, S.settingsModelMissing)
            : ml.isModelLoaded
            ? (Icons.check_circle_outline, S.settingsModelReady)
            : (Icons.schedule, S.settingsModelPending);
    final (locStatus, canActivate) = switch (_access) {
      LocationAccess.granted => (S.settingsLocOn, false),
      LocationAccess.serviceDisabled => (S.settingsLocGps, false),
      LocationAccess.denied || LocationAccess.deniedForever => (S.settingsLocOff, true),
      null => ('', false),
    };

    Widget section(String t) =>
        Padding(padding: const EdgeInsets.fromLTRB(Tokens.s4, Tokens.s5, Tokens.s4, Tokens.s1), child: Eyebrow(t));

    return Scaffold(
      appBar: AppBar(title: const Text(S.settingsTitle)),
      body: ListView(
        children: [
          section(S.settingsModel),
          ListTile(
            leading: Icon(modelIcon, color: ml.initFailure != null ? Tokens.danger : Tokens.ink2),
            title: Text(ModelInfo.id, style: monoStyle(15)),
            subtitle: Text(modelStatus),
          ),
          section(S.settingsLocation),
          ListTile(
            leading: const Icon(Icons.location_on_outlined),
            title: const Text(S.settingsLocation),
            subtitle: Text(locStatus),
            trailing:
                canActivate ? TextButton(onPressed: _activateLocation, child: const Text(S.settingsLocActivate)) : null,
          ),
          section(S.settingsData),
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: Text(S.settingsSaved(count))),
          ListTile(
            enabled: count > 0,
            leading: Icon(Icons.delete_outline, color: count > 0 ? Tokens.danger : null),
            title: Text(S.settingsClear, style: TextStyle(color: count > 0 ? Tokens.danger : null)),
            onTap: count > 0 ? () => _clear(provider) : null,
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text(S.settingsAbout),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AboutScreen())),
          ),
          Padding(
            padding: const EdgeInsets.all(Tokens.s4),
            child: Text(S.aboutVersion(kAppVersion), style: monoStyle(12, color: Tokens.ink2)),
          ),
        ],
      ),
    );
  }
}
