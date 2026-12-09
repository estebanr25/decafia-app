import 'package:flutter/material.dart';

import '../copy/strings.dart';
import '../theme/tokens.dart';

/// The landing favicon (viewfinder corners + cyanotype leaf) drawn natively.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 28, this.background = false});

  final double size;

  /// Paints the paper tile behind the mark (as in the favicon).
  final bool background;

  @override
  Widget build(BuildContext context) =>
      ExcludeSemantics(child: CustomPaint(size: Size.square(size), painter: _MarkPainter(background)));
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.background);

  final bool background;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32, size.height / 32);
    if (background) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 32, 32), const Radius.circular(6)),
        Paint()..color = Tokens.paper,
      );
    }
    final corners =
        Path()
          ..moveTo(4, 10)
          ..lineTo(4, 4)
          ..lineTo(10, 4)
          ..moveTo(22, 4)
          ..lineTo(28, 4)
          ..lineTo(28, 10)
          ..moveTo(28, 22)
          ..lineTo(28, 28)
          ..lineTo(22, 28)
          ..moveTo(10, 28)
          ..lineTo(4, 28)
          ..lineTo(4, 22);
    canvas.drawPath(
      corners,
      Paint()
        ..color = Tokens.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    final leaf =
        Path()
          ..moveTo(9.5, 22.5)
          ..cubicTo(9.5, 14, 15, 8.6, 23, 9)
          ..cubicTo(23.4, 17, 18, 22.6, 9.5, 22.5)
          ..close();
    canvas.drawPath(leaf, Paint()..color = Tokens.primary);
    canvas.drawLine(
      const Offset(9.5, 22.5),
      const Offset(19.5, 12.5),
      Paint()
        ..color = Tokens.paper
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.background != background;
}

/// "DECAF IA" wordmark next to the mark.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 20, this.color = Tokens.ink});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    label: S.appName,
    child: ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BrandMark(size: size * 1.35),
          SizedBox(width: size * 0.45),
          Text(
            S.appName,
            style: TextStyle(
              fontFamily: 'ArchivoDisplay',
              fontWeight: FontWeight.w800,
              fontSize: size,
              letterSpacing: size * 0.02,
              height: 1,
              color: color,
            ),
          ),
        ],
      ),
    ),
  );
}
