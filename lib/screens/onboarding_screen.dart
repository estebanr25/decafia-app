import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../content/leaf_classes.dart';
import '../copy/strings.dart';
import '../theme/tokens.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';

const _kOnboardingDone = 'onboarding_done_v2';

Future<bool> onboardingDone() async => (await SharedPreferences.getInstance()).getBool(_kOnboardingDone) ?? false;

/// Three short pages on first launch: what it detects, how to take the
/// photo, and that everything stays on the phone.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _page = 0;

  static const _content = [(S.onb1Title, S.onb1Body), (S.onb2Title, S.onb2Body), (S.onb3Title, S.onb3Body)];

  Future<void> _finish() async {
    await (await SharedPreferences.getInstance()).setBool(_kOnboardingDone, true);
    widget.onDone();
  }

  void _next() {
    if (_page == _content.length - 1) {
      _finish();
    } else {
      _pages.nextPage(
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : Tokens.medium,
        curve: Tokens.emphasized,
      );
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final last = _page == _content.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Tokens.s4, Tokens.s2, Tokens.s2, 0),
              child: Row(
                children: [
                  const Wordmark(size: 18),
                  const Spacer(),
                  if (!last) TextButton(onPressed: _finish, child: const Text(S.onbSkip)),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (p) => setState(() => _page = p),
                children: [
                  for (var i = 0; i < _content.length; i++)
                    LayoutBuilder(
                      builder:
                          (context, box) => SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(horizontal: Tokens.s5),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(minHeight: box.maxHeight),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: Tokens.s4),
                                  Center(
                                    child: _Visual(
                                      i,
                                      maxSide:
                                          (box.maxWidth - 2 * Tokens.s5).clamp(160.0, 420.0).toDouble() <
                                                  box.maxHeight * 0.5
                                              ? (box.maxWidth - 2 * Tokens.s5).clamp(160.0, 420.0).toDouble()
                                              : (box.maxHeight * 0.5).clamp(120.0, 420.0).toDouble(),
                                    ),
                                  ),
                                  const SizedBox(height: Tokens.s6),
                                  Eyebrow('${i + 1} / ${_content.length}'),
                                  const SizedBox(height: Tokens.s2),
                                  Semantics(header: true, child: Text(_content[i].$1, style: tt.headlineMedium)),
                                  const SizedBox(height: Tokens.s3),
                                  Text(_content[i].$2, style: tt.bodyLarge?.copyWith(color: Tokens.ink2)),
                                  const SizedBox(height: Tokens.s5),
                                ],
                              ),
                            ),
                          ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Tokens.s5, 0, Tokens.s5, Tokens.s4),
              child: Row(
                children: [
                  for (var i = 0; i < _content.length; i++)
                    AnimatedContainer(
                      duration: Tokens.fast,
                      margin: const EdgeInsets.only(right: 6),
                      width: i == _page ? 22 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _page ? Tokens.primary : Tokens.rule,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  const Spacer(),
                  SizedBox(
                    height: Tokens.touchPrimary,
                    child: FilledButton(onPressed: _next, child: Text(last ? S.onbStart : S.onbNext)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Visual extends StatelessWidget {
  const _Visual(this.index, {required this.maxSide});

  final int index;
  final double maxSide;

  @override
  Widget build(BuildContext context) {
    final w = maxSide;
    switch (index) {
      case 0:
        return SizedBox(
          width: w,
          child: Row(
            children: [
              for (final c in kLeafClasses) ...[
                Expanded(
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(Tokens.radius),
                        child: AspectRatio(
                          aspectRatio: 0.8,
                          child: Image.asset(c.photoAsset, fit: BoxFit.cover, semanticLabel: c.photoAlt),
                        ),
                      ),
                      const SizedBox(height: Tokens.s2),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ClassSwatch(c.key, size: 10),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              c.name,
                              style: Theme.of(context).textTheme.titleSmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (c != kLeafClasses.last) const SizedBox(width: Tokens.s2),
              ],
            ],
          ),
        );
      case 1:
        return SizedBox.square(
          dimension: w * 0.8,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: const EdgeInsets.all(18),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(Tokens.radius),
                  child: Image.asset(kLeafClasses.first.photoAsset, fit: BoxFit.cover, excludeFromSemantics: true),
                ),
              ),
              const CustomPaint(painter: _Corners()),
            ],
          ),
        );
      default:
        return Container(
          width: w * 0.7,
          height: w * 0.7,
          decoration: BoxDecoration(color: Tokens.deep, borderRadius: BorderRadius.circular(Tokens.radiusCard)),
          alignment: Alignment.center,
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.phone_android, size: 72, color: Tokens.onDeep),
              SizedBox(height: Tokens.s3),
              Icon(Icons.wifi_off, size: 28, color: Tokens.onDeep2),
            ],
          ),
        );
    }
  }
}

/// Viewfinder corners, as in the brand mark.
class _Corners extends CustomPainter {
  const _Corners();

  @override
  void paint(Canvas canvas, Size size) {
    final p =
        Paint()
          ..color = Tokens.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3;
    const l = 34.0;
    final w = size.width, h = size.height;
    final path =
        Path()
          ..moveTo(0, l)
          ..lineTo(0, 0)
          ..lineTo(l, 0)
          ..moveTo(w - l, 0)
          ..lineTo(w, 0)
          ..lineTo(w, l)
          ..moveTo(w, h - l)
          ..lineTo(w, h)
          ..lineTo(w - l, h)
          ..moveTo(l, h)
          ..lineTo(0, h)
          ..lineTo(0, h - l);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_Corners old) => false;
}
