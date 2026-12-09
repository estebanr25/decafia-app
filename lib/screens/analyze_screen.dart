import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../copy/strings.dart';
import '../providers/diagnosis_provider.dart';
import '../services/location_service.dart';
import '../services/ml_service.dart';
import '../theme/tokens.dart';
import '../widgets/location_permission.dart';
import '../widgets/scan_line.dart';
import 'result_screen.dart';

final _picker = ImagePicker();

/// Entry point of the main action: asks camera or gallery, then opens the
/// preview. Used by the "Analizar hoja" button everywhere.
Future<void> startAnalysis(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder:
        (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Tokens.s4, 0, Tokens.s4, Tokens.s4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(S.analyzeSourceTitle, style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: Tokens.s4),
                SizedBox(
                  height: Tokens.touchPrimary,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.pop(ctx, ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text(S.analyzeCamera),
                  ),
                ),
                const SizedBox(height: Tokens.s3),
                SizedBox(
                  height: Tokens.touchPrimary,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(ctx, ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text(S.analyzeGallery),
                  ),
                ),
              ],
            ),
          ),
        ),
  );
  if (source == null || !context.mounted) return;
  final picked = await _pick(source);
  if (picked == null || !context.mounted) return;
  await Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => AnalyzeScreen(initialPath: picked, source: source)));
}

Future<String?> _pick(ImageSource source) async {
  final picked = await _picker.pickImage(source: source, imageQuality: 85, maxWidth: 1024, maxHeight: 1024);
  return picked?.path;
}

/// Preview of the chosen photo, then the analysis. On success it is
/// replaced by the result (already saved); on failure it says so and keeps
/// the photo so the user can retry or take another.
class AnalyzeScreen extends StatefulWidget {
  const AnalyzeScreen({super.key, required this.initialPath, required this.source});

  final String initialPath;
  final ImageSource source;

  @override
  State<AnalyzeScreen> createState() => _AnalyzeScreenState();
}

class _AnalyzeScreenState extends State<AnalyzeScreen> {
  late String _path = widget.initialPath;
  AnalysisFailed? _failure;
  bool _running = false;

  Future<void> _retake() async {
    final picked = await _pick(widget.source);
    if (picked != null && mounted) {
      setState(() {
        _path = picked;
        _failure = null;
      });
    }
  }

  Future<void> _analyze() async {
    setState(() {
      _running = true;
      _failure = null;
    });
    final provider = context.read<DiagnosisProvider>();
    final allowed = await locationAllowedQuietly(context);
    final location = allowed ? LocationService.currentPosition() : null;
    final outcome = await provider.analyzeAndSave(_path, location: location);
    if (!mounted) return;
    switch (outcome) {
      case AnalysisSaved(:final diagnosis):
        await Navigator.of(
          context,
        ).pushReplacement(MaterialPageRoute(builder: (_) => ResultScreen(diagnosis: diagnosis, isNew: true)));
      case AnalysisFailed():
        setState(() {
          _running = false;
          _failure = outcome;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return PopScope(
      canPop: !_running,
      child: Scaffold(
        backgroundColor: Tokens.ink,
        appBar: AppBar(
          backgroundColor: Tokens.ink,
          foregroundColor: Tokens.paper,
          iconTheme: const IconThemeData(color: Tokens.paper),
          titleTextStyle: tt.titleLarge?.copyWith(color: Tokens.paper),
          title: const Text(S.ctaAnalyze),
          automaticallyImplyLeading: !_running,
        ),
        body: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(File(_path), fit: BoxFit.contain, gaplessPlayback: true),
                  if (_running) const ScanLine(),
                ],
              ),
            ),
            Container(
              color: Tokens.paper,
              padding: const EdgeInsets.fromLTRB(Tokens.s4, Tokens.s4, Tokens.s4, Tokens.s4),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_failure != null) ...[
                      _FailureNote(failure: _failure!),
                      const SizedBox(height: Tokens.s3),
                    ] else
                      Padding(
                        padding: const EdgeInsets.only(bottom: Tokens.s3),
                        child: Text(
                          _running ? S.analyzeRunning : S.analyzeHint,
                          style: tt.bodyMedium?.copyWith(color: Tokens.ink2),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: Tokens.touchPrimary,
                            child: OutlinedButton(
                              onPressed: _running ? null : _retake,
                              child: const Text(S.analyzeRetake),
                            ),
                          ),
                        ),
                        const SizedBox(width: Tokens.s3),
                        Expanded(
                          flex: 2,
                          child: SizedBox(
                            height: Tokens.touchPrimary,
                            child: FilledButton.icon(
                              onPressed: _running ? null : _analyze,
                              icon:
                                  _running
                                      ? const SizedBox.square(
                                        dimension: 20,
                                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Tokens.ink2),
                                      )
                                      : const Icon(Icons.center_focus_strong_outlined),
                              label: Text(_running ? S.analyzeRunning : S.ctaAnalyze),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Honest failure state: nothing was saved and no numbers are shown.
class _FailureNote extends StatelessWidget {
  const _FailureNote({required this.failure});

  final AnalysisFailed failure;

  @override
  Widget build(BuildContext context) {
    final (title, body) = switch (failure.mode) {
      MlFailureMode.timeout => (S.failTimeoutTitle, S.failTimeoutBody),
      MlFailureMode.inferenceError => (S.failErrorTitle, S.failErrorBody),
      MlFailureMode.modelMissing => (S.failModelTitle, S.failModelBody),
    };
    final tt = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(Tokens.s3),
        decoration: const BoxDecoration(
          color: Tokens.dangerSurface,
          border: Border(left: BorderSide(color: Tokens.danger, width: 3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: tt.titleSmall?.copyWith(color: const Color(0xFF5C1010))),
            const SizedBox(height: 2),
            Text(body, style: tt.bodyMedium?.copyWith(color: const Color(0xFF5C1010))),
          ],
        ),
      ),
    );
  }
}
