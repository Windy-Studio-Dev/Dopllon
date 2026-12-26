// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:convert';

/// A user-facing failure whose message is safe to show in the UI.
class LauncherException implements Exception {
  LauncherException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

/// An error returned across the C ABI by the native core.
class CoreCallException extends LauncherException {
  CoreCallException(super.message, {super.code});
}

Map<String, dynamic> _asMap(Object? value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  return const <String, dynamic>{};
}

List<Map<String, dynamic>> _asMapList(Object? value) {
  if (value is! List) {
    return const <Map<String, dynamic>>[];
  }
  return value
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .toList(growable: false);
}

String _string(Map<String, dynamic> json, String key, {String fallback = ''}) {
  final value = json[key];
  return value is String ? value : fallback;
}

int _integer(Map<String, dynamic> json, String key, {int fallback = 0}) {
  final value = json[key];
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value) ?? fallback;
  }
  return fallback;
}

DateTime? _dateTime(Object? value) {
  if (value is String && value.isNotEmpty) {
    return DateTime.tryParse(value)?.toLocal();
  }
  return null;
}

String? _dateTimeJson(DateTime? value) => value?.toUtc().toIso8601String();

class VersionSummary {
  const VersionSummary({
    required this.id,
    required this.type,
    required this.url,
    this.releaseTime,
  });

  factory VersionSummary.fromJson(Map<String, dynamic> json) {
    return VersionSummary(
      id: _string(json, 'id'),
      type: _string(json, 'type', fallback: 'release'),
      url: _string(json, 'url'),
      releaseTime: _dateTime(json['releaseTime']),
    );
  }

  final String id;
  final String type;
  final String url;
  final DateTime? releaseTime;

  bool get isRelease => type == 'release';

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'url': url,
    if (releaseTime != null) 'releaseTime': _dateTimeJson(releaseTime),
  };
}

class VersionManifest {
  const VersionManifest({
    required this.latestRelease,
    required this.latestSnapshot,
    required this.versions,
  });

  factory VersionManifest.fromJson(Map<String, dynamic> json) {
    final latest = _asMap(json['latest']);
    final versions = _asMapList(json['versions'])
        .map(VersionSummary.fromJson)
        .where((version) => version.id.isNotEmpty && version.url.isNotEmpty)
        .toList(growable: false);
    final release = _string(latest, 'release');
    final snapshot = _string(latest, 'snapshot');
    if (release.isEmpty || versions.isEmpty) {
      throw const FormatException('版本清单缺少必要字段');
    }
    return VersionManifest(
      latestRelease: release,
      latestSnapshot: snapshot,
      versions: versions,
    );
  }

  final String latestRelease;
  final String latestSnapshot;
  final List<VersionSummary> versions;

  Map<String, dynamic> toJson() => {
    'latest': {'release': latestRelease, 'snapshot': latestSnapshot},
    'versions': versions.map((version) => version.toJson()).toList(),
  };

  VersionSummary? findById(String? id) {
    if (id == null) {
      return null;
    }
    for (final version in versions) {
      if (version.id == id) {
        return version;
      }
    }
    return null;
  }

  VersionSummary get latestReleaseVersion {
    return findById(latestRelease) ??
        versions.firstWhere(
          (version) => version.isRelease,
          orElse: () => versions.first,
        );
  }
}

class PlanArtifact {
  const PlanArtifact({
    required this.kind,
    required this.path,
    this.url = '',
    this.sha1 = '',
    this.size = 0,
  });

  factory PlanArtifact.fromJson(Map<String, dynamic> json) {
    return PlanArtifact(
      kind: _string(json, 'kind'),
      path: _string(json, 'path'),
      url: _string(json, 'url'),
      sha1: _string(json, 'sha1'),
      size: _integer(json, 'size'),
    );
  }

  final String kind;
  final String path;
  final String url;
  final String sha1;
  final int size;
}

class NativeExtraction {
  const NativeExtraction({required this.jarPath, required this.excludes});

  factory NativeExtraction.fromJson(Map<String, dynamic> json) {
    final excludes = json['excludes'];
    return NativeExtraction(
      jarPath: _string(json, 'jar'),
      excludes: excludes is List
          ? excludes.whereType<String>().toList(growable: false)
          : const <String>['META-INF/'],
    );
  }

  final String jarPath;
  final List<String> excludes;
}

class MinecraftInstallPlan {
  const MinecraftInstallPlan({
    required this.id,
    required this.type,
    required this.mainClass,
    required this.javaMajor,
    required this.artifacts,
    required this.natives,
    required this.assetIndexId,
    required this.assetIndexPath,
    required this.resourcesBaseUrl,
    this.loggingArgument = '',
  });

