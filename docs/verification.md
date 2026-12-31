# 验证记录

最近更新：2026-12-27（Asia/Shanghai）。记录当前工作树（基于 `v0.1.0` 的 M1 里程碑第二轮改动）。

## 环境

- Windows x64；Flutter **3.50.4** / Dart **3.14.4** stable。
- Visual Studio 2022 Build Tools（MSVC v143、Windows SDK、CMake、Ninja）。
- Temurin JRE **25.0.5.1+2**（用于 Minecraft 26.4.1 的 Java 25 要求）。
- 冒烟数据目录：`E:\devtools\dopllon-smoke`（隔离；不是用户的正式数据目录）。
- 本轮所有构建与测试均串行执行（`--concurrency=1` / 单次集成测试 / 单次 Release 构建），
  构建时 `CMAKE_BUILD_PARALLEL_LEVEL=2` 并使用低于正常优先级；没有并行跑多个重型构建。

## 本轮结果汇总（2026-12-27）

| 检查项 | 命令 / 方式 | 结果 |
| --- | --- | --- |
| 静态分析 | `flutter analyze` | **No issues found**（lib、test、integration_test、tool 全量） |
| C++ 核心测试 | `native\build\bin\dopllon_core_tests.exe` | **462 checks / 0 failures**（新增跨卷发布判定） |
| Dart / Flutter 单元测试 | `flutter test test --no-pub --concurrency=1` | **61 passed** |
| 下载器 / 原生核心集成测试 | `flutter test test\download_manager_test.dart --no-pub --concurrency=1` | **5 passed**（加载真实 `dopllon_core.dll`；新增跨卷目标用例） |
| 回环 OAuth 单元测试 | `flutter test test\loopback_auth_test.dart --no-pub --concurrency=1` | **6 passed**（4 回环 + 2 授权码交换） |
| Windows UI 集成测试 | `flutter test integration_test\app_smoke_test.dart -d windows --reporter expanded` | **1 passed**；11 张截图；含真实启动游戏、每实例设置与中英切换 |
| Windows Release 构建 | `flutter build windows --release --no-pub` | **成功**（126.3 s；`app.so` 与 `dopllon_core.dll` 均为本轮新产物） |
| 真实原版安装 | 上一轮 `tool/smoke_minecraft.dart --install-only` | 26.4.1，**5483 个受管文件、617,921,348 bytes**（沿用旧安装数据，本轮未重下） |
| 真实启动 | 集成测试从首页按钮触发 | 进入运行状态并出现 `home-refresh-running`，导出 `home_running.png` |

61 项 Dart 测试的构成：`models_test.dart` 9 项、`settings_source_test.dart` 4 项、
`l10n_settings_test.dart` 11 项、`loopback_auth_test.dart` 6 项、`auth_test.dart` 25 项、
`windows_vault_test.dart` 1 项、`download_manager_test.dart` 5 项。

## 1. 跨卷安装修复（本轮核心 bug）

用户实际环境：Dopllon 数据目录在 `C:\Users\...\AppData\Roaming\Dopllon`，而
`settings.json` 的 `gameDirectory` 指向另一块盘 `E:\Minecraft`；安装时报
`无法写入新文件：MoveFileExW failed: Win32 error 17 (系统无法将文件移到不同的磁盘驱动器。)`。

根因：暂存文件落在数据目录/缓存所在的 C: 盘，写完后用 `MoveFileExW` 发布到 E: 盘目标，
Windows 的重命名不能跨卷，返回 `ERROR_NOT_SAME_DEVICE`（17）。

修复：

- `lib/src/services/download_manager.dart`：每个文件在**目标文件同目录**创建暂存
  `.dopllon-stage-<sha>-<ts>-<n>.part`，校验通过后同卷原子发布；`finally` 清理暂存；
  `destination_exists` 映射为 `DownloadConflictException`，其它发布失败映射为可读的
  `publish_failed` / `staging_failed` 提示；预检已存在文件的字节数并入进度。
- `lib/src/services/minecraft_installer.dart`：版本 JSON 与旧式 natives 的临时解压也
  改到目标目录内的 `.dopllon-version-*` / `.dopllon-native-*`，`finally` 清理。
- `native/src/process.cpp`：`publish_new_file_impl` 保留 `MoveFileExW(..., MOVEFILE_WRITE_THROUGH)`；
  若返回 `ERROR_NOT_SAME_DEVICE`，回退为 `CopyFileW(src, dst, TRUE)`（`bFailIfExists=TRUE`，
  **绝不覆盖**）成功后 `DeleteFileW(src)`；其它错误照旧映射。POSIX 分支的 `EXDEV` 回退保留。
