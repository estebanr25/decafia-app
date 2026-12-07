import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:decafia_app/ml/letterbox.dart';
import 'package:decafia_app/ml/postprocess.dart';
import 'package:flutter_test/flutter_test.dart';

/// Builds a channels-first [7, anchors] tensor from (cx, cy, w, h, s0, s1, s2) rows.
Float32List chFirst(List<List<double>> anchors) {
  final n = anchors.length;
  final out = Float32List(7 * n);
  for (var a = 0; a < n; a++) {
    for (var c = 0; c < 7; c++) {
      out[c * n + a] = anchors[a][c];
    }
  }
  return out;
}

Float32List transpose(Float32List chFirstData, int channels, int anchors) {
  final out = Float32List(chFirstData.length);
  for (var c = 0; c < channels; c++) {
    for (var a = 0; a < anchors; a++) {
      out[a * channels + c] = chFirstData[c * anchors + a];
    }
  }
  return out;
}

void main() {
  final square = Letterbox.compute(640, 640); // identity mapping

  final anchors = <List<double>>[
    [100, 100, 40, 40, 0.90, 0.10, 0.00], // roya A
    [104, 102, 40, 40, 0.80, 0.00, 0.00], // roya, overlaps A -> suppressed
    [104, 102, 40, 40, 0.00, 0.70, 0.00], // coco, same place -> kept (class-wise NMS)
    [400, 300, 60, 30, 0.00, 0.00, 0.95], // minador
    [500, 500, 20, 20, 0.50, 0.00, 0.00], // exactly 0.5 -> dropped (Ultralytics uses >)
    [600, 600, 20, 20, 0.30, 0.20, 0.10], // below threshold
  ];

  group('OutputLayout', () {
    test('resolves channels-first and channels-last shapes', () {
      final a = OutputLayout.fromShape(const [1, 7, 8400]);
      expect(a.channels, 7);
      expect(a.anchors, 8400);
      expect(a.channelsFirst, isTrue);
      final b = OutputLayout.fromShape(const [1, 8400, 7]);
      expect(b.channelsFirst, isFalse);
      expect(b.numClasses, 3);
    });

    test('uses the expected channel count when anchors are fewer than channels', () {
      final l = OutputLayout.fromShape(const [1, 6, 7], expectedChannels: 7);
      expect(l.channelsFirst, isFalse);
      expect(l.anchors, 6);
    });

    test('rejects shapes without class scores', () {
      expect(() => OutputLayout.fromShape(const [1, 4, 8400]), throwsFormatException);
      expect(() => OutputLayout.fromShape(const [1, 2, 3, 4]), throwsFormatException);
    });
  });

  group('parseDetections', () {
    test('keeps the best class per anchor, applies conf > 0.5 and class-wise NMS', () {
      final dets = parseDetections(chFirst(anchors), [1, 7, anchors.length], square);
      expect(dets.map((d) => d.classKey).toList(), ['minador', 'roya', 'coco']);
      expect(dets.map((d) => d.conf).toList(),
          [closeTo(0.95, 1e-6), closeTo(0.90, 1e-6), closeTo(0.70, 1e-6)]);
      expect(dets[1].box, const Rect.fromLTRB(80, 80, 120, 120));
    });

    test('gives the same result for [1,7,N] and [1,N,7]', () {
      final data = chFirst(anchors);
      final a = parseDetections(data, [1, 7, anchors.length], square);
      final b = parseDetections(transpose(data, 7, anchors.length), [1, anchors.length, 7], square);
      expect(b.length, a.length);
      for (var i = 0; i < a.length; i++) {
        expect(b[i].cls, a[i].cls);
        expect(b[i].conf, a[i].conf);
        expect(b[i].box, a[i].box);
      }
    });

    test('detects logits and applies a sigmoid only then', () {
      double logit(double p) => p <= 0 ? -20 : (p >= 1 ? 20 : math.log(p / (1 - p)));
      final asLogits = [
        for (final r in anchors) [...r.sublist(0, 4), ...r.sublist(4).map(logit)],
      ];
      final data = chFirst(asLogits);
      expect(scoresLookLikeLogits(data, OutputLayout.fromShape([1, 7, anchors.length], expectedChannels: 7)), isTrue);
      expect(scoresLookLikeLogits(chFirst(anchors), OutputLayout.fromShape([1, 7, anchors.length], expectedChannels: 7)), isFalse);
      final dets = parseDetections(data, [1, 7, anchors.length], square);
      expect(dets.map((d) => d.classKey).toList(), ['minador', 'roya', 'coco']);
      expect(dets.first.conf, closeTo(0.95, 1e-6));
    });

    test('maps boxes back through the letterbox', () {
      final lb = Letterbox.compute(960, 512); // gain 2/3, padTop 149
      final data = chFirst([
        [320, 149 + 100, 60, 40, 0.9, 0, 0],
      ]);
      final d = parseDetections(data, const [1, 7, 1], lb).single;
      expect(d.box.left, closeTo((320 - 30) / (2 / 3), 1e-3));
      expect(d.box.top, closeTo((100 - 20) / (2 / 3), 1e-3));
    });

    test('refuses a model with the wrong number of classes (e.g. the old 4-class model)', () {
      final old = Float32List(8 * 10);
      expect(() => parseDetections(old, const [1, 8, 10], square), throwsFormatException);
    });

    test('rejects a buffer that does not match the shape', () {
      expect(() => parseDetections(Float32List(10), const [1, 7, 8400], square), throwsFormatException);
    });
  });

  group('nonMaxSuppression', () {
    test('suppresses only same-class boxes above the IoU threshold', () {
      final kept = nonMaxSuppression([
        const Candidate(0, 0.9, Rect.fromLTRB(0, 0, 10, 10)),
        const Candidate(0, 0.8, Rect.fromLTRB(1, 1, 11, 11)), // IoU 0.68 -> removed
        const Candidate(0, 0.7, Rect.fromLTRB(5, 0, 15, 10)), // IoU 0.33 -> kept
        const Candidate(1, 0.6, Rect.fromLTRB(0, 0, 10, 10)), // other class -> kept
      ]);
      expect(kept.map((c) => c.conf).toList(), [0.9, 0.7, 0.6]);
    });

    test('IoU exactly at the threshold is kept (suppression needs IoU > threshold)', () {
      // Two 30x10 boxes overlapping by 20 px: IoU = 200 / 400 = 0.5
      final kept = nonMaxSuppression([
        const Candidate(0, 0.9, Rect.fromLTRB(0, 0, 30, 10)),
        const Candidate(0, 0.8, Rect.fromLTRB(10, 0, 40, 10)),
      ]);
      expect(iou(const Rect.fromLTRB(0, 0, 30, 10), const Rect.fromLTRB(10, 0, 40, 10)), closeTo(0.5, 1e-12));
      expect(kept.length, 2);
    });

    test('caps the number of detections', () {
      final many = [
        for (var i = 0; i < 50; i++) Candidate(0, 0.99 - i * 0.001, Rect.fromLTRB(i * 20.0, 0, i * 20.0 + 10, 10)),
      ];
      expect(nonMaxSuppression(many, maxDetections: 7).length, 7);
    });
  });

  test('flattenNested recovers data and shape', () {
    final flat = flattenNested([
      [
        [1.0, 2.0, 3.0],
        [4.0, 5.0, 6.0],
      ],
    ]);
    expect(flat.shape, [1, 2, 3]);
    expect(flat.data, [1, 2, 3, 4, 5, 6]);
  });
}
