# 验证记录

最近更新：2026-12-31（Asia/Shanghai）。记录 `v0.1.0` 基线上的 M1 第三轮改动：修复用户
实测发现的 Microsoft 登录 `invalid_request`、BMCLAPI 下 log4j 配置 404、中英混合与
界面审美反馈。第二轮（跨卷安装修复、性能设置、每实例设置、中英双语初版）的记录保留在
提交历史与本文件的延续说明中。

## 环境

- Windows x64；Flutter **3.50.4** / Dart **3.14.4** stable。
- Visual Studio 2022 Build Tools（MSVC v143、Windows SDK、CMake、Ninja）。
- Temurin JRE **25.0.5.1+2**（用于 Minecraft 26.4.1 的 Java 25 要求）。
- 冒烟数据目录：`E:\devtools\dopllon-smoke`（隔离；不是用户的正式数据目录）。
- 所有构建与测试串行执行（`--concurrency=1` / 单次集成测试 / 单次 Release 构建），
  `CMAKE_BUILD_PARALLEL_LEVEL=2` 且低于正常优先级；没有并行跑多个重型构建。

## 本轮结果汇总（2026-12-31）

| 检查项 | 命令 / 方式 | 结果 |
| --- | --- | --- |
| 静态分析 | `flutter analyze` | **No issues found** |
| C++ 核心测试 | `native\build\bin\dopllon_core_tests.exe` | **462 checks / 0 failures**（本轮未改 C++，沿用并重新确认） |
| Dart / Flutter 单元测试 | `flutter test test --no-pub --concurrency=1` | **62 passed** |
| 下载器 / 原生核心集成测试 | 完整单元测试中的 `download_manager_test.dart` | **5 passed**（加载真实 `dopllon_core.dll`） |
| 回环 OAuth 单元测试 | `loopback_auth_test.dart` | **6 passed**（4 回环 + 2 授权码交换） |
| Windows UI 集成测试 | `flutter test integration_test\app_smoke_test.dart -d windows --reporter expanded` | **1 passed**；10 张截图；含真实启动游戏、每实例设置、中英文检查 |
| Windows Release 构建 | `flutter build windows --release --no-pub` | **成功**（142.1 s；`app.so` 为 19:20 新产物） |

62 项 Dart 测试的构成：`models_test.dart` 9 项、`settings_source_test.dart` 5 项、
`l10n_settings_test.dart` 11 项、`loopback_auth_test.dart` 6 项、`auth_test.dart` 25 项、
`windows_vault_test.dart` 1 项、`download_manager_test.dart` 5 项。

## 1. Microsoft 一键登录 `invalid_request` 修复

用户的浏览器截图显示：

> `invalid_request: The provided value for the input parameter 'redirect_uri' is not valid.
> The expected value is a URI which matches a redirect URI registered for this client application.`

URL 中的 `client_id=c36a9fb6-4f2a-41ff-90bd-ae7cc92031eb`，与此前内置的公开客户端 ID
一致。使用该 ID 与我们的 scope 对真实 Microsoft 授权端点做了探测：

| redirect_uri | 结果 |
| --- | --- |
| `http://localhost:54321/` | 200，Microsoft 登录页 |
| `http://localhost:54321` | 200，Microsoft 登录页 |
| `http://127.0.0.1:54321/` | 200，Microsoft 登录页 |
| `http://localhost:54321/auth/callback` | 200 但为 `invalid_request` 错误页 |

即：这个公开客户端只注册了**根路径**回环回调。修复：

- `MicrosoftLoopbackAuth.redirectPath` 默认值从 `/auth/callback` 改为 `/`，实际
  `redirect_uri` 为 `http://127.0.0.1:<port>/`；授权码交换沿用同一 URI。
- 同步更新 `test/loopback_auth_test.dart`：新增断言 `result.redirectUri` 的 path 为 `/`，
  防止回归到 `/auth/callback`。
- 真实令牌交换、Xbox Live → XSTS → Minecraft、vault 存储与刷新路径不变；**仍需真实账号
  完成“登录 → 启动 → 进服”的端到端验证**（本轮只验证了 authorize 端点接受回调 URI）。

## 2. BMCLAPI 安装日志配置 404 修复

用户实际设置 `downloadSource=bmclapi`，安装 Minecraft 26.4.1 时失败：

> `下载 assets/log_configs/client-1.21.2.xml 失败 (HTTP 404)`

验证：

- 版本元数据中的文件 URL 为
  `https://piston-data.mojang.com/v1/objects/39384bd14c0606d812afec88d8aff595b2587dd9/client-1.21.2.xml`；
  官方源 HEAD 返回 **200**；
- 经过旧 `DownloadSourceUrls.rewrite` 改写到
  `https://bmclapi2.bangbang93.com/v1/objects/39384bd.../client-1.21.2.xml` 后 HEAD
  返回 **404**（BMCLAPI 不镜像这个 log4j 配置对象；`/assets/log_configs/...` 同样 404）。

