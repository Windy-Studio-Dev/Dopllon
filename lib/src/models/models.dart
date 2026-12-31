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
    this.skinSiteApiRoot,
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
      skinSiteApiRoot: _string(json, 'skinSiteApiRoot').isEmpty
          ? null
          : _string(json, 'skinSiteApiRoot'),
    );
  }

  final String id;
  final String name;
  final String uuid;
  final String compactUuid;
  final AccountKind kind;
  final DateTime createdAt;

  /// API root of the Yggdrasil-compatible skin site. Only set for
  /// [AccountKind.skinSite] accounts; never contains a password or token.
  final String? skinSiteApiRoot;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'uuid': uuid,
    'compactUuid': compactUuid,
    'kind': kind.name,
    'createdAt': _dateTimeJson(createdAt),
    if (skinSiteApiRoot != null) 'skinSiteApiRoot': skinSiteApiRoot,
  };

  AccountRecord copyWith({String? name, Object? skinSiteApiRoot = _unset}) {
    return AccountRecord(
      id: id,
      name: name ?? this.name,
      uuid: uuid,
      compactUuid: compactUuid,
      kind: kind,
      createdAt: createdAt,
      skinSiteApiRoot: identical(skinSiteApiRoot, _unset)
          ? this.skinSiteApiRoot
          : skinSiteApiRoot as String?,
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
      orElse: () => AppThemePreference.system,
    );
  }
}

/// UI language. `en` is a full English translation; `system` follows the
/// platform locale when the app boots and resolves to English unless the
/// platform is Chinese.
enum AppLanguage {
  system,
  zh,
  en;

  static AppLanguage fromName(Object? value) {
    return AppLanguage.values.firstWhere(
      (language) => language.name == value,
      orElse: () => AppLanguage.system,
    );
  }
}

/// Per-instance launch preferences. Kept on the installed instance record so
/// changing one instance never affects another; a `null` value in the JSON
/// means "inherit the global default".
class InstanceLaunchOptions {
  const InstanceLaunchOptions({
    this.memoryMb,
    this.javaPath,
    this.gameDirectory,
  });

  factory InstanceLaunchOptions.fromJson(Object? json) {
    if (json is! Map) {
      return const InstanceLaunchOptions();
    }
    final map = Map<String, dynamic>.from(json);
    final memory = map['memoryMb'];
    final java = _string(map, 'javaPath').trim();
    final directory = _string(map, 'gameDirectory').trim();
    return InstanceLaunchOptions(
      memoryMb: memory is num ? memory.toInt().clamp(256, 65536) : null,
      javaPath: java.isEmpty ? null : java,
      gameDirectory: directory.isEmpty ? null : directory,
    );
  }

  /// JVM max heap for this instance; `null` inherits [AppSettings.memoryMb].
  final int? memoryMb;

  /// Explicit Java executable for this instance; `null` inherits the global
  /// runtime choice.
  final String? javaPath;

  /// Custom game directory for this instance; `null` uses the layout derived
  /// from [InstalledInstance.isolated].
  final String? gameDirectory;

  bool get hasOverrides =>
      memoryMb != null || javaPath != null || gameDirectory != null;

  Map<String, dynamic> toJson() => {
    'memoryMb': memoryMb,
    'javaPath': javaPath,
    'gameDirectory': gameDirectory,
  };
}

/// Where game metadata and files are downloaded from. Every file is still
/// checked against the SHA-1 published by Mojang's metadata, regardless of
/// which source delivered it.
enum DownloadSource {
  official,
  bmclapi;

  static DownloadSource fromName(Object? value) {
    return DownloadSource.values.firstWhere(
      (source) => source.name == value,
      orElse: () => DownloadSource.official,
    );
  }
}

/// Default Microsoft OAuth client ID, supplied at build time with
/// `--dart-define=DOPLLON_MS_CLIENT_ID=...`. Empty means the user must enter
/// an Azure application (public client) ID in settings before MSA login.
const String kDefaultMicrosoftClientId = String.fromEnvironment(
  'DOPLLON_MS_CLIENT_ID',
  defaultValue: '',
);

