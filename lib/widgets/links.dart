import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../content/leaf_classes.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

Future<void> openExternal(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

/// Underlined link with a 48 dp touch target.
class LinkText extends StatelessWidget {
  const LinkText(this.label, {super.key, required this.url, this.mono = false});

  final String label;
  final String url;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final base =
        mono ? monoStyle(13, color: Tokens.primary, weight: FontWeight.w400) : Theme.of(context).textTheme.bodyMedium;
    return Semantics(
      link: true,
      child: InkWell(
        onTap: () => openExternal(url),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Tokens.touch),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: Text(
              label,
              style: base?.copyWith(
                color: Tokens.primary,
                decoration: TextDecoration.underline,
                decorationColor: Tokens.primary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A citation followed by its DOI link.
class SourceCitation extends StatelessWidget {
  const SourceCitation(this.source, {super.key});

  final Source source;

  Widget _citation(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: Tokens.ink2);
    final it = source.italic;
    final i = it == null ? -1 : source.citation.indexOf(it);
    if (i < 0) return Text(source.citation, style: style);
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: source.citation.substring(0, i)),
          TextSpan(text: it, style: const TextStyle(fontStyle: FontStyle.italic)),
          TextSpan(text: source.citation.substring(i + it!.length)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [_citation(context), LinkText('doi:${source.doi}', url: source.url, mono: true)],
    );
  }
}
