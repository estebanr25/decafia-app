import 'dart:async';

import 'package:flutter/foundation.dart';

import '../app_info.dart';
import '../ml/model_info.dart';
import '../models/diagnosis.dart';
import '../services/database_service.dart';
import '../services/location_service.dart';
import '../services/ml_service.dart';
import '../services/photo_store.dart';
import '../utils/log.dart';

enum AnalysisState { idle, analyzing }

/// Result of one "Analizar" tap.
sealed class AnalysisOutcome {}

/// The model ran and the diagnosis was saved (auto-save; can be undone).
class AnalysisSaved extends AnalysisOutcome {
  AnalysisSaved(this.diagnosis);
  final Diagnosis diagnosis;
}

/// Nothing was saved; [mode] says why. No numbers are fabricated.
class AnalysisFailed extends AnalysisOutcome {
  AnalysisFailed(this.mode, this.reason);
  final MlFailureMode mode;
  final String reason;
}

class DiagnosisProvider extends ChangeNotifier {
  DiagnosisProvider({
    DatabaseService? db,
    PhotoStore? photos,
    ImageAnalyzer? ml,
    this.locationGrace = const Duration(milliseconds: 1500),
  }) : _db = db ?? DatabaseService.instance,
       _photos = photos ?? PhotoStore.instance,
       _ml = ml ?? MlService.instance;

  final DatabaseService _db;
  final PhotoStore _photos;
  final ImageAnalyzer _ml;

  /// How long a slow GPS fix may delay showing the result.
  final Duration locationGrace;

  List<Diagnosis> _history = [];
  AnalysisState _state = AnalysisState.idle;
  MlFailureMode? _lastFailure;
  bool _isLoading = false;
  int _legacyFallbackCount = 0;

  List<Diagnosis> get history => List.unmodifiable(_history);
  AnalysisState get state => _state;
  MlFailureMode? get lastFailure => _lastFailure;
  bool get isLoading => _isLoading;
  int get legacyFallbackCount => _legacyFallbackCount;
  int get noLocationCount => _history.where((d) => !d.hasLocation).length;

  Future<void> loadHistory() async {
    _isLoading = true;
    notifyListeners();
    _history = await _db.getAllDiagnoses();
    _legacyFallbackCount = await _db.countFallbackCoordinateRows();
    if (_legacyFallbackCount > 0) {
      appLog('DB', '$_legacyFallbackCount row(s) carry the legacy El Socorro fallback coordinate');
    }
    _isLoading = false;
    notifyListeners();
  }

  /// Runs the model on [sourcePath] and, if it produced a result, saves it
  /// at once (photo copied into app storage). [location] runs in parallel;
  /// a fix that arrives after the result is attached to the saved row later.
  Future<AnalysisOutcome> analyzeAndSave(String sourcePath, {Future<GeoPoint?>? location}) async {
    _state = AnalysisState.analyzing;
    _lastFailure = null;
    notifyListeners();
    try {
      final result = await _ml.analyze(sourcePath);
      switch (result) {
        case MlFailure(:final mode, :final reason):
          _lastFailure = mode;
          return AnalysisFailed(mode, reason);
        case MlSuccess(result: final r):
          GeoPoint? fix;
          var fixPending = false;
          if (location != null) {
            fix = await location.timeout(
              locationGrace,
              onTimeout: () {
                fixPending = true;
                return null;
              },
            );
          }
          final storedPath = await _photos.import(sourcePath);
          final draft = Diagnosis.fromResult(
            r,
            imagePath: storedPath,
            timestamp: DateTime.now(),
            appVersion: kAppVersion,
            latitude: fix?.latitude,
            longitude: fix?.longitude,
          );
          final saved = draft.copyWith(id: await _db.insertDiagnosis(draft));
          _history.insert(0, saved);
          if (fixPending) unawaited(_attachLateLocation(saved.id!, location!));
          return AnalysisSaved(saved);
      }
    } catch (e) {
      appLog('ANALYZE', 'failed: $e');
      _lastFailure = MlFailureMode.inferenceError;
      return AnalysisFailed(MlFailureMode.inferenceError, '$e');
    } finally {
      _state = AnalysisState.idle;
      notifyListeners();
    }
  }

