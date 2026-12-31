// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:io';

import '../models/models.dart';

/// Lightweight two-language localization. English is the default; Chinese is
/// selected when the setting is `zh` or `system` on a Chinese platform.
class AppStrings {
  const AppStrings._(this.language);

  final String language;

  static AppStrings forPreference(
    AppLanguage preference, {
    String? platformLanguage,
    String? platformLocale,
  }) {
    switch (preference) {
      case AppLanguage.en:
        return const AppStrings._('en');
      case AppLanguage.zh:
        return const AppStrings._('zh');
      case AppLanguage.system:
        final lang = (platformLanguage ?? platformLocale ?? '').toLowerCase();
        return lang.startsWith('zh')
            ? const AppStrings._('zh')
            : const AppStrings._('en');
    }
  }

  static AppStrings resolve(AppLanguage preference) {
    final lang = Platform.localeName.replaceAll('_', '-').toLowerCase();
    return AppStrings.forPreference(preference, platformLocale: lang);
  }

  bool get isZh => language == 'zh';

  String _pick(String en, String zh) => isZh ? zh : en;

  // Navigation and shell.
  String get navGroupGame => _pick('Game', '游戏');
  String get navGroupAccount => _pick('Account', '账户');
  String get navGroupLauncher => _pick('Launcher', '启动器');
  String get home => _pick('Play', '开始游戏');
  String get library => _pick('Library', '游戏库');
  String get mods => _pick('Mods', '模组');
  String get accounts => _pick('Accounts', '账户');
  String get settings => _pick('Settings', '设置');
  String get installNewVersion => _pick('Install new version', '安装新版本');
  String get themeToggleTip => _pick('Toggle light / dark', '切换浅色 / 深色');
  String get aboutTip => _pick('About', '关于');
  String get minimizeTip => _pick('Minimize', '最小化');
  String get maximizeTip => _pick('Maximize', '最大化');
  String get closeTip => _pick('Close', '关闭');

  // Home dynamic strings.
  String get memoryTitle => _pick('Memory', '内存');
  String get greetingNoAccount =>
      _pick('Pick a version, install, and start playing.', '选择版本、安装，然后开始游戏。');
  String greetingReady(String name, String id) =>
      _pick('$name, Minecraft $id is ready.', '$name，Minecraft $id 已准备就绪。');
  String greetingTarget(String name, String id) =>
      _pick('$name, target is Minecraft $id.', '$name，当前目标为 Minecraft $id。');
  String greetingLoading(String name) =>
      _pick('$name, loading versions…', '$name，正在获取版本信息…');
  String runningProcess(int pid) =>
      _pick('PID $pid · independent process', 'PID $pid · 独立进程');
  String get refreshRunningTip => _pick('Re-check running state', '重新检测运行状态');
  String get notSelectedVersion => _pick('No version selected', '尚未选择版本');
  String get releaseLabel => _pick('Release · Java Edition', '正式版 · Java 版');
  String get snapshotLabel => _pick('Snapshot · Java Edition', '快照 · Java 版');
  String lastPlayed(String when) => _pick('Last played $when', '上次启动 $when');
  String get javaRuntimeTitle => _pick('Java runtime', 'Java 环境');
  String get javaRuntimeSubtitle => _pick(
    'Only reads paths and runs java -version; never downloads or modifies Java.',
    '只读取路径并运行 java -version，不下载、不修改 Java 安装',
  );
  String get javaDetecting => _pick('Detecting Java…', '正在检测 Java…');
  String get javaNotFound => _pick('Java not detected', '未检测到 Java');
  String javaRuntimeDetail(String source, String version) =>
      _pick('$source · $version', '$source · $version');
  String get javaMissingSubtitle =>
      _pick('A runtime is required for this version', '需要为游戏版本配置运行时');

  // Home.
  String get launchHeroSubtitle =>
      _pick('Vanilla Java Edition · installed and ready', '原版 Java 版 · 安装即可开玩');
  String get playGame => _pick('Play', '启动游戏');
  String get installGame => _pick('Install', '安装游戏');
  String get retryVersion => _pick('Retry', '重试获取版本');
  String get loadingVersions => _pick('Loading versions…', '正在获取版本…');
  String get installing => _pick('Installing…', '正在安装…');
  String get launching => _pick('Launching…', '正在启动…');
  String get runningLabel => _pick('Running', '游戏运行中');
  String get anotherRunning => _pick('Another game is running', '已有游戏在运行');
  String get retryInstall => _pick('Retry install', '重试安装');
  String get selectVersionTip => _pick('Select version', '选择版本');
  String get installedTag => _pick('Installed', '已安装');
  String get notInstalledTag => _pick('Not installed', '尚未安装');
  String get selectAccountFirst => _pick(
    'Add an account first. Offline or Microsoft sign-in takes one click.',
    '还没有添加账户，添加离线账户即可开始游玩。',
  );
  String get javaMissingHint =>
      _pick('Java not detected for this version.', '未检测到可用于该版本的 Java。');
  String get configureJava => _pick('Configure Java', '配置 Java');
  String get playerProfile => _pick('Player profile', '玩家档案');
  String get noAccount => _pick('No active account', '尚未添加账户');
  String get noAccountBody => _pick(
    'Offline or Microsoft account — one click to play.',
    '离线账户或一键 Microsoft 登录，马上进入游戏。',
  );
  String get manage => _pick('Manage', '管理');
  String get manageJava => _pick('Manage Java', '管理 Java');
  String get memorySubtitle =>
      _pick('JVM max heap · adjustable in settings', 'JVM 最大堆 · 可在设置中调整');
  String get gameDirectory => _pick('Game directory', '游戏目录');
  String get installedVersions => _pick('Installed versions', '已安装版本');
  String get noInstalled => _pick('No version installed yet', '还没有安装游戏');
  String get noInstalledSubtitle => _pick(
    'Install vanilla Minecraft in one click. Your saves are kept isolated.',
    '一键安装原版 Minecraft，存档与配置按版本隔离保存。',
  );
  String get playNow => _pick('Play now', '立即开玩');

