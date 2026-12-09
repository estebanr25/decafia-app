import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../content/leaf_classes.dart';
import '../copy/strings.dart';
import '../models/diagnosis.dart';
import '../providers/diagnosis_provider.dart';
import '../services/photo_store.dart';
import '../services/share_service.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/detection_overlay.dart';
import '../widgets/legacy_badge.dart';
import 'photo_viewer_screen.dart';

/// Shows one saved analysis. Everything on screen comes from the
/// [Diagnosis] (looked up again by id, so a late GPS fix or edited notes
/// appear); nothing is read from the provider's last-analysis state.
///
/// [isNew] = it was just analysed and auto-saved: a "Deshacer" snackbar
/// lets the user discard it. Otherwise the screen is read-only except notes.
class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.diagnosis, this.isNew = false});

  final Diagnosis diagnosis;
  final bool isNew;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  late final TextEditingController _notes = TextEditingController(text: widget.diagnosis.notes);
  bool _notesDirty = false;
  bool _discarded = false;
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    if (widget.isNew) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showSavedSnackBar());
    }
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  void _showSavedSnackBar() {
    if (!mounted) return;
    // Captured now so "Deshacer" still works if the user already went back.
    final provider = context.read<DiagnosisProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final id = widget.diagnosis.id!;
    messenger.showSnackBar(
      SnackBar(
        content: const Text(S.snackSaved),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
          label: S.snackUndo,
          onPressed: () async {
            if (_discarded) return;
            _discarded = true;
            await provider.deleteDiagnosis(provider.byId(id) ?? widget.diagnosis);
            if (mounted) Navigator.of(context).pop();
            messenger.showSnackBar(const SnackBar(content: Text(S.snackDiscarded)));
          },
        ),
      ),
    );
  }

  Future<void> _saveNotes(Diagnosis d) async {
    await context.read<DiagnosisProvider>().updateNotes(d.id!, _notes.text.trim());
    if (!mounted) return;
    setState(() => _notesDirty = false);
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(S.notesSaved)));
  }

  Future<void> _share(Diagnosis d) async {
    setState(() => _sharing = true);
    try {
      await ShareService.share(d);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(S.shareFailed)));
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DiagnosisProvider>();
    final d = (widget.diagnosis.id == null ? null : provider.byId(widget.diagnosis.id!)) ?? widget.diagnosis;
    final tt = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isNew ? S.resultTitleNew : S.resultTitleSaved),
        actions: [
          IconButton(tooltip: S.share, onPressed: _sharing ? null : () => _share(d), icon: const Icon(Icons.ios_share)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Tokens.s6),
        children: [
          _Photo(diagnosis: d),
          Padding(
            padding: const EdgeInsets.fromLTRB(Tokens.s4, Tokens.s3, Tokens.s4, 0),
            child: Row(
              children: [
                Text(DateFormat('dd/MM/yyyy · HH:mm').format(d.timestamp), style: monoStyle(13, color: Tokens.ink2)),
                const Spacer(),
                if (d.isLegacy) const LegacyBadge(),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Tokens.s4, Tokens.s3, Tokens.s4, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (d.isNoDetection) const _NoDetectionPanel() else _DetectionsPanel(diagnosis: d),
                if (d.isLegacy) ...[
                  const SizedBox(height: Tokens.s3),
                  Text(S.legacyBody, style: tt.bodyMedium?.copyWith(color: Tokens.ink2)),
                ],
                const SizedBox(height: Tokens.s5),
                Text(S.todoTitle, style: tt.titleMedium),
                const SizedBox(height: Tokens.s1),
                for (final line in S.todo) Bullet(line),
                const SizedBox(height: Tokens.s4),
                AsideNote(child: Text(S.disclaimerShort, style: tt.bodyMedium?.copyWith(color: Tokens.ink))),
                const SizedBox(height: Tokens.s4),
                const Divider(),
                _LocationTile(diagnosis: d),
                const Divider(),
                const SizedBox(height: Tokens.s4),
                Text(S.notesTitle, style: tt.titleMedium),
                const SizedBox(height: Tokens.s2),
                TextField(
                  controller: _notes,
                  maxLines: 3,
                  minLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (v) => setState(() => _notesDirty = v.trim() != d.notes),
                  decoration: const InputDecoration(hintText: S.notesHint),
                ),
                const SizedBox(height: Tokens.s2),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: _notesDirty ? () => _saveNotes(d) : null,
                    child: const Text(S.notesSave),
                  ),
                ),
                if (!d.isLegacy) ...[
                  const SizedBox(height: Tokens.s4),
                  Text(S.meta(d.modelId, d.inferenceMs ?? 0), style: monoStyle(12, color: Tokens.ink2)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Photo with boxes; tap opens the zoomable viewer.
class _Photo extends StatelessWidget {
  const _Photo({required this.diagnosis});

  final Diagnosis diagnosis;

  @override
  Widget build(BuildContext context) {
    final d = diagnosis;
    final file = PhotoStore.instance.fileFor(d.imagePath);
    final size =
        (d.imageWidth != null && d.imageHeight != null)
            ? Size(d.imageWidth!.toDouble(), d.imageHeight!.toDouble())
            : null;
    if (!file.existsSync()) {
      return const SizedBox(height: 200, child: PhotoMissing());
    }
    final height = (MediaQuery.sizeOf(context).height * 0.42).clamp(220.0, 420.0);
    return Semantics(
      button: true,
      label: S.photoOpenHint,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PhotoViewerScreen(diagnosis: d))),
        child: SizedBox(
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Hero(tag: 'photo-${d.id}', child: DetectionImage(file: file, detections: d.detections, imageSize: size)),
              const Positioned(
                right: Tokens.s3,
                bottom: Tokens.s3,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Tokens.paper,
                    borderRadius: BorderRadius.all(Radius.circular(Tokens.radius)),
                  ),
                  child: Padding(padding: EdgeInsets.all(6), child: Icon(Icons.zoom_in, size: 22, color: Tokens.ink)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One row per detected class: detections after NMS and the highest model
/// confidence. No severity: the model does not measure it.
class _DetectionsPanel extends StatelessWidget {
  const _DetectionsPanel({required this.diagnosis});

  final Diagnosis diagnosis;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final counts = diagnosis.countsByClass;
    final best = diagnosis.maxConfByClass;
    final keys = best.keys.toList()..sort((a, b) => best[b]!.compareTo(best[a]!));
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final cls in keys) ...[
            Row(
              children: [
                ClassSwatch(cls, size: 14),
                const SizedBox(width: Tokens.s2),
                Expanded(child: Text(className(cls), style: tt.headlineSmall)),
                if (!diagnosis.isLegacy) Text(S.count(counts[cls] ?? 0), style: tt.bodyMedium),
              ],
            ),
            const SizedBox(height: Tokens.s1),
            Row(
              children: [
                Expanded(child: Text(S.confMaxLabel, style: tt.bodyMedium?.copyWith(color: Tokens.ink2))),
                Text(fmtConf(best[cls]!), style: monoStyle(17)),
              ],
            ),
            if (cls != keys.last) const Padding(padding: EdgeInsets.symmetric(vertical: Tokens.s3), child: Divider()),
          ],
          const SizedBox(height: Tokens.s3),
          Text(S.confHelp, style: tt.bodySmall?.copyWith(color: Tokens.ink2)),
        ],
      ),
    );
  }
}

class _NoDetectionPanel extends StatelessWidget {
  const _NoDetectionPanel();

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(S.noneTitle, style: tt.headlineSmall),
          const SizedBox(height: Tokens.s2),
          Text(S.noneBody, style: tt.bodyLarge),
          const SizedBox(height: Tokens.s2),
          Text(S.noneCaution, style: tt.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: Tokens.s3),
          Text(S.noneTipsTitle, style: tt.titleSmall),
          for (final tip in S.noneTips) Bullet(tip, style: tt.bodyMedium),
        ],
      ),
    );
  }
}

class _LocationTile extends StatelessWidget {
  const _LocationTile({required this.diagnosis});

  final Diagnosis diagnosis;

  @override
  Widget build(BuildContext context) {
    final d = diagnosis;
    if (!d.hasLocation) {
      return const ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.location_off_outlined),
        title: Text(S.locNoneTitle),
        subtitle: Text(S.locNoneBody),
      );
    }
    final coords = '${d.latitude!.toStringAsFixed(5)}, ${d.longitude!.toStringAsFixed(5)}';
    if (d.hasLegacyFallbackLocation) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.wrong_location_outlined),
        title: const Text(S.locFakeTitle),
        subtitle: Text('$coords\n${S.locFakeBody}'),
        isThreeLine: true,
      );
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.location_on_outlined),
      title: const Text(S.locOk),
      subtitle: Text(coords, style: monoStyle(13, color: Tokens.ink2)),
    );
  }
}
