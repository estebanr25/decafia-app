import 'package:flutter/material.dart';

import '../content/leaf_classes.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Small uppercase mono label, as the landing's section indexes.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color = Tokens.ink2});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(), style: monoStyle(12, color: color, ls: 1.0));
}

/// Square colour key for a class. Never the only cue: always next to a name.
class ClassSwatch extends StatelessWidget {
  const ClassSwatch(this.classKey, {super.key, this.size = 12});

  final String classKey;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: classColor(classKey),
      borderRadius: BorderRadius.circular(1.5),
      border: Border.all(color: Tokens.ink.withValues(alpha: 0.25)),
    ),
  );
}

/// Scientific names and other runs: italic spans in Source Serif 4.
class RichSpans extends StatelessWidget {
  const RichSpans(this.spans, {super.key, this.style});

  final List<Span> spans;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final base = style ?? Theme.of(context).textTheme.bodyLarge!;
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          for (final s in spans)
            TextSpan(text: s.text, style: s.italic ? sciStyle.copyWith(fontSize: (base.fontSize ?? 16) + 1) : null),
        ],
      ),
    );
  }
}

/// Bulleted line with a hanging indent.
class Bullet extends StatelessWidget {
  const Bullet(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final s = style ?? Theme.of(context).textTheme.bodyLarge;
    return Padding(
      padding: const EdgeInsets.only(top: Tokens.s1),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Text('—  ', style: s?.copyWith(color: Tokens.ink2)), Expanded(child: Text(text, style: s))],
      ),
    );
  }
}

/// Bordered white panel (cards without shadows, as on the landing).
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(Tokens.s4), this.color});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? Tokens.white,
      borderRadius: BorderRadius.circular(Tokens.radiusCard),
      border: Border.all(color: Tokens.rule),
    ),
    child: child,
  );
}

/// Left-ruled note, as the landing's aside-note.
class AsideNote extends StatelessWidget {
  const AsideNote({super.key, required this.child, this.ruleColor = Tokens.primary});

  final Widget child;
  final Color ruleColor;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(Tokens.s4, Tokens.s3, Tokens.s4, Tokens.s3),
    decoration: BoxDecoration(color: Tokens.white, border: Border(left: BorderSide(color: ruleColor, width: 3))),
    child: child,
  );
}

/// Centered empty state with a title, body and optional action.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.body, this.action});

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Tokens.s6, vertical: Tokens.s7),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: Tokens.ink2),
          const SizedBox(height: Tokens.s4),
          Text(title, style: tt.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: Tokens.s2),
          Text(body, style: tt.bodyMedium?.copyWith(color: Tokens.ink2), textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: Tokens.s5), action!],
        ],
      ),
    );
  }
}