  // Library.
  String libraryInstalledCount(int count) => _pick(
    '$count versions installed · each with its own or shared game folder',
    '已安装 $count 个版本 · 各自使用独立或共享的游戏目录',
  );
  String get libraryIsolationTitle =>
      _pick('File protection & version isolation', '文件保护与版本隔离');
  String get installMinecraft => _pick('Install Minecraft', '安装 Minecraft');
  String installingMinecraft(String id) =>
      _pick('Installing Minecraft $id…', '正在安装 Minecraft $id…');
  String get librarySubtitle =>
      _pick('Every instance keeps its own saves & mods', '每个版本都有独立的存档与配置');
  String get libraryEmpty => _pick('Your library is empty', '游戏库还是空的');
  String get libraryIsolationInfo => _pick(
    'Version isolation: saves, configs and mods live under versions/<version>/.minecraft/. Libraries and assets are shared and verified. Installed files are never overwritten.',
    '版本隔离：每个版本的存档、配置与模组放在 versions/<版本>/.minecraft/ 下；库和资源跨版本共享并始终校验。已有文件绝不覆盖。',
  );

  // Download page.
  String get downloadPageTitle => _pick('Install Minecraft', '下载游戏');
  String get downloadPageSubtitle => _pick(
    'Pick a version to install. Existing files are verified and never overwritten.',
    '选择要安装的游戏版本。已有文件会先校验，绝不覆盖。',
  );
  String get refreshList => _pick('Refresh list', '刷新列表');
  String get installVersionAction => _pick('Install', '安装');
  String downloadVersionCount(int count) =>
      _pick('$count versions', '$count 个版本');

  // Mods.
  String get modsSubtitle => _pick(
    'Planned for the next milestone: Modrinth search, loaders and dependency resolution.',
    '下一个里程碑：Modrinth 搜索、加载器版本与依赖解析。',
  );
  String get modsRoadmapTitle => _pick('First Mod milestone', '首个 Mod 里程碑');
  String get modsRoadmapSubtitle => _pick(
    'We finish a verifiable minimal loop first and never fake features that do not work.',
    '先做出可验证的最小闭环，不假装已经能用。',
  );
  String get modsSearchTitle =>
      _pick('Modrinth search & one-click install', 'Modrinth 搜索与一键安装');
  String get modsSearchBody => _pick(
    'Filter by game version, loader and category; verify SHA-1 and install new files into the instance mods folder.',
    '按游戏版本、加载器与分类筛选项目；SHA-1 校验后把新文件安装到实例的 mods 目录。',
  );
  String get modsLoaderTitle =>
      _pick('Fabric / NeoForge versions', 'Fabric / NeoForge 版本');
  String get modsLoaderBody => _pick(
    'Start with one loader and expand to inherited version merging. Existing vanilla jars are never touched.',
    '先支持一种加载器，再扩展版本继承解析。安装同样只新增文件，不触碰原版核心 jar。',
  );
  String get modsDepsTitle =>
      _pick('Dependencies & conflict notices', '依赖解析与冲突提示');
  String get modsDepsBody => _pick(
    'Missing dependencies and version conflicts are listed for you to confirm; nothing is silently installed or removed.',
    '列出缺失依赖与版本冲突，由用户确认安装；不静默安装，也不删除已有模组。',
  );
  String get modsSafetyTitle => _pick('Add-only, never overwrite', '只新增、不覆盖');
  String get modsSafetyBody => _pick(
    'The mods folder uses the same publish policy: an existing file with different content stops the install; configs are never rewritten.',
    'mods 目录沿用同一套发布策略：遇到同名但内容不同的文件就停止；不修改配置文件。',
  );
  String get modsWhyTitle =>
      _pick('Why the page only shows plans now', '为什么现在只展示规划');
  String get modsWhyBody => _pick(
    'Vanilla install, no-overwrite publishing, detached processes and Java detection are the foundation. Without those constraints, mod installation would just be a tool that silently breaks your game folder.',
    '原版安装、无覆盖写入、独立进程和 Java 检测是模组功能的地基。没有这些约束，模组安装只会把启动器变成另一个会悄悄改坏游戏目录的工具。',
  );

