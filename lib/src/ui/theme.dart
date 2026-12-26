// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

/// Dopllon's compact palette. One ocean accent, neutral surfaces, semantic
/// success/error colours. Gradients are limited to the game-cover tile; every
/// other surface is flat.
class DopllonPalette {
  static const Color ocean = Color(0xFF1469E8);
  static const Color pageLight = Color(0xFFF4F7FB);
  static const Color pageDark = Color(0xFF0C1017);
}

ThemeData buildDopllonTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: DopllonPalette.ocean,
        brightness: brightness,
      ).copyWith(
        primary: isDark ? const Color(0xFF5AAEFF) : DopllonPalette.ocean,
        onPrimary: isDark ? const Color(0xFF00264F) : Colors.white,
        primaryContainer: isDark
            ? const Color(0xFF103A66)
            : const Color(0xFFDCEBFF),
        onPrimaryContainer: isDark
            ? const Color(0xFFD3E7FF)
            : const Color(0xFF082A58),
        secondary: isDark ? const Color(0xFF2CD4EA) : const Color(0xFF0D8CA8),
        onSecondary: isDark ? const Color(0xFF00363F) : Colors.white,
        secondaryContainer: isDark
            ? const Color(0xFF0D3944)
            : const Color(0xFFD9F0F6),
        onSecondaryContainer: isDark
            ? const Color(0xFFBDEEF7)
            : const Color(0xFF063A45),
        tertiary: isDark ? const Color(0xFF6EDAA5) : const Color(0xFF2D8F60),
        onTertiary: isDark ? const Color(0xFF003822) : Colors.white,
        tertiaryContainer: isDark
            ? const Color(0xFF153C2C)
            : const Color(0xFFDDF3E7),
        onTertiaryContainer: isDark
            ? const Color(0xFFC1F1D9)
            : const Color(0xFF0C3A23),
        surface: isDark ? const Color(0xFF171D27) : Colors.white,
        onSurface: isDark ? const Color(0xFFECF2FA) : const Color(0xFF16202C),
        onSurfaceVariant: isDark
            ? const Color(0xFF93A4B8)
            : const Color(0xFF627084),
        outline: isDark ? const Color(0xFF4A5A70) : const Color(0xFFC0CCD9),
        outlineVariant: isDark
            ? const Color(0xFF283443)
            : const Color(0xFFE2E8F0),
        surfaceContainerLowest: isDark ? const Color(0xFF0E131A) : Colors.white,
        surfaceContainerLow: isDark
            ? const Color(0xFF121821)
            : const Color(0xFFF7F9FC),
        surfaceContainer: isDark
            ? const Color(0xFF1D2531)
            : const Color(0xFFEFF3F8),
        surfaceContainerHigh: isDark
            ? const Color(0xFF242E3C)
            : const Color(0xFFE7EDF5),
        surfaceContainerHighest: isDark
            ? const Color(0xFF2C394A)
            : const Color(0xFFDFE7F0),
        error: isDark ? const Color(0xFFFFB4AB) : const Color(0xFFB3261E),
        onError: isDark ? const Color(0xFF690005) : Colors.white,
        errorContainer: isDark
            ? const Color(0xFF5D1B1A)
            : const Color(0xFFFFDAD6),
        onErrorContainer: isDark
            ? const Color(0xFFFFDAD6)
            : const Color(0xFF410002),
      );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: isDark
        ? DopllonPalette.pageDark
        : DopllonPalette.pageLight,
    visualDensity: VisualDensity.standard,
  );
  final primaryButtonColor = isDark
      ? const Color(0xFF328BFF)
      : DopllonPalette.ocean;
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(10),
  );
  const buttonText = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      thickness: 1,
      space: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: primaryButtonColor,
        foregroundColor: Colors.white,
        disabledBackgroundColor: scheme.surfaceContainerHigh,
        disabledForegroundColor: scheme.onSurfaceVariant.withValues(
          alpha: 0.62,
        ),
        minimumSize: const Size(0, 42),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: buttonShape,
        textStyle: buttonText,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.primary,
        disabledForegroundColor: scheme.onSurfaceVariant.withValues(
          alpha: 0.62,
        ),
        minimumSize: const Size(0, 42),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: buttonShape,
        side: BorderSide(color: scheme.outlineVariant),
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: scheme.primary,
        disabledForegroundColor: scheme.onSurfaceVariant.withValues(
          alpha: 0.55,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: scheme.onSurfaceVariant,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: scheme.error),
      ),
      hintStyle: TextStyle(color: scheme.onSurfaceVariant),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: isDark
          ? const Color(0xFF2A374A)
          : const Color(0xFF182433),
      contentTextStyle: const TextStyle(
        color: Colors.white,
        fontSize: 13.5,
        height: 1.4,
      ),
      actionTextColor: const Color(0xFF9CC6FF),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      insetPadding: const EdgeInsets.all(16),
      elevation: 4,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: scheme.inverseSurface,
        borderRadius: BorderRadius.circular(6),
      ),
      textStyle: TextStyle(color: scheme.onInverseSurface, fontSize: 12),
      waitDuration: const Duration(milliseconds: 500),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      linearTrackColor: scheme.surfaceContainerHighest,
      circularTrackColor: Colors.transparent,
    ),
    sliderTheme: base.sliderTheme.copyWith(
      activeTrackColor: scheme.primary,
      inactiveTrackColor: scheme.surfaceContainerHighest,
      thumbColor: scheme.primary,
      overlayColor: scheme.primary.withValues(alpha: 0.12),
      trackHeight: 4,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}
