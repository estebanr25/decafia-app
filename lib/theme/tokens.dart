import 'package:flutter/animation.dart';

/// Design tokens ported from the landing page (decafia-landing/css/styles.css)
/// so the app and the site read as one product: cyanotype blue on cool
/// herbarium paper, hairline rules instead of shadows, small radii.
abstract final class Tokens {
  // ── Paper & ink ──────────────────────────────────────────────────────────
  static const paper = Color(0xFFF2F4F1);
  static const paper2 = Color(0xFFE6EAE5);
  static const white = Color(0xFFFFFFFF);
  static const ink = Color(0xFF0E1A14);
  static const ink2 = Color(0xFF46534C);

  /// Form borders / disabled text (4.3:1 on paper: large text and UI only).
  static const field = Color(0xFF6A766F);

  /// Hairlines, decorative only (never text).
  static const rule = Color(0xFFCDD5CF);

  // ── Cyanotype ────────────────────────────────────────────────────────────
  static const primary = Color(0xFF1B3F75);
  static const primaryPressed = Color(0xFF24508F);
  static const deep = Color(0xFF0F2747);
  static const deep2 = Color(0xFF16335C);
  static const onDeep = Color(0xFFF2F4F1);
  static const onDeep2 = Color(0xFFA9B9D0);

  /// Field-notebook highlighter (ink text on it).
  static const mark = Color(0xFFF3D64B);

  /// Errors (not in the landing palette): 6.8:1 on paper, white text 7.5:1.
  static const danger = Color(0xFFA32121);
  static const dangerSurface = Color(0xFFF7E3E1);

  // ── Detection classes ────────────────────────────────────────────────────
  // For boxes, swatches and chips with ink text. Never as text colour on
  // paper (minador yellow is ~1.6:1). Always paired with a text label.
  static const roya = Color(0xFFE8772E);
  static const coco = Color(0xFFD6337F);
  static const minador = Color(0xFFF2C230);

  /// Text on a class-coloured label (checked ≥ 4.5:1 in contrast_test).
  static const onRoya = ink;
  static const onCoco = white;
  static const onMinador = ink;

  // ── Shape & space (4/8-pt scale) ─────────────────────────────────────────
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 24;
  static const double s6 = 32;
  static const double s7 = 48;

  static const double radius = 4;
  static const double radiusCard = 8;
  static const double hairline = 1;

  /// Minimum touch target and primary action height (field use, gloves).
  static const double touch = 48;
  static const double touchPrimary = 56;

  // ── Motion ───────────────────────────────────────────────────────────────
  static const fast = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 250);
  static const slow = Duration(milliseconds: 400);
  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
  static const Curve emphasized = Cubic(0.2, 0.0, 0.0, 1.0);

  // ── Font families (bundled; see assets/fonts and pubspec.yaml) ───────────
  static const sans = 'Archivo';
  static const mono = 'IBMPlexMono';
  static const serif = 'SourceSerif4';
}
