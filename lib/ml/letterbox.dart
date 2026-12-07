import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'model_info.dart';

/// Python 3 `round()` (round half to even). Ultralytics uses it for the
/// resized size and the padding, so the same rule is needed for parity.
int pyRound(double x) {
  final floor = x.floorToDouble();
  final diff = x - floor;
  if (diff > 0.5) return floor.toInt() + 1;
  if (diff < 0.5) return floor.toInt();
  final f = floor.toInt();
  return f.isEven ? f : f + 1;
}

/// Geometry of an Ultralytics `LetterBox(new_shape=640, auto=False)`:
/// resize keeping aspect ratio, then pad to a square with value 114.
class Letterbox {
  const Letterbox._({
    required this.srcWidth,
    required this.srcHeight,
    required this.dstSize,
    required this.gain,
    required this.newWidth,
    required this.newHeight,
    required this.padLeft,
    required this.padTop,
  });

  factory Letterbox.compute(int srcWidth, int srcHeight,
      {int dstSize = ModelInfo.inputSize}) {
    if (srcWidth <= 0 || srcHeight <= 0) {
      throw ArgumentError('Invalid image size ${srcWidth}x$srcHeight');
    }
    final gain = math.min(dstSize / srcHeight, dstSize / srcWidth);
    final newWidth = pyRound(srcWidth * gain);
    final newHeight = pyRound(srcHeight * gain);
    final dw = (dstSize - newWidth) / 2;
    final dh = (dstSize - newHeight) / 2;
    return Letterbox._(
      srcWidth: srcWidth,
      srcHeight: srcHeight,
      dstSize: dstSize,
      gain: gain,
      newWidth: newWidth,
      newHeight: newHeight,
      padLeft: pyRound(dw - 0.1),
      padTop: pyRound(dh - 0.1),
    );
  }

  final int srcWidth;
  final int srcHeight;
  final int dstSize;
  final double gain;
  final int newWidth;
  final int newHeight;
  final int padLeft;
  final int padTop;

  /// Maps an xyxy box from network-input space back to source pixels and clips
  /// it to the image, like Ultralytics `scale_boxes` + `clip_boxes`.
  Rect toSource(double x1, double y1, double x2, double y2) {
    double cx(double v) => ((v - padLeft) / gain).clamp(0.0, srcWidth.toDouble());
    double cy(double v) => ((v - padTop) / gain).clamp(0.0, srcHeight.toDouble());
    return Rect.fromLTRB(cx(x1), cy(y1), cx(x2), cy(y2));
  }

  /// Inverse of [toSource] (no clipping); used by tests.
  Rect toInput(Rect src) => Rect.fromLTRB(
        src.left * gain + padLeft,
        src.top * gain + padTop,
        src.right * gain + padLeft,
        src.bottom * gain + padTop,
      );
}

/// Resizes interleaved RGB bytes like OpenCV `cv2.resize(..., INTER_LINEAR)`
/// on 8-bit images (what Ultralytics `LetterBox` calls): half-pixel centres,
/// 11-bit fixed-point weights, OpenCV's SIMD/scalar rounding, and the 2×
/// downscale shortcut through `INTER_AREA`. OpenCV builds with Intel IPP may
/// still differ by ±1 on a small fraction of values.
Uint8List resizeBilinearRgb(
    Uint8List src, int srcW, int srcH, int dstW, int dstH) {
  if (src.length != srcW * srcH * 3) {
    throw ArgumentError('RGB buffer has ${src.length} bytes, expected ${srcW * srcH * 3}');
  }
  if (srcW == dstW && srcH == dstH) return Uint8List.fromList(src);
  if (srcW == dstW * 2 && srcH == dstH * 2) return _halve(src, srcW, dstW, dstH);

  const coefScale = 2048; // INTER_RESIZE_COEF_SCALE (1 << 11)
  final xOfs = Int32List(dstW);
  final xA0 = Int32List(dstW);
  final xA1 = Int32List(dstW);
  _linearTaps(srcW, dstW, xOfs, xA0, xA1, coefScale);
  final yOfs = Int32List(dstH);
  final yB0 = Int32List(dstH);
  final yB1 = Int32List(dstH);
  _linearTaps(srcH, dstH, yOfs, yB0, yB1, coefScale);

  final dst = Uint8List(dstW * dstH * 3);
  final row0 = Int32List(dstW * 3);
  final row1 = Int32List(dstW * 3);
  void horizontal(int sy, Int32List out) {
    final base = sy * srcW * 3;
    for (var x = 0; x < dstW; x++) {
      final sx = xOfs[x];
      final p0 = base + sx * 3;
      final p1 = sx + 1 < srcW ? p0 + 3 : p0;
      final a0 = xA0[x], a1 = xA1[x];
      final o = x * 3;
      out[o] = src[p0] * a0 + src[p1] * a1;
      out[o + 1] = src[p0 + 1] * a0 + src[p1 + 1] * a1;
      out[o + 2] = src[p0 + 2] * a0 + src[p1 + 2] * a1;
    }
  }

  // Vertical pass. OpenCV's vectorised kernel (VResizeLinearVec_32s8u) handles
  // whole blocks of 8 values per row with 16-bit arithmetic,
  //   ((S0 >> 4) * b0 >> 16) + ((S1 >> 4) * b1 >> 16), then (v + 2) >> 2,
  // and the scalar FixedPtCast handles the tail: (S0*b0 + S1*b1 + 2^21) >> 22.
  // The two round differently; reproducing both keeps the input identical to
  // Ultralytics for every pixel.
  const roundBias = 1 << 21;
  final rowLen = dstW * 3;
  final simdEnd = rowLen - rowLen % 8;
  for (var y = 0; y < dstH; y++) {
    final sy = yOfs[y];
    horizontal(sy, row0);
    horizontal(sy + 1 < srcH ? sy + 1 : sy, row1);
    final b0 = yB0[y], b1 = yB1[y];
    final o = y * rowLen;
    for (var i = 0; i < simdEnd; i++) {
      final v = ((((row0[i] >> 4) * b0) >> 16) + (((row1[i] >> 4) * b1) >> 16) + 2) >> 2;
      dst[o + i] = v < 0 ? 0 : (v > 255 ? 255 : v);
    }
    for (var i = simdEnd; i < rowLen; i++) {
      final v = (row0[i] * b0 + row1[i] * b1 + roundBias) >> 22;
      dst[o + i] = v < 0 ? 0 : (v > 255 ? 255 : v);
    }
  }
  return dst;
}

