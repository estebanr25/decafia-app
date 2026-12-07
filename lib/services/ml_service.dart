import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:onnxruntime_v2/onnxruntime_v2.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../ml/detection.dart';
import '../ml/model_info.dart';
import '../ml/postprocess.dart';
import '../ml/preprocess.dart';
import '../utils/log.dart';

enum MlFailureMode { timeout, inferenceError, modelMissing }

sealed class MlResult {}

/// The model ran. `result.detections` may be empty ("Sin detecciones").
class MlSuccess extends MlResult {
  MlSuccess(this.result);
  final DetectionResult result;
}

/// The model could not produce a result. No numbers are fabricated.
class MlFailure extends MlResult {
  MlFailure(this.mode, this.reason);
  final MlFailureMode mode;
  final String reason;
}

/// Anything that can analyse a photo (the real model, or a fake in tests).
abstract interface class ImageAnalyzer {
  Future<MlResult> analyze(String imagePath);
}

/// Runs `decafia_grouped_v1` on-device with ONNX Runtime.
///
/// All image maths lives in pure functions (`lib/ml/`) so it can be unit
/// tested against Ultralytics fixtures; this class only handles I/O, the
/// session lifecycle, isolates and timeouts.
class MlService implements ImageAnalyzer {
  MlService._();
  static final MlService instance = MlService._();

  /// Provisional. Raise or lower after measuring on a low/mid-range phone.
  static const Duration timeout = Duration(seconds: 30);

  OrtSession? _session;
  OrtSessionOptions? _options;
  Future<void>? _initFuture;
  MlFailure? _initFailure;

  bool get isModelLoaded => _session != null;

  /// Why the model could not be loaded, once initialisation has run.
  MlFailure? get initFailure => _initFailure;

  Future<void> init() => _initFuture ??= _init();

  Future<void> _init() async {
    final sw = Stopwatch()..start();
    try {
      final file = await _ensureModelFile();
      OrtEnv.instance.init();
      final threads = math.max(1, math.min(4, Platform.numberOfProcessors));
      _options = OrtSessionOptions()
        ..setIntraOpNumThreads(threads)
        ..setInterOpNumThreads(1)
        ..setSessionGraphOptimizationLevel(GraphOptimizationLevel.ortEnableAll);
      _session = OrtSession.fromFile(file, _options!);
      appLog('ML', 'session ready in ${sw.elapsedMilliseconds} ms '
          '(threads=$threads, inputs=${_session!.inputNames}, outputs=${_session!.outputNames})');
    } on _ModelMissing catch (e) {
      _initFailure = MlFailure(MlFailureMode.modelMissing, e.message);
      appLog('ML', 'model missing: ${e.message}');
    } catch (e) {
      _initFailure = MlFailure(MlFailureMode.inferenceError, 'Session init failed: $e');
      appLog('ML', 'init failed: $e');
    }
  }

  /// ONNX Runtime needs a file path; assets live inside the APK. The model is
  /// copied once to app-support storage and reused while its size matches.
  Future<File> _ensureModelFile() async {
    final dir = await getApplicationSupportDirectory();
    final file = File(p.join(dir.path, 'models', ModelInfo.fileName));
    if (await file.exists() && await file.length() == ModelInfo.sizeBytes) {
      return file;
    }
    final ByteData data;
    try {
      data = await rootBundle.load(ModelInfo.asset);
    } catch (e) {
      throw _ModelMissing('${ModelInfo.asset} is not bundled in this build');
    }
    if (data.lengthInBytes != ModelInfo.sizeBytes) {
      throw _ModelMissing('${ModelInfo.asset} has ${data.lengthInBytes} bytes, '
          'expected ${ModelInfo.sizeBytes} (wrong model file)');
    }
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true);
    await tmp.rename(file.path);
    return file;
  }

  /// Analyses one photo. Always resolves; failures come back as [MlFailure].
  @override
  Future<MlResult> analyze(String imagePath) async {
    await init();
    final session = _session;
    if (session == null) {
      return _initFailure ??
          MlFailure(MlFailureMode.modelMissing, 'Model not loaded');
    }
    try {
      return await _run(session, imagePath).timeout(timeout);
    } on TimeoutException {
      appLog('ML', 'timeout after ${timeout.inSeconds} s');
      return MlFailure(MlFailureMode.timeout,
          'Analysis did not finish within ${timeout.inSeconds} s');
    } catch (e) {
      appLog('ML', 'analysis failed: $e');
      return MlFailure(MlFailureMode.inferenceError, '$e');
    }
  }

  Future<MlResult> _run(OrtSession session, String imagePath) async {
    final bytes = await File(imagePath).readAsBytes();
    final preWatch = Stopwatch()..start();
    DecodedImage decoded;
    try {
      decoded = await decodeWithEngine(bytes);
    } catch (e) {
      appLog('ML', 'engine decode failed ($e); using the pure-Dart decoder');
      decoded = await compute(decodeWithImagePackage, bytes);
    }
    final pre = await compute(tensorFromDecoded, decoded);
    final preprocessMs = preWatch.elapsedMilliseconds;

    final input = OrtValueTensor.createTensorWithDataList(
        pre.tensor, const [1, 3, ModelInfo.inputSize, ModelInfo.inputSize]);
    final runOptions = OrtRunOptions();
    List<OrtValue?> outputs = const [];
    try {
      final inferWatch = Stopwatch()..start();
      outputs = await session.runAsync(
              runOptions, {ModelInfo.inputName: input}) ??
          const [];
      final inferenceMs = inferWatch.elapsedMilliseconds;
      final output = outputs.isEmpty ? null : outputs.first;
      if (output == null) throw StateError('Empty output from ONNX session');

      final flat = flattenNested(output.value);
      final detections = parseDetections(flat.data, flat.shape, pre.letterbox);
      appLog('ML', 'image ${pre.letterbox.srcWidth}x${pre.letterbox.srcHeight} '
          'preprocess=${preprocessMs}ms inference=${inferenceMs}ms '
          'output=${flat.shape} detections=${detections.length}');
      return MlSuccess(DetectionResult(
        detections: detections,
        imageWidth: pre.letterbox.srcWidth,
        imageHeight: pre.letterbox.srcHeight,
        preprocessMs: preprocessMs,
        inferenceMs: inferenceMs,
      ));
    } finally {
      input.release();
      runOptions.release();
      for (final o in outputs) {
        o?.release();
      }
    }
  }
}

class _ModelMissing implements Exception {
  _ModelMissing(this.message);
  final String message;
}
