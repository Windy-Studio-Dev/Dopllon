// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../core/dopllon_core.dart';
import '../data/app_paths.dart';
import '../data/launcher_store.dart';
import '../error_text.dart';
import '../models/models.dart';
import '../services/download_manager.dart';
import '../services/auth/auth_models.dart';
import '../services/auth/microsoft_auth_service.dart';
import '../services/auth/yggdrasil_auth_service.dart';
import '../services/java_detector.dart';
import '../services/minecraft_installer.dart';
import '../services/minecraft_launcher.dart';
import '../services/mojang_repository.dart';

/// Application state and orchestration.
///
/// Invariants:
///  * Installation is the only flow that creates files inside the game root,
///    and it does so exclusively via publish-without-replace.
///  * Launching never writes inside the game root. The child process is
///    detached and is never owned or terminated by this controller.
///  * `dispose()` only cancels our process-status timer. It never kills a game.
class LauncherController extends ChangeNotifier {
  LauncherController({
    required this.paths,
    required this.core,
    required this.store,
    required this.repository,
    required this.downloadManager,
    required this.installer,
    required this.launcher,
    required this.javaDetector,
    required this.httpClient,
    required this.microsoftAuth,
    required this.yggdrasilAuth,
  });

  final AppPaths paths;
  final DopllonCore core;
  final LauncherStore store;
  final MojangRepository repository;
  final DownloadManager downloadManager;
  final MinecraftInstaller installer;
  final MinecraftLauncherService launcher;
  final JavaDetector javaDetector;
  final http.Client httpClient;
  final MicrosoftAuthService microsoftAuth;
  final YggdrasilAuthService yggdrasilAuth;

  bool _disposed = false;
  bool _initializing = true;
  String? _startupError;
  AppSettings _settings = const AppSettings();
  AccountState _accounts = const AccountState();
  List<InstalledInstance> _installed = const <InstalledInstance>[];
  RunningGame? _running;
  VersionManifest? _manifest;
  bool _versionsLoading = false;
  String? _versionsError;
  List<JavaRuntime> _javaRuntimes = const <JavaRuntime>[];
  bool _javaDetecting = false;
  String? _javaError;
  bool _busy = false;
  bool _launching = false;
  InstallProgress? _installProgress;
  String? _installError;
  DateTime _lastInstallNotify = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _processTimer;
  bool _checkingProcess = false;

  bool get initializing => _initializing;
  String? get startupError => _startupError;
  AppSettings get settings => _settings;
  AccountState get accounts => _accounts;
  AccountRecord? get activeAccount => _accounts.activeAccount;
  List<InstalledInstance> get installed {
    final copy = [..._installed]
      ..sort((a, b) => b.installedAt.compareTo(a.installedAt));
    return List<InstalledInstance>.unmodifiable(copy);
  }

  RunningGame? get running => _running;
  bool get hasRunningGame => _running != null;
  VersionManifest? get manifest => _manifest;
  List<VersionSummary> get versions =>
      _manifest?.versions ?? const <VersionSummary>[];
  bool get versionsLoading => _versionsLoading;
  String? get versionsError => _versionsError;
  List<JavaRuntime> get javaRuntimes =>
      List<JavaRuntime>.unmodifiable(_javaRuntimes);
  bool get javaDetecting => _javaDetecting;
  String? get javaError => _javaError;
  bool get busy => _busy;
  bool get launching => _launching;
  InstallProgress? get installProgress => _installProgress;
  String? get installError => _installError;
  DownloadSource get downloadSource => _settings.downloadSource;
  bool get isolateVersions => _settings.isolateVersions;

  /// Base directory used by the next game install.
  String get gameDirectory =>
      p.normalize(p.absolute(_settings.gameDirectory ?? paths.legacyGameRoot));

  /// Non-empty when Microsoft login has a public client ID available.
  String get microsoftClientId =>
      (_settings.microsoftClientId ?? kDefaultMicrosoftClientId).trim();