修复：`download_source.dart` 新增 `rewriteFor(value, kind:)`，当 `kind == 'loggingConfig'`
时保留 Mojang 官方 HTTPS 地址（仍按版本元数据中的 SHA-1 / 大小校验），其余文件继续走所
选下载源；`minecraft_installer.dart` 的 artifact task 改用 `rewriteFor`。新增
`settings_source_test.dart` 用例 `mirror keeps the log4j config on Mojang official host`
（测试总数 61 → 62）。这条 404 会让整个安装流程中止，修复后用户重新点击“重试安装”即可
从已有已校验文件续装（未重新下载整套游戏做验证）。

## 3. 界面再次重做（用户反馈“不太好看”）

- **删除与开始页重复的“概览”页**，导航只保留：开始游戏、游戏库、模组、账户、设置；
  同时顺带修正了旧索引导致的 `onNavigate` 跳错页面的问题（账户管理/运行环境按钮）。
- **新壳层**（`shell.dart`）：自绘 Material 3 品牌侧栏（Dopllon 徽标 + 名称 + 副标题、
  全宽“安装新版本”按钮、带图标与选中胶囊的导航项、底部当前账户卡、主题/帮助按钮），
  右侧是 44 px 的透明拖动条与窗口按钮；窄窗口（<1080 px）侧栏自动收缩为 82 px 图标栏。
- **新主题**（`theme.dart`）：`ColorScheme.fromSeed` 改用 M3 的
  `DynamicSchemeVariant.vibrant`（更鲜明的海蓝主色与蓝紫 tertiary）；标题层级放大加粗至
  `displaySmall`；卡片统一 24 px 圆角、输入框 14 px、对话框 28 px；`PageBackdrop`
  在主内容顶部做很轻的主题色晕染；卡片不再全部依赖灰底 `Card.outlined`。
- **新开始页**（`home_page.dart`）：大面积的**蓝紫渐变启动主卡**（白色 Minecraft 文字
  徽标、大号版本名、状态胶囊、半透明元信息胶囊、白色主按钮与下拉按钮、主卡内联的
  进度/错误/Java 缺失提示）；下面按宽窗口并排（窄窗口单列）的**玩家卡片**（渐变皮肤
  底板 + 圆角卡片 + 精简的小标签）与**运行环境卡片**（Java / 内存 / 游戏目录三行，
  可点进对应设置分区）；再下面是带数量胶囊的已安装版本列表。空状态改为带 Minecraft
  图标的提示卡。
- **新实例行**（`minecraft_visuals.dart`）：圆角 tonal 卡片、图标底板、字号层级、
  `当前` 胶囊、较小且弱化的元信息、重做后的播放按钮与实例设置按钮。
- 以上截图全部由 `integration_test/app_smoke_test.dart` 在真实 Windows 应用内重新导出：
  `home_installed.png` / `home_zh.png` / `accounts.png` / `library.png` /
  `instance_settings.png` / `mods.png` / `settings.png` / `settings_downloads.png` /
  `settings_performance.png` / `home_running.png`。旧 `overview.png`、`overview_zh.png`
  随页面删除。

## 4. 清理中英混合

用户截图里的中文界面出现了 `Manage`、`Offline`、`Default skin`、`Unverified`。逐项修复：

- `player_skin.dart` 的账户类型 / 皮肤 / 验证标签改为 `AppStrings.accountKind /
  accountSkin / accountVerification`；`PlayerProfileInfo` 的 `Manage` 也走 `strings.manage`。
- `InstanceRow` 新增 `strings`，`Release / Snapshot / Isolated / Running / Play` 与
  tooltip、相对时间（`formatRelative(chinese: strings.isZh)`）全部本地化。
- 所有对话框（离线账户、手动 Java、版本选择、Microsoft 设备码、皮肤站、确认框）的
  标题、说明、字段标签、按钮、操作提示、SnackBar 均接入 `AppStrings`；版本日期按语言
  格式化。
- Java 设置分区此前遗留的英文 `Detect again` / `Detect the best Java` / `Set Java path
  manually` / `How Java is chosen` 等全部改为中英双语；Java 来源（手动指定 / 系统目录 /
  启动器运行时）通过 `javaSourceLabel` 映射，不再出现中文来源英文界面或反之。
- 关于分区、启动时的 Splash 与启动错误页、时间格式、`_WindowActionsBar` 的 tooltip 都已
  本地化。
- 新增集成断言：切到简体中文后主页面显示「管理」「离线账户」，并断言
  `Manage` / `Offline` / `Default skin` / `Unverified` 全部找不到；随后进入账户页，
  断言出现「添加账户」「添加离线账户」且没有 `Add account`。截图 `home_zh.png` 可见
  中文首页（侧栏、主卡、玩家卡、环境卡、实例行均无英文碎片）。