- 并发/重试设置：`DownloadManager` 的 `maxConcurrency` 可变、默认 12（`requested` clamp
  1..32），`retryAttempts`/`retryDelay` 在设置变化时即时应用到共享实例。

验证：

- `native/tests/core_tests.cpp` 新增 Windows 跨卷测试：自动选取与测试目录**卷序列号不同**
  的卷（优先 `TEMP`，否则扫描固定盘）；检查新文件跨卷发布成功、源被消费、字节不变、
  目标已存在时返回 `destination_exists` 且不修改目标内容。本轮重建 DLL 后运行通过。
- `test/download_manager_test.dart` 新增第 5 个用例 `publishes into a game root on a
  different volume from the cache`：选择非临时盘的目标根（可用 `DOPLLON_CROSS_VOLUME_ROOT`
  覆盖），从本地 HTTP 下载并发布到跨卷目标，验证字节、无 `.dopllon-` 残留、冲突仍拒绝。
  若机器没有第二个可写卷则跳过该用例。
- 说明：没有重新下载 618 MB 完整游戏；跨卷发布由上述 C++ 与 Dart 两层测试覆盖，另在
  开发过程中用真实 DLL 从 E: 到 C: 临时目录做过一次最小跨卷发布验证（已清理临时文件）。

## 2. 界面与交互（Material 3）

- 新增 **概览仪表盘**（`lib/src/ui/pages/overview_page.dart`，导航第 0 项）：四张统计卡
  （账户 / 已安装版本 / Java / 下载源与内存、并发）+ 快捷操作（进入启动页、目录与下载源、
  性能、语言）+ 文件保护与进程独立提示。
- 页面重排为：概览、开始游戏、游戏库、模组、账户、设置；导航与页面标题改由 `AppStrings`
  本地化，页面标题统一用 Material 3 `PageHeader`、`Card`、`FilledButton` 等标准组件。
- 设置页新增 **Performance（性能）** 分区：内存 512–65536 MB（滑块 + 数值输入，64 GB 上限）、
  GC 分段按钮（G1 / ZGC / Serial）、大页内存、启动前确认、退出提醒、游戏窗口宽高
  （`--width` / `--height`）、全屏（`--fullscreen`）、下载并发 1–32、每文件重试 0–8、
  Microsoft 登录方式（浏览器一键 / 设备代码），以及 `glClearLauncher` 高级项。
  下载并发/重试在下一次设置变更时即时写入 `DownloadManager`。
- 新增 **每实例设置对话框**（`lib/src/ui/instance_dialog.dart`）：从开始页与游戏库的实例
  行齿轮按钮打开；可覆盖内存、Java 运行时、工作目录、隔离方式，并可**打开游戏文件夹**
  （Windows 用 explorer.exe）。修改只作用于该实例，不移动已有存档；运行中的实例禁止
  修改隔离。内存/Java/自定义目录与隔离方式在 `installed.json` 的 `launchOptions` 中
  一次性原子写入。
- 修复启动参数位置：把 `--windowed` / `--width` / `--height` / `--fullscreen` 作为**游戏
  参数**追加在 `launch.arguments` 之后（`MinecraftLauncherService.launch(... extraGameArguments)`），
  不再混入 JVM 参数；JVM 参数只保留 GC 与大页内存。
- 新隔离布局改为 `<gameRoot>/versions/<versionId>/.minecraft/`（与 HMCL/PCL 手动安装
  布局一致），默认设置与下载源分区文案已同步更新；旧记录继续使用其存储的 `gameDir`。

集成测试 `integration_test/app_smoke_test.dart` 在真实 Windows 应用内覆盖：

1. 概览页（英文）→ `overview.png`；
2. 账户页（如无离线账户则通过对话框添加）→ `accounts.png`；
3. 首页等待 Java 25（显式 `javaPath` 与 `JAVA_HOME` 均可）→ `home_installed.png`；
4. 游戏库 → `library.png`；点实例行设置按钮打开每实例设置对话框 → `instance_settings.png`，\n   再取消关闭；模组路线图页 → `mods.png`；
5. 设置 Java 分区 → `settings.png`；下载源/隔离分区 → `settings_downloads.png`；
   性能分区（GC 分段按钮等）→ `settings_performance.png`；通用分区可见；
