// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:convert';
import 'dart:io';

import '../models/models.dart';
import 'app_paths.dart';

/// Persists launcher-owned JSON state. Nothing in this class writes to the
/// game instance; install manifests are bookkeeping for future safe cleanup.
class LauncherStore {
  LauncherStore(this.paths);

  final AppPaths paths;

  Future<void> ensureLayout() => paths.ensureLayout();

  Future<Map<String, dynamic>?> _readObject(File file) async {
    if (!await file.exists()) {
      return null;
    }
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry(key.toString(), value));
      }
      await _backupCorrupt(file);
      return null;
    } on FormatException {
      await _backupCorrupt(file);
      return null;
    } on FileSystemException {
      return null;
    }
  }

  Future<void> _backupCorrupt(File file) async {
    try {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      await file.rename('${file.path}.corrupt-$stamp');
    } on FileSystemException {
      // A read-only or transiently locked state file must not crash startup.
    }
  }

  Future<void> _writeObject(File file, Object value) async {
    await file.parent.create(recursive: true);
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(jsonEncode(value), flush: true);
    try {
      await temporary.rename(file.path);
    } on FileSystemException {
      // On platforms where rename cannot replace an existing file, fall back
      // to a short remove-and-rename. This only ever touches launcher state.
      if (await file.exists()) {
        await file.delete();
      }
      await temporary.rename(file.path);
    }
  }

  Future<AppSettings> loadSettings() async {
    final json = await _readObject(paths.settingsFile);
    return json == null ? const AppSettings() : AppSettings.fromJson(json);
  }

  Future<void> saveSettings(AppSettings settings) {
    return _writeObject(paths.settingsFile, settings.toJson());
  }

  Future<AccountState> loadAccounts() async {
    final json = await _readObject(paths.accountsFile);
    if (json == null) {
      return const AccountState();
    }
    final accounts = <AccountRecord>[];
    final rawAccounts = json['accounts'];
    if (rawAccounts is List) {
      for (final raw in rawAccounts) {
        if (raw is! Map) {
          continue;
        }
        final account = AccountRecord.fromJson(Map<String, dynamic>.from(raw));
        if (account.id.isEmpty ||
            account.name.isEmpty ||
            account.compactUuid.isEmpty) {
          continue;
        }
        accounts.add(account);
      }
    }
    final activeId = json['activeAccountId'];
    return AccountState(
      accounts: accounts,
      activeAccountId: activeId is String && activeId.isNotEmpty
          ? activeId
          : null,
    );
  }

  Future<void> saveAccounts(AccountState state) {
    return _writeObject(paths.accountsFile, {
      'accounts': state.accounts.map((account) => account.toJson()).toList(),
      'activeAccountId': state.activeAccountId,
    });
  }

  Future<List<InstalledInstance>> loadInstalled() async {
    final json = await _readObject(paths.installedFile);
    if (json == null) {
      return const <InstalledInstance>[];
    }
    final result = <InstalledInstance>[];
    final seen = <String>{};
    final rawInstances = json['instances'];
    if (rawInstances is List) {
      for (final raw in rawInstances) {
        if (raw is! Map) {
          continue;
        }
        final instance = InstalledInstance.fromJson(
          Map<String, dynamic>.from(raw),
        );
        if (instance.versionId.isNotEmpty && seen.add(instance.versionId)) {
          final resolved = GamePaths.resolveInstance(
            instance.gameRoot,
            instance.gameDir,
            instance.isolated,
            paths.legacyGameRoot,
          );
          result.add(
            instance.copyWith(
              gameRoot: resolved.gameRoot,
              gameDir: resolved.gameDir,
              isolated: resolved.isolated,
            ),
          );
        }
      }
    }
    return result;
  }

  Future<void> saveInstalled(List<InstalledInstance> instances) {
    return _writeObject(paths.installedFile, {
      'instances': instances.map((instance) => instance.toJson()).toList(),
    });
  }

  Future<RunningGame?> loadRunning() async {
    final json = await _readObject(paths.runningFile);
    if (json == null) {
      return null;
    }
    final running = RunningGame.fromJson(json);
    if (running.pid <= 0 || running.instanceId.isEmpty) {
      return null;
    }
    return running;
  }

  Future<void> saveRunning(RunningGame? running) async {
    if (running == null) {
      if (await paths.runningFile.exists()) {
        await paths.runningFile.delete();
      }
      return;
    }
    await _writeObject(paths.runningFile, running.toJson());
  }

  Future<void> saveInstallManifest(
    String versionId,
    Map<String, dynamic> manifest,
  ) {
    return _writeObject(paths.manifestFile(versionId), manifest);
  }

  Future<void> saveManifestCache(Map<String, dynamic> manifest) {
    return _writeObject(paths.manifestCacheFile, manifest);
  }

  Future<Map<String, dynamic>?> loadManifestCache() async {
    return _readObject(paths.manifestCacheFile);
  }
}
