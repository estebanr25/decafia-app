/// Test-set metrics of decafia_grouped_v1 on split_grouped_v1 (project
/// RESULTS.md, section 0 of the app spec). The only figures the app shows.
/// Locked by test/copy/forbidden_terms_test.dart.
abstract final class ModelCard {
  static const architecture = 'YOLOv8m';
  static const split = 'split_grouped_v1';
  static const trainImages = 1577;
  static const valImages = 382;
  static const testImages = 356;

  /// (mAP50, mAP50-95) per row, in display order.
  static const metrics = <String, (double, double)>{
    'all': (0.929, 0.734),
    'roya': (0.841, 0.537),
    'coco': (0.962, 0.795),
    'minador': (0.985, 0.871),
  };

  static const datasetName = 'CoffeeLeaf-CO';
  static const datasetVersion = 'v2.1.0';
  static const datasetDoi = '10.5281/zenodo.24691602';
  static const silvaDoi = '10.17632/vfxf4trtcg.5';
  static const website = 'https://decaf-ia.netlify.app';
}