  // Local mods page (functional local file management).
  String get modsPageSubtitle => _pick(
    'Manage the local mod files of one installed instance.',
    '管理一个已安装实例的本地 Mod 文件。',
  );
  String get modsImportAction => _pick('Import mods', '导入 Mod');
  String get modsOpenFolderAction => _pick('Open mods folder', '打开 Mod 文件夹');
  String get modsFolderLabel => _pick('Mods folder', 'Mod 文件夹');
  String get modsEmptyTitle => _pick('No mods yet', '还没有 Mod');
  String get modsEmptyBody => _pick(
    'Import .jar files here or drop them into the mods folder. '
        'Mod downloads and loader installation are not available yet.',
    '可以在这里导入 .jar 文件，或手动放进 Mod 文件夹。Mod 下载和加载器安装尚未接入。',
  );
  String get modsNoInstanceTitle =>
      _pick('No installed instance yet', '还没有已安装的实例');
  String get modsNoInstanceBody => _pick(
    'Install Minecraft first from the Download page, then return here to manage mods.',
    '请先在“下载”页安装 Minecraft，再回来管理 Mod。',
  );
  String get modsLocalOnlyNote => _pick(
    'Only adds, lists and removes files in this instance\'s mods folder. '
        'No network downloads happen here.',
    '这里只在本实例的 Mod 文件夹内新增、列出和移除文件，不进行任何网络下载。',
  );
  String modsFileCount(int count) => _pick('$count files', '$count 个文件');
  String modsImportDone(int count) =>
      _pick('Imported $count mod file(s).', '已导入 $count 个 Mod 文件。');
  String modsFileExists(String name) => _pick(
    'A file named "$name" already exists; nothing was overwritten.',
    '已存在同名文件“$name”，未覆盖。',
  );
  String get modsRemoveTitle => _pick('Remove this mod?', '移除此 Mod？');
  String modsRemoveBody(String name) => _pick(
    'Only deletes "$name" from this instance\'s mods folder. Game saves are not touched.',
    '只会从该实例的 Mod 文件夹中删除“$name”，不会改动游戏存档。',
  );
  String get modsRemoveAction => _pick('Remove', '移除');
  String modsRemoved(String name) => _pick('Removed $name.', '已移除 $name。');

