import 'dart:io';

import 'package:flutter/material.dart';

import '../content/leaf_classes.dart';
import '../copy/strings.dart';
import '../ml/detection.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Draws detection boxes over an image laid out with [BoxFit.contain].
///
/// Boxes are in source-image pixels ([imageSize]). [zoom] is the current
/// InteractiveViewer scale, so strokes and labels keep a constant on-screen
/// size while the photo is zoomed.
class DetectionPainter extends CustomPainter {
  DetectionPainter({required this.detections, required this.imageSize, this.showLabels = false, this.zoom = 1});

  final List<Detection> detections;
  final Size imageSize;
  final bool showLabels;
  final double zoom;

  static Rect fittedRect(Size imageSize, Size area) {
    final fitted = applyBoxFit(BoxFit.contain, imageSize, area);
    return Alignment.center.inscribe(fitted.destination, Offset.zero & area);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (imageSize.isEmpty || detections.isEmpty) return;
    final dst = fittedRect(imageSize, size);
    final sx = dst.width / imageSize.width;
    final sy = dst.height / imageSize.height;
    final halo =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 / zoom
          ..color = Tokens.ink.withValues(alpha: 0.55);
    final stroke =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 / zoom;

    // Lowest confidence first, so the strongest boxes end up on top.
    final ordered = [...detections]..sort((a, b) => a.conf.compareTo(b.conf));
    for (final d in ordered) {
      final r = Rect.fromLTRB(
        dst.left + d.box.left * sx,
        dst.top + d.box.top * sy,
        dst.left + d.box.right * sx,
        dst.top + d.box.bottom * sy,
      );
      canvas.drawRect(r, halo);
      canvas.drawRect(r, stroke..color = classColor(d.classKey));
      if (showLabels) _label(canvas, r, d, dst);
    }
  }

  void _label(Canvas canvas, Rect box, Detection d, Rect bounds) {
    final c = leafClass(d.classKey);
    if (c == null) return;
    final tp = TextPainter(
      text: TextSpan(text: S.chip(c.name, d.conf), style: monoStyle(11 / zoom, color: c.onColor)),
      textDirection: TextDirection.ltr,
    )..layout();
    final pad = 4 / zoom;
    final w = tp.width + pad * 2;
    final h = tp.height + pad;
    var top = box.top - h;
    if (top < bounds.top) top = box.top; // no room above: draw inside the box
    final left = box.left.clamp(bounds.left, (bounds.right - w).clamp(bounds.left, bounds.right));
    final bg = Rect.fromLTWH(left, top, w, h);
    canvas.drawRect(bg, Paint()..color = c.color);
    tp.paint(canvas, Offset(bg.left + pad, bg.top + pad / 2));
  }

  @override
  bool shouldRepaint(DetectionPainter old) =>
      old.detections != detections || old.imageSize != imageSize || old.showLabels != showLabels || old.zoom != zoom;
}

/// A stored photo with its boxes, contained in the available space.
class DetectionImage extends StatelessWidget {
  const DetectionImage({
    super.key,
    required this.file,
    required this.detections,
    required this.imageSize,
    this.showBoxes = true,
    this.showLabels = false,
    this.zoom = 1,
    this.background = Tokens.ink,
    this.semanticLabel,
  });

  final File file;
  final List<Detection> detections;

  /// Size the boxes refer to (decoded, EXIF-oriented). Null for legacy rows.
  final Size? imageSize;
  final bool showBoxes;
  final bool showLabels;
  final double zoom;
  final Color background;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: background,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.file(
            file,
            fit: BoxFit.contain,
            semanticLabel: semanticLabel,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => const _PhotoMissing(),
          ),
          if (showBoxes && imageSize != null)
            CustomPaint(
              painter: DetectionPainter(
                detections: detections,
                imageSize: imageSize!,
                showLabels: showLabels,
                zoom: zoom,
              ),
            ),
        ],
      ),
    );
  }
}

class _PhotoMissing extends StatelessWidget {
  const _PhotoMissing();

  @override
  Widget build(BuildContext context) => Container(
    color: Tokens.paper2,
    alignment: Alignment.center,
    padding: const EdgeInsets.all(Tokens.s4),
    child: Text(S.photoMissing, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Tokens.ink2)),
  );
}

/// Placeholder used where a row's photo file is gone.
class PhotoMissing extends StatelessWidget {
  const PhotoMissing({super.key});

  @override
  Widget build(BuildContext context) => const _PhotoMissing();
}
