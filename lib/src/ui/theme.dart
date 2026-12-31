// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

/// Dopllon's single brand seed and the derived accent colors used only for
/// the launch hero's tonal surface. Every normal control still resolves its
/// colors through the Material 3 [ColorScheme] roles below.
class DopllonPalette {
  static const Color ocean = Color(0xFF1469E8);
  static const Color deepOcean = Color(0xFF0B3A8F);
  static const Color sky = Color(0xFF5AA7FF);
}

/// The Material 3 color scheme used everywhere in the app.
///
/// We ask Material 3's own tonal palette generator for the `vibrant` variant:
/// it keeps the ocean seed but produces a saturated primary and a warmer
/// tertiary accent, which gives cards, buttons and focus rings a clearer
/// hierarchy than the muted default tonal-spot scheme.
ColorScheme dopllonScheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: DopllonPalette.ocean,
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.vibrant,
  );
  if (brightness == Brightness.light) {
    return scheme.copyWith(
      surface: const Color(0xFFF8FAFF),
      surfaceContainerLowest: const Color(0xFFFFFFFF),
      surfaceContainerLow: const Color(0xFFF2F5FD),
      surfaceContainer: const Color(0xFFECF1FB),
    );
  }
  return scheme;
}

/// Builds the Material 3 theme for [brightness].
///
/// Cards use a 24 px shape, inputs 14 px and dialogs 28 px, all through the
/// standard M3 component themes. Component states, focus rings and disabled
/// colors continue to come from the color scheme; no widget is restyled by
/// hand with random hex colors.
ThemeData buildDopllonTheme(Brightness brightness) {
  final ColorScheme scheme = dopllonScheme(brightness);
  final ThemeData base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: brightness == Brightness.light
        ? const Color(0xFFF8FAFF)
        : scheme.surface,
    visualDensity: VisualDensity.standard,
    splashFactory: InkSparkle.splashFactory,
  );
  final TextTheme raw = base.textTheme;
  final TextTheme text = raw.copyWith(
    displaySmall: raw.displaySmall?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.7,
      height: 1.08,
    ),
    headlineMedium: raw.headlineMedium?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.5,
      height: 1.12,
    ),
    headlineSmall: raw.headlineSmall?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -0.25,
      height: 1.2,
    ),
    titleLarge: raw.titleLarge?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -0.15,
    ),
    titleMedium: raw.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    labelLarge: raw.labelLarge?.copyWith(fontWeight: FontWeight.w600),
  );

  const StadiumBorder buttonShape = StadiumBorder();
  final RoundedRectangleBorder cardShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(24),
  );
  final RoundedRectangleBorder dialogShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(28),
  );
  final OutlineInputBorder inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
  );
  OutlineInputBorder inputBorderWith(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );

  return base.copyWith(
    textTheme: text,
    appBarTheme: AppBarThemeData(
      backgroundColor: Colors.transparent,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
      ),
      iconTheme: IconThemeData(color: scheme.onSurface, size: 24),
      actionsIconTheme: IconThemeData(color: scheme.onSurfaceVariant, size: 24),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 44),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        shape: buttonShape,
        textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 44),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        shape: buttonShape,
        textStyle: text.labelLarge,
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 40),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: buttonShape,
        textStyle: text.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(40, 40),
        padding: const EdgeInsets.all(8),
        shape: buttonShape,
      ),
    ),
    cardTheme: CardThemeData(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: cardShape,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerHigh,
      elevation: 8,
      shadowColor: Colors.black.withValues(alpha: 0.12),
      surfaceTintColor: Colors.transparent,
      shape: dialogShape,
      iconColor: scheme.primary,
      titleTextStyle: text.headlineSmall?.copyWith(color: scheme.onSurface),
      contentTextStyle: text.bodyMedium?.copyWith(
        color: scheme.onSurfaceVariant,
        height: 1.5,
      ),
      actionsPadding: const EdgeInsets.only(left: 24, right: 24, bottom: 24),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      filled: true,
      fillColor: scheme.surfaceContainerHighest.withValues(
        alpha: brightness == Brightness.light ? 0.45 : 0.35,
      ),
      border: inputBorder,
      enabledBorder: inputBorderWith(scheme.outlineVariant),
      focusedBorder: inputBorderWith(scheme.primary, 2),
      disabledBorder: inputBorderWith(scheme.onSurface.withValues(alpha: 0.12)),
      errorBorder: inputBorderWith(scheme.error),
      focusedErrorBorder: inputBorderWith(scheme.error, 2),
      hintStyle: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
    ),
    chipTheme: const ChipThemeData(
      elevation: 0,
      pressElevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      showCheckmark: true,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: text.bodyMedium?.copyWith(
        color: scheme.onInverseSurface,
      ),
      actionTextColor: scheme.inversePrimary,
      disabledActionTextColor: scheme.inversePrimary,
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      showCloseIcon: false,
    ),
    progressIndicatorTheme: base.progressIndicatorTheme.copyWith(
      color: scheme.primary,
      linearTrackColor: scheme.primaryContainer.withValues(alpha: 0.45),
      linearMinHeight: 6,
      borderRadius: BorderRadius.circular(8),
      stopIndicatorColor: scheme.primary,
      stopIndicatorRadius: 2,
      strokeCap: StrokeCap.round,
    ),
    sliderTheme: base.sliderTheme.copyWith(
      activeTrackColor: scheme.primary,
      inactiveTrackColor: scheme.secondaryContainer,
      secondaryActiveTrackColor: scheme.primary.withValues(alpha: 0.54),
      thumbColor: scheme.primary,
      valueIndicatorColor: scheme.inverseSurface,
      valueIndicatorTextStyle: text.labelLarge?.copyWith(
        color: scheme.onInverseSurface,
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: scheme.inverseSurface,
        borderRadius: BorderRadius.circular(10),
      ),
      textStyle: text.bodySmall?.copyWith(color: scheme.onInverseSurface),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      waitDuration: const Duration(milliseconds: 500),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant.withValues(alpha: 0.7),
      thickness: 1,
      space: 1,
    ),
  );
}
