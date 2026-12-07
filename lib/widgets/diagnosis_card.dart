import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/diagnosis.dart';
import '../services/photo_store.dart';
import '../utils/disease_data.dart';
import 'legacy_badge.dart';

class DiagnosisCard extends StatelessWidget {
  final Diagnosis diagnosis;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  const DiagnosisCard({
    super.key,
    required this.diagnosis,
    this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final key = diagnosis.displayKey;
    final info = kDiseaseInfo[key];
    final color = diseaseColor(key);
    final name = info?['nameEs'] ?? key;
    final severity = info?['severity'] ?? 'unknown';
    final showConfidence = !diagnosis.isNoDetection;
    final photo = PhotoStore.instance.fileFor(diagnosis.imagePath);
    final count = diagnosis.isLegacy ? null : diagnosis.detections.length;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            // Thumbnail
            SizedBox(
              width: 80,
              height: 80,
              child: photo.existsSync()
                  ? Image.file(photo, fit: BoxFit.cover, cacheWidth: 240)
                  : Container(
                      color: color.withAlpha(30),
                      child: Icon(diseaseIcon(key), color: color, size: 36),
                    ),
            ),
            // Info
            Expanded(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: color,
                              fontSize: 15,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: severityColor(severity).withAlpha(30),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            severityLabel(severity),
                            style: TextStyle(
                              fontSize: 10,
                              color: severityColor(severity),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (showConfidence) ...[
                      const SizedBox(height: 4),
                      LinearProgressIndicator(
                        value: diagnosis.confidence,
                        backgroundColor: color.withAlpha(30),
                        valueColor: AlwaysStoppedAnimation<Color>(color),
                        minHeight: 4,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (showConfidence)
                          Text(
                            count == null
                                ? 'confianza ${diagnosis.confidence.toStringAsFixed(2)}'
                                : '$count ${count == 1 ? 'detección' : 'detecciones'} · '
                                    'máx. ${diagnosis.confidence.toStringAsFixed(2)}',
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey.shade700),
                          ),
                        if (diagnosis.isLegacy) ...[
                          const SizedBox(width: 6),
                          const LegacyBadge(),
                        ],
                        const Spacer(),
                        Text(
                          DateFormat('dd/MM/yyyy HH:mm')
                              .format(diagnosis.timestamp),
                          style: TextStyle(
                              fontSize: 11, color: Colors.grey.shade500),
                        ),
                      ],
                    ),
                    if (diagnosis.latitude != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(
                          children: [
                            Icon(Icons.location_on,
                                size: 11, color: Colors.grey.shade500),
                            const SizedBox(width: 2),
                            Text(
                              '${diagnosis.latitude!.toStringAsFixed(4)}, '
                              '${diagnosis.longitude!.toStringAsFixed(4)}',
                              style: TextStyle(
                                  fontSize: 10, color: Colors.grey.shade500),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (onDelete != null)
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                onPressed: onDelete,
                tooltip: 'Eliminar',
              ),
          ],
        ),
      ),
    );
  }
}