  // Accounts.
  String get accountsSubtitle =>
      _pick('Microsoft, skin sites and offline profiles', 'Microsoft、皮肤站与离线账户');
  String get addAccount => _pick('Add account', '添加账户');
  String get activeAccount => _pick('Current account', '当前账户');
  String get allAccounts => _pick('All accounts', '全部账户');
  String get accountsProvidersHint => _pick(
    'Offline, one-click Microsoft browser login and Yggdrasil skin sites. Credentials stay only in the Windows Credential Manager.',
    '离线、Microsoft 浏览器一键登录与 Yggdrasil 皮肤站；凭据只保存在 Windows 凭据管理器。',
  );
  String get noActiveAccountTitle => _pick('No active account yet', '还没有活动账户');
  String get noActiveAccountBody => _pick(
    'Add an offline profile or sign in with Microsoft (opens your browser).',
    '添加离线账户，或点击 Microsoft 一键登录（自动打开浏览器）。',
  );
  String get offlineProviderTitle => _pick('Offline account', '离线账户');
  String get offlineBadge => _pick('Local', '本地');
  String get offlineProviderBody => _pick(
    'Generates a UUID from the player name. No Mojang verification server needed; great for singleplayer, offline testing and LAN.',
    '用玩家名在本地生成 UUID，不连接 Mojang 验证服务器。适合单人、离线测试与局域网联机。',
  );
  String get offlineProviderAction => _pick('Add offline account', '添加离线账户');
  String get microsoftProviderTitle =>
      _pick('Microsoft account', 'Microsoft 账户');
  String get microsoftOneClickBadge => _pick('One click', '一键登录');
  String get microsoftDeviceCodeBadge => _pick('Device code', '设备代码');
  String get microsoftProviderBodyBrowser => _pick(
    'Click sign in → Microsoft opens in your browser → you are done. No code to copy or paste.',
    '点击登录后自动打开 Microsoft 页面，登录完成即回到启动器，无需复制或粘贴任何代码。',
  );
  String get microsoftProviderBodyDeviceCode => _pick(
    'Shows a code to enter on microsoft.com/link. Access is exchanged for Xbox Live, XSTS and Minecraft tokens.',
    '显示一次性代码，在浏览器中输入后完成授权的设备代码流程。',
  );
  String get microsoftSignInOneClick =>
      _pick('Sign in with Microsoft', 'Microsoft 一键登录');
  String get microsoftSignInDeviceCode =>
      _pick('Sign in with device code', '设备代码登录');
  String get skinSiteProviderTitle => _pick('Skin site account', '皮肤站账户');
  String get skinSiteProviderBody => _pick(
    'Uses a Yggdrasil-compatible skin site account. Tokens are stored in the OS credential store and authlib-injector is applied at launch.',
    '使用支持 Yggdrasil 协议的皮肤站账户。凭据保存在系统凭据库，启动时自动注入 authlib-injector。',
  );
  String get skinSiteProviderAction => _pick('Sign in to skin site', '登录皮肤站');
  String get allAccountsHint => _pick(
    'One active account at a time; switching never changes any game file.',
    '同一时间只使用一个活动账户；切换不会改动任何游戏文件。',
  );
  String get switchTo => _pick('Use', '切换');
  String get removeAccountTitle => _pick('Remove account', '移除账户');
  String removeAccountBody(String name) => _pick(
    'Only removes the "$name" entry saved by Dopllon and its token in the credential store. It never touches game saves, configs or mods.',
    '只会移除 Dopllon 保存的“$name”账户记录与系统凭据库中的令牌，不会修改任何游戏存档、配置或模组。',
  );
  String get removeAccountAction => _pick('Remove account', '移除账户');
  String get accountSecurityTitle =>
      _pick('Account data & credentials', '账户数据与凭据');
  String get accountSecurityBody => _pick(
    'Offline accounts store only the player name and local UUID. Microsoft/Yggdrasil tokens are kept in the Windows Credential Manager, never written to account JSON, logs or this repository.',
    '离线账户只保存玩家名和本地 UUID。Microsoft 与皮肤站令牌保存在 Windows 凭据管理器，不写入账户 JSON、日志或仓库。',
  );
  String get offlineAdded =>
      _pick('Offline account added and set as active.', '离线账户已添加并设为当前账户。');
  String get microsoftSignedIn => _pick(
    'Signed in with Microsoft and set as active.',
    'Microsoft 账户已登录并设为当前账户。',
  );
  String get skinSiteSignedIn => _pick(
    'Skin site account signed in and set as active.',
    '皮肤站账户已登录并设为当前账户。',
  );
  String switchedAccount(String name) =>
      _pick('Switched to $name.', '已切换到 $name。');
  String removedAccount(String name) => _pick('Removed $name.', '已移除 $name。');
  String get microsoftSignIn => _pick('Sign in with Microsoft', 'Microsoft 登录');
  String get microsoftSignInSubtitle => _pick(
    'Opens your browser. One click, no codes to copy.',
    '浏览器一键登录，无需手动复制代码。',
  );
  String get offlineSignIn => _pick('Offline account', '离线账户');
  String get skinSiteSignIn => _pick('Skin site (Yggdrasil)', '皮肤站账户');
  String get verifyBrushless => _pick('One-click browser login', '浏览器一键登录');
  // Settings sections.
  String get settingsTitle => _pick('Settings', '设置');
  String get settingsSubtitle => _pick(
    'Java, sources & folders, isolation, performance, appearance and data',
    'Java、下载源与目录、版本隔离、性能、外观与数据位置',
  );
  String settingsStoredAt(String path) =>
      _pick('Settings live in: $path', '设置保存在启动器数据目录：$path');
  String get javaSection => _pick('Java', 'Java');
  String get gameSection => _pick('Game', '游戏');
  String get downloadsSection => _pick('Downloads', '下载');
  String get generalSection => _pick('General', '通用');
  String get appearanceSection => _pick('Appearance', '外观');
  String get aboutSection => _pick('About', '关于');
  String get performanceSection => _pick('Performance', '性能');
  String get languageSection => _pick('Language', '语言');
  String get languageHint =>
      _pick('Applied immediately. English is default.', '立即生效，默认英文。');
  String get gameMemorySubtitle => _pick(
    'JVM max heap passed to Java; never writes game options.txt.',
    '只作为 JVM 最大堆传给 Java，不会写入游戏 options.txt',
  );
  String get gameMoreInPerformance => _pick(
    'GC, window size, OpenGL, confirm and notifications are in Performance.',
    '垃圾回收器、窗口尺寸、OpenGL、启动确认与退出提醒都在“性能”分区。',
  );
  String get versionWord => _pick('version', '版本');
  String get downloadSourceTitle => _pick('Download source', '下载源');
  String get downloadSourceSubtitle => _pick(
    'Only changes which server files are fetched from; every file is still verified by SHA-1 from Mojang metadata.',
    '下载源只改变文件从哪台服务器获取，所有文件仍按 Mojang 元数据中的 SHA-1 校验',
  );
  String get downloadSourceOfficial =>
      _pick('Official (Mojang)', '官方源（Mojang）');
  String get downloadSourceMirror => _pick('BMCLAPI mirror', 'BMCLAPI 镜像');
  String get downloadSourceOfficialBody => _pick(
    'Uses Mojang official services for manifest, libraries, client and assets.',
    '默认使用 Mojang 官方服务。版本清单、库文件、客户端与资源文件都会从官方地址获取。',
  );
  String get downloadSourceMirrorBody => _pick(
    'Uses the BMCLAPI community mirror (third-party) for manifests and files, still verified by official SHA-1.',
    '使用 BMCLAPI 社区镜像（第三方）加速。版本元数据仍与官方 SHA-1 校验；镜像不可用时可在上方切回官方源。',
  );
  String get gameDownloadDirectory => _pick('Game download folder', '游戏下载目录');
  String get gameDownloadDirectorySubtitle => _pick(
    'Future installs use this folder; installed instances stay where they are, never moved or overwritten.',
    '后续安装使用此目录；已安装的实例保留它们原来的位置，不会被移动或覆盖',
  );
  String get gameDownloadDirectoryHint => _pick(
    'The folder must be writable; the launcher only publishes new files inside it.',
    '下载目录必须可写；启动器只会在这个目录中发布新文件。',
  );
  String get isolationNewInstalls =>
      _pick('Version isolation (new installs)', '版本隔离（新安装）');
  String get isolationNewInstallsBody => _pick(
    'Each new install gets its own versions/<id>/.minecraft folder for saves, config, resource packs and mods. Libraries and assets stay shared; existing instances keep their layout.',
    '为每个新安装版本创建 versions/<版本>/.minecraft 目录，保存独立的存档、配置、资源包与模组。库和资源仍共享；已安装实例保持原样。',
  );
  String isolationExampleOn(String example) => _pick(
    'When on, a new instance game folder: $example',
    '开启时，新实例的游戏目录将是：$example',
  );
  String isolationExampleOff(String root) => _pick(
    'When off, the game folder is the shared root: $root',
    '关闭时，新实例的游戏目录就是共享根目录：$root（多个版本共享存档与模组）',
  );
  String directoryChangedTo(String path) =>
      _pick('Future installs will use: $path', '后续安装将使用新目录：$path');
  String get defaultDirectoryRestored =>
      _pick('Restored the default download folder.', '已恢复默认下载目录。');
  String sourceRefreshFailed(String error) => _pick(
    'Saved the source, but refreshing versions failed: $error',
    '已保存下载源，但刷新版本列表失败：$error',
  );
  String get dataLocationTitle => _pick('Data location', '数据位置');
  String get dataLocationSubtitle => _pick(
    'Launcher state, cache, logs and game folders are managed separately.',
    '启动器状态、缓存、日志与游戏目录分开管理；游戏实例是一个独立目录',
  );
  String get launcherDataDir => _pick('Launcher data folder', '启动器数据目录');
  String get currentDownloadDir => _pick('Current download folder', '当前下载目录');
  String get launcherVersion => _pick('Launcher version', '启动器版本');
  String get fileProtectionTitle =>
      _pick('File protection & detached process', '文件保护与独立进程');
  String get fileProtectionBody => _pick(
    'Installs only create missing files; a different existing file stops the install and is never overwritten. The game runs as an independent process: closing or crashing the launcher does not end it. All state, cache and logs stay in the launcher data folder.',
    '安装只创建缺失的新文件，遇到内容不同的已有文件会停止并报告，绝不覆盖。游戏由独立进程启动，关闭或崩溃退出启动器不会结束游戏；所有状态、缓存和日志都在启动器数据目录。',
  );
  String get appearanceSubtitle => _pick(
    'Material 3 theme applies instantly and is saved to the launcher data folder.',
    'Material 3 主题会立即生效，并保存在启动器数据目录',
  );
  String get themeSystem => _pick('System', '跟随系统');
  String get themeLight => _pick('Light', '浅色');
  String get themeDark => _pick('Dark', '深色');
  String get performanceJvmTitle => _pick('JVM performance', 'JVM 性能');
  String get performanceJvmSubtitle => _pick(
    'Garbage collector, huge pages and launch behavior; applied on next launch.',
    '垃圾回收器、大页内存与启动行为；下次启动生效。',
  );
  String get fullscreenOnLabel =>
      _pick('Fullscreen on (tap to reset)', '已设为全屏启动（点击重置）');
  String get fullscreenOffLabel => _pick('Start in fullscreen', '全屏启动');
  String get glClearLauncherHint => _pick(
    'Advanced only. Leave empty for the default OpenGL clear behavior.',
    '仅高级用户：留空使用默认 OpenGL 清除方式。',
  );
  String get performanceDownloadTitle => _pick('Download performance', '下载性能');
  String get performanceDownloadSubtitle => _pick(
    'Concurrency applies to the next batch; retries apply per file.',
    '并发数用于下一批文件；重试次数对每个文件生效。',
  );

