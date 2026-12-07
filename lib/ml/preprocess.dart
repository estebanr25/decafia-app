import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import 'letterbox.dart';
import 'model_info.dart';

/// Decoded pixels in the orientation the user sees (EXIF already applied).
class DecodedImage {
  const DecodedImage(this.pixels, this.width, this.height, {required this.channels});

  /// Interleaved 8-bit pixels, [channels] per pixel (3 = RGB, 4 = RGBA).
  final Uint8List pixels;
  final int width;
  final int height;
  final int channels;
}

/// Network input plus the geometry needed to map boxes back.
class PreprocessOutput {
  const PreprocessOutput(this.tensor, this.letterbox);

  /// `[1, 3, 640, 640]` RGB, CHW, values in [0, 1].
  final Float32List tensor;
  final Letterbox letterbox;
}

/// Decodes with Flutter's engine codec (Skia + libjpeg-turbo, the library
/// OpenCV uses too), which applies the EXIF orientation. This is what makes
/// the input match Ultralytics: the pure-Dart JPEG decoder differs from
/// libjpeg-turbo by up to ~26 grey levels on some pixels.
///
/// Needs `dart:ui`, so call it from the root isolate; decoding itself runs on
/// engine worker threads.
Future<DecodedImage> decodeWithEngine(Uint8List encoded) async {
  final codec = await ui.instantiateImageCodec(encoded);
  try {
    final frame = await codec.getNextFrame();
    final image = frame.image;
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) throw const FormatException('Engine returned no pixels');
      return DecodedImage(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          image.width,
          image.height,
          channels: 4);
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

/// Pure-Dart fallback for files the engine cannot decode. Isolate-safe.
DecodedImage decodeWithImagePackage(Uint8List encoded) {
  final decoded = img.decodeImage(encoded);
  if (decoded == null) {
    throw const FormatException('Unsupported or corrupt image file');
  }
  final rgb = orientedRgbBytes(decoded);
  return DecodedImage(rgb.bytes, rgb.width, rgb.height, channels: 3);
}

/// Applies the EXIF orientation explicitly (box mapping needs the rotated
/// size) and returns tightly packed 8-bit RGB.
({Uint8List bytes, int width, int height}) orientedRgbBytes(img.Image decoded) {
  var image = decoded;
  if (image.exif.imageIfd.hasOrientation && image.exif.imageIfd.orientation != 1) {
    image = img.bakeOrientation(image);
  }
  if (image.numChannels != 3 || image.format != img.Format.uint8 || image.hasPalette) {
    image = image.convert(format: img.Format.uint8, numChannels: 3);
  }
  final bytes = image.getBytes(order: img.ChannelOrder.rgb);
  return (bytes: Uint8List.fromList(bytes), width: image.width, height: image.height);
}

/// Letterbox (pad 114) → CHW float /255. Top-level and isolate-safe, so it
/// can run through `compute`.
PreprocessOutput tensorFromDecoded(DecodedImage image) {
  final rgb = image.channels == 3 ? image.pixels : _dropAlpha(image);
  final lb = Letterbox.compute(image.width, image.height);
  final boxed = letterboxRgb(rgb, lb);
  return PreprocessOutput(
      hwcToChwFloat(boxed, ModelInfo.inputSize, ModelInfo.inputSize), lb);
}

Uint8List _dropAlpha(DecodedImage image) {
  final n = image.width * image.height;
  final src = image.pixels;
  final out = Uint8List(n * 3);
  for (var i = 0, j = 0; i < n; i++, j += 4) {
    out[i * 3] = src[j];
    out[i * 3 + 1] = src[j + 1];
    out[i * 3 + 2] = src[j + 2];
  }
  return out;
}