  VersionSummary? get targetVersion {
    final manifest = _manifest;
    if (manifest == null) {
      return null;
    }
    return manifest.findById(_settings.targetVersionId) ??
        manifest.latestReleaseVersion;
  }

  InstalledInstance? get installedTarget {
    final id = targetVersion?.id;
    if (id == null) {
      return null;
    }
    for (final instance in _installed) {
      if (instance.versionId == id) {
        return instance;
      }
    }
    return null;
  }

  bool get isTargetInstalled => installedTarget != null;
  bool get isRunningTarget =>
      _running != null && _running!.instanceId == targetVersion?.id;
  bool get hasRunningOther =>
      _running != null && _running!.instanceId != targetVersion?.id;

  Future<void> initialize() async {
    try {
      await store.ensureLayout();
      _settings = await store.loadSettings();
      _accounts = await store.loadAccounts();
      _installed = await store.loadInstalled();
      final savedRunning = await store.loadRunning();
      if (savedRunning != null) {
        if (core.isProcessAlive(savedRunning.pid)) {
          _running = savedRunning;
          _startProcessTimer();
        } else {
          await store.saveRunning(null);
        }
      }
      final cachedManifest = await store.loadManifestCache();
      if (cachedManifest != null) {
        try {
          _manifest = VersionManifest.fromJson(cachedManifest);
          _reconcileTarget();
        } on FormatException {
          // A corrupt cache is harmless: the network refresh replaces it.
        }
      }
    } catch (error) {
      _startupError = '启动器状态加载失败：${describeError(error)}';
    }
    _initializing = false;
    _notify();
    if (_startupError == null) {
      unawaited(refreshVersions());
      unawaited(refreshJava());
    }
  }

  Future<void> refreshVersions() async {
    if (_versionsLoading) {
      return;
    }
    _versionsLoading = true;
    _versionsError = null;
    _notify();
    try {
      final manifest = await repository.fetchVersionManifest(
        source: _settings.downloadSource,
      );
      if (_disposed) {
        return;
      }
      _manifest = manifest;
      _reconcileTarget();
      try {
        await store.saveManifestCache(manifest.toJson());
      } on FileSystemException {
        // Caching is optional; the freshly fetched in-memory manifest is enough.
      }
    } catch (error) {
      _versionsError = describeError(error);
    } finally {
      _versionsLoading = false;
      _notify();
    }
  }

  Future<void> refreshJava() async {
    if (_javaDetecting) {
      return;
    }
    _javaDetecting = true;
    _javaError = null;
    _notify();
    try {
      final runtimes = await javaDetector.detect(
        configuredPath: _settings.javaPath,
      );
      if (_disposed) {
        return;
      }
      _javaRuntimes = runtimes;
    } catch (error) {
      _javaError = describeError(error);
    } finally {
      _javaDetecting = false;
      _notify();
    }
  }

  Future<void> selectTargetVersion(VersionSummary version) async {
    if (_busy) {
      throw LauncherException('正在安装，请等待当前任务完成后再切换版本');
    }
    if (_manifest?.findById(version.id) == null) {
      throw LauncherException('这个版本不在当前版本列表中，请刷新后重试');
    }
    final previous = _settings;
    _settings = _settings.copyWith(targetVersionId: version.id);
    _installProgress = null;
    _installError = null;
    _notify();
    try {
      await store.saveSettings(_settings);
    } catch (error) {
      _settings = previous;
      _notify();
      throw LauncherException('保存设置失败：${describeError(error)}');
    }
  }

  Future<void> setThemePreference(AppThemePreference preference) async {
    await _updateSettings(_settings.copyWith(theme: preference));
  }

  Future<void> setDownloadSource(DownloadSource source) async {
    if (_settings.downloadSource == source) {
      return;
    }
    if (_busy) {
      throw LauncherException('正在安装游戏，请等待完成后再切换下载源');
    }
    await _updateSettings(_settings.copyWith(downloadSource: source));
    await refreshVersions();
  }

