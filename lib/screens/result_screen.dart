import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../ml/model_info.dart';
import '../models/diagnosis.dart';
import '../providers/diagnosis_provider.dart';
import '../services/photo_store.dart';
import '../utils/disease_data.dart';
import '../widgets/legacy_badge.dart';

/// Shows one saved diagnosis. Everything on screen comes from the
/// [Diagnosis] (looked up again by id, so a late GPS fix or edited notes
/// appear); nothing is read from the provider's last-analysis state.
///
/// [isNew] = it was just analysed and auto-saved: a "Deshacer" snackbar
/// lets the user discard it. Otherwise the screen is read-only except notes.
class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.diagnosis, this.isNew = false});

  final Diagnosis diagnosis;
  final bool isNew;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  late final TextEditingController _notes =
      TextEditingController(text: widget.diagnosis.notes);
  bool _notesDirty = false;
  bool _discarded = false;

  @override
  void initState() {
    super.initState();
    if (widget.isNew) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showSavedSnackBar());
    }
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  void _showSavedSnackBar() {
    if (!mounted) return;
    // Captured now so "Deshacer" still works if the user already went back.
    final provider = context.read<DiagnosisProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final id = widget.diagnosis.id!;
    messenger.showSnackBar(
      SnackBar(
        content: const Text('Diagnóstico guardado'),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () async {
            if (_discarded) return;
            _discarded = true;
            await provider.deleteDiagnosis(provider.byId(id) ?? widget.diagnosis);
            if (mounted) Navigator.of(context).pop();
            messenger.showSnackBar(const SnackBar(content: Text('Diagnóstico descartado')));
          },
        ),
      ),
    );
  }

  Future<void> _saveNotes(Diagnosis d) async {
    await context.read<DiagnosisProvider>().updateNotes(d.id!, _notes.text.trim());
    if (!mounted) return;
    setState(() => _notesDirty = false);
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Notas guardadas')));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DiagnosisProvider>();
    final d = (widget.diagnosis.id == null ? null : provider.byId(widget.diagnosis.id!)) ??
        widget.diagnosis;
    final key = d.displayKey;
    final info = kDiseaseInfo[key];
    final color = diseaseColor(key);
    final file = PhotoStore.instance.fileFor(d.imagePath);

    return Scaffold(
      appBar: AppBar(title: Text(widget.isNew ? 'Resultado' : 'Diagnóstico guardado')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: file.existsSync()
                ? Image.file(file, width: double.infinity, height: 240, fit: BoxFit.cover)
                : Container(
                    height: 240,
                    color: Colors.grey.shade200,
                    alignment: Alignment.center,
                    child: const Text('La foto ya no está disponible'),
                  ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(DateFormat('dd/MM/yyyy HH:mm').format(d.timestamp),
                  style: TextStyle(color: Colors.grey.shade700)),
              const Spacer(),
              if (d.isLegacy) const LegacyBadge(),
            ],
          ),
          const SizedBox(height: 12),
          if (d.isNoDetection) const _NoDetectionCard() else _DetectionsCard(diagnosis: d, color: color),
          if (d.isLegacy) ...[
            const SizedBox(height: 12),
            Text(
              'Este diagnóstico se hizo con un modelo anterior de la app. '
              'Sus resultados no son comparables con los actuales.',
              style: TextStyle(color: Colors.grey.shade700, height: 1.4),
            ),
          ],
          const SizedBox(height: 16),
          if (info != null && !d.isNoDetection) ...[
            _InfoSection('Descripción', info['description']!),
            _InfoSection('Síntomas', info['symptoms']!),
            _InfoSection('Tratamiento', info['treatment']!),
          ],
          const Divider(),
          _LocationTile(diagnosis: d),
          const Divider(),
          const SizedBox(height: 8),
          Text('Notas', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _notes,
            maxLines: 3,
            onChanged: (v) => setState(() => _notesDirty = v.trim() != d.notes),
            decoration: const InputDecoration(
              hintText: 'Observaciones sobre esta muestra (lote, variedad, fecha…)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: _notesDirty ? () => _saveNotes(d) : null,
              child: const Text('Guardar notas'),
            ),
          ),
          const SizedBox(height: 16),
          if (!d.isLegacy)
            Text(
              'Modelo ${d.modelId} · análisis ${((d.inferenceMs ?? 0) / 1000).toStringAsFixed(1)} s',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
        ],
      ),
    );
  }
}

