import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'detection.dart';
import 'letterbox.dart';
import 'model_info.dart';

/// How a YOLOv8 detection head output is laid out in memory.
class OutputLayout {
  const OutputLayout({
    required this.channels,
    required this.anchors,
    required this.channelsFirst,
  });

  /// Resolves `[1, C, A]`, `[1, A, C]`, `[C, A]` or `[A, C]` at runtime.
  ///
  /// When [expectedChannels] (4 + number of classes) matches exactly one
  /// dimension, that dimension holds the channels; if both match, the
  /// Ultralytics default (channels first) is assumed. Otherwise the smaller
  /// dimension is taken as channels (YOLOv8 has thousands of anchors).
  factory OutputLayout.fromShape(List<int> shape, {int? expectedChannels}) {
    final dims = List<int>.of(shape);
    while (dims.length > 2 && dims.first == 1) {
      dims.removeAt(0);
    }
    if (dims.length != 2) {
      throw FormatException('Unexpected detector output shape $shape');
    }
    final bool channelsFirst;
    if (expectedChannels != null &&
        (dims[0] == expectedChannels || dims[1] == expectedChannels)) {
      channelsFirst = dims[0] == expectedChannels;
    } else {
      channelsFirst = dims[0] <= dims[1];
    }
    final channels = channelsFirst ? dims[0] : dims[1];
    final anchors = channelsFirst ? dims[1] : dims[0];
    if (channels < 5) {
      throw FormatException('Output shape $shape has no class scores');
    }
    return OutputLayout(
        channels: channels, anchors: anchors, channelsFirst: channelsFirst);
  }

  final int channels;
  final int anchors;
  final bool channelsFirst;

  int get numClasses => channels - 4;

  int index(int channel, int anchor) =>
      channelsFirst ? channel * anchors + anchor : anchor * channels + channel;
}

/// Ultralytics exports scores after a sigmoid (0..1). A model exported
/// without it emits logits; detect that empirically, as the landing demo does.
bool scoresLookLikeLogits(Float32List raw, OutputLayout layout) {
  for (var a = 0; a < layout.anchors; a++) {
    for (var c = 4; c < layout.channels; c++) {
      final v = raw[layout.index(c, a)];
      if (v < -0.001 || v > 1.001) return true;
    }
  }
  return false;
}

double _sigmoid(double x) => 1 / (1 + math.exp(-x));

/// Intersection over union of two xyxy boxes (no +1 pixel convention,
/// same as torchvision).
double iou(Rect a, Rect b) {
  final iw = math.max(0.0, math.min(a.right, b.right) - math.max(a.left, b.left));
  final ih = math.max(0.0, math.min(a.bottom, b.bottom) - math.max(a.top, b.top));
  final inter = iw * ih;
  final union = a.width * a.height + b.width * b.height - inter;
  return union <= 0 ? 0.0 : inter / union;
}

/// A candidate box before mapping back to the source image.
class Candidate {
  const Candidate(this.cls, this.conf, this.box);
  final int cls;
  final double conf;
  final Rect box;
}

/// Greedy class-wise NMS: a box is dropped when it overlaps a higher-scoring
/// box *of the same class* with IoU > [iouThreshold]. Returns the kept
/// candidates sorted by confidence, at most [maxDetections].
List<Candidate> nonMaxSuppression(List<Candidate> candidates,
    {double iouThreshold = ModelInfo.iouThreshold,
    int maxDetections = ModelInfo.maxDetections}) {
  final sorted = List<Candidate>.of(candidates)
    ..sort((a, b) => b.conf.compareTo(a.conf));
  final kept = <Candidate>[];
  final removed = List<bool>.filled(sorted.length, false);
  for (var i = 0; i < sorted.length && kept.length < maxDetections; i++) {
    if (removed[i]) continue;
    final keep = sorted[i];
    kept.add(keep);
    for (var j = i + 1; j < sorted.length; j++) {
      if (!removed[j] &&
          sorted[j].cls == keep.cls &&
          iou(keep.box, sorted[j].box) > iouThreshold) {
        removed[j] = true;
      }
    }
  }
  return kept;
}

/// Decodes a YOLOv8 detection output into boxes in source-image pixels.
///
/// Mirrors Ultralytics `non_max_suppression` + `scale_boxes` for
/// `conf=0.5, iou=0.5, agnostic=False, multi_label=False`: the best class per
/// anchor is kept when its score is strictly greater than [confThreshold].
///
/// Throws [FormatException] if the output does not have exactly
/// [ModelInfo.classKeys].length classes, so a wrong model fails loudly
/// instead of mislabelling results.
List<Detection> parseDetections(
  Float32List raw,
  List<int> shape,
  Letterbox letterbox, {
  double confThreshold = ModelInfo.confThreshold,
  double iouThreshold = ModelInfo.iouThreshold,
  int maxDetections = ModelInfo.maxDetections,
  bool? scoresAreLogits,
}) {
  final layout = OutputLayout.fromShape(shape,
      expectedChannels: 4 + ModelInfo.classKeys.length);
  if (raw.length != layout.channels * layout.anchors) {
    throw FormatException(
        'Output has ${raw.length} values, shape $shape implies ${layout.channels * layout.anchors}');
  }
  if (layout.numClasses != ModelInfo.classKeys.length) {
    throw FormatException(
        'Model outputs ${layout.numClasses} classes; ${ModelInfo.id} has ${ModelInfo.classKeys.length}');
  }
  final logits = scoresAreLogits ?? scoresLookLikeLogits(raw, layout);

  final candidates = <Candidate>[];
  for (var a = 0; a < layout.anchors; a++) {
    var best = -double.infinity;
    var cls = -1;
    for (var c = 0; c < layout.numClasses; c++) {
      var s = raw[layout.index(4 + c, a)];
      if (logits) s = _sigmoid(s);
      if (s > best) {
        best = s;
        cls = c;
      }
    }
    if (!(best > confThreshold)) continue;
    final cx = raw[layout.index(0, a)];
    final cy = raw[layout.index(1, a)];
    final w = raw[layout.index(2, a)];
    final h = raw[layout.index(3, a)];
    candidates.add(Candidate(
        cls, best, Rect.fromLTRB(cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2)));
  }

  final kept = nonMaxSuppression(candidates,
      iouThreshold: iouThreshold, maxDetections: maxDetections);
  return [
    for (final k in kept)
      Detection(
        cls: k.cls,
        conf: k.conf,
        box: letterbox.toSource(k.box.left, k.box.top, k.box.right, k.box.bottom),
      ),
  ];
}

/// Flattens the nested lists returned by the `onnxruntime` plugin
/// (`OrtValueTensor.value`) and recovers their shape.
({Float32List data, List<int> shape}) flattenNested(Object? value) {
  final shape = <int>[];
  Object? cursor = value;
  while (cursor is List) {
    shape.add(cursor.length);
    cursor = cursor.isEmpty ? null : cursor.first;
  }
  final total = shape.fold<int>(1, (a, b) => a * b);
  final out = Float32List(total);
  var i = 0;
  void walk(Object? v) {
    if (v is List) {
      for (final e in v) {
        walk(e);
      }
    } else {
      out[i++] = (v as num).toDouble();
    }
  }

  walk(value);
  if (i != total) throw const FormatException('Ragged tensor output');
  return (data: out, shape: shape);
}