  Future<void> setGameDirectory(String? input) async {
    if (_busy) {
      throw LauncherException('正在安装游戏，请等待完成后再修改下载目录');
    }
    final trimmed = input?.trim() ?? '';
    String? normalized;
    if (trimmed.isNotEmpty) {
      normalized = p.normalize(p.absolute(trimmed));
      final type = await FileSystemEntity.type(normalized);
      if (type == FileSystemEntityType.file ||
          type == FileSystemEntityType.link) {
        throw LauncherException('这个路径是一个文件，请选择一个目录');
      }
      try {
        await Directory(normalized).create(recursive: true);
      } on FileSystemException catch (error) {
        throw LauncherException('无法使用这个目录：${error.message}');
      }
    }
    await _updateSettings(_settings.copyWith(gameDirectory: normalized));
  }

  Future<void> setIsolateVersions(bool value) async {
    await _updateSettings(_settings.copyWith(isolateVersions: value));
  }

  Future<void> setMicrosoftClientId(String? input) async {
    final trimmed = input?.trim() ?? '';
    await _updateSettings(
      _settings.copyWith(microsoftClientId: trimmed.isEmpty ? null : trimmed),
    );
  }

  Future<void> setMemoryMb(int memoryMb) async {
    await _updateSettings(
      _settings.copyWith(memoryMb: memoryMb.clamp(512, 8192)),
    );
  }

