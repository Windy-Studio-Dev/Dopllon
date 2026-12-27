// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'src/core/dopllon_core.dart';
import 'src/data/app_paths.dart';
import 'src/data/launcher_store.dart';
import 'src/error_text.dart';
import 'src/services/download_manager.dart';
import 'src/services/auth/microsoft_auth_service.dart';
import 'src/services/auth/token_vault.dart';
import 'src/services/auth/yggdrasil_auth_service.dart';
import 'src/services/java_detector.dart';
import 'src/services/minecraft_installer.dart';
import 'src/services/minecraft_launcher.dart';
import 'src/services/mojang_repository.dart';
import 'src/services/network.dart';
import 'src/state/launcher_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _configureWindow();
  try {
    final paths = AppPaths.resolve();
    final core = DopllonCore.open();
    final store = LauncherStore(paths);
    final httpClient = createNetworkClient();
    final repository = MojangRepository(httpClient);
    final downloads = DownloadManager(
      paths: paths,
      core: core,
      client: httpClient,
    );
    final installer = MinecraftInstaller(
      paths: paths,
      core: core,
      repository: repository,
      store: store,
      downloads: downloads,
    );
    final javaDetector = JavaDetector(paths);
    final minecraftLauncher = MinecraftLauncherService(
      paths: paths,
      core: core,
    );
    final tokenVault = SecureTokenVault();
    final microsoftAuth = MicrosoftAuthService(
      client: httpClient,
      vault: tokenVault,
    );
    final yggdrasilAuth = YggdrasilAuthService(
      client: httpClient,
      vault: tokenVault,
      cacheDirectory: paths.cacheDir,
    );
    final controller = LauncherController(
      paths: paths,
      core: core,
      store: store,
      repository: repository,
      downloadManager: downloads,
      installer: installer,
      launcher: minecraftLauncher,
      javaDetector: javaDetector,
      httpClient: httpClient,
      microsoftAuth: microsoftAuth,
      yggdrasilAuth: yggdrasilAuth,
    );
    await controller.initialize();
    runApp(DopllonApp(controller: controller));
  } catch (error) {
    runApp(DopllonStartupErrorApp(message: describeError(error)));
  }
}

/// Frames the app with Dopllon's own ocean title bar instead of the native
/// Windows caption. Called without awaiting `waitUntilReadyToShow`: that future
/// completes only after Flutter has rendered its first frame.
void _configureWindow() {
  unawaited(() async {
    try {
      await windowManager.ensureInitialized();
      const options = WindowOptions(
        size: Size(1360, 860),
        minimumSize: Size(1120, 740),
        center: true,
        title: 'Dopllon',
        titleBarStyle: TitleBarStyle.hidden,
        windowButtonVisibility: false,
      );
      unawaited(
        windowManager.waitUntilReadyToShow(options, () async {
          await windowManager.show();
          await windowManager.focus();
        }),
      );
    } catch (_) {
      // If window_manager is unavailable, the native Windows frame remains a
      // fully usable fallback. The in-app title bar still renders.
    }
  }());
}
