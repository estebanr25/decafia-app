import 'dart:convert';

import '../ml/detection.dart';
import '../ml/model_info.dart';

/// Model id stored for rows created before schema v2 (old 4-class model).
const String kLegacyModelId = 'legacy_v0';

/// Coordinate the very first app versions wrote when GPS failed (El Socorro).
/// Rows carrying it have no real location.
const double kLegacyFallbackLat = 6.441083;
const double kLegacyFallbackLon = -73.215445;

/// Disease keys that are not detections of a class.
const String kNoDetection = 'no_detection';

/// Value the old 4-class model stored for its "healthy" output. Matched only
/// to show those rows as "Sin detecciones"; never displayed. (Allow-listed in
/// test/copy/forbidden_terms_test.dart.)
const String kLegacyHealthyKey = 'sano';

/// One saved analysis.
class Diagnosis {
  const Diagnosis({
    this.id,
    required this.imagePath,
    required this.disease,
    required this.confidence,
    this.latitude,
    this.longitude,
    required this.timestamp,
    this.notes = '',
    this.detections = const [],
    this.imageWidth,
    this.imageHeight,
    this.modelId = kLegacyModelId,
    this.modelSha,
    this.inferenceMs,
    this.appVersion,
  });

  /// Builds a v2 diagnosis from a model result.
  factory Diagnosis.fromResult(
    DetectionResult result, {
    required String imagePath,
    required DateTime timestamp,
    required String appVersion,
    double? latitude,
    double? longitude,
  }) {
    final top = result.top;
    return Diagnosis(
      imagePath: imagePath,
      disease: top?.classKey ?? kNoDetection,
      confidence: top?.conf ?? 0.0,
      latitude: latitude,
      longitude: longitude,
      timestamp: timestamp,
      detections: result.detections,
      imageWidth: result.imageWidth,
      imageHeight: result.imageHeight,
      modelId: result.modelId,
      modelSha: result.modelSha256,
      inferenceMs: result.inferenceMs,
      appVersion: appVersion,
    );
  }

  final int? id;

  /// v2 rows: path relative to the app documents directory (`photos/…`).
  /// Legacy rows: the absolute path the old app stored (often a cache file
  /// that Android may already have deleted).
  final String imagePath;

  /// Top class key, [kNoDetection], or a legacy value of the old model
  /// (including [kLegacyHealthyKey], which is not a class of the current model).
  final String disease;

  /// Confidence of the top detection (0 when there is none).
  final double confidence;
  final double? latitude;
  final double? longitude;
  final DateTime timestamp;
  final String notes;

  /// All boxes after NMS, sorted by confidence. Empty for legacy rows.
  final List<Detection> detections;
  final int? imageWidth;
  final int? imageHeight;
  final String modelId;
  final String? modelSha;
  final int? inferenceMs;
  final String? appVersion;

  bool get isLegacy => modelId == kLegacyModelId;

  /// "Sin detecciones": the model ran and found nothing. Legacy "healthy"
  /// rows are treated the same way (healthy is not a model output).
  bool get isNoDetection =>
      isLegacy ? (disease == kNoDetection || disease == kLegacyHealthyKey) : detections.isEmpty;

  bool get hasLocation => latitude != null && longitude != null;

  /// Key used to look up names, colours and icons: [kNoDetection] for any
  /// "nothing found" result (including legacy "healthy"), else [disease].
  String get displayKey => isNoDetection ? kNoDetection : disease;

  /// True for rows carrying the old El Socorro fallback instead of a real fix.
  bool get hasLegacyFallbackLocation =>
      hasLocation &&
      (latitude! - kLegacyFallbackLat).abs() < 0.0001 &&
      (longitude! - kLegacyFallbackLon).abs() < 0.0001;

  /// Classes present, with their detection count. Legacy rows report their
  /// single stored class with a count of 1 (the old app had no boxes).
  Map<String, int> get countsByClass {
    if (isLegacy) {
      return ModelInfo.classKeys.contains(disease) ? {disease: 1} : const {};
    }
    final counts = <String, int>{};
    for (final d in detections) {
      counts[d.classKey] = (counts[d.classKey] ?? 0) + 1;
    }
    return counts;
  }

  /// Highest confidence per class, highest first.
  Map<String, double> get maxConfByClass {
    if (isLegacy) {
      return ModelInfo.classKeys.contains(disease) ? {disease: confidence} : const {};
    }
    final best = <String, double>{};
    for (final d in detections) {
      final current = best[d.classKey];
      if (current == null || d.conf > current) best[d.classKey] = d.conf;
    }
    final entries = best.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(entries);
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'imagePath': imagePath,
        'disease': disease,
        'confidence': confidence,
        'latitude': latitude,
        'longitude': longitude,
        'timestamp': timestamp.toIso8601String(),
        'notes': notes,
        'detections': jsonEncode([for (final d in detections) d.toJson()]),
        'imageWidth': imageWidth,
        'imageHeight': imageHeight,
        'modelId': modelId,
        'modelSha': modelSha,
        'inferenceMs': inferenceMs,
        'appVersion': appVersion,
      };

  factory Diagnosis.fromMap(Map<String, Object?> map) {
    final rawDetections = map['detections'] as String?;
    final decoded = (rawDetections == null || rawDetections.isEmpty)
        ? const <Object?>[]
        : jsonDecode(rawDetections) as List<Object?>;
    double? asDouble(Object? v) => v == null ? null : (v as num).toDouble();
    return Diagnosis(
      id: map['id'] as int?,
      imagePath: map['imagePath'] as String,
      disease: map['disease'] as String,
      confidence: (map['confidence'] as num).toDouble(),
      latitude: asDouble(map['latitude']),
      longitude: asDouble(map['longitude']),
      timestamp: DateTime.parse(map['timestamp'] as String),
      notes: map['notes'] as String? ?? '',
      detections: [
        for (final d in decoded) Detection.fromJson((d as Map).cast<String, Object?>()),
      ],
      imageWidth: map['imageWidth'] as int?,
      imageHeight: map['imageHeight'] as int?,
      modelId: map['modelId'] as String? ?? kLegacyModelId,
      modelSha: map['modelSha'] as String?,
      inferenceMs: map['inferenceMs'] as int?,
      appVersion: map['appVersion'] as String?,
    );
  }

  Diagnosis copyWith({
    int? id,
    String? notes,
    double? latitude,
    double? longitude,
  }) =>
      Diagnosis(
        id: id ?? this.id,
        imagePath: imagePath,
        disease: disease,
        confidence: confidence,
        latitude: latitude ?? this.latitude,
        longitude: longitude ?? this.longitude,
        timestamp: timestamp,
        notes: notes ?? this.notes,
        detections: detections,
        imageWidth: imageWidth,
        imageHeight: imageHeight,
        modelId: modelId,
        modelSha: modelSha,
        inferenceMs: inferenceMs,
        appVersion: appVersion,
      );
}
