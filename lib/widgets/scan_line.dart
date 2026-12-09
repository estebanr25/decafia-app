import 'package:flutter/material.dart';

import '../copy/strings.dart';
import '../theme/tokens.dart';

/// Analysis in progress: a highlighter line sweeping the photo, as on a
/// scanner bed. With "remove animations" on, a still veil and a spinner.
class ScanLine extends StatefulWidget {
  const ScanLine({super.key});

  @override
  State<ScanLine> createState() => _ScanLineState();
}

class _ScanLineState extends State<ScanLine> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: S.analyzeRunning,
      liveRegion: true,
      child: ColoredBox(
        color: Tokens.ink.withValues(alpha: 0.35),
        child:
            still
                ? const Center(child: CircularProgressIndicator(color: Tokens.mark))
                : AnimatedBuilder(
                  animation: _c,
                  builder: (context, _) => CustomPaint(painter: _ScanPainter(Tokens.emphasized.transform(_c.value))),
                ),
      ),
    );
  }
}

class _ScanPainter extends CustomPainter {
  const _ScanPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height * t;
    final glow = Rect.fromLTWH(0, y - 36, size.width, 36);
    canvas.drawRect(
      glow,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Tokens.mark.withValues(alpha: 0), Tokens.mark.withValues(alpha: 0.28)],
        ).createShader(glow),
    );
    canvas.drawRect(Rect.fromLTWH(0, y - 1.5, size.width, 3), Paint()..color = Tokens.mark);
  }

  @override
  bool shouldRepaint(_ScanPainter old) => old.t != t;
}