  // Settings: performance.
  String get memoryPerformance =>
      _pick('Game memory (JVM max heap)', '游戏内存（JVM 最大堆）');
  String get memoryRangeHint => _pick(
    '512 MB – 65536 MB · higher uses more RAM',
    '512 – 65536 MB · 越大占用越多内存',
  );
  String get gcLabel => _pick('Garbage collector', '垃圾回收器');
  String get gcSubtitle =>
      _pick('Passed to the JVM on the next launch', '下次启动时传入 JVM');
  String get hugePagesLabel => _pick('Large pages (experimental)', '大页内存（实验性）');
  String get fullscreenLabel => _pick('Start in fullscreen', '全屏启动');
  String get confirmLaunchLabel => _pick('Confirm before launching', '启动前询问');
  String get notifyExitLabel => _pick('Notify when game exits', '游戏退出时提醒');
  String get downloadConcurrency => _pick('Parallel downloads', '并行下载数');
  String get downloadConcurrencyHint => _pick(
    'Read live for the next batch (1–32). Lower values are gentler on slow networks.',
    '实时生效（1–32）；网络慢时调低更稳',
  );
  String get downloadRetries => _pick('Retries per file', '每文件重试次数');
  String get downloadRetriesHint =>
      _pick('Extra attempts after transient failures (0–8)', '失败后额外重试次数（0–8）');
  String get windowSizeLabel => _pick('Window size', '窗口尺寸');
  String get windowSizeHint => _pick(
    'e.g. 1280 × 720, leave empty for defaults',
    '例如 1280 × 720，留空使用默认',
  );
  String get glClearLauncherLabel =>
      _pick('OpenGL clear launcher (advanced)', 'OpenGL Clear 启动器（高级）');
  String get applyButton => _pick('Apply', '应用');
  String get resetButton => _pick('Reset', '重置');

