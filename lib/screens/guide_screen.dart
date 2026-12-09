import 'package:flutter/material.dart';

import '../content/leaf_classes.dart';
import '../copy/strings.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/links.dart';

/// What the app can detect, with sourced descriptions only. No doses,
/// prices, deadlines or severity: see claude/app-v2-phase3-copy.md.
class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text(S.navGuide)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Tokens.s4, Tokens.s2, Tokens.s4, 112),
        children: [
          Text(S.guideIntro, style: tt.bodyLarge?.copyWith(color: Tokens.ink2)),
          const SizedBox(height: Tokens.s5),
          for (var i = 0; i < kLeafClasses.length; i++) ...[
            _ClassSection(index: i + 1, leaf: kLeafClasses[i]),
            const SizedBox(height: Tokens.s6),
          ],
          const Divider(),
          const SizedBox(height: Tokens.s5),
          Text(S.noneName, style: tt.headlineSmall),
          const SizedBox(height: Tokens.s2),
          Text(S.noneBody, style: tt.bodyLarge),
          const SizedBox(height: Tokens.s1),
          Text(S.noneCaution, style: tt.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: Tokens.s6),
          Text(S.guideTodo, style: tt.headlineSmall),
          const SizedBox(height: Tokens.s1),
          for (final line in S.todo) Bullet(line),
          const SizedBox(height: Tokens.s4),
          AsideNote(child: Text(S.disclaimerLong, style: tt.bodyMedium)),
        ],
      ),
    );
  }
}

class _ClassSection extends StatelessWidget {
  const _ClassSection({required this.index, required this.leaf});

  final int index;
  final LeafClass leaf;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(Tokens.radiusCard),
          child: AspectRatio(
            aspectRatio: 960 / 512,
            child: Image.asset(leaf.photoAsset, fit: BoxFit.cover, semanticLabel: leaf.photoAlt),
          ),
        ),
        const SizedBox(height: Tokens.s1),
        Text(leaf.photoCredit, style: tt.bodySmall?.copyWith(color: Tokens.ink2)),
        const SizedBox(height: Tokens.s4),
        Row(
          children: [
            Eyebrow('N.º ${index.toString().padLeft(2, '0')}'),
            const SizedBox(width: Tokens.s2),
            ClassSwatch(leaf.key),
          ],
        ),
        const SizedBox(height: Tokens.s1),
        Semantics(header: true, child: Text(leaf.name, style: tt.headlineMedium)),
        const SizedBox(height: Tokens.s2),
        RichSpans(leaf.identity),
        const SizedBox(height: Tokens.s4),
        Text(S.guideLook, style: tt.titleMedium),
        const SizedBox(height: Tokens.s1),
        Text(leaf.look, style: tt.bodyLarge),
        if (leaf.lookSource != null) ...[const SizedBox(height: Tokens.s2), SourceCitation(leaf.lookSource!)],
        if (leaf.note != null) ...[
          const SizedBox(height: Tokens.s4),
          AsideNote(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow(S.guideNote),
                const SizedBox(height: Tokens.s1),
                Text(leaf.note!, style: tt.bodyLarge),
                if (leaf.noteSource != null && leaf.noteSource != leaf.lookSource) ...[
                  const SizedBox(height: Tokens.s2),
                  SourceCitation(leaf.noteSource!),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
