// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import 'src/app_version.dart';
import 'src/l10n/app_strings.dart';
import 'src/models/models.dart';
import 'src/state/launcher_controller.dart';
import 'src/ui/shell.dart';
import 'src/ui/theme.dart';
import 'src/ui/widgets/common.dart';

class DopllonApp extends StatelessWidget {
  const DopllonApp({super.key, required this.controller});

  final LauncherController controller;

  /// Repaint boundary used by integration tests to capture offscreen renders
  /// of the real desktop UI (without taking over the user's mouse/keyboard).
  static const Key rootBoundaryKey = ValueKey('dopllon-root-boundary');

  /// Maps the app's language preference onto a concrete locale so that widget
  /// tests can read `Localizations.localeOf(context)` consistently.
  static Locale effectiveLocale(AppLanguage language) {
    final resolved = AppStrings.resolve(language);
    return Locale(resolved.isZh ? 'zh' : 'en');
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final preference = controller.settings.theme;
        final themeMode = switch (preference) {
          AppThemePreference.system => ThemeMode.system,
          AppThemePreference.light => ThemeMode.light,
          AppThemePreference.dark => ThemeMode.dark,
        };
        final locale = effectiveLocale(controller.settings.language);
        return RepaintBoundary(
          key: rootBoundaryKey,
          child: MaterialApp(
            title: 'Dopllon',
            debugShowCheckedModeBanner: false,
            locale: locale,
            supportedLocales: const [Locale('en'), Locale('zh')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: buildDopllonTheme(
              Brightness.light,
              language: controller.settings.language,
            ),
            darkTheme: buildDopllonTheme(
              Brightness.dark,
              language: controller.settings.language,
            ),
            themeMode: themeMode,
            scrollBehavior: const NoGlowScrollBehavior(),
            home: controller.initializing
                ? _BootSplash(
                    strings: AppStrings.resolve(controller.settings.language),
                  )
                : DopllonShell(controller: controller),
          ),
        );
      },
    );
  }
}

class _BootSplash extends StatelessWidget {
  const _BootSplash({required this.strings});

  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Spinner(size: 22),
            const SizedBox(height: 14),
            Text(
              strings.preparingLauncher,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown when the native core or essential wiring cannot be initialised.
class DopllonStartupErrorApp extends StatelessWidget {
  const DopllonStartupErrorApp({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.resolve(AppLanguage.system);
    return MaterialApp(
      title: 'Dopllon',
      debugShowCheckedModeBanner: false,
      darkTheme: buildDopllonTheme(Brightness.dark),
      theme: buildDopllonTheme(Brightness.dark),
      home: Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    strings.startupErrorTitle,
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 12),
                  SelectableText(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFA7BAD0),
                      fontSize: 13.5,
                      height: 1.65,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    strings.startupErrorBody(kDopllonVersion),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF7F95AD),
                      fontSize: 12,
                      height: 1.55,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