  // Settings: language.
  String get languageLabel => _pick('Interface language', '界面语言');
  String get languageSystem => _pick('System', '跟随系统');
  String get languageEnglish => _pick('English', 'English');
  String get languageChinese => _pick('简体中文', '简体中文');

  // Settings: Microsoft.
  String get microsoftClientIdLabel =>
      _pick('Microsoft OAuth client ID', 'Microsoft 应用 ID');
  String get microsoftClientIdHint => _pick(
    'Leave empty to use the built-in public client. Fill this only if you registered your own Azure app.',
    '留空使用内置公开客户端；仅在你自行注册 Azure 应用时填写。',
  );
  String get microsoftClientSettingsTitle =>
      _pick('Microsoft OAuth client', 'Microsoft OAuth 客户端');
  String get microsoftClientSettingsBody => _pick(
    'Microsoft shows the registered app name on its sign-in page. The built-in public client belongs to Prism Launcher, so that name appears during sign-in. '
        'To show your own app name (for example Dopllon): in Azure Portal → App registrations → New registration choose personal Microsoft accounts; under Authentication add the "Mobile and desktop applications" platform with redirect URI http://localhost, enable "Allow public client flows", then paste the Application (client) ID here.',
    'Microsoft 会在登录页显示 OAuth 应用的注册名称。内置公开客户端属于 Prism Launcher，因此登录页会显示这个名称。'
        '如果想显示自己的应用名（例如 Dopllon）：在 Azure 门户 → 应用注册 → 新注册中选择个人 Microsoft 帐户；'
        '在“身份验证”中添加“移动和桌面应用程序”平台，重定向 URI 填 http://localhost，开启“允许公共客户端流”，'
        '再把“应用程序(客户端) ID”填到这里。',
  );
  String get microsoftClientSettingsSaved =>
      _pick('Microsoft OAuth client updated.', 'Microsoft OAuth 客户端已更新。');
  String get microsoftClientBuiltinNotice => _pick(
    'The Microsoft sign-in page shows the built-in public client name “Prism Launcher”. '
        'To show your own app name (e.g. Dopllon), register an Azure app and enter its client ID here.',
    'Microsoft 登录页会显示内置公开客户端的注册名“Prism Launcher”。'
        '如果想显示自己的应用名（例如 Dopllon），可在 Azure 注册应用后把客户端 ID 填在这里。',
  );
  String get openAzurePortal =>
      _pick('Open Azure app registrations', '打开 Azure 应用注册');
  String get loginModeLabel =>
      _pick('Microsoft sign-in method', 'Microsoft 登录方式');
  String get loginModeBrowser => _pick('Browser (one click)', '浏览器一键登录');
  String get loginModeDeviceCode => _pick('Device code', '设备代码');

  // Dialogs.
  String get cancel => _pick('Cancel', '取消');
  String get close => _pick('Close', '关闭');
  String get save => _pick('Save', '保存');
  String get confirm => _pick('Confirm', '确认');
  String get chooseDirectory => _pick('Choose directory', '选择目录');
  String get directoryPickerTitle => _pick('Choose a folder', '选择目录');
  String get openFolder => _pick('Open folder', '打开文件夹');
  String get pickFolder => _pick('Pick…', '选择…');
  String get restoreDefault => _pick('Restore default', '恢复默认');
  String get inherited => _pick('Inherited from global setting', '跟随全局设置');
  String get instanceCustomDirMismatchHint => _pick(
    'A custom directory overrides the isolation layout for this instance. Existing files are not moved.',
    '自定义目录优先于此实例的隔离布局。已有存档和文件不会被移动。',
  );
  String get instanceSettings => _pick('Instance settings', '实例设置');
  String get instanceSettingsSubtitle =>
      _pick('Overrides apply to this instance only.', '以下选项仅影响这个版本。');
  String get instanceMemory => _pick('Memory override (MB)', '内存覆盖（MB）');
  String get instanceJava => _pick('Java override', '指定 Java');
  String get instanceGameDir => _pick('Game directory override', '覆盖游戏目录');
  String get instanceIsolated => _pick('Version isolation', '版本隔离');
  String get instanceIsolatedBody => _pick(
    'on: saves/mods in this instance folder · off: shared root',
    '开启：存档与 mod 放在独立实例目录；关闭：与游戏根目录共享',
  );
  String get applyInstance => _pick('Save instance settings', '保存实例设置');
  String get instanceOpenLog => _pick('Open latest log', '查看最新日志');
  String get instanceNoLog =>
      _pick('No game log for this instance yet.', '这个实例还没有游戏日志。');