  Future<void> setJavaPath(String? input) async {
    if (input == null) {
      await _updateSettings(_settings.copyWith(javaPath: null));
      await refreshJava();
      return;
    }
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      throw LauncherException('请输入 Java 可执行文件、bin 目录或 Java 主目录的路径');
    }
    final runtime = await javaDetector.probePath(trimmed);
    if (runtime == null) {
      throw LauncherException(
        '没有在该路径找到可用的 Java。请选择 java 可执行文件、bin 目录或 Java 主目录。',
        code: 'java_not_found',
      );
    }
    await _updateSettings(_settings.copyWith(javaPath: runtime.executablePath));
    await refreshJava();
  }

  /// `null` means automatic selection. Used by the settings page.
  JavaRuntime? get configuredRuntime {
    final configured = _settings.javaPath;
    if (configured == null) {
      return null;
    }
    for (final runtime in _javaRuntimes) {
      if (_samePath(runtime.executablePath, configured)) {
        return runtime;
      }
    }
    return null;
  }

  bool get configuredJavaMissing =>
      !_javaDetecting &&
      _settings.javaPath != null &&
      configuredRuntime == null;

  /// Pick an installed runtime for a Minecraft version. Exact major matches
  /// win; an explicit user choice wins among equals; otherwise the closest
  /// newer runtime is used.
  JavaRuntime? javaForMajor(int requiredMajor) {
    if (_javaRuntimes.isEmpty) {
      return null;
    }
    final configured = configuredRuntime;
    if (configured != null && configured.major == requiredMajor) {
      return configured;
    }
    for (final runtime in _javaRuntimes) {
      if (runtime.major == requiredMajor) {
        return runtime;
      }
    }
    if (configured != null && configured.major > requiredMajor) {
      return configured;
    }
    final newer =
        _javaRuntimes.where((runtime) => runtime.major > requiredMajor).toList()
          ..sort((a, b) => a.major.compareTo(b.major));
    return newer.isEmpty ? null : newer.first;
  }

  JavaRuntime? get preferredJava {
    final installed = installedTarget;
    if (installed != null) {
      return javaForMajor(installed.javaMajor);
    }
    if (_javaRuntimes.isEmpty) {
      return null;
    }
    final configured = configuredRuntime;
    if (configured != null) {
      return configured;
    }
    final sorted = [..._javaRuntimes]
      ..sort((a, b) => b.major.compareTo(a.major));
    return sorted.first;
  }

  Future<AccountRecord> addOfflineAccount(String username) async {
    final identity = core.offlineAccount(username);
    final id = 'offline:${identity.compactUuid}';
    AccountRecord? existing;
    for (final account in _accounts.accounts) {
      if (account.id == id) {
        existing = account;
        break;
      }
    }
    final nextAccounts = [..._accounts.accounts];
    final record = existing ?? AccountRecord.offline(identity);
    if (existing == null) {
      nextAccounts.add(record);
    }
    final previous = _accounts;
    _accounts = _accounts.copyWith(
      accounts: nextAccounts,
      activeAccountId: record.id,
    );
    _notify();
    try {
      await store.saveAccounts(_accounts);
    } catch (error) {
      _accounts = previous;
      _notify();
      throw LauncherException('保存账户失败：${describeError(error)}');
    }
    return record;
  }

  Future<void> setActiveAccount(String accountId) async {
    var found = false;
    for (final account in _accounts.accounts) {
      if (account.id == accountId) {
        found = true;
        break;
      }
    }
    if (!found) {
      throw LauncherException('找不到这个账户');
    }
    final previous = _accounts;
    _accounts = _accounts.copyWith(activeAccountId: accountId);
    _notify();
    try {
      await store.saveAccounts(_accounts);
    } catch (error) {
      _accounts = previous;
      _notify();
      throw LauncherException('保存账户失败：${describeError(error)}');
    }
  }

  Future<void> removeAccount(String accountId) async {
    final previous = _accounts;
    AccountRecord? removed;
    final remaining = _accounts.accounts.where((account) {
      if (account.id == accountId) {
        removed = account;
        return false;
      }
      return true;
    }).toList();
    if (remaining.length == _accounts.accounts.length) {
      return;
    }
    String? active = _accounts.activeAccountId;
    if (active == accountId) {
      active = remaining.isEmpty ? null : remaining.first.id;
    }
    _accounts = AccountState(accounts: remaining, activeAccountId: active);
    _notify();
    try {
      await store.saveAccounts(_accounts);
    } catch (error) {
      _accounts = previous;
      _notify();
      throw LauncherException('保存账户失败：${describeError(error)}');
    }
    if (removed != null) {
      try {
        if (removed!.kind == AccountKind.microsoft) {
          await microsoftAuth.signOut(removed!);
        } else if (removed!.kind == AccountKind.skinSite) {
          await yggdrasilAuth.signOut(removed!);
        }
      } catch (_) {
        // Removing the local account record is the user-facing operation;
        // clearing a secure-store entry must not make it fail.
      }
    }
  }

  Future<MicrosoftDeviceCodeInfo> requestMicrosoftDeviceCode() async {
    final clientId = microsoftClientId;
    if (clientId.isEmpty) {
      throw LauncherException(
        '尚未配置 Microsoft 应用 ID。请填写 Azure 公共客户端 ID 后再登录。',
        code: 'microsoft_client_id_missing',
      );
    }
    return microsoftAuth.requestDeviceCode(clientId: clientId);
  }

  Future<AccountRecord> completeMicrosoftLogin(
    MicrosoftDeviceCodeInfo code, {
    bool Function()? isCancelled,
    void Function(String status)? onStatus,
  }) async {
    final clientId = microsoftClientId;
    if (clientId.isEmpty) {
      throw LauncherException(
        '尚未配置 Microsoft 应用 ID。请填写 Azure 公共客户端 ID 后再登录。',
        code: 'microsoft_client_id_missing',
      );
    }
    final account = await microsoftAuth.awaitLogin(
      clientId: clientId,
      code: code,
      isCancelled: isCancelled,
      onStatus: onStatus,
    );
    await _saveAuthenticatedAccount(account);
    return account;
  }

  Future<AccountRecord> signInYggdrasil({
    required String apiRoot,
    required String username,
    required String password,
  }) async {
    final account = await yggdrasilAuth.signIn(
      apiRoot: apiRoot,
      username: username,
      password: password,
    );
    await _saveAuthenticatedAccount(account);
    return account;
  }

  Future<void> _saveAuthenticatedAccount(AccountRecord account) async {
    final previous = _accounts;
    final next = [
      ..._accounts.accounts.where((item) => item.id != account.id),
      account,
    ];
    _accounts = _accounts.copyWith(accounts: next, activeAccountId: account.id);
    _notify();
    try {
      await store.saveAccounts(_accounts);
    } catch (error) {
      _accounts = previous;
      _notify();
      throw LauncherException('保存账户失败：${describeError(error)}');
    }
  }

  Future<void> installTarget() async {
    if (_busy) {
      throw LauncherException('已有安装任务在进行中');
    }
    if (_launching) {
      throw LauncherException('正在准备启动游戏，请稍候');
    }
    if (_running != null) {
      throw LauncherException(
        '游戏正在运行。安装操作不会改动正在使用的实例，请先退出游戏，'
        '再点击“重新检测”后重试。',
        code: 'game_running',
      );
    }
    final target = targetVersion;
    if (target == null) {
      throw LauncherException(_versionsError ?? '版本列表尚未加载，请稍后重试');
    }
    _busy = true;
    _installError = null;
    _installProgress = InstallProgress(
      label: '准备安装',
      detail: '正在准备 Minecraft ${target.id}…',
      fraction: 0,
      step: 1,
      totalSteps: 4,
    );
    _lastInstallNotify = DateTime.fromMillisecondsSinceEpoch(0);
    _notify();
    try {
      final instance = await installer.install(
        target,
        onProgress: _setInstallProgress,
        gameRoot: gameDirectory,
        isolateVersions: _settings.isolateVersions,
        source: _settings.downloadSource,
      );
      final next = [
        ..._installed.where((item) => item.versionId != instance.versionId),
        instance,
      ];
      _installed = next;
      try {
        await store.saveInstalled(next);
      } catch (error) {
        throw LauncherException(
          '文件已安装完成，但保存实例状态失败：${describeError(error)}。'
          '可以重新点击安装来完成状态写入。',
        );
      }
      _notify();
    } catch (error) {
      _installError = describeError(error);
      _notify();
      rethrow;
    } finally {
      _busy = false;
      _notify();
    }
  }

  void _setInstallProgress(InstallProgress progress) {
    _installProgress = progress;
    final now = DateTime.now();
    if (progress.fraction >= 1 ||
        now.difference(_lastInstallNotify).inMilliseconds >= 100) {
      _lastInstallNotify = now;
      _notify();
    }
  }

  Future<void> launchTarget() async {
    final target = targetVersion;
    if (target == null) {
      throw LauncherException('版本列表尚未加载，请稍后重试');
    }
    if (installedTarget == null) {
      throw LauncherException('请先安装 Minecraft ${target.id}');
    }
    await launchInstance(target.id);
  }

  Future<void> launchInstance(String versionId) async {
    if (_busy) {
      throw LauncherException('正在安装游戏文件，请等待完成后再启动');
    }
    if (_launching) {
      throw LauncherException('正在准备启动，请稍候');
    }

    // Re-check a persisted PID before deciding that the game is still running.
    await refreshRunningState();
    if (_running != null) {
      if (_running!.instanceId == versionId) {
        throw LauncherException('这个实例已经在运行了（PID ${_running!.pid}）');
      }
      throw LauncherException(
        '已有另一个游戏实例正在运行（PID ${_running!.pid}）。'
        '请先退出它并重新检测。',
        code: 'another_game_running',
      );
    }

    InstalledInstance? instance;
    for (final item in _installed) {
      if (item.versionId == versionId) {
        instance = item;
        break;
      }
    }
    if (instance == null) {
      throw LauncherException('这个版本还没有安装');
    }
    final account = activeAccount;
    if (account == null) {
      throw LauncherException('还没有可用的账户。请先在“账户”页添加一个离线账户。', code: 'no_account');
    }
    final java = javaForMajor(instance.javaMajor);
    if (java == null) {
      throw LauncherException(
        '未检测到可用于该版本的 Java ${instance.javaMajor}。'
        '请在“设置”中配置 Java 路径，或安装 Java 后点击“重新检测”。',
        code: 'no_java',
      );
    }

    _launching = true;
    _notify();
    try {
      final LaunchCredentials credentials;
      switch (account.kind) {
        case AccountKind.offline:
          credentials = const LaunchCredentials(
            accessToken: '0',
            userType: 'legacy',
          );
          break;
        case AccountKind.microsoft:
          final clientId = microsoftClientId;
          if (clientId.isEmpty) {
            throw LauncherException(
              '尚未配置 Microsoft 应用 ID，请先在账户页填写 Azure 公共客户端 ID。',
              code: 'microsoft_client_id_missing',
            );
          }
          credentials = await microsoftAuth.credentialsForLaunch(
            account,
            clientId: clientId,
          );
          break;
        case AccountKind.skinSite:
          credentials = await yggdrasilAuth.credentialsForLaunch(account);
          break;
      }
      final outcome = await launcher.launch(
        instance: instance,
        account: account,
        java: java,
        memoryMb: _settings.memoryMb,
        credentials: credentials,
      );
      _running = outcome.running;
      _installProgress = null;
      _installError = null;
      _startProcessTimer();
      try {
        await store.saveRunning(_running);
      } on FileSystemException {
        // The process is already independent; a failed status write must not
        // make us try to stop or relaunch the game.
      }
      final playedAt = DateTime.now();
      _installed = _installed
          .map(
            (item) => item.versionId == versionId
                ? item.copyWith(lastPlayedAt: playedAt)
                : item,
          )
          .toList(growable: false);
      try {
        await store.saveInstalled(_installed);
      } on FileSystemException {
        // Last-played metadata is non-critical.
      }
      _notify();
    } finally {
      _launching = false;
      _notify();
    }
  }

  Future<void> refreshRunningState() async {
    final current = _running;
    if (current == null || _checkingProcess) {
      return;
    }
    _checkingProcess = true;
    try {
      if (!core.isProcessAlive(current.pid)) {
        _running = null;
        _processTimer?.cancel();
        _processTimer = null;
        try {
          await store.saveRunning(null);
        } on FileSystemException {
          // The stale PID is still re-checked on the next refresh.
        }
        _notify();
      }
    } finally {
      _checkingProcess = false;
    }
  }

  void _startProcessTimer() {
    _processTimer?.cancel();
    if (_running == null) {
      return;
    }
    _processTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      unawaited(refreshRunningState());
    });
  }

  void _reconcileTarget() {
    final manifest = _manifest;
    if (manifest == null) {
      return;
    }
    if (manifest.findById(_settings.targetVersionId) == null) {
      _settings = _settings.copyWith(
        targetVersionId: manifest.latestReleaseVersion.id,
      );
      unawaited(_saveSettingsBestEffort());
    }
  }

  Future<void> _saveSettingsBestEffort() async {
    try {
      await store.saveSettings(_settings);
    } on FileSystemException {
      // The in-memory value is still usable for this session.
    }
  }

  Future<void> _updateSettings(AppSettings next) async {
    final previous = _settings;
    _settings = next;
    _notify();
    try {
      await store.saveSettings(next);
    } catch (error) {
      _settings = previous;
      _notify();
      throw LauncherException('保存设置失败：${describeError(error)}');
    }
  }

  bool _samePath(String left, String right) {
    final a = p.normalize(p.absolute(left));
    final b = p.normalize(p.absolute(right));
    return Platform.isWindows ? a.toLowerCase() == b.toLowerCase() : a == b;
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    // Never touches the detached game process. Only launcher-owned resources.
    _disposed = true;
    _processTimer?.cancel();
    httpClient.close();
    super.dispose();
  }
}
