// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import 'src/app_version.dart';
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
        return RepaintBoundary(
          key: rootBoundaryKey,
          child: MaterialApp(
            title: 'Dopllon',
            debugShowCheckedModeBanner: false,
            theme: buildDopllonTheme(Brightness.light),
            darkTheme: buildDopllonTheme(Brightness.dark),
            themeMode: themeMode,
            scrollBehavior: const NoGlowScrollBehavior(),
            home: controller.initializing
                ? const _BootSplash()
                : DopllonShell(controller: controller),
          ),
        );
      },
    );
  }
}

class _BootSplash extends StatelessWidget {
  const _BootSplash();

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
              '正在准备启动器…',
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
                  const Text(
                    'Dopllon 无法启动',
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
                    '请重新构建应用，并确认 dopllon_core 原生库与可执行文件位于同一目录。\n'
                    '版本 v$kDopllonVersion',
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