  // Misc.
  String get bytesUnit => _pick('B', 'B');
  String get loading => _pick('Loading…', '正在加载…');
  String get errorTitle => _pick('Something went wrong', '出了点问题');
  String get retry => _pick('Retry', '重试');
  String get unknownError =>
      _pick('Unexpected error. See logs for details.', '发生未知错误，请查看日志。');

  // ---- Round 3: localized account labels and all dialog text. ----

  /// Account-kind labels used by profile cards and account rows.
  String accountKind(AccountKind kind) => switch (kind) {
    AccountKind.offline => _pick('Offline', '离线账户'),
    AccountKind.microsoft => _pick('Microsoft', 'Microsoft 账户'),
    AccountKind.skinSite => _pick('Skin site', '皮肤站账户'),
  };

  String accountVerification(AccountKind kind) => switch (kind) {
    AccountKind.offline => _pick('Unverified', '未验证'),
    AccountKind.microsoft => _pick('Verified by Microsoft', 'Microsoft 已验证'),
    AccountKind.skinSite => _pick('Verified by skin site', '皮肤站已验证'),
  };

  String accountSkin(AccountKind kind) => switch (kind) {
    AccountKind.offline => _pick('Default skin', '默认皮肤'),
    AccountKind.microsoft => _pick('Mojang skin', 'Mojang 皮肤'),
    AccountKind.skinSite => _pick('Skin site character', '皮肤站角色'),
  };

  // ---- Round 3: new home / sidebar copy. ----
  String get environmentTitle => _pick('Environment', '运行环境');
  String get targetTag => _pick('Current', '当前');
  String get openLibrary => _pick('Open library', '打开游戏库');
  String get instanceReleaseLabel => _pick('Release', '正式版');
  String get instanceSnapshotLabel => _pick('Snapshot', '快照');
  String get isolatedTag => _pick('Isolated', '版本隔离');
  String get playerProfileTitle => _pick('Player profile', '玩家档案');
  String get setupProgress => _pick('Getting ready', '安装进度');
  String get switchAccountTip => _pick('Switch account', '切换账户');
  String get appTagline => _pick('Minecraft Launcher', 'Minecraft 启动器');
  String get preparingLauncher => _pick('Preparing launcher…', '正在准备启动器…');
  String get startupErrorTitle =>
      _pick('Dopllon could not start', 'Dopllon 无法启动');
  String startupErrorBody(String version) => _pick(
    'Rebuild the app and make sure the dopllon_core native library sits next to the executable.\nVersion v$version',
    '请重新构建应用，并确认 dopllon_core 原生库与可执行文件位于同一目录。\n版本 v$version',
  );

  // ---- Round 3: offline-account dialog. ----
  String get addOfflineAccountTitle => _pick('Add offline account', '添加离线账户');
  String get addOfflineAccountBody => _pick(
    'Generates an offline UUID locally without contacting Mojang. Great for singleplayer and offline testing.',
    '只在本机生成离线 UUID，不连接 Mojang 验证服务器，适合单人游戏和离线测试。',
  );
  String get playerNameLabel => _pick('Player name', '玩家名');
  String get playerNameHelper =>
      _pick('3–16 letters, digits or underscores', '3–16 位字母、数字或下划线');
  String get addAndSetActive => _pick('Add and set active', '添加并设为当前');

  // ---- Round 3: manual Java dialog. ----
  String get manualJavaTitle =>
      _pick('Specify Java path manually', '手动指定 Java 路径');
  String get manualJavaBody => _pick(
    'Enter java.exe, a bin folder, or a Java home folder. The launcher only inspects and tests it; Java is never modified.',
    '可以填写 java 可执行文件、bin 目录或 Java 主目录。启动器只读取和运行检测，不会修改 Java。',
  );
  String get javaPathLabel => _pick('Java path', 'Java 路径');

  // ---- Round 3: version picker dialog. ----
  String get chooseVersionTitle =>
      _pick('Choose Minecraft version', '选择 Minecraft 版本');
  String get searchVersionsHint => _pick('Search versions', '搜索版本号');
  String get filterAll => _pick('All', '全部');
  String get filterReleases => _pick('Releases', '正式版');
  String get filterSnapshots => _pick('Snapshots', '快照');
  String get versionListLoading => _pick(
    'The version list is still loading. Please try again shortly.',
    '版本列表还没有加载完成，请稍后再试。',
  );
  String get noMatchingVersions => _pick('No matching versions', '没有匹配的版本');

