/// Identity of the only model the app is allowed to run.
///
/// `decafia_grouped_v1` (YOLOv8m, Ultralytics 8.4.148), trained on the
/// CoffeeLeaf-CO grouped split `split_grouped_v1`. The same file is served by
/// https://huggingface.co/estebanr25/decafia/resolve/main/decafia_grouped_v1_best.onnx
abstract final class ModelInfo {
  static const String id = 'decafia_grouped_v1';
  static const String fileName = 'decafia_grouped_v1_best.onnx';
  static const String asset = 'assets/models/$fileName';
  static const String sha256 =
      '3fe3e5d9f78c20df39576f0e36934726e358c0073cb3bd0402b26650422ecadf';
  static const int sizeBytes = 103630235;

  /// Square network input (pixels), NCHW `[1, 3, 640, 640]`, RGB, /255.
  static const int inputSize = 640;
  static const String inputName = 'images';

  /// Letterbox padding value used by Ultralytics.
  static const int padValue = 114;

  /// Order of the class scores in the model output (channels 4..6).
  static const List<String> classKeys = ['roya', 'coco', 'minador'];

  /// Post-processing used by Ultralytics `predict` and the landing demo.
  static const double confThreshold = 0.50;
  static const double iouThreshold = 0.50;
  static const int maxDetections = 300;
}
