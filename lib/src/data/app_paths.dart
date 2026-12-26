// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:io';

import 'package:path/path.dart' as p;

/// All paths owned by Dopllon.
///
/// The game root lives inside Dopllon's own data directory, never inside the
/// user's existing `.minecraft` folder. This is what makes the "never modify
/// an existing game installation" guarantee practical: everything we write is
/// either a new file in our own instance or launcher-owned state/cache.
class AppPaths {
  AppPaths._(this.root);

  final Directory root;

  /// Explicit root for tests and developer tools. Normal app startup uses
  /// [AppPaths.resolve] instead so the location follows platform conventions.
  factory AppPaths.at(Directory root) {
    return AppPaths._(Directory(p.normalize(p.absolute(root.path))));
  }

  static AppPaths resolve() {
    final environment = Platform.environment;
    final override = environment['DOPLLON_DATA_DIR']?.trim();
    if (override != null && override.isNotEmpty) {
      return AppPaths._(Directory(p.normalize(p.absolute(override))));
    }

    if (Platform.isWindows) {
      final appData =
          environment['APPDATA'] ??
          (environment['USERPROFILE'] == null
              ? null
              : p.join(environment['USERPROFILE']!, 'AppData', 'Roaming'));
      if (appData != null && appData.isNotEmpty) {
        return AppPaths._(Directory(p.join(appData, 'Dopllon')));
      }
      return AppPaths._(
        Directory(p.join(Directory.current.path, '.dopllon-data')),
      );
    }

    final home = environment['HOME'] ?? Directory.current.path;
    if (Platform.isMacOS) {
      return AppPaths._(
        Directory(p.join(home, 'Library', 'Application Support', 'Dopllon')),
      );
    }
    final xdg = environment['XDG_DATA_HOME'];
    final dataHome = (xdg != null && xdg.isNotEmpty)
        ? xdg
        : p.join(home, '.local', 'share');
    return AppPaths._(Directory(p.join(dataHome, 'dopllon')));
  }

  String get rootPath => root.path;

  Directory get stateDir => Directory(p.join(root.path, 'state'));
  Directory get cacheDir => Directory(p.join(root.path, 'cache'));
  Directory get tmpDir => Directory(p.join(root.path, 'tmp'));
  Directory get logsDir => Directory(p.join(root.path, 'logs'));
  Directory get runtimesDir => Directory(p.join(root.path, 'runtimes'));
  Directory get nativesDir => Directory(p.join(root.path, 'natives'));

  /// Isolated Minecraft game directory. Saves/mod options created by the game
  /// itself live here and are never edited by the launcher.
  String get gameRoot => p.join(root.path, 'minecraft');
  String get librariesPath => p.join(gameRoot, 'libraries');
  String get assetsPath => p.join(gameRoot, 'assets');
  String get versionsPath => p.join(gameRoot, 'versions');
  String get modsPath => p.join(gameRoot, 'mods');
  String get savesPath => p.join(gameRoot, 'saves');

  String versionDir(String versionId) => p.join(versionsPath, versionId);
  String versionJsonPath(String versionId) =>
      p.join(versionDir(versionId), '$versionId.json');
  String clientJarPath(String versionId) =>
      p.join(versionDir(versionId), '$versionId.jar');
  String nativesPathFor(String versionId) => p.join(nativesDir.path, versionId);
  String assetIndexPath(String indexId) =>
      p.join(assetsPath, 'indexes', '$indexId.json');
  String loggingConfigPath(String fileId) =>
      p.join(assetsPath, 'log_configs', fileId);

  String gameLogPath(String versionId, DateTime startedAt) => p.join(
    logsDir.path,
    'game-$versionId-${startedAt.millisecondsSinceEpoch}.log',
  );

  File get settingsFile => File(p.join(stateDir.path, 'settings.json'));
  File get accountsFile => File(p.join(stateDir.path, 'accounts.json'));
  File get installedFile => File(p.join(stateDir.path, 'installed.json'));
  File get runningFile => File(p.join(stateDir.path, 'running.json'));
  File get manifestCacheFile =>
      File(p.join(cacheDir.path, 'version_manifest_v2.json'));
  File manifestFile(String versionId) =>
      File(p.join(stateDir.path, 'manifests', '$versionId.json'));

  Future<void> ensureLayout() async {
    // Only launcher-owned directories are created here. The game instance
    // directories appear as files are installed with publish-without-replace.
    for (final directory in [
      stateDir,
      cacheDir,
      tmpDir,
      logsDir,
      runtimesDir,
      nativesDir,
    ]) {
      await directory.create(recursive: true);
    }
  }
}