  factory MinecraftInstallPlan.fromJson(Map<String, dynamic> json) {
    final assetIndex = _asMap(json['assetIndex']);
    return MinecraftInstallPlan(
      id: _string(json, 'id'),
      type: _string(json, 'type', fallback: 'release'),
      mainClass: _string(json, 'mainClass'),
      javaMajor: _integer(json, 'javaMajor', fallback: 8),
      artifacts: _asMapList(json['artifacts'])
          .map(PlanArtifact.fromJson)
          .toList(),
      natives: _asMapList(json['natives'])
          .map(NativeExtraction.fromJson)
          .toList(),
      assetIndexId: _string(assetIndex, 'id'),
      assetIndexPath: _string(assetIndex, 'path'),
      resourcesBaseUrl: _string(json, 'resourcesBaseUrl', fallback: ''),
      loggingArgument: _string(json, 'loggingArgument'),
    );
  }

  final String id;
  final String type;
  final String mainClass;
  final int javaMajor;
  final List<PlanArtifact> artifacts;
  final List<NativeExtraction> natives;
  final String assetIndexId;
  final String assetIndexPath;
  final String resourcesBaseUrl;
  final String loggingArgument;
}

class LaunchArguments {
  const LaunchArguments({
    required this.javaMajor,
    required this.classpath,
    required this.jvmArgs,
    required this.mainClass,
    required this.gameArgs,
    required this.arguments,
  });

  factory LaunchArguments.fromJson(Map<String, dynamic> json) {
    List<String> strings(Object? value) {
      return value is List ? value.whereType<String>().toList() : <String>[];
    }

    return LaunchArguments(
      javaMajor: _integer(json, 'javaMajor', fallback: 8),
      classpath: strings(json['classpath']),
      jvmArgs: strings(json['jvmArgs']),
      mainClass: _string(json, 'mainClass'),
      gameArgs: strings(json['gameArgs']),
      arguments: strings(json['arguments']),
    );
  }

  final int javaMajor;
  final List<String> classpath;
  final List<String> jvmArgs;
  final String mainClass;
  final List<String> gameArgs;
  final List<String> arguments;
}

class OfflineIdentity {
  const OfflineIdentity({
    required this.name,
    required this.uuid,
    required this.compactUuid,
  });

  factory OfflineIdentity.fromJson(Map<String, dynamic> json) {
    return OfflineIdentity(
      name: _string(json, 'name'),
      uuid: _string(json, 'uuid'),
      compactUuid: _string(json, 'compactUuid'),
    );
  }

  final String name;
  final String uuid;
  final String compactUuid;
}

enum AccountKind {
  offline,
  microsoft,
  skinSite;

  static AccountKind fromName(Object? value) {
    return AccountKind.values.firstWhere(
      (kind) => kind.name == value,
      orElse: () => AccountKind.offline,
    );
  }
}

class AccountRecord {
  const AccountRecord({
    required this.id,
    required this.name,
    required this.uuid,
    required this.compactUuid,
    required this.kind,
    required this.createdAt,
  });

  factory AccountRecord.offline(OfflineIdentity identity) {
    return AccountRecord(
      id: 'offline:${identity.compactUuid}',
      name: identity.name,
      uuid: identity.uuid,
      compactUuid: identity.compactUuid,
      kind: AccountKind.offline,
      createdAt: DateTime.now(),
    );
  }

  factory AccountRecord.fromJson(Map<String, dynamic> json) {
    return AccountRecord(
      id: _string(json, 'id'),
      name: _string(json, 'name'),
      uuid: _string(json, 'uuid'),
      compactUuid: _string(json, 'compactUuid'),
      kind: AccountKind.fromName(json['kind']),
      createdAt: _dateTime(json['createdAt']) ?? DateTime.now(),
    );
  }

  final String id;
  final String name;
  final String uuid;
  final String compactUuid;
  final AccountKind kind;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'uuid': uuid,
    'compactUuid': compactUuid,
    'kind': kind.name,
    'createdAt': _dateTimeJson(createdAt),
  };

  AccountRecord copyWith({String? name}) {
    return AccountRecord(
      id: id,
      name: name ?? this.name,
      uuid: uuid,
      compactUuid: compactUuid,
      kind: kind,
      createdAt: createdAt,
    );
  }
}

class AccountState {
  const AccountState({
    this.accounts = const <AccountRecord>[],
    this.activeAccountId,
  });

  final List<AccountRecord> accounts;
  final String? activeAccountId;

  AccountRecord? get activeAccount {
    for (final account in accounts) {
      if (account.id == activeAccountId) {
        return account;
      }
    }
    return null;
  }

  AccountState copyWith({
    List<AccountRecord>? accounts,
    Object? activeAccountId = _unset,
  }) {
    return AccountState(
      accounts: accounts ?? this.accounts,
      activeAccountId: identical(activeAccountId, _unset)
          ? this.activeAccountId
          : activeAccountId as String?,
    );
  }
}

enum AppThemePreference {
  system,
  light,
  dark;

  static AppThemePreference fromName(Object? value) {
    return AppThemePreference.values.firstWhere(
      (preference) => preference.name == value,
      orElse: () => AppThemePreference.dark,
    );
  }
}

