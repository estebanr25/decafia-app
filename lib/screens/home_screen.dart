import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../content/leaf_classes.dart';
import '../copy/strings.dart';
import '../models/diagnosis.dart';
import '../providers/diagnosis_provider.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import '../widgets/diagnosis_card.dart';
import 'result_screen.dart';
import 'settings_screen.dart';

/// Inicio: what the app does, the last 30 days, recent analyses and a tip.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onSelectTab});

  /// Switches the bottom-navigation tab (1 = Historial, 3 = Guía).
  final ValueChanged<int> onSelectTab;

  static final int _tip = math.Random().nextInt(S.homeTips.length);

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DiagnosisProvider>();
    final tt = Theme.of(context).textTheme;
    final recent = provider.history.take(3).toList();
    final since = DateTime.now().subtract(const Duration(days: 30));
    final stats = provider.statsSince(since);
    final analysed30 = provider.history.where((d) => !d.timestamp.isBefore(since)).length;

    return Scaffold(
      appBar: AppBar(
        title: const Wordmark(),
        actions: [
          IconButton(
            tooltip: S.settingsTitle,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Tokens.s4, Tokens.s3, Tokens.s4, 112),
        children: [
          Semantics(header: true, child: Text(S.homeHeroTitle, style: tt.displaySmall)),
          const SizedBox(height: Tokens.s3),
          Text(S.homeHeroBody, style: tt.bodyLarge?.copyWith(color: Tokens.ink2)),
          const SizedBox(height: Tokens.s4),
          _ClassStrip(onTap: () => onSelectTab(3)),
          const SizedBox(height: Tokens.s6),
          const _SectionTitle(S.homeStatsTitle),
          const SizedBox(height: Tokens.s2),
          Panel(
            child:
                analysed30 == 0
                    ? Text(S.homeStatsEmpty, style: tt.bodyMedium?.copyWith(color: Tokens.ink2))
                    : _Stats(stats: stats, total: analysed30),
          ),
          const SizedBox(height: Tokens.s6),
          Row(
            children: [
              const Expanded(child: _SectionTitle(S.homeRecentTitle)),
              if (recent.isNotEmpty) TextButton(onPressed: () => onSelectTab(1), child: const Text(S.homeRecentAll)),
            ],
          ),
          const SizedBox(height: Tokens.s2),
          if (recent.isEmpty)
            const Panel(child: EmptyState(icon: Icons.eco_outlined, title: S.homeEmptyTitle, body: S.homeEmptyBody))
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(Tokens.radiusCard),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: Tokens.rule),
                  borderRadius: BorderRadius.circular(Tokens.radiusCard),
                ),
                child: Column(
                  children: [
                    for (final d in recent) ...[
                      DiagnosisCard(
                        diagnosis: d,
                        showDate: true,
                        onTap:
                            () => Navigator.of(
                              context,
                            ).push(MaterialPageRoute(builder: (_) => ResultScreen(diagnosis: d))),
                      ),
                      if (d != recent.last) const Divider(height: 1),
                    ],
                  ],
                ),
              ),
            ),
          const SizedBox(height: Tokens.s6),
          AsideNote(
            ruleColor: Tokens.mark,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow(S.homeTipTitle),
                const SizedBox(height: Tokens.s1),
                Text(S.homeTips[_tip], style: tt.bodyLarge),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Semantics(header: true, child: Text(text, style: Theme.of(context).textTheme.titleLarge));
}

/// The three classes as small photo plates; opens the guide.
class _ClassStrip extends StatelessWidget {
  const _ClassStrip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: '${S.navGuide}: ${kLeafClasses.map((c) => c.name).join(', ')}',
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Tokens.radiusCard),
          child: Row(
            children: [
              for (final c in kLeafClasses) ...[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(Tokens.radius),
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: Image.asset(c.photoAsset, fit: BoxFit.cover, cacheWidth: 360),
                        ),
                      ),
                      const SizedBox(height: Tokens.s1),
                      Row(
                        children: [
                          ClassSwatch(c.key, size: 10),
                          const SizedBox(width: 6),
                          Flexible(child: Text(c.name, style: tt.titleSmall, overflow: TextOverflow.ellipsis)),
                        ],
                      ),
                    ],
                  ),
                ),
                if (c != kLeafClasses.last) const SizedBox(width: Tokens.s2),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Bars: share of the last-30-day analyses in which each class was found.
class _Stats extends StatelessWidget {
  const _Stats({required this.stats, required this.total});

  final Map<String, int> stats;
  final int total;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final c in kLeafClasses)
          Padding(
            padding: const EdgeInsets.only(bottom: Tokens.s3),
            child: Semantics(
              label: '${c.name}: ${stats[c.key] ?? 0}',
              child: ExcludeSemantics(
                child: Row(
                  children: [
                    SizedBox(width: 76, child: Text(c.name, style: tt.bodyMedium)),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final n = stats[c.key] ?? 0;
                          final w = total == 0 ? 0.0 : box.maxWidth * n / total;
                          return Stack(
                            children: [
                              Container(height: 14, color: Tokens.paper2),
                              Container(
                                height: 14,
                                width: n == 0 ? 0 : math.max(w, 3),
                                decoration: BoxDecoration(
                                  color: c.color,
                                  border: Border.all(color: Tokens.ink.withValues(alpha: 0.25)),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    SizedBox(
                      width: 40,
                      child: Text('${stats[c.key] ?? 0}', textAlign: TextAlign.right, style: monoStyle(15)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Text(S.homeStatsNone(stats[kNoDetection] ?? 0), style: tt.bodyMedium?.copyWith(color: Tokens.ink2)),
      ],
    );
  }
}