6. 外观分区把语言下拉切到「简体中文」，断言出现「设置」「概览」→ `overview_zh.png`；
7. 回首页点击 `home-launch-button`；通过真实 C++ 核心启动游戏，等待
   `home-refresh-running` → `home_running.png`。

本轮输出（`E:\devtools\flutter_integration.log`）：

```
Building Windows application... 33.1s
√ Built build\windows\x64\runner\Debug\dopllon.exe
SCREENSHOT overview.png -> E:\Dopllon-Launcher\docs\screenshots\overview.png
SCREENSHOT accounts.png -> E:\Dopllon-Launcher\docs\screenshots\accounts.png
SCREENSHOT home_installed.png -> E:\Dopllon-Launcher\docs\screenshots\home_installed.png
SCREENSHOT library.png -> E:\Dopllon-Launcher\docs\screenshots\library.png
SCREENSHOT instance_settings.png -> E:\Dopllon-Launcher\docs\screenshots\instance_settings.png
SCREENSHOT mods.png -> E:\Dopllon-Launcher\docs\screenshots\mods.png
SCREENSHOT settings.png -> E:\Dopllon-Launcher\docs\screenshots\settings.png
SCREENSHOT settings_downloads.png -> E:\Dopllon-Launcher\docs\screenshots\settings_downloads.png
SCREENSHOT settings_performance.png -> E:\Dopllon-Launcher\docs\screenshots\settings_performance.png
SCREENSHOT overview_zh.png -> E:\Dopllon-Launcher\docs\screenshots\overview_zh.png
SCREENSHOT home_running.png -> E:\Dopllon-Launcher\docs\screenshots\home_running.png
00:21 +1: (tearDownAll)
00:21 +1: All tests passed!
```

截图通过测试内的 `RepaintBoundary.toImage` 捕获，不使用系统级鼠标/键盘输入。

集成测试使用临时/隔离的 `E:\devtools\dopllon-smoke` 数据目录，并临时为其设置
`language=en`、`javaPath=E:\devtools\jre25\jdk-25.0.5.1+2-jre\bin\java.exe`，测试内再切换
到简体中文；正式用户数据目录 `%APPDATA%\Dopllon` 未改动。

**未覆盖 / 不应宣称**：真实 Microsoft / 皮肤站账号登录；真实皮肤拉取；系统目录选择器
对话框的实际点击；BMCLAPI 整套安装；全新隔离布局的完整下载与启动；深色主题的自动化
截图；Linux / macOS 构建与运行；屏幕阅读器流程。

## 3. Microsoft 登录：浏览器一键 OAuth + 设备代码回退

- 新增 `lib/src/services/auth/microsoft_loopback_auth.dart`：
  - 在 `127.0.0.1:0` 绑定随机本地端口，回调路径 `/auth/callback`；
  - 生成 PKCE `code_verifier`（64 字符）与 S256 `code_challenge`、随机 `state`；
  - 授权 URL：`login.microsoftonline.com/consumers/oauth2/v2.0/authorize`，
    `response_type=code`、`scope=XboxLive.signin offline_access`、`response_mode=query`、
    `prompt=select_account`、本地 `redirect_uri`；
  - 用系统默认浏览器打开（Windows `rundll32 url.dll,FileProtocolHandler`）；
  - 校验 `state`、处理 `error` 回调、10 分钟超时；返回
    `LoopbackAuthResult(code, redirectUri, codeVerifier)`。
- `MicrosoftAuthService.loginWithAuthorizationCode(...)`：用授权码 + PKCE 换取 token，
  再复用现有 `_finishLogin` 完成 Xbox Live → XSTS → Minecraft → profile 流程；错误码
  （`invalid_grant`→`auth_expired` 等）映射为可读提示；令牌只写入系统 Credential Manager。
- 内置公开的 Minecraft 公共客户端 ID（`kBuiltinMinecraftClientId`，
  `c36a9fb6-4f2a-41ff-90bd-ae7cc92031eb`，与 HMCL / PCL2 等使用的公开应用同类，不是密钥）；
  设置或 `--dart-define=DOPLLON_MS_CLIENT_ID` 可覆盖。**不再要求用户填写 Azure 应用 ID**。
- 登录对话框默认直接走浏览器一键流程；失败（超时/拒绝/参数错误）时提示并打开设备代码
  回退对话框；设置 → 性能 → 登录方式也可固定选设备代码。设备代码对话框的 Client ID
  输入框保留为可选高级项，且默认预填客户端 ID；`requestMicrosoftDeviceCode` /
  `completeMicrosoftLogin` 原有路径保留。
