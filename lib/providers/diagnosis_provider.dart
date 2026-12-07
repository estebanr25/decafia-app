import 'package:flutter/foundation.dart';
import '../ml/detection.dart';
import '../models/diagnosis.dart';
import '../services/database_service.dart';
import '../services/ml_service.dart';

enum AnalysisState { idle, analyzing, done, error }

class DiagnosisProvider extends ChangeNotifier {
  List<Diagnosis> _history = [];
  AnalysisState _state = AnalysisState.idle;
  DetectionResult? _lastResult;
  bool _noDetection = false;
  MlFailureMode? _failureMode;
  String? _errorMessage;
  bool _isLoading = false;
  int _legacyFallbackCount = 0;

  List<Diagnosis> get history => List.unmodifiable(_history);
  AnalysisState get state => _state;
  /// Full result of the last live analysis (boxes, timings, model id).
  DetectionResult? get lastResult => _lastResult;

  /// Highest model confidence per detected class, highest first.
  Map<String, double> get lastProbabilities =>
      Map.unmodifiable(_lastResult?.maxConfByClass ?? const {});
  bool get noDetection => _noDetection;
  MlFailureMode? get failureMode => _failureMode;

  /// Detections of the top class after NMS (0 when nothing was detected).
  int get lastLesionCount {
    final top = _lastResult?.top;
    if (top == null) return 0;
    return _lastResult!.countsByClass[top.classKey] ?? 0;
  }
  String? get errorMessage => _errorMessage;
  bool get isLoading => _isLoading;
  int get legacyFallbackCount => _legacyFallbackCount;
  int get noLocationCount =>
      _history.where((d) => d.latitude == null).length;

  // ── History management ────────────────────────────────────────────────────

  Future<void> loadHistory() async {
    _isLoading = true;
    notifyListeners();
    _history = await DatabaseService.instance.getAllDiagnoses();
    _legacyFallbackCount =
        await DatabaseService.instance.countFallbackCoordinateRows();
    if (_legacyFallbackCount > 0) {
      debugPrint(
          'GPS: $_legacyFallbackCount row(s) carry the legacy El Socorro fallback coordinate.');
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<Diagnosis?> analyze(String imagePath,
      {double? lat, double? lon}) async {
    _state = AnalysisState.analyzing;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await MlService.instance.analyze(imagePath);

      final String disease;
      final double confidence;
      switch (result) {
        case MlSuccess(result: final r):
          _lastResult = r;
          _failureMode = null;
          final top = r.top;
          _noDetection = top == null;
          disease = top?.classKey ?? 'no_detection';
          confidence = top?.conf ?? 0.0;
        case MlFailure(mode: final mode):
          // No fabricated values; the caller must not persist this result.
          _lastResult = null;
          _noDetection = false;
          _failureMode = mode;
          disease = 'model_unavailable';
          confidence = 0.0;
      }

      final d = Diagnosis(
        imagePath: imagePath,
        disease: disease,
        confidence: confidence,
        latitude: lat,
        longitude: lon,
        timestamp: DateTime.now(),
      );

      _state = AnalysisState.done;
      notifyListeners();
      return d;
    } catch (e) {
      _state = AnalysisState.error;
      _errorMessage = e.toString();
      notifyListeners();
      return null;
    }
  }

  Future<Diagnosis> saveDiagnosis(Diagnosis d) async {
    final id = await DatabaseService.instance.insertDiagnosis(d);
    final saved = d.copyWith(id: id);
    _history.insert(0, saved);
    notifyListeners();
    return saved;
  }

  Future<void> deleteDiagnosis(int id) async {
    await DatabaseService.instance.deleteDiagnosis(id);
    _history.removeWhere((d) => d.id == id);
    notifyListeners();
  }

  Future<void> updateNotes(int id, String notes) async {
    await DatabaseService.instance.updateNotes(id, notes);
    final idx = _history.indexWhere((d) => d.id == id);
    if (idx != -1) {
      _history[idx] = _history[idx].copyWith(notes: notes);
      notifyListeners();
    }
  }

  Future<void> clearHistory() async {
    await DatabaseService.instance.clearAll();
    _history = [];
    notifyListeners();
  }

  void resetState() {
    _state = AnalysisState.idle;
    _lastResult = null;
    _noDetection = false;
    _failureMode = null;
    _errorMessage = null;
    notifyListeners();
  }

  // ── Stats ─────────────────────────────────────────────────────────────────

  Map<String, int> get diseaseStats {
    final stats = <String, int>{};
    for (final d in _history) {
      stats[d.disease] = (stats[d.disease] ?? 0) + 1;
    }
    return stats;
  }

  List<Diagnosis> get historyWithLocation =>
      _history.where((d) => d.latitude != null && d.longitude != null).toList();
}
