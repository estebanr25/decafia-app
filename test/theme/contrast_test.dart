import 'dart:math' as math;

import 'package:decafia_app/theme/app_theme.dart';
import 'package:decafia_app/theme/tokens.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG 2.x contrast ratio.
double contrast(Color a, Color b) {
  double lum(Color c) {
    double ch(double v) => v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
  }

  final la = lum(a), lb = lum(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  // Every text/background pair the app uses. Normal text needs 4.5:1 (AA).
  const textPairs = <String, (Color, Color)>{
    'ink on paper': (Tokens.ink, Tokens.paper),
    'ink on white': (Tokens.ink, Tokens.white),
    'ink on paper2': (Tokens.ink, Tokens.paper2),
    'ink2 on paper': (Tokens.ink2, Tokens.paper),
    'ink2 on white': (Tokens.ink2, Tokens.white),
    'ink2 on paper2': (Tokens.ink2, Tokens.paper2),
    'primary on paper (links)': (Tokens.primary, Tokens.paper),
    'primary on white (links)': (Tokens.primary, Tokens.white),
    'white on primary (buttons)': (Tokens.white, Tokens.primary),
    'white on primaryPressed': (Tokens.white, Tokens.primaryPressed),
    'deep on primaryTint (selected)': (Tokens.deep, AppTheme.primaryTint),
    'ink on primaryTint': (Tokens.ink, AppTheme.primaryTint),
    'onDeep on deep': (Tokens.onDeep, Tokens.deep),
    'onDeep2 on deep': (Tokens.onDeep2, Tokens.deep),
    'onDeep on deep2': (Tokens.onDeep, Tokens.deep2),
    'ink on mark': (Tokens.ink, Tokens.mark),
    'paper on ink (snackbar)': (Tokens.paper, Tokens.ink),
    'mark on ink (snackbar action)': (Tokens.mark, Tokens.ink),
    'white on danger': (Tokens.white, Tokens.danger),
    'danger on paper': (Tokens.danger, Tokens.paper),
    'danger on white': (Tokens.danger, Tokens.white),
    'onErrorContainer on dangerSurface': (Color(0xFF5C1010), Tokens.dangerSurface),
    'onRoya on roya': (Tokens.onRoya, Tokens.roya),
    'onCoco on coco': (Tokens.onCoco, Tokens.coco),
    'onMinador on minador': (Tokens.onMinador, Tokens.minador),
  };

  // Non-text UI parts (borders of inputs, focus rings): 3:1 (WCAG 1.4.11).
  const uiPairs = <String, (Color, Color)>{
    'field border on white': (Tokens.field, Tokens.white),
    'field border on paper': (Tokens.field, Tokens.paper),
    'primary focus on paper': (Tokens.primary, Tokens.paper),
    'ink outline on paper': (Tokens.ink, Tokens.paper),
  };

  for (final e in textPairs.entries) {
    test('text ${e.key} ≥ 4.5', () {
      final r = contrast(e.value.$1, e.value.$2);
      expect(r, greaterThanOrEqualTo(4.5), reason: '${e.key}: ${r.toStringAsFixed(2)}');
    });
  }
  for (final e in uiPairs.entries) {
    test('ui ${e.key} ≥ 3', () {
      final r = contrast(e.value.$1, e.value.$2);
      expect(r, greaterThanOrEqualTo(3.0), reason: '${e.key}: ${r.toStringAsFixed(2)}');
    });
  }

  test('scheme roles use the checked pairs', () {
    const cs = AppTheme.colorScheme;
    expect(contrast(cs.onPrimary, cs.primary), greaterThanOrEqualTo(4.5));
    expect(contrast(cs.onSurface, cs.surface), greaterThanOrEqualTo(4.5));
    expect(contrast(cs.onSurfaceVariant, cs.surface), greaterThanOrEqualTo(4.5));
    expect(contrast(cs.onError, cs.error), greaterThanOrEqualTo(4.5));
    expect(contrast(cs.onPrimaryContainer, cs.primaryContainer), greaterThanOrEqualTo(4.5));
    expect(contrast(cs.onSecondary, cs.secondary), greaterThanOrEqualTo(4.5));
    expect(contrast(cs.onTertiary, cs.tertiary), greaterThanOrEqualTo(4.5));
  });

  test('print table for docs', () {
    for (final e in {...textPairs, ...uiPairs}.entries) {
      // ignore: avoid_print
      print('${e.key}\t${contrast(e.value.$1, e.value.$2).toStringAsFixed(2)}');
    }
  });
}