- 说明：仍保留 Minecraft / Java / Microsoft / Yggdrasil / Flutter 等品牌名与
  `Java 25`、`G1 / ZGC / Serial` 等技术标识；服务层异常文本仍以中文为主（英文界面下的
  部分底层错误提示可能仍为中文，属于尚未全面本地化的边界）。

## 5. 集成测试与截图清单

环境变量（隔离测试数据）：

```powershell
$env:DOPLLON_DATA_DIR='E:\devtools\dopllon-smoke'
$env:JAVA_HOME='E:\devtools\jre25\jdk-25.0.5.1+2-jre'
$env:DOPLLON_SCREENSHOT_DIR='E:\Dopllon-Launcher\docs\screenshots'
$env:DOPLLON_SMOKE_VERSION='26.4.1'
```

流程：启动应用 → 账户页（已有账户时跳过添加）→ 开始游戏（等待 Java 25 与 Manual 来源，
截图 `home_installed.png`）→ 游戏库（截图并打开每实例设置对话框，截图后取消）→ 模组
→ 设置（Java / 下载 / 性能 / 通用）→ 外观切换「简体中文」→ 开始游戏（断言
「管理」「离线账户」等并确认无英文碎片，截图 `home_zh.png`）→ 账户页（断言中文文案，
无 `Add account`）→ 返回开始页并点击 `home-launch-button` → 等待
`home-refresh-running`（真实启动游戏）→ `home_running.png`。

本轮日志：

```
Building Windows application... 43.8s
√ Built build\windows\x64\runner\Debug\dopllon.exe
SCREENSHOT accounts.png -> E:\Dopllon-Launcher\docs\screenshots\accounts.png
SCREENSHOT home_installed.png -> E:\Dopllon-Launcher\docs\screenshots\home_installed.png
SCREENSHOT library.png -> E:\Dopllon-Launcher\docs\screenshots\library.png
SCREENSHOT instance_settings.png -> E:\Dopllon-Launcher\docs\screenshots\instance_settings.png
SCREENSHOT mods.png -> E:\Dopllon-Launcher\docs\screenshots\mods.png
SCREENSHOT settings.png -> E:\Dopllon-Launcher\docs\screenshots\settings.png
SCREENSHOT settings_downloads.png -> E:\Dopllon-Launcher\docs\screenshots\settings_downloads.png
SCREENSHOT settings_performance.png -> E:\Dopllon-Launcher\docs\screenshots\settings_performance.png
SCREENSHOT home_zh.png -> E:\Dopllon-Launcher\docs\screenshots\home_zh.png
SCREENSHOT home_running.png -> E:\Dopllon-Launcher\docs\screenshots\home_running.png
00:22 +1: All tests passed!
```

截图通过测试内的 `RepaintBoundary.toImage` 捕获，不使用系统级鼠标/键盘输入。集成测试
使用隔离的 `E:\devtools\dopllon-smoke` 并把 `language` 临时设为 `en`、`javaPath` 指向
Temurin 25；测试结束后非正式数据之外的正式 `%APPDATA%\Dopllon` 未改动。

### Release 构建

```
flutter build windows --release --no-pub
Building Windows application... 142.1s
√ Built build\windows\x64\runner\Release\dopllon.exe
```

本轮 `build/windows/x64/runner/Release/data/app.so`（19:20:19）为新构建；`dopllon_core.dll`
本轮未改 C++，保持 12-27 产物。未做 Release 包在桌面会话中的人工双击目视复核。

## 6. 仍未验证 / 边界

- 真实 Microsoft 账号的完整登录（authorize → 回调 → 令牌 → 启动 → 进服）未完成；
  本轮只验证了真实授权端点接受新的根路径回调地址。设备代码路径仍未用真实账号验证。
- 修复 404 后未重新跑一整次 BMCLAPI 的 618 MB 完整下载；已验证具体 URL 状态与单元
  测试，`test/settings_source_test.dart` 新增 404 回归用例。
- 每实例设置、隔离布局、跨卷修复、性能设置与语言切换的既有测试仍通过；全新
  `versions/<id>/.minecraft` 隔离实例的完整下载/启动、BMCLAPI 整套安装、皮肤站真实
  账号登录进入服务器仍待端到端实测。
- 英文界面下服务层部分异常/进度字符串仍是中文（尚未全面抽取）；`glClearLauncher`
  仍是仅保存的高级预留值；深色主题未做逐页截图回归。
- 平台验证仅 Windows x64；Linux/macOS 未在该平台构建。
- 请继续遵守低并发原则：`--concurrency=1`、`CMAKE_BUILD_PARALLEL_LEVEL=2`，同一时间
  只跑一个重型任务。
