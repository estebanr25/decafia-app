import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../content/leaf_classes.dart';
import '../copy/strings.dart';
import '../models/diagnosis.dart';
import '../services/photo_store.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'legacy_badge.dart';

/// One saved analysis in a list: thumbnail, classes found, counts and time.
class DiagnosisCard extends StatelessWidget {
  const DiagnosisCard({super.key, required this.diagnosis, this.onTap, this.showDate = false});

  final Diagnosis diagnosis;
  final VoidCallback? onTap;

  /// Show the date as well as the time (lists not grouped by day).
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final d = diagnosis;
    final tt = Theme.of(context).textTheme;
    final photo = PhotoStore.instance.fileFor(d.imagePath);
    final best = d.maxConfByClass;
    final counts = d.countsByClass;
    final keys = best.keys.toList()..sort((a, b) => best[b]!.compareTo(best[a]!));
    final title = d.isNoDetection ? S.noneName : keys.map(className).join(' · ');
    final detail =
        d.isNoDetection
            ? null
            : d.isLegacy
            ? '${S.confLabel} ${fmtConf(d.confidence)}'
            : keys.map((k) => '${S.count(counts[k] ?? 0)} · ${fmtConf(best[k]!)}').join('   ');
    final time = DateFormat(showDate ? 'dd/MM · HH:mm' : 'HH:mm').format(d.timestamp);

    return Material(
      color: Tokens.white,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Tokens.s4, vertical: Tokens.s3),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(Tokens.radius),
                child: SizedBox.square(
                  dimension: 64,
                  child:
                      photo.existsSync()
                          ? Image.file(photo, fit: BoxFit.cover, cacheWidth: 192, excludeFromSemantics: true)
                          : const ColoredBox(
                            color: Tokens.paper2,
                            child: Icon(Icons.image_not_supported_outlined, color: Tokens.ink2),
                          ),
                ),
              ),
              const SizedBox(width: Tokens.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (d.isNoDetection)
                          const SizedBox.shrink()
                        else
                          for (final k in keys) ...[ClassSwatch(k), const SizedBox(width: 4)],
                        if (!d.isNoDetection) const SizedBox(width: 2),
                        Expanded(
                          child: Text(title, style: tt.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
                    if (detail != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        detail,
                        style: monoStyle(12, color: Tokens.ink2),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (d.notes.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        d.notes,
                        style: tt.bodySmall?.copyWith(color: Tokens.ink2),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: Tokens.s2),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(time, style: monoStyle(12, color: Tokens.ink2)),
                  if (d.isLegacy) ...[const SizedBox(height: 4), const LegacyBadge()],
                  if (!d.hasLocation)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Icon(
                        Icons.location_off_outlined,
                        size: 16,
                        color: Tokens.ink2,
                        semanticLabel: S.locNoneTitle,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