const Object _unset = Object();

class AppSettings {
  const AppSettings({
    this.memoryMb = 2048,
    this.theme = AppThemePreference.dark,
    this.javaPath,
    this.targetVersionId,
  });

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final memory = _integer(json, 'memoryMb', fallback: 2048).clamp(512, 8192);
    final javaPath = _string(json, 'javaPath');
    final targetVersionId = _string(json, 'targetVersionId');
    return AppSettings(
      memoryMb: memory,
      theme: AppThemePreference.fromName(json['theme']),
      javaPath: javaPath.isEmpty ? null : javaPath,
      targetVersionId: targetVersionId.isEmpty ? null : targetVersionId,
    );
  }

  final int memoryMb;
  final AppThemePreference theme;

  /// Explicit user choice. `null` means "auto-select the best detected Java".
  final String? javaPath;
  final String? targetVersionId;

  AppSettings copyWith({
    int? memoryMb,
    AppThemePreference? theme,
    Object? javaPath = _unset,
    Object? targetVersionId = _unset,
  }) {
    return AppSettings(
      memoryMb: memoryMb ?? this.memoryMb,
      theme: theme ?? this.theme,
      javaPath: identical(javaPath, _unset)
          ? this.javaPath
          : javaPath as String?,
      targetVersionId: identical(targetVersionId, _unset)
          ? this.targetVersionId
          : targetVersionId as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'memoryMb': memoryMb,
    'theme': theme.name,
    'javaPath': javaPath,
    'targetVersionId': targetVersionId,
  };
}

class JavaRuntime {
  const JavaRuntime({
    required this.executablePath,
    required this.version,
    required this.major,
    required this.source,
  });

  final String executablePath;
  final String version;
  final int major;
  final String source;
}

class InstalledInstance {
  const InstalledInstance({
    required this.versionId,
    required this.type,
    required this.javaMajor,
    required this.installedAt,
    this.lastPlayedAt,
    this.fileCount = 0,
    this.totalBytes = 0,
  });

  factory InstalledInstance.fromJson(Map<String, dynamic> json) {
    return InstalledInstance(
      versionId: _string(json, 'versionId'),
      type: _string(json, 'type', fallback: 'release'),
      javaMajor: _integer(json, 'javaMajor', fallback: 8),
      installedAt: _dateTime(json['installedAt']) ?? DateTime.now(),
      lastPlayedAt: _dateTime(json['lastPlayedAt']),
      fileCount: _integer(json, 'fileCount'),
      totalBytes: _integer(json, 'totalBytes'),
    );
  }

  final String versionId;
  final String type;
  final int javaMajor;
  final DateTime installedAt;
  final DateTime? lastPlayedAt;
  final int fileCount;
  final int totalBytes;

  InstalledInstance copyWith({DateTime? lastPlayedAt}) {
    return InstalledInstance(
      versionId: versionId,
      type: type,
      javaMajor: javaMajor,
      installedAt: installedAt,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
      fileCount: fileCount,
      totalBytes: totalBytes,
    );
  }

  Map<String, dynamic> toJson() => {
    'versionId': versionId,
    'type': type,
    'javaMajor': javaMajor,
    'installedAt': _dateTimeJson(installedAt),
    'lastPlayedAt': _dateTimeJson(lastPlayedAt),
    'fileCount': fileCount,
    'totalBytes': totalBytes,
  };
}

class RunningGame {
  const RunningGame({
    required this.instanceId,
    required this.pid,
    required this.startedAt,
    required this.logPath,
  });

  factory RunningGame.fromJson(Map<String, dynamic> json) {
    return RunningGame(
      instanceId: _string(json, 'instanceId'),
      pid: _integer(json, 'pid'),
      startedAt: _dateTime(json['startedAt']) ?? DateTime.now(),
      logPath: _string(json, 'logPath'),
    );
  }

  final String instanceId;
  final int pid;
  final DateTime startedAt;
  final String logPath;

  Map<String, dynamic> toJson() => {
    'instanceId': instanceId,
    'pid': pid,
    'startedAt': _dateTimeJson(startedAt),
    'logPath': logPath,
  };
}

class InstallProgress {
  const InstallProgress({
    required this.label,
    required this.detail,
    required this.fraction,
    required this.step,
    this.totalSteps = 5,
    this.filesDone = 0,
    this.filesTotal = 0,
    this.bytesDone = 0,
    this.bytesTotal = 0,
  });

  final String label;
  final String detail;
  final double fraction;
  final int step;
  final int totalSteps;
  final int filesDone;
  final int filesTotal;
  final int bytesDone;
  final int bytesTotal;

  double get clampedFraction => fraction.clamp(0.0, 1.0).toDouble();
}

String encodePrettyJson(Object? value) {
  return const JsonEncoder.withIndent('  ').convert(value);
}
