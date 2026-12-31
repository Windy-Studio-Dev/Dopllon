// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../models/models.dart';

/// Dopllon's single brand accent. Everything in the interface is built from
/// this ocean blue plus neutral surfaces — no decorative purple, pink or
/// glow accents.
class DopllonPalette {
  static const Color ocean = Color(0xFF1469E8);
}

/// The Material 3 color roles used across the launcher.
///
/// The scheme keeps one calm blue accent (`primary`) over neutral blue-grey
/// surfaces. Container tones are deliberately quiet: a light-blue selected
/// state, white cards and soft grey borders — the same visual hierarchy used
/// by desktop Minecraft launchers such as HMCL and PCL2 Community Edition.
ColorScheme dopllonScheme(Brightness brightness) {
  final ColorScheme base = ColorScheme.fromSeed(
    seedColor: DopllonPalette.ocean,
    brightness: brightness,
  );
  if (brightness == Brightness.light) {
    return base.copyWith(
      primary: const Color(0xFF1469E8),
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFE3EEFF),
      onPrimaryContainer: const Color(0xFF0A3D91),
      secondary: const Color(0xFF596579),
      secondaryContainer: const Color(0xFFEDF1F7),
      onSecondaryContainer: const Color(0xFF273141),
      surface: const Color(0xFFF5F7FA),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Colors.white,
      surfaceContainer: const Color(0xFFF7F9FC),
      surfaceContainerHigh: const Color(0xFFEDF1F6),
      surfaceContainerHighest: const Color(0xFFE3E9F1),
      onSurface: const Color(0xFF1B2430),
      onSurfaceVariant: const Color(0xFF5E6A7B),
      outline: const Color(0xFF8E99A8),
      outlineVariant: const Color(0xFFDCE3EC),
    );
  }
  return base.copyWith(
    primary: const Color(0xFF9FC3FF),
    onPrimary: const Color(0xFF002F65),
    primaryContainer: const Color(0xFF1C4A8E),
    onPrimaryContainer: const Color(0xFFDCEBFF),
    secondaryContainer: const Color(0xFF273141),
    onSecondaryContainer: const Color(0xFFD9E2F0),
    surface: const Color(0xFF11161C),
    surfaceContainerLowest: const Color(0xFF0C1116),
    surfaceContainerLow: const Color(0xFF171D25),
    surfaceContainer: const Color(0xFF1C232C),
    surfaceContainerHigh: const Color(0xFF232B35),
    surfaceContainerHighest: const Color(0xFF2C3541),
    onSurface: const Color(0xFFE5EAF1),
    onSurfaceVariant: const Color(0xFFAFB9C7),
    outline: const Color(0xFF8893A3),
    outlineVariant: const Color(0xFF39424E),
  );
}

/// Builds the calm Material 3 theme for [brightness].
ThemeData buildDopllonTheme(
  Brightness brightness, {
  AppLanguage language = AppLanguage.system,
}) {
  final ColorScheme scheme = dopllonScheme(brightness);
  final bool isZh = AppStrings.resolve(language).isZh;
  // Use the native Windows UI typefaces: Microsoft YaHei UI for Chinese and
  // Segoe UI for English. These are the same families native desktop launchers
  // use, so the text weight and spacing look familiar instead of the default
  // Flutter fallback chain.
  final String? fontFamily = Platform.isWindows
      ? (isZh ? 'Microsoft YaHei UI' : 'Segoe UI')
      : null;
  final ThemeData base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    visualDensity: VisualDensity.standard,
    fontFamily: fontFamily,
    fontFamilyFallback: const [
      'Microsoft YaHei UI',
      'Microsoft YaHei',
      'Segoe UI',
    ],
  );
  final TextTheme raw = base.textTheme;
  final TextTheme text = raw.copyWith(
    headlineMedium: raw.headlineMedium?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
    ),
    headlineSmall: raw.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
    titleLarge: raw.titleLarge?.copyWith(fontWeight: FontWeight.w600),
    titleMedium: raw.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    labelLarge: raw.labelLarge?.copyWith(fontWeight: FontWeight.w600),
  );

  final RoundedRectangleBorder buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(10),
  );
  final RoundedRectangleBorder cardShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(16),
  );
  final RoundedRectangleBorder dialogShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(16),
  );
  OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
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
      titleTextStyle: text.titleLarge?.copyWith(color: scheme.onSurface),
      iconTheme: IconThemeData(color: scheme.onSurface, size: 22),
      actionsIconTheme: IconThemeData(color: scheme.onSurfaceVariant, size: 22),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 40),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        shape: buttonShape,
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 40),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        shape: buttonShape,
        textStyle: text.labelLarge,
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 36),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        shape: buttonShape,
        textStyle: text.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(36, 36),
        padding: const EdgeInsets.all(7),
        shape: const CircleBorder(),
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
      backgroundColor: scheme.surfaceContainerLowest,
      elevation: 4,
      shadowColor: Colors.black.withValues(alpha: 0.16),
      surfaceTintColor: Colors.transparent,
      shape: dialogShape,
      iconColor: scheme.primary,
      titleTextStyle: text.titleLarge?.copyWith(color: scheme.onSurface),
      contentTextStyle: text.bodyMedium?.copyWith(
        color: scheme.onSurfaceVariant,
        height: 1.5,
      ),
      actionsPadding: const EdgeInsets.only(left: 20, right: 20, bottom: 18),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      filled: true,
      fillColor: scheme.surfaceContainerHigh.withValues(alpha: 0.55),
      border: inputBorder(scheme.outlineVariant.withValues(alpha: 0)),
      enabledBorder: inputBorder(scheme.outlineVariant),
      focusedBorder: inputBorder(scheme.primary, 1.6),
      disabledBorder: inputBorder(scheme.onSurface.withValues(alpha: 0.12)),
      errorBorder: inputBorder(scheme.error),
      focusedErrorBorder: inputBorder(scheme.error, 1.6),
      hintStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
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
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      showCloseIcon: false,
    ),
    progressIndicatorTheme: base.progressIndicatorTheme.copyWith(
      color: scheme.primary,
      linearTrackColor: scheme.secondaryContainer,
      linearMinHeight: 4,
      borderRadius: BorderRadius.circular(4),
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
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: text.bodySmall?.copyWith(color: scheme.onInverseSurface),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      waitDuration: const Duration(milliseconds: 500),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      thickness: 1,
      space: 1,
    ),
  );
}
