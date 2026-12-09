import 'package:flutter/material.dart';

import 'tokens.dart';

/// Light theme built by hand from [Tokens] (no `ColorScheme.fromSeed`): every
/// role is a landing colour, and every text/background pair the app uses is
/// checked in test/theme/contrast_test.dart.
abstract final class AppTheme {
  static const ColorScheme colorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Tokens.primary,
    onPrimary: Tokens.white,
    primaryContainer: primaryTint,
    onPrimaryContainer: Tokens.deep,
    secondary: Tokens.deep,
    onSecondary: Tokens.onDeep,
    secondaryContainer: Tokens.paper2,
    onSecondaryContainer: Tokens.ink,
    tertiary: Tokens.mark,
    onTertiary: Tokens.ink,
    tertiaryContainer: Tokens.mark,
    onTertiaryContainer: Tokens.ink,
    error: Tokens.danger,
    onError: Tokens.white,
    errorContainer: Tokens.dangerSurface,
    onErrorContainer: Color(0xFF5C1010),
    surface: Tokens.paper,
    onSurface: Tokens.ink,
    onSurfaceVariant: Tokens.ink2,
    surfaceDim: Tokens.paper2,
    surfaceBright: Tokens.white,
    surfaceContainerLowest: Tokens.white,
    surfaceContainerLow: Tokens.white,
    surfaceContainer: Color(0xFFECEFEB),
    surfaceContainerHigh: Tokens.paper2,
    surfaceContainerHighest: Color(0xFFDDE2DC),
    outline: Tokens.field,
    outlineVariant: Tokens.rule,
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Tokens.ink,
    onInverseSurface: Tokens.paper,
    inversePrimary: Tokens.onDeep2,
    surfaceTint: Color(0x00000000),
  );

  /// Pale cyanotype for selected states (nav indicator, selected chips).
  static const primaryTint = Color(0xFFDCE4F0);

  static TextStyle _sans(double size, FontWeight w, double height, [double ls = 0]) =>
      TextStyle(fontFamily: Tokens.sans, fontSize: size, fontWeight: w, height: height, letterSpacing: ls);

  static TextStyle _display(double size, double height, double ls) => TextStyle(
    fontFamily: 'ArchivoDisplay',
    fontSize: size,
    fontWeight: FontWeight.w700,
    height: height,
    letterSpacing: ls,
  );

  static const _mono = TextStyle(
    fontFamily: Tokens.mono,
    fontWeight: FontWeight.w500,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static final TextTheme textTheme = TextTheme(
    displaySmall: _display(34, 1.05, -0.8),
    headlineMedium: _display(28, 1.08, -0.5),
    headlineSmall: _display(23, 1.12, -0.3),
    titleLarge: _sans(20, FontWeight.w700, 1.2, -0.1),
    titleMedium: _sans(17, FontWeight.w600, 1.3),
    titleSmall: _sans(15, FontWeight.w600, 1.3),
    bodyLarge: _sans(17, FontWeight.w400, 1.5),
    bodyMedium: _sans(15, FontWeight.w400, 1.45),
    bodySmall: _sans(13, FontWeight.w400, 1.4),
    labelLarge: _sans(16, FontWeight.w600, 1.1),
    labelMedium: _mono.copyWith(fontSize: 12, height: 1.3, letterSpacing: 1.0),
    labelSmall: _mono.copyWith(fontSize: 11, height: 1.3, letterSpacing: 0.8),
  ).apply(bodyColor: Tokens.ink, displayColor: Tokens.ink);

  static final ThemeData light = _build();

  static ThemeData _build() {
    const cs = colorScheme;
    final tt = textTheme;
    const shapeSmall = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(Tokens.radius)));
    const buttonSize = Size(64, Tokens.touch);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 12);

    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      textTheme: tt,
      fontFamily: Tokens.sans,
      scaffoldBackgroundColor: Tokens.paper,
      canvasColor: Tokens.paper,
      splashFactory: InkRipple.splashFactory,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        backgroundColor: Tokens.paper,
        foregroundColor: Tokens.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: tt.titleLarge,
        iconTheme: const IconThemeData(color: Tokens.ink),
      ),
      cardTheme: const CardThemeData(
        color: Tokens.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(Tokens.radiusCard)),
          side: BorderSide(color: Tokens.rule),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: Tokens.primary,
          foregroundColor: Tokens.white,
          disabledBackgroundColor: Tokens.paper2,
          disabledForegroundColor: Tokens.ink2,
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: shapeSmall,
          textStyle: tt.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Tokens.ink,
          side: const BorderSide(color: Tokens.ink),
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: shapeSmall,
          textStyle: tt.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: Tokens.primary,
          minimumSize: buttonSize,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: shapeSmall,
          textStyle: tt.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: Tokens.ink, minimumSize: const Size(Tokens.touch, Tokens.touch)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: Tokens.primary,
        foregroundColor: Tokens.white,
        elevation: 2,
        focusElevation: 3,
        hoverElevation: 3,
        highlightElevation: 1,
        extendedSizeConstraints: const BoxConstraints.tightFor(height: Tokens.touchPrimary),
        extendedPadding: const EdgeInsets.symmetric(horizontal: 22),
        extendedTextStyle: tt.labelLarge,
        shape: shapeSmall,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Tokens.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        indicatorColor: primaryTint,
        indicatorShape: shapeSmall,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? Tokens.deep : Tokens.ink2),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => _sans(
            13,
            s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
            1.2,
          ).copyWith(color: s.contains(WidgetState.selected) ? Tokens.ink : Tokens.ink2),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Tokens.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: tt.bodyMedium?.copyWith(color: Tokens.ink2),
        labelStyle: tt.bodyMedium?.copyWith(color: Tokens.ink2),
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(Tokens.radius)),
          borderSide: BorderSide(color: Tokens.field),
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(Tokens.radius)),
          borderSide: BorderSide(color: Tokens.field),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(Tokens.radius)),
          borderSide: BorderSide(color: Tokens.primary, width: 2),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Tokens.white,
        selectedColor: primaryTint,
        disabledColor: Tokens.paper2,
        side: const BorderSide(color: Tokens.rule),
        shape: shapeSmall,
        labelStyle: _sans(14, FontWeight.w500, 1.2).copyWith(color: Tokens.ink),
        secondaryLabelStyle: _sans(14, FontWeight.w600, 1.2).copyWith(color: Tokens.deep),
        checkmarkColor: Tokens.deep,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: Tokens.ink,
        contentTextStyle: tt.bodyMedium?.copyWith(color: Tokens.paper),
        actionTextColor: Tokens.mark,
        behavior: SnackBarBehavior.floating,
        shape: shapeSmall,
        elevation: 2,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Tokens.white,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(Tokens.radiusCard))),
        titleTextStyle: tt.titleLarge,
        contentTextStyle: tt.bodyLarge?.copyWith(color: Tokens.ink2),
        iconColor: Tokens.primary,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Tokens.white,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: Tokens.rule,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Tokens.radiusCard))),
      ),
      dividerTheme: const DividerThemeData(color: Tokens.rule, thickness: 1, space: 1),
      listTileTheme: ListTileThemeData(
        iconColor: Tokens.ink2,
        textColor: Tokens.ink,
        titleTextStyle: tt.bodyLarge,
        subtitleTextStyle: tt.bodyMedium?.copyWith(color: Tokens.ink2),
        minVerticalPadding: 12,
        contentPadding: const EdgeInsets.symmetric(horizontal: Tokens.s4),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: Tokens.primary,
        linearTrackColor: Tokens.paper2,
        circularTrackColor: Tokens.paper2,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: const BoxDecoration(
          color: Tokens.ink,
          borderRadius: BorderRadius.all(Radius.circular(Tokens.radius)),
        ),
        textStyle: tt.bodySmall?.copyWith(color: Tokens.paper),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Tokens.white : Tokens.field,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Tokens.primary : Tokens.paper2,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Tokens.primary : Tokens.field,
        ),
      ),
    );
  }
}

/// IBM Plex Mono with tabular figures, for numbers (confidence, metrics,
/// coordinates, hashes) and small uppercase eyebrows.
TextStyle monoStyle(double size, {Color color = Tokens.ink, FontWeight weight = FontWeight.w500, double ls = 0}) =>
    TextStyle(
      fontFamily: Tokens.mono,
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: ls,
      height: 1.3,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

/// Source Serif 4 italic for scientific names.
const TextStyle sciStyle = TextStyle(
  fontFamily: Tokens.serif,
  fontStyle: FontStyle.italic,
  fontWeight: FontWeight.w400,
);