void _linearTaps(int srcLen, int dstLen, Int32List ofs, Int32List w0,
    Int32List w1, int coefScale) {
  // OpenCV: scale = 1 / (dst/src) in double; fx = (float)((d + 0.5)*scale - 0.5);
  // weights = cvRound(float(1 - fx) * 2048) and cvRound(fx * 2048).
  final scale = 1.0 / (dstLen / srcLen);
  for (var d = 0; d < dstLen; d++) {
    var f = _toFloat32((d + 0.5) * scale - 0.5);
    var s = f.floor();
    f = _toFloat32(f - s);
    if (s < 0) {
      f = 0;
      s = 0;
    }
    if (s >= srcLen - 1) {
      f = 0;
      s = srcLen - 1;
    }
    ofs[d] = s;
    w0[d] = _roundHalfEven(_toFloat32(1.0 - f) * coefScale);
    w1[d] = _roundHalfEven(f * coefScale);
  }
}

/// `cvRound` (lrint with the default rounding mode): ties go to even.
int _roundHalfEven(double x) => pyRound(x);

final Float32List _f32 = Float32List(1);
double _toFloat32(double v) {
  _f32[0] = v;
  return _f32[0];
}

Uint8List _halve(Uint8List src, int srcW, int dstW, int dstH) {
  final dst = Uint8List(dstW * dstH * 3);
  for (var y = 0; y < dstH; y++) {
    final r0 = (2 * y) * srcW * 3;
    final r1 = r0 + srcW * 3;
    for (var x = 0; x < dstW; x++) {
      final c = 2 * x * 3;
      for (var k = 0; k < 3; k++) {
        final sum = src[r0 + c + k] + src[r0 + c + 3 + k] + src[r1 + c + k] + src[r1 + c + 3 + k];
        dst[(y * dstW + x) * 3 + k] = (sum + 2) >> 2;
      }
    }
  }
  return dst;
}

/// Letterboxes interleaved RGB bytes into a `dstSize`×`dstSize` RGB buffer.
Uint8List letterboxRgb(Uint8List rgb, Letterbox lb,
    {int padValue = ModelInfo.padValue}) {
  final resized =
      resizeBilinearRgb(rgb, lb.srcWidth, lb.srcHeight, lb.newWidth, lb.newHeight);
  final size = lb.dstSize;
  final out = Uint8List(size * size * 3)..fillRange(0, size * size * 3, padValue);
  final rowBytes = lb.newWidth * 3;
  for (var y = 0; y < lb.newHeight; y++) {
    final dy = y + lb.padTop;
    if (dy < 0 || dy >= size) continue;
    final start = (dy * size + lb.padLeft) * 3;
    out.setRange(start, start + rowBytes, resized, y * rowBytes);
  }
  return out;
}

/// HWC uint8 RGB → CHW float32 in [0, 1].
Float32List hwcToChwFloat(Uint8List hwc, int width, int height) {
  final plane = width * height;
  final out = Float32List(3 * plane);
  for (var i = 0; i < plane; i++) {
    out[i] = hwc[i * 3] / 255.0;
    out[plane + i] = hwc[i * 3 + 1] / 255.0;
    out[2 * plane + i] = hwc[i * 3 + 2] / 255.0;
  }
  return out;
}