/// Built-in public client ID for the Mottled Launcher (MSL) OAuth application,
/// used by many open-source Minecraft launchers. An Azure public client ID is
/// not a secret. Overriding via `--dart-define=DOPLLON_MS_CLIENT_ID=...` or the
/// settings field takes precedence.
const String kBuiltinMinecraftClientId = 'c36a9fb6-4f2a-41ff-90bd-ae7cc92031eb';

/// Garbage collector preference exposed in performance settings.
enum GcProfile {
  g1,
  zgc,
  serial;

  static GcProfile fromName(Object? value) {
    return GcProfile.values.firstWhere(
      (profile) => profile.name == value,
      orElse: () => GcProfile.g1,
    );
  }

  String get flag => switch (this) {
    GcProfile.g1 => '-XX:+UseG1GC',
    GcProfile.zgc => '-XX:+UseZGC',
    GcProfile.serial => '-XX:+UseSerialGC',
  };
}

/// How the Microsoft sign-in flow tries to receive the OAuth redirect.
enum LoginMode {
  browser,
  deviceCode;

  static LoginMode fromName(Object? value) {
    return LoginMode.values.firstWhere(
      (mode) => mode.name == value,
      orElse: () => LoginMode.browser,
    );
  }
}

const Object _unset = Object();

class AppSettings {
  const AppSettings({
    this.memoryMb = 2048,
    this.theme = AppThemePreference.system,
    this.javaPath,
    this.targetVersionId,
    this.downloadSource = DownloadSource.official,
    this.gameDirectory,
    this.isolateVersions = true,
    this.microsoftClientId,
    this.language = AppLanguage.system,
    this.maxDownloadConcurrency = 12,
    this.downloadRetries = 3,
    this.jvmGc = GcProfile.g1,
    this.jvmHugePages = false,
    this.maxGameWidth,
    this.maxGameHeight,
    this.fullscreen = false,
    this.glClearLauncher,
    this.loginMode = LoginMode.browser,
    this.notifyOnGameExit = true,
    this.confirmBeforeLaunch = false,
    this.showDateTimeInLogList = false,
  });

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final memory = _integer(json, 'memoryMb', fallback: 2048).clamp(512, 65536);
    final javaPath = _string(json, 'javaPath');
    final targetVersionId = _string(json, 'targetVersionId');
    final gameDirectory = _string(json, 'gameDirectory').trim();
    final microsoftClientId = _string(json, 'microsoftClientId').trim();
    final width = _optionalPositiveInt(json['maxGameWidth'], max: 16384);
    final height = _optionalPositiveInt(json['maxGameHeight'], max: 16384);
    return AppSettings(
      memoryMb: memory,
      theme: AppThemePreference.fromName(json['theme']),
      javaPath: javaPath.isEmpty ? null : javaPath,
      targetVersionId: targetVersionId.isEmpty ? null : targetVersionId,
      downloadSource: DownloadSource.fromName(json['downloadSource']),
      gameDirectory: gameDirectory.isEmpty ? null : gameDirectory,
      isolateVersions: json['isolateVersions'] is bool
          ? json['isolateVersions'] as bool
          : true,
      microsoftClientId: microsoftClientId.isEmpty ? null : microsoftClientId,
      language: AppLanguage.fromName(json['language']),
      maxDownloadConcurrency: _integer(
        json,
        'maxDownloadConcurrency',
        fallback: 12,
      ).clamp(1, 32),
      downloadRetries: _integer(
        json,
        'downloadRetries',
        fallback: 3,
      ).clamp(0, 8),
      jvmGc: GcProfile.fromName(json['jvmGc']),
      jvmHugePages: json['jvmHugePages'] is bool
          ? json['jvmHugePages'] as bool
          : false,
      maxGameWidth: width,
      maxGameHeight: height,
      fullscreen: json['fullscreen'] is bool
          ? json['fullscreen'] as bool
          : false,
      glClearLauncher: json['glClearLauncher'] is String
          ? json['glClearLauncher'] as String
          : null,
      loginMode: LoginMode.fromName(json['loginMode']),
      notifyOnGameExit: json['notifyOnGameExit'] is bool
          ? json['notifyOnGameExit'] as bool
          : true,
      confirmBeforeLaunch: json['confirmBeforeLaunch'] is bool
          ? json['confirmBeforeLaunch'] as bool
          : false,
      showDateTimeInLogList: json['showDateTimeInLogList'] is bool
          ? json['showDateTimeInLogList'] as bool
          : false,
    );
  }

  static int? _optionalPositiveInt(Object? value, {required int max}) {
    if (value is! num || value <= 0) {
      return null;
    }
    final integer = value.toInt();
    return integer.clamp(256, max);
  }

  final int memoryMb;
  final AppThemePreference theme;

  /// Explicit user choice. `null` means "auto-select the best detected Java".
  final String? javaPath;
  final String? targetVersionId;

  /// Download source for future metadata/file requests.
  final DownloadSource downloadSource;

  /// Base directory for future game installs. `null` means the legacy
  /// Dopllon-owned default `<data root>/minecraft`.
  final String? gameDirectory;

  /// Whether new installs put saves/mods/config in an instance-specific
  /// game directory. Instances remember the mode they were installed with.
  final bool isolateVersions;

  /// Optional override for the Microsoft OAuth public client ID.
  final String? microsoftClientId;

  /// App UI language; `system` resolves at runtime.
  final AppLanguage language;

  /// Parallel file downloads (1..32). Read live for the next batch.
  final int maxDownloadConcurrency;

  /// Extra retry attempts after the first download attempt fails transients.
  final int downloadRetries;

  /// Garbage collector family passed to the JVM.
  final GcProfile jvmGc;
  final bool jvmHugePages;

  /// Optional initial window size passed to Minecraft.
  final int? maxGameWidth;
  final int? maxGameHeight;
  final bool fullscreen;

  /// Optional `org.lwjgl.system.allocator` override; `null` leaves default.
  final String? glClearLauncher;

  final LoginMode loginMode;
  final bool notifyOnGameExit;
  final bool confirmBeforeLaunch;
  final bool showDateTimeInLogList;

  AppSettings copyWith({
    int? memoryMb,
    AppThemePreference? theme,
    Object? javaPath = _unset,
    Object? targetVersionId = _unset,
    DownloadSource? downloadSource,
    Object? gameDirectory = _unset,
    bool? isolateVersions,
    Object? microsoftClientId = _unset,
    AppLanguage? language,
    int? maxDownloadConcurrency,
    int? downloadRetries,
    GcProfile? jvmGc,
    bool? jvmHugePages,
    Object? maxGameWidth = _unset,
    Object? maxGameHeight = _unset,
    bool? fullscreen,
    Object? glClearLauncher = _unset,
    LoginMode? loginMode,
    bool? notifyOnGameExit,
    bool? confirmBeforeLaunch,
    bool? showDateTimeInLogList,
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
      downloadSource: downloadSource ?? this.downloadSource,
      gameDirectory: identical(gameDirectory, _unset)
          ? this.gameDirectory
          : gameDirectory as String?,
      isolateVersions: isolateVersions ?? this.isolateVersions,
      microsoftClientId: identical(microsoftClientId, _unset)
          ? this.microsoftClientId
          : microsoftClientId as String?,
      language: language ?? this.language,
      maxDownloadConcurrency:
          (maxDownloadConcurrency ?? this.maxDownloadConcurrency).clamp(1, 32),
      downloadRetries: (downloadRetries ?? this.downloadRetries).clamp(0, 8),
      jvmGc: jvmGc ?? this.jvmGc,
      jvmHugePages: jvmHugePages ?? this.jvmHugePages,
      maxGameWidth: identical(maxGameWidth, _unset)
          ? this.maxGameWidth
          : maxGameWidth as int?,
      maxGameHeight: identical(maxGameHeight, _unset)
          ? this.maxGameHeight
          : maxGameHeight as int?,
      fullscreen: fullscreen ?? this.fullscreen,
      glClearLauncher: identical(glClearLauncher, _unset)
          ? this.glClearLauncher
          : glClearLauncher as String?,
      loginMode: loginMode ?? this.loginMode,
      notifyOnGameExit: notifyOnGameExit ?? this.notifyOnGameExit,
      confirmBeforeLaunch: confirmBeforeLaunch ?? this.confirmBeforeLaunch,
      showDateTimeInLogList:
          showDateTimeInLogList ?? this.showDateTimeInLogList,
    );
  }

  Map<String, dynamic> toJson() => {
    'memoryMb': memoryMb,
    'theme': theme.name,
    'javaPath': javaPath,
    'targetVersionId': targetVersionId,
    'downloadSource': downloadSource.name,
    'gameDirectory': gameDirectory,
    'isolateVersions': isolateVersions,
    'microsoftClientId': microsoftClientId,
    'language': language.name,
    'maxDownloadConcurrency': maxDownloadConcurrency,
    'downloadRetries': downloadRetries,
    'jvmGc': jvmGc.name,
    'jvmHugePages': jvmHugePages,
    'maxGameWidth': maxGameWidth,
    'maxGameHeight': maxGameHeight,
    'fullscreen': fullscreen,
    'glClearLauncher': glClearLauncher,
    'loginMode': loginMode.name,
    'notifyOnGameExit': notifyOnGameExit,
    'confirmBeforeLaunch': confirmBeforeLaunch,
    'showDateTimeInLogList': showDateTimeInLogList,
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
    this.gameRoot = '',
    this.gameDir = '',
    this.isolated = false,
    this.launchOptions = const InstanceLaunchOptions(),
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
      gameRoot: _string(json, 'gameRoot'),
      gameDir: _string(json, 'gameDir'),
      isolated: json['isolated'] is bool ? json['isolated'] as bool : false,
      launchOptions: InstanceLaunchOptions.fromJson(json['launchOptions']),
    );
  }

  final String versionId;
  final String type;
  final int javaMajor;
  final DateTime installedAt;
  final DateTime? lastPlayedAt;
  final int fileCount;
  final int totalBytes;

  /// Absolute base directory containing `versions/`, `libraries/`, `assets/`
  /// and (for isolated installs) `versions/<id>/.minecraft/`. Empty on legacy v0.1 records;
  /// callers resolve that to `<data root>/minecraft`.
  final String gameRoot;

  /// Absolute working directory supplied to the game as `--gameDir`.
  final String gameDir;

  /// True when saves/mods/config live in a per-version directory.
  final bool isolated;

  /// Per-instance launch overrides (memory, Java, custom game directory).
  final InstanceLaunchOptions launchOptions;

  InstalledInstance copyWith({
    DateTime? lastPlayedAt,
    String? gameRoot,
    String? gameDir,
    bool? isolated,
    InstanceLaunchOptions? launchOptions,
  }) {
    return InstalledInstance(
      versionId: versionId,
      type: type,
      javaMajor: javaMajor,
      installedAt: installedAt,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
      fileCount: fileCount,
      totalBytes: totalBytes,
      gameRoot: gameRoot ?? this.gameRoot,
      gameDir: gameDir ?? this.gameDir,
      isolated: isolated ?? this.isolated,
      launchOptions: launchOptions ?? this.launchOptions,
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
    'gameRoot': gameRoot,
    'gameDir': gameDir,
    'isolated': isolated,
    if (launchOptions.hasOverrides) 'launchOptions': launchOptions.toJson(),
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
