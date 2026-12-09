import 'package:flutter/material.dart';

import '../app_info.dart';
import '../content/leaf_classes.dart';
import '../content/model_card.dart';
import '../copy/strings.dart';
import '../ml/model_info.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import '../widgets/links.dart';

/// Model card, data credits, licenses and privacy. Figures come only from
/// [ModelCard] and [ModelInfo].
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    Widget h(String t) => Padding(
      padding: const EdgeInsets.only(top: Tokens.s6, bottom: Tokens.s2),
      child: Semantics(header: true, child: Text(t, style: tt.titleLarge)),
    );
    return Scaffold(
      appBar: AppBar(title: const Text(S.settingsAbout)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Tokens.s4, Tokens.s3, Tokens.s4, Tokens.s7),
        children: [
          const Align(alignment: Alignment.centerLeft, child: Wordmark(size: 26)),
          const SizedBox(height: Tokens.s2),
          Text(S.tagline, style: tt.bodyMedium?.copyWith(color: Tokens.ink2)),
          h(S.aboutWhatTitle),
          const RichSpans([Span(S.aboutWhatPre), Span(S.aboutWhatSci, italic: true), Span(S.aboutWhatPost)]),
          const SizedBox(height: Tokens.s4),
          AsideNote(child: Text(S.disclaimerLong, style: tt.bodyMedium)),
          h(S.aboutModelTitle),
          Text('${ModelInfo.id} · ${S.aboutModelKind}', style: tt.bodyLarge),
          const SizedBox(height: Tokens.s2),
          const Eyebrow('SHA-256'),
          SelectableText(ModelInfo.sha256, style: monoStyle(12, color: Tokens.ink2, weight: FontWeight.w400)),
          h(S.aboutMetricsTitle),
          Text(S.aboutMetricsIntro, style: tt.bodyMedium),
          const SizedBox(height: Tokens.s3),
          const _MetricsTable(),
          const SizedBox(height: Tokens.s3),
          Text(S.aboutMetricsNote, style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: Tokens.s1),
          Text(S.aboutMetricsHelp, style: tt.bodySmall?.copyWith(color: Tokens.ink2)),
          h(S.aboutDataTitle),
          Text(S.aboutDataBody, style: tt.bodyMedium),
          const LinkText('doi:${ModelCard.datasetDoi}', url: 'https://doi.org/${ModelCard.datasetDoi}', mono: true),
          Text(S.aboutDataCredit, style: tt.bodyMedium),
          const LinkText('doi:${ModelCard.silvaDoi}', url: 'https://doi.org/${ModelCard.silvaDoi}', mono: true),
          h(S.aboutLicensesTitle),
          Text(S.aboutLicenses, style: tt.bodyMedium),
          const SizedBox(height: Tokens.s2),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed:
                  () => showLicensePage(
                    context: context,
                    applicationName: S.appName,
                    applicationVersion: kAppVersion,
                    applicationIcon: const Padding(padding: EdgeInsets.all(8), child: BrandMark(size: 48)),
                  ),
              child: const Text(S.aboutOpenLicenses),
            ),
          ),
          h(S.aboutPrivacyTitle),
          Text(S.aboutPrivacy, style: tt.bodyMedium),
          const SizedBox(height: Tokens.s6),
          const Divider(),
          const SizedBox(height: Tokens.s4),
          Text(S.aboutAuthor, style: tt.bodyMedium),
          const LinkText(S.aboutWebsite, url: ModelCard.website),
          Text(S.aboutVersion(kAppVersion), style: monoStyle(12, color: Tokens.ink2)),
        ],
      ),
    );
  }
}

class _MetricsTable extends StatelessWidget {
  const _MetricsTable();

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    TableRow row(Widget name, String a, String b, {bool head = false}) => TableRow(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: head ? Tokens.ink : Tokens.rule))),
      children: [
        Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: name),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(a, textAlign: TextAlign.right, style: head ? monoStyle(12, color: Tokens.ink2) : monoStyle(15)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(b, textAlign: TextAlign.right, style: head ? monoStyle(12, color: Tokens.ink2) : monoStyle(15)),
        ),
      ],
    );
    return Table(
      columnWidths: const {0: FlexColumnWidth(1.4), 1: FlexColumnWidth(), 2: FlexColumnWidth()},
      children: [
        row(const SizedBox.shrink(), S.aboutMetricsHead1, S.aboutMetricsHead2, head: true),
        for (final e in ModelCard.metrics.entries)
          row(
            Row(
              children: [
                if (e.key != 'all') ...[ClassSwatch(e.key), const SizedBox(width: Tokens.s2)],
                Text(e.key == 'all' ? S.aboutMetricsAll : className(e.key), style: tt.bodyLarge),
              ],
            ),
            fmtMetric(e.value.$1),
            fmtMetric(e.value.$2),
          ),
      ],
    );
  }
}
