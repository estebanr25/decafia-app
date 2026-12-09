import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../content/leaf_classes.dart';
import '../copy/strings.dart';
import '../models/diagnosis.dart';
import '../widgets/detection_overlay.dart';
import 'photo_store.dart';

/// Builds the text that goes with a shared result (one line per class).
String shareTextFor(Diagnosis d) {
  final date = DateFormat('dd/MM/yyyy HH:mm').format(d.timestamp);
  if (d.isNoDetection) return S.shareText(date, [S.noneName]);
  final counts = d.countsByClass;
  final best = d.maxConfByClass;
  final lines = [
    for (final k in best.keys)
      d.isLegacy
          ? '${className(k)} (confianza ${fmtConf(best[k]!)})'
          : S.shareClassLine(className(k), counts[k] ?? 0, best[k]!),
  ];
  return S.shareText(date, lines);
}

/// Renders the photo with its boxes to a PNG (no EXIF, so no GPS or camera
/// metadata leaves the phone) and opens the system share sheet.
class ShareService {
  static Future<void> share(Diagnosis d) async {
    final text = shareTextFor(d);
    final file = PhotoStore.instance.fileFor(d.imagePath);
    final files = <XFile>[];
    if (await file.exists()) {
      final png = await _render(file, d);
      if (png != null) files.add(XFile(png.path, mimeType: 'image/png'));
    }
    await SharePlus.instance.share(ShareParams(text: text, files: files.isEmpty ? null : files));
  }

  static Future<File?> _render(File source, Diagnosis d) async {
    // Same engine decode as the analysis (applies EXIF orientation), so the
    // boxes line up. Stored photos are at most 1024 px on the long side.
    final codec = await ui.instantiateImageCodec(await source.readAsBytes());
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final size = Size(image.width.toDouble(), image.height.toDouble());

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImage(image, Offset.zero, Paint());
    final ref =
        (d.imageWidth != null && d.imageHeight != null)
            ? Size(d.imageWidth!.toDouble(), d.imageHeight!.toDouble())
            : null;
    if (ref != null && d.detections.isNotEmpty) {
      // Strokes scaled to the output so they read like on screen.
      final zoom = 1 / (size.longestSide / 900).clamp(1.0, 3.0);
      DetectionPainter(detections: d.detections, imageSize: ref, showLabels: true, zoom: zoom).paint(canvas, size);
    }
    final out = await recorder.endRecording().toImage(image.width, image.height);
    final data = await out.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    out.dispose();
    codec.dispose();
    if (data == null) return null;
    final dir = await getTemporaryDirectory();
    final path = p.join(dir.path, 'decaf_ia_${d.id ?? 0}.png');
    return File(path).writeAsBytes(data.buffer.asUint8List(), flush: true);
  }
}
