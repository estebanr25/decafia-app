import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../content/leaf_classes.dart';
import '../copy/strings.dart';
import '../models/diagnosis.dart';
import '../providers/diagnosis_provider.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/diagnosis_card.dart';
import 'result_screen.dart';

/// Saved analyses grouped by day, with a class filter and a notes search.
/// Swipe to delete, with "Deshacer".
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String? _filter; // class key, kNoDetection, or null for all
  String _query = '';

  bool _matches(Diagnosis d) {
    if (_filter == kNoDetection && !d.isNoDetection) return false;
    if (_filter != null && _filter != kNoDetection && !d.countsByClass.containsKey(_filter)) return false;
    if (_query.isNotEmpty && !d.notes.toLowerCase().contains(_query.toLowerCase())) return false;
    return true;
  }

  String _dayLabel(DateTime t) {
    final now = DateTime.now();
    final day = DateTime(t.year, t.month, t.day);
    final today = DateTime(now.year, now.month, now.day);
    if (day == today) return S.historyToday;
    if (day == today.subtract(const Duration(days: 1))) return S.historyYesterday;
    return DateFormat('d MMM yyyy', 'es').format(t);
  }

  Future<void> _remove(DiagnosisProvider provider, Diagnosis d) async {
    final messenger = ScaffoldMessenger.of(context);
    await provider.removeWithUndo(d);
    messenger.hideCurrentSnackBar();
    final closed =
        messenger
            .showSnackBar(
              SnackBar(
                content: const Text(S.historyDeleted),
                duration: const Duration(seconds: 6),
                action: SnackBarAction(label: S.snackUndo, onPressed: () => provider.undoRemoval(d)),
              ),
            )
            .closed;
    await closed;
    await provider.commitRemoval(d);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DiagnosisProvider>();
    final all = provider.history;
    final items = all.where(_matches).toList();
    final tt = Theme.of(context).textTheme;

    // Flatten into day headers + rows.
    final rows = <Object>[];
    String? lastDay;
    for (final d in items) {
      final label = _dayLabel(d.timestamp);
      if (label != lastDay) {
        rows.add(label);
        lastDay = label;
      }
      rows.add(d);
    }

    final filters = <(String?, String)>[
      (null, S.historyAll),
      for (final c in kLeafClasses) (c.key, c.name),
      (kNoDetection, S.noneName),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text(S.historyTitle)),
      body:
          all.isEmpty
              ? const Center(
                child: EmptyState(
                  icon: Icons.photo_library_outlined,
                  title: S.historyEmptyTitle,
                  body: S.historyEmptyBody,
                ),
              )
              : CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(Tokens.s4, Tokens.s1, Tokens.s4, Tokens.s2),
                      child: TextField(
                        onChanged: (v) => setState(() => _query = v.trim()),
                        textInputAction: TextInputAction.search,
                        decoration: const InputDecoration(hintText: S.historySearch, prefixIcon: Icon(Icons.search)),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 56,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: Tokens.s4),
                        itemCount: filters.length,
                        separatorBuilder: (_, __) => const SizedBox(width: Tokens.s2),
                        itemBuilder: (_, i) {
                          final (key, label) = filters[i];
                          return Center(
                            child: FilterChip(
                              selected: _filter == key,
                              showCheckmark: false,
                              avatar: key == null || key == kNoDetection ? null : ClassSwatch(key),
                              label: Text(label),
                              onSelected: (_) => setState(() => _filter = key),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  if (items.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: EmptyState(icon: Icons.filter_alt_off_outlined, title: S.historyEmptyFiltered, body: ''),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.only(bottom: 112),
                      sliver: SliverList.builder(
                        itemCount: rows.length,
                        itemBuilder: (context, i) {
                          final row = rows[i];
                          if (row is String) {
                            return Padding(
                              padding: const EdgeInsets.fromLTRB(Tokens.s4, Tokens.s4, Tokens.s4, Tokens.s2),
                              child: Semantics(
                                header: true,
                                child: Text(row, style: tt.titleSmall?.copyWith(color: Tokens.ink2)),
                              ),
                            );
                          }
                          final d = row as Diagnosis;
                          return Dismissible(
                            key: ValueKey('dx-${d.id}'),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              color: Tokens.danger,
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: Tokens.s5),
                              child: const Icon(Icons.delete_outline, color: Tokens.white),
                            ),
                            onDismissed: (_) => _remove(provider, d),
                            child: Semantics(
                              customSemanticsActions: {
                                const CustomSemanticsAction(label: S.historyDeleteConfirm): () => _remove(provider, d),
                              },
                              child: Column(
                                children: [
                                  DiagnosisCard(
                                    diagnosis: d,
                                    onTap:
                                        () => Navigator.of(
                                          context,
                                        ).push(MaterialPageRoute(builder: (_) => ResultScreen(diagnosis: d))),
                                  ),
                                  const Divider(height: 1),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
    );
  }
}