  // ---- Round 3: Microsoft device-code dialog. ----
  String get microsoftLoginTitle =>
      _pick('Sign in with Microsoft', '登录 Microsoft 账户');
  String get microsoftDeviceIntro => _pick(
    'Device code flow: open the page shown in any browser and enter the one-time code. '
        'The built-in public client works by default; fill in your own Azure client ID only to override it.',
    '设备代码登录：在浏览器中打开页面并输入一次性代码。默认使用内置公共客户端，'
        '只有在你想覆盖时才需要填写自己的 Azure 客户端 ID。',
  );
  String get microsoftClientIdOptionalLabel =>
      _pick('Microsoft client ID (optional)', 'Microsoft 客户端 ID（可选）');
  String get microsoftOpenPageIntro => _pick(
    'Open the page below and enter this one-time code:',
    '在浏览器中打开以下页面，并输入一次性代码：',
  );
  String get microsoftOpenBrowserAction => _pick('Open browser', '打开浏览器');
  String get microsoftCopyCodeAction => _pick('Copy code', '复制代码');
  String get microsoftGetCodeAction => _pick('Get code', '获取代码');
  String get microsoftCodeCopied => _pick('Code copied.', '登录代码已复制。');
  String get microsoftBrowserOpenFailed => _pick(
    'Could not open the browser automatically. Open the address above manually.',
    '无法自动打开浏览器，请手动打开上方地址。',
  );
  String get microsoftDeviceStatus => _pick(
    'Open the page in your browser and enter the one-time code below.',
    '请在浏览器中打开验证地址，并输入下面的一次性代码。',
  );
  String get microsoftClientIdRequired =>
      _pick('Microsoft client ID is required.', '请输入 Microsoft 客户端 ID。');

  // ---- Round 3: skin-site dialog. ----
  String get skinSiteLoginTitle => _pick('Sign in to a skin site', '登录皮肤站账户');
  String get skinSiteIntro => _pick(
    'Use a Yggdrasil-compatible skin site account. Your password is used only for this sign-in request and is never saved. '
        'Tokens are kept in the Windows Credential Manager and authlib-injector is applied at launch.',
    '使用支持 Yggdrasil 协议的皮肤站账号。密码只用于本次登录请求，不会保存；'
        '令牌保存在系统安全凭据库中。启动时会按账户保存的 API 地址注入 authlib-injector。',
  );
  String get skinSiteApiRootLabel =>
      _pick('Skin site API root (HTTPS)', '皮肤站 API 根地址');
  String get skinSiteUsernameLabel => _pick('Username or email', '用户名或邮箱');
  String get skinSitePasswordLabel => _pick('Password', '密码');
  String get skinSiteSubmit => _pick('Sign in', '登录皮肤站');

  // ---- Round 3: feedback after install/launch. ----
  String get installedSuccess => _pick(
    'Minecraft installed. You can start playing now.',
    'Minecraft 安装完成，可以启动游戏。',
  );
  String get gameStarted => _pick('Game started.', '游戏已启动。');

  // ---- Round 3: Java settings section (previously English-only). ----
  String get detectAgain => _pick('Detect again', '重新检测');
  String javaDetectProblem(String error) =>
      _pick('Java detection problem: $error', '检测时出现问题：$error');
  String get javaAutoPickTitle =>
      _pick('Automatically pick the best Java', '自动选择最合适的 Java');
  String get javaAutoPickSubtitle => _pick(
    'Matches the version requirement by major release, then picks the nearest newer build.',
    '按游戏版本要求优先匹配主版本，再选择最接近的更高版本。',
  );
  String get javaNoneDetected => _pick(
    'No usable Java detected. Pick a path below or install a compatible Java runtime.',
    '没有检测到可用的 Java。可以在下方手动指定路径，或先安装适配版本的 Java。',
  );
  String get javaPathUpdated => _pick('Java path updated.', 'Java 路径已更新。');
  String get javaManualPick => _pick('Set Java path manually', '手动指定 Java 路径');
  String get javaChoiceHelpTitle => _pick('How Java is chosen', '运行时选择说明');
  String get javaChoiceHelpBody => _pick(
    'Dopllon only uses existing detected Java; a manual path can be java.exe, a bin folder, or a Java home. '
        'Heap and other JVM flags never get written into the game directory.',
    '启动器只使用检测到的已有 Java；手动指定可以是 java 可执行文件、bin 目录或 Java 主目录。'
        '内存等 JVM 参数不会写入游戏目录。',
  );
  String get widthLabel => _pick('Width', '宽度');
  String get heightLabel => _pick('Height', '高度');
  String javaSourceLabel(String source) => switch (source) {
    '手动指定' => _pick('Manual', '手动指定'),
    '启动器运行时' => _pick('Launcher runtime', '启动器运行时'),
    '系统目录' => _pick('System folder', '系统目录'),
    _ => source,
  };

  // ---- Round 3: about section. ----
  String aboutTagline(String version, String url) => _pick(
    'Open-source game launcher · v$version · LGPL-3.0-or-later\nDopllon is not affiliated with Mojang, Microsoft or Oracle.\n$url',
    '开源游戏启动器 · v$version · LGPL-3.0-or-later\nDopllon 与 Mojang、Microsoft、Oracle 没有关联。\n$url',
  );
  String get aboutIconsNote => _pick(
    'UI icons: Material Icons. Minecraft, Java and Microsoft marks belong to their respective owners.',
    '界面图标使用 Material Icons；Minecraft、Java 与 Microsoft 标志归各自权利人所有。',
  );
}
