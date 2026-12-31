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

  /// v0.1's default game root. Kept as the fallback for legacy records.
  String get legacyGameRoot => p.join(root.path, 'minecraft');

  /// Default game root used for new installs when the user has not chosen a
  /// custom directory. Like HMCL/PCL, a transparent `minecraft` folder beside
  /// the application (portable layout) is preferred when writable; otherwise
  /// the launcher-owned `<data root>/minecraft` remains the default.
  String get defaultGameRoot {
    if (Platform.isWindows) {
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      final portable = p.join(exeDir, 'minecraft');
      if (_isPortableWritable(portable)) {
        return p.normalize(p.absolute(portable));
      }
    }
    return p.join(root.path, 'minecraft');
  }

  bool _isPortableWritable(String candidate) {
    try {
      final directory = Directory(candidate);
      if (directory.existsSync()) {
        // An existing portable folder must actually be writable for the
        // launcher to publish new files into it.
        final probe = File(p.join(candidate, '.dopllon-write-probe'));
        probe.writeAsStringSync('', flush: true);
        probe.deleteSync();
        return true;
      }
      // Only create the portable folder next to an executable that is not
      // running from a read-only location (e.g. Program Files).
      final exeDir = File(Platform.resolvedExecutable).parent;
      if (!exeDir.path.toLowerCase().contains('program files') &&
          exeDir.existsSync()) {
        directory.createSync(recursive: true);
        return directory.existsSync();
      }
    } on FileSystemException {
      return false;
    }
    return false;
  }

  String nativesPathFor(String versionId) => p.join(nativesDir.path, versionId);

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

/// Layout of a chosen game base directory. One base directory can contain
/// several versions; with version isolation enabled each version additionally
/// gets its own game directory (`versions/<id>/.minecraft/`) for saves, configs, mods
/// and resource packs. Libraries/assets remain shared because they are
/// immutable, checksum-verified content.
class GamePaths {
  const GamePaths({
    required this.gameRoot,
    required this.isolated,
    String? isolatedBase,
  }) : _isolatedBase = isolatedBase; // ignore: prefer_initializing_formals

  final String gameRoot;
  final bool isolated;
  final String? _isolatedBase;

  String get librariesPath => p.join(gameRoot, 'libraries');
  String get assetsPath => p.join(gameRoot, 'assets');
  String get versionsPath => p.join(gameRoot, 'versions');
  String get instancesPath => p.join(gameRoot, 'instances');
  String get modsPath => p.join(gameRoot, 'mods');
  String get savesPath => p.join(gameRoot, 'saves');

  String versionDir(String versionId) => p.join(versionsPath, versionId);
  String versionJsonPath(String versionId) =>
      p.join(versionDir(versionId), '$versionId.json');
  String clientJarPath(String versionId) =>
      p.join(versionDir(versionId), '$versionId.jar');
  String assetIndexPath(String indexId) =>
      p.join(assetsPath, 'indexes', '$indexId.json');
  String loggingConfigPath(String fileId) =>
      p.join(assetsPath, 'log_configs', fileId);

  /// Folder name used for legacy Dopllon instances (`instances/<id>`), while
  /// new isolated installs follow the HMCL/PCL convention
  /// `versions/<id>/.minecraft` so the instance lives next to its version
  /// JSON/jar and is easy to inspect or move as one folder.
  String isolatedGameDirFor(String id) {
    final base = _isolatedBase;
    if (base != null && base.isNotEmpty) {
      return p.join(base, id);
    }
    return p.join(versionsPath, id, '.minecraft');
  }

  String gameDirFor(String versionId) =>
      isolated ? isolatedGameDirFor(versionId) : gameRoot;

  /// Resolves the stored instance paths, falling back to the legacy v0.1
  /// layout for records created before custom roots / isolation existed.
  static ({String gameRoot, String gameDir, bool isolated}) resolveInstance(
    String storedGameRoot,
    String storedGameDir,
    bool storedIsolated,
    String legacyGameRoot,
  ) {
    final gameRoot = storedGameRoot.isEmpty ? legacyGameRoot : storedGameRoot;
    final gameDir = storedGameDir.isEmpty ? gameRoot : storedGameDir;
    return (
      gameRoot: p.normalize(p.absolute(gameRoot)),
      gameDir: p.normalize(p.absolute(gameDir)),
      isolated: storedIsolated,
    );
  }
}
