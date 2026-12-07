import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../providers/diagnosis_provider.dart';
import '../services/location_service.dart';
import '../services/ml_service.dart';
import '../widgets/location_permission.dart';
import 'result_screen.dart';

class DiagnoseScreen extends StatefulWidget {
  const DiagnoseScreen({super.key});

  @override
  State<DiagnoseScreen> createState() => _DiagnoseScreenState();
}

class _DiagnoseScreenState extends State<DiagnoseScreen> {
  File? _selectedImage;
  AnalysisFailed? _failure;
  final _picker = ImagePicker();

  Future<void> _pickImage(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1024,
      maxHeight: 1024,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedImage = File(picked.path);
        _failure = null;
      });
    }
  }

  Future<void> _analyze() async {
    final image = _selectedImage;
    if (image == null) return;
    final provider = context.read<DiagnosisProvider>();
    final location = await _locationForAnalysis();
    if (!mounted) return;

    final outcome = await provider.analyzeAndSave(image.path, location: location);
    if (!mounted) return;
    switch (outcome) {
      case AnalysisSaved(:final diagnosis):
        setState(() => _failure = null);
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ResultScreen(diagnosis: diagnosis, isNew: true)),
        );
        if (mounted) setState(() => _selectedImage = null);
      case AnalysisFailed():
        setState(() => _failure = outcome);
    }
  }

  /// GPS runs in parallel with the model and never blocks it. The system
  /// prompt is only shown after the in-app explanation, and only once.
  Future<Future<GeoPoint?>?> _locationForAnalysis() async {
    final allowed = await locationAllowedQuietly(context);
    return allowed ? LocationService.currentPosition() : null;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DiagnosisProvider>();
    final isAnalyzing = provider.state == AnalysisState.analyzing;
    final color = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(title: const Text('Diagnóstico')),
      body: Column(
        children: [
          if (_failure != null) _FailureBanner(failure: _failure!),
          Expanded(
            child: _selectedImage == null
                ? _buildPlaceholder(color)
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.file(_selectedImage!, fit: BoxFit.contain),
                      if (isAnalyzing)
                        Container(
                          color: Colors.black54,
                          child: const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(color: Colors.white),
                                SizedBox(height: 16),
                                Text('Analizando…', style: TextStyle(color: Colors.white, fontSize: 16)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: isAnalyzing ? null : () => _pickImage(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt),
                        label: const Text('Cámara'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: isAnalyzing ? null : () => _pickImage(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library),
                        label: const Text('Galería'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton.icon(
                    onPressed: (_selectedImage == null || isAnalyzing) ? null : _analyze,
                    icon: const Icon(Icons.search),
                    label: Text(isAnalyzing ? 'Analizando…' : 'Analizar hoja'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceholder(Color color) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.add_photo_alternate_outlined, size: 100, color: color.withAlpha(80)),
          const SizedBox(height: 16),
          Text(
            'Tome o elija una foto\nde una hoja de café',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700, fontSize: 16),
          ),
        ],
      ),
    );
  }
}

/// Honest failure states. Nothing was saved and no numbers are shown.
class _FailureBanner extends StatelessWidget {
  const _FailureBanner({required this.failure});

  final AnalysisFailed failure;

  @override
  Widget build(BuildContext context) {
    final (title, body) = switch (failure.mode) {
      MlFailureMode.timeout => (
          'El análisis tardó demasiado',
          'Cierre otras aplicaciones y vuelva a intentarlo.',
        ),
      MlFailureMode.inferenceError => (
          'No se pudo analizar esta foto',
          'Pruebe con otra foto o vuelva a intentarlo.',
        ),
      MlFailureMode.modelMissing => (
          'El modelo no está disponible',
          'Esta instalación está incompleta. Reinstale la aplicación.',
        ),
    };
    return Container(
      width: double.infinity,
      color: Colors.red.shade50,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: Colors.red.shade800),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red.shade900)),
                const SizedBox(height: 4),
                Text(body, style: TextStyle(color: Colors.red.shade900)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