  Future<void> _attachLateLocation(int id, Future<GeoPoint?> location) async {
    final fix = await location;
    if (fix == null) return;
    final idx = _history.indexWhere((d) => d.id == id);
    if (idx == -1) return; // undone or deleted meanwhile
    await _db.updateLocation(id, fix.latitude, fix.longitude);
    _history[idx] = _history[idx].copyWith(latitude: fix.latitude, longitude: fix.longitude);
    notifyListeners();
  }

  /// Latest version of a saved diagnosis (e.g. after notes or a late GPS fix).
  Diagnosis? byId(int id) {
    for (final d in _history) {
      if (d.id == id) return d;
    }
    return null;
  }

  /// Removes the row but keeps its photo until [commitRemoval], so the
  /// history list can offer "Deshacer".
  Future<void> removeWithUndo(Diagnosis d) async {
    if (d.id == null) return;
    await _db.deleteDiagnosis(d.id!);
    _history.removeWhere((x) => x.id == d.id);
    notifyListeners();
  }

  /// Puts back a row removed with [removeWithUndo] (same id and photo).
  Future<void> undoRemoval(Diagnosis d) async {
    if (d.id == null || byId(d.id!) != null) return;
    await _db.restoreDiagnosis(d);
    _history
      ..add(d)
      ..sort((a, b) {
        final t = b.timestamp.compareTo(a.timestamp);
        return t != 0 ? t : (b.id ?? 0).compareTo(a.id ?? 0);
      });
    notifyListeners();
  }

  /// Deletes the photo of a row removed with [removeWithUndo], unless it
  /// was restored meanwhile.
  Future<void> commitRemoval(Diagnosis d) async {
    if (d.id != null && byId(d.id!) != null) return;
    await _photos.deleteIfOwned(d.imagePath);
  }

  /// Start-up clean-up of photos whose undo window was interrupted.
  Future<void> sweepOrphanPhotos() async {
    final removed = await _photos.sweepOrphans({for (final d in _history) d.imagePath});
    if (removed > 0) appLog('PHOTOS', 'removed $removed orphan photo(s)');
  }

  /// Number of saved analyses since [since] where each class was detected,
  /// plus "Sin detecciones" under [kNoDetection].
  Map<String, int> statsSince(DateTime since) {
    final stats = <String, int>{for (final k in ModelInfo.classKeys) k: 0, kNoDetection: 0};
    for (final d in _history) {
      if (d.timestamp.isBefore(since)) continue;
      if (d.isNoDetection) {
        stats[kNoDetection] = stats[kNoDetection]! + 1;
      } else {
        for (final k in d.countsByClass.keys) {
          stats[k] = (stats[k] ?? 0) + 1;
        }
      }
    }
    return stats;
  }

  /// Deletes the row and the photo the app copied for it.
  Future<void> deleteDiagnosis(Diagnosis d) async {
    if (d.id == null) return;
    await _db.deleteDiagnosis(d.id!);
    await _photos.deleteIfOwned(d.imagePath);
    _history.removeWhere((x) => x.id == d.id);
    notifyListeners();
  }

  Future<void> updateNotes(int id, String notes) async {
    await _db.updateNotes(id, notes);
    final idx = _history.indexWhere((d) => d.id == id);
    if (idx != -1) {
      _history[idx] = _history[idx].copyWith(notes: notes);
      notifyListeners();
    }
  }

  Future<void> clearHistory() async {
    for (final d in _history) {
      await _photos.deleteIfOwned(d.imagePath);
    }
    await _db.clearAll();
    _history = [];
    notifyListeners();
  }

  // ── Stats ──────────────────────────────────────────────────────────────

  /// Number of diagnoses in which each class was detected. A diagnosis with
  /// several classes counts once for each; "Sin detecciones" is not a class.
  Map<String, int> get classStats {
    final stats = <String, int>{for (final k in ModelInfo.classKeys) k: 0};
    for (final d in _history) {
      for (final k in d.countsByClass.keys) {
        stats[k] = (stats[k] ?? 0) + 1;
      }
    }
    stats.removeWhere((_, v) => v == 0);
    return stats;
  }

  int get noDetectionCount => _history.where((d) => d.isNoDetection).length;

  List<Diagnosis> get historyWithLocation => _history.where((d) => d.hasLocation).toList();
}