/// Top class plus one row per detected class: detections after NMS and the
/// highest model confidence.
class _DetectionsCard extends StatelessWidget {
  const _DetectionsCard({required this.diagnosis, required this.color});

  final Diagnosis diagnosis;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final counts = diagnosis.countsByClass;
    final best = diagnosis.maxConfByClass;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withAlpha(20),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withAlpha(80)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final cls in best.keys) ...[
            Row(
              children: [
                Icon(diseaseIcon(cls), color: diseaseColor(cls)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(kDiseaseInfo[cls]?['nameEs'] ?? cls,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
                if (!diagnosis.isLegacy)
                  Text('${counts[cls]} ${counts[cls] == 1 ? 'detección' : 'detecciones'}'),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Expanded(child: Text('Confianza del modelo (máxima)')),
                Text(best[cls]!.toStringAsFixed(2),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontFeatures: [FontFeature.tabularFigures()])),
              ],
            ),
            const SizedBox(height: 4),
            LinearProgressIndicator(
              value: best[cls],
              color: diseaseColor(cls),
              backgroundColor: diseaseColor(cls).withAlpha(40),
              minHeight: 6,
            ),
            if (cls != best.keys.last) const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}

class _LocationTile extends StatelessWidget {
  const _LocationTile({required this.diagnosis});

  final Diagnosis diagnosis;

  @override
  Widget build(BuildContext context) {
    final d = diagnosis;
    if (!d.hasLocation) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.location_off, color: Colors.grey.shade500),
        title: const Text('Sin ubicación'),
        subtitle: const Text('No se registró la ubicación de esta muestra.'),
      );
    }
    final coords = '${d.latitude!.toStringAsFixed(5)}, ${d.longitude!.toStringAsFixed(5)}';
    if (d.hasLegacyFallbackLocation) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.wrong_location_outlined, color: Colors.grey.shade600),
        title: const Text('Ubicación no real'),
        subtitle: Text('$coords\nUna versión anterior guardó un punto fijo de El Socorro cuando no había GPS.'),
        isThreeLine: true,
      );
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.location_on),
      title: const Text('Ubicación registrada'),
      subtitle: Text(coords),
    );
  }
}

class _InfoSection extends StatelessWidget {
  const _InfoSection(this.title, this.content);

  final String title;
  final String content;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(content, style: TextStyle(color: Colors.grey.shade700, height: 1.5)),
        ],
      ),
    );
  }
}

class _NoDetectionCard extends StatelessWidget {
  const _NoDetectionCard();

  static const _tips = [
    'Acerque la cámara a una sola hoja.',
    'Que la hoja ocupe casi toda la foto.',
    'Use luz natural, sin sombras ni reflejos.',
    'Revise otras hojas antes de concluir que la planta está bien.',
  ];

  @override
  Widget build(BuildContext context) {
    final grey = Colors.grey.shade800;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sin detecciones',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: grey)),
          const SizedBox(height: 4),
          Text(
            'El modelo no encontró roya, picudo ni minador con confianza mayor a '
            '${ModelInfo.confThreshold.toStringAsFixed(2)}.',
            style: TextStyle(color: grey, height: 1.4),
          ),
          const SizedBox(height: 12),
          Text('Para una foto más útil:', style: TextStyle(fontWeight: FontWeight.w600, color: grey)),
          for (final tip in _tips)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('• $tip', style: TextStyle(color: grey, height: 1.4)),
            ),
        ],
      ),
    );
  }
}
