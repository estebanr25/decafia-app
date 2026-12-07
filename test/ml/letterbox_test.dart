import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:decafia_app/ml/letterbox.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('pyRound (Python 3 round)', () {
    test('rounds half to even', () {
      expect(pyRound(0.5), 0);
      expect(pyRound(1.5), 2);
      expect(pyRound(2.5), 2);
      expect(pyRound(-0.5), 0);
      expect(pyRound(149.4), 149);
      expect(pyRound(149.6), 150);
      expect(pyRound(298.666), 299);
    });
  });

  group('Letterbox.compute matches Ultralytics LetterBox(640, auto=False)', () {
    // [w, h, gain, newW, newH, left, top] from ultralytics 8.4.148 get_params.
    const cases = [
      [960, 512, 0.6666666666666666, 640, 341, 0, 149],
      [448, 960, 0.6666666666666666, 299, 640, 170, 0],
      [669, 581, 0.9566517189835575, 640, 556, 0, 42],
      [832, 960, 0.6666666666666666, 555, 640, 42, 0],
      [4000, 3000, 0.16, 640, 480, 0, 80],
      [1280, 960, 0.5, 640, 480, 0, 80],
      [640, 640, 1.0, 640, 640, 0, 0],
      [300, 200, 2.1333333333333333, 640, 427, 0, 106],
      [1001, 1, 0.6393606393606394, 640, 1, 0, 319],
    ];
    for (final c in cases) {
      test('${c[0]}x${c[1]}', () {
        final lb = Letterbox.compute(c[0] as int, c[1] as int);
        expect(lb.gain, closeTo(c[2] as double, 1e-12));
        expect(lb.newWidth, c[3]);
        expect(lb.newHeight, c[4]);
        expect(lb.padLeft, c[5]);
        expect(lb.padTop, c[6]);
      });
    }
  });

  group('box mapping', () {
    test('toSource inverts toInput for boxes inside the image', () {
      for (final size in const [(960, 512), (448, 960), (669, 581), (4000, 3000)]) {
        final lb = Letterbox.compute(size.$1, size.$2);
        final src = Rect.fromLTRB(size.$1 * 0.1, size.$2 * 0.2, size.$1 * 0.7, size.$2 * 0.9);
        final input = lb.toInput(src);
        final back = lb.toSource(input.left, input.top, input.right, input.bottom);
        expect(back.left, closeTo(src.left, 1e-6));
        expect(back.top, closeTo(src.top, 1e-6));
        expect(back.right, closeTo(src.right, 1e-6));
        expect(back.bottom, closeTo(src.bottom, 1e-6));
      }
    });

    test('toSource clips boxes that reach into the padding', () {
      final lb = Letterbox.compute(960, 512); // padTop 149
      final r = lb.toSource(-20, 100, 700, 600);
      expect(r.left, 0);
      expect(r.top, 0);
      expect(r.right, 960);
      expect(r.bottom, 512);
    });
  });

  group('resizeBilinearRgb vs OpenCV INTER_LINEAR', () {
    final data = jsonDecode(File('test/fixtures/parity/resize_cases.json').readAsStringSync())
        as Map<String, dynamic>;
    for (final c in (data['cases'] as List).cast<Map<String, dynamic>>()) {
      test('${c['sw']}x${c['sh']} -> ${c['dw']}x${c['dh']} (OpenCV ${data['opencv']})', () {
        final src = Uint8List.fromList((c['src'] as List).cast<int>());
        final expected = (c['dst'] as List).cast<int>();
        final out = resizeBilinearRgb(src, c['sw'] as int, c['sh'] as int, c['dw'] as int, c['dh'] as int);
        expect(out.length, expected.length);
        var maxDiff = 0, exact = 0;
        for (var i = 0; i < out.length; i++) {
          final d = (out[i] - expected[i]).abs();
          if (d > maxDiff) maxDiff = d;
          if (d == 0) exact++;
        }
        // The pip OpenCV build routes some resizes through Intel IPP (HAL), whose
        // rounding is not public; the rest is reproduced bit for bit.
        expect(maxDiff, lessThanOrEqualTo(1));
        expect(exact / out.length, greaterThanOrEqualTo(0.98));
      });
    }
  });

  test('letterboxRgb pads with 114 and places the image at the padding offset', () {
    final lb = Letterbox.compute(4, 2, dstSize: 8); // gain 2 -> 8x4, padTop 2
    final rgb = Uint8List.fromList(List.filled(4 * 2 * 3, 200));
    final out = letterboxRgb(rgb, lb);
    expect(lb.padTop, 2);
    expect(out[0], 114); // top-left pixel is padding
    expect(out[(2 * 8 + 0) * 3], 200); // first image row
    expect(out[(6 * 8 + 0) * 3], 114); // below the image
  });

  test('hwcToChwFloat splits channels and divides by 255', () {
    final hwc = Uint8List.fromList([255, 0, 51, 0, 255, 102]); // 2 pixels
    final chw = hwcToChwFloat(hwc, 2, 1);
    expect(chw, [1.0, 0.0, 0.0, 1.0, 0.2, 0.4].map((v) => closeTo(v, 1e-6)).toList());
  });
}