- 测试：`test/loopback_auth_test.dart` 共 6 项通过（授权 URL 参数、PKCE S256 校验、
  state 不匹配不完成后续正确回调、拒绝/超时、交换成功且只存 vault、`invalid_grant` 映射）。
  原有 `test/auth_test.dart` 25 项（设备代码、Xbox/XSTS/Minecraft 交换、刷新、取消等）
  和 `test/windows_vault_test.dart` 1 项仍通过。
- **真实 Microsoft 账号登录尚未端到端验证**。

## 4. 每实例设置、性能与本地化测试

`test/l10n_settings_test.dart`（新增，11 项）覆盖：

- `AppLanguage.fromName` 与 `AppStrings` 的中/英/system 解析；显式 en/zh 不受平台 locale
  影响；`system` 在非中文环境默认英文、在中文平台显示中文；
- 插值字符串（安装提示、问候语、PID）；
- 新性能字段 JSON 往返（memory 6144、并发 8、重试 2、ZGC、大页、1920×1080、全屏、
  `glClearLauncher`、登录模式、退出/确认/时间显示等）；
- 不可信数值钳制（memory 最大 65536、并发 32、重试 8、窗口 16384、未知 GC 回退 G1、
  未知登录方式回退浏览器、未知语言回退 system）；
- `copyWith` 可清空可空字段；GC flag 字符串；内置 client ID 非空；
- `InstanceLaunchOptions` 的 JSON 往返与默认省略；新隔离布局 `versions/<id>/.minecraft`；
  共享根模式下 `gameDirFor(id) == gameRoot`；旧 `instances/<id>` 记录路径保持不变。

其它：`models_test.dart` 的内存上限断言从旧 8192 更新为 65536（内存上限扩大到 65536）。

## 5. C++ 核心

重建 `dopllon_core.dll`（`cmake --build native/build --parallel 2`，ninja 报告无剩余工作，
DLL 时间戳为 12:41:41）；`dopllon_core_tests.exe` 动态链接同一 DLL，运行结果
**462 checks, 0 failure(s)**（新增跨卷发布相关断言）。覆盖：离线 UUID 参考向量、真实
Mojang 26.4.1 fixture 安装计划、平台规则与库过滤、启动参数（现代/旧式 arguments）、
拒绝继承版本与不安全路径、不覆盖发布（含跨卷回退）、独立进程启动 / 日志重定向 / 探活。

**历史提示**：2026-12-26 曾因批量插入 SPDX 注释而破坏 JSON 夹具，已修复。本项目只给
代码文件加 SPDX 头，不给 `.json` 夹具加。

## 6. Release 构建

```
flutter build windows --release --no-pub
Building Windows application... 126.3s
√ Built build\windows\x64\runner\Release\dopllon.exe
```

本轮新产物：

- `build/windows/x64/runner/Release/data/app.so`（14:16:09，8.3 MB）
- `build/windows/x64/runner/Release/dopllon_core.dll`（14:14:31，291,840 bytes）
- `dopllon.exe` 运行器自上一轮未改动（12:06:12）仍由 Flutter 工具校验后复用；插件 DLL 同。

本轮未在正常桌面会话里人工双击 Release 可执行文件做目视复核；Release 编译成功来自
上述命令，交互行为来自 Debug 集成测试与同一份 Dart/C++ 源码。

## 7. 仍需注意

- 平台验证仅限 Windows x64；Linux / macOS 代码与工程骨架未在这两个平台构建，且这两个
  平台的安全凭据库尚未实现（会明确返回 `vault_unsupported`，不会退回明文）。
- 真实 Microsoft 一键登录/设备代码登录、进入服务器与重启后刷新尚未端到端验证；
  皮肤站真实登录同样未验证。
- 跨卷安装已由自动化测试覆盖，但没有在本轮重新做 618 MB 完整下载；真实 BMCLAPI 全套
  安装、全新 `versions/<id>/.minecraft` 隔离实例的完整下载/启动仍待实测。
- `glClearLauncher` 仅保存高级设置值，当前不映射到实际 OpenGL clear 行为，文档与界面
  已如实标明。
- `flutter test` 与构建请串行、一次只跑一个重型任务；本轮全部 `--concurrency=1`、
  `CMAKE_BUILD_PARALLEL_LEVEL=2`、低于正常优先级，未并行重型任务。
