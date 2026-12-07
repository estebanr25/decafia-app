import 'dart:ui' show Rect;

import 'model_info.dart';

/// One detected region, in pixels of the original image (after EXIF orientation).
class Detection {
  const Detection({required this.cls, required this.conf, required this.box});

  /// Index into [ModelInfo.classKeys].
  final int cls;

  /// Model confidence (0..1). Not a probability of disease.
  final double conf;

  final Rect box;

  String get classKey => ModelInfo.classKeys[cls];

  Map<String, Object> toJson() => {
        'cls': classKey,
        'conf': conf,
        'x1': box.left,
        'y1': box.top,
        'x2': box.right,
        'y2': box.bottom,
      };

  factory Detection.fromJson(Map<String, Object?> json) {
    final key = json['cls'] as String;
    final cls = ModelInfo.classKeys.indexOf(key);
    if (cls < 0) throw FormatException('Unknown class "$key"');
    return Detection(
      cls: cls,
      conf: (json['conf'] as num).toDouble(),
      box: Rect.fromLTRB(
        (json['x1'] as num).toDouble(),
        (json['y1'] as num).toDouble(),
        (json['x2'] as num).toDouble(),
        (json['y2'] as num).toDouble(),
      ),
    );
  }

  @override
  String toString() =>
      'Detection($classKey ${conf.toStringAsFixed(3)} ${box.left.toStringAsFixed(1)},'
      '${box.top.toStringAsFixed(1)},${box.right.toStringAsFixed(1)},${box.bottom.toStringAsFixed(1)})';
}

/// Output of one analysis. An empty [detections] list means "Sin detecciones";
/// "healthy" is not a model class.
class DetectionResult {
  const DetectionResult({
    required this.detections,
    required this.imageWidth,
    required this.imageHeight,
    required this.preprocessMs,
    required this.inferenceMs,
    this.modelId = ModelInfo.id,
    this.modelSha256 = ModelInfo.sha256,
  });

  /// Sorted by confidence, highest first.
  final List<Detection> detections;
  final int imageWidth;
  final int imageHeight;

  /// Decode + orientation + letterbox time.
  final int preprocessMs;

  /// ONNX Runtime session time only.
  final int inferenceMs;
  final String modelId;
  final String modelSha256;

  bool get isEmpty => detections.isEmpty;

  /// Highest-confidence detection, or null when there are none.
  Detection? get top => detections.isEmpty ? null : detections.first;

  /// Number of detections per class after NMS (only classes present).
  Map<String, int> get countsByClass {
    final counts = <String, int>{};
    for (final d in detections) {
      counts[d.classKey] = (counts[d.classKey] ?? 0) + 1;
    }
    return counts;
  }

  /// Highest confidence per class, ordered from highest to lowest.
  Map<String, double> get maxConfByClass {
    final best = <String, double>{};
    for (final d in detections) {
      final current = best[d.classKey];
      if (current == null || d.conf > current) best[d.classKey] = d.conf;
    }
    final entries = best.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(entries);
  }
}
