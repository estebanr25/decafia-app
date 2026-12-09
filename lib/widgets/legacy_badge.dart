import 'package:flutter/material.dart';

import '../copy/strings.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Discreet marker for analyses made with the old 4-class model.
class LegacyBadge extends StatelessWidget {
  const LegacyBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: S.legacyBadgeSemantics,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(border: Border.all(color: Tokens.field), borderRadius: BorderRadius.circular(2)),
          child: Text(S.legacyBadge, style: monoStyle(11, color: Tokens.ink2)),
        ),
      ),
    );
  }
}
