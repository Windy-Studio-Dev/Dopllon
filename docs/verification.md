# 验证记录

最近更新：2026-12-27（Asia/Shanghai）。记录当前工作树（基于 `v0.1.0` 的 M1 里程碑改动）。

## 环境

- Windows x64；Flutter **3.50.4** / Dart **3.14.4** stable。
- Visual Studio 2022 Build Tools（MSVC v143、Windows SDK、CMake、Ninja）。
- Temurin JRE **25.0.5.1+2**（用于 Minecraft 26.4.1 的 Java 25 要求）。
- 冒烟数据目录：`E:\devtools\dopllon-smoke`（隔离；不是用户的正式数据目录）。
- 本轮所有构建与测试均串行执行（`--concurrency=1` / 单次集成测试），构建时
  `CMAKE_BUILD_PARALLEL_LEVEL=2` 并使用低于正常优先级；没有并行跑多个重型构建。

## 本轮结果汇总（2026-12-27）

| 检查项 | 命令 / 方式 | 结果 |
| --- | --- | --- |
| 静态分析 | `flutter analyze --no-pub` | **No issues found** |
| C++ 核心测试 | `native/build/bin/dopllon_core_tests.exe`（本轮未改 C++） | 沿用基线 **457 checks / 0 failures**；本轮未重新运行 |
| Dart 模型 / 设置测试 | `flutter test test/models_test.dart --no-pub --concurrency=1` | **9 passed** |
| 下载源 / 目录 / 隔离模型测试 | `flutter test test/settings_source_test.dart --no-pub --concurrency=1` | **4 passed** |
| 账户服务测试（Mock HTTP） | `flutter test test/auth_test.dart --no-pub --concurrency=1` | **25 passed** |
| Windows 凭据库测试 | `flutter test test/windows_vault_test.dart --no-pub --concurrency=1` | **1 passed**（真实 `CredWriteW` / `CredReadW` / `CredDeleteW` 往返） |
| 下载器 / 原生核心集成测试 | `flutter test test/download_manager_test.dart --no-pub --concurrency=1` | **4 passed**（加载真实 `dopllon_core.dll`） |
| Windows UI 集成测试 | `flutter test integration_test/app_smoke_test.dart -d windows --reporter expanded` | **1 passed**；7 张截图；Debug 增量构建 37.5s |
| Windows Release 构建 | `flutter build windows --release --no-pub` | 见下文构建记录 |
| 真实原版安装 | 上一里程碑 `tool/smoke_minecraft.dart --install-only` | 26.4.1，**5483 个受管文件、617,921,348 bytes**（沿用旧安装数据，本轮未重下） |
| 真实启动 | 集成测试从首页按钮触发（v0.1 共享旧布局邀请） | 进入“游戏运行中”，PID 6504；本轮新增约束见下文 |

## C++ 核心

本轮没有修改 `native/` 下的任何 C++ 源码或测试，既有构建的测试二进制仍与源码一致。
上一轮结果：`457 checks, 0 failure(s)`，覆盖离线 UUID 参考向量、真实 Mojang 26.4.1
fixture 安装计划、平台规则与库过滤、启动参数（现代 / 旧式 arguments）、拒绝继承版本与
不安全路径、不覆盖发布、独立进程启动 / 日志重定向 / 探活。

**历史提示**：2026-12-26 曾因批量插入 SPDX 注释而破坏 JSON 夹具（`//` 不是合法 JSON），
已移除非 JSON 行并保留 48 KB 原数据。本项目只给代码文件加 SPDX 头，不给 JSON 夹具加。

## Dart / Flutter 测试

### 模型与设置（9 项）

版本清单解析与按 ID 查找、manifest 缓存往返、拒绝坏 manifest、内存设置 clamp、
设置 / 账户 copyWith、离线账户 JSON 往返与活动账户选择、原生安装计划模型、启动参数
模型、Java 版本字符串解析（含 legacy 1.x、25、EA 版）。本轮 `theme` 默认值改为 `system`
（已同步测试）；旧 `settings.json` 中已经显式保存的 `dark` 不受影响。

### 下载源与目录 / 隔离（`settings_source_test.dart`，4 项）

- 新设置字段往返不丢默认值；未知下载源回退 `official`，未知主题回退 `system`；
- URL 路由：官方源保持原 URL；BMCLAPI 只改写已知 Mojang HTTPS 主机
  （libraries / resources / piston-meta / piston-data / launchermeta / launcher），
  未知主机与非 HTTPS 原样返回；
- 旧 v0.1 实例记录（无 `gameRoot` / `gameDir` / `isolated`）解析到旧共享 `<data>/minecraft`；
- 新隔离实例记录 `gameRoot` / `gameDir` / `isolated` 的 JSON 往返。

### 账户与安全存储（`auth_test.dart` 25 项 + `windows_vault_test.dart` 1 项）

- `MicrosoftAuthService`：设备代码请求校验 client ID 并发送表单；完整设备代码 →
  Xbox Live → XSTS → Minecraft Services 交换；XSTS XErr 映射为可理解的错误码；
  profile 404 映射为“未拥有 Minecraft”且不保存半成品；轮询错误 / 取消；过期访问令牌
  自动用 refresh token 刷新并轮换 vault；`invalid_grant` 清除旧状态且不泄露 refresh token；
  网络错误映射为 `network_error`。令牌只写入 `TokenVault`，不会进入账户 JSON。
- `YggdrasilAuthService`：API Root 规范化（仅允许 HTTPS、去尾斜杠、拒绝歧义或畸形地址）；
  登录、选择 profile（无选择时取首个可用 profile）、密码错误不保存状态、令牌只存
  vault；启动前确保 authlib-injector 并注入对应 `-javaagent:<jar>=<apiRoot>`；退出清理。
- `AuthlibInjectorProvisioner`：从官方元数据获取最新版本与 SHA-256 并下载到启动器
  缓存；缓存命中后离线复用；摘要不匹配 / 非 HTTPS / 超大小限制均拒绝。
- `SecureTokenVault`：在 Windows 上通过 `win32` FFI 实际调用 Credential Manager：
  不存在的目标返回 `null`，写入后可读回，覆盖写入更新，删除后返回 `null`，重复删除
  幂等。测试使用一次性的 `dopllon.test.vault.*` 键并在结束时清理。

### 下载管理器（4 项，真实原生核心）

使用本地 HTTP 服务与真实的 `dopllon_core.dll`：下载 → SHA-1 校验 → 原子发布 → 再次
安装相同文件时跳过；已有内容不同的目标文件时拒绝覆盖；摘要错误时不会把文件发布到
目标；路径穿越在访问网络前被拒绝。将 `DOPLLON_CORE_LIBRARY` 指向
`native/build/bin/dopllon_core.dll`（或 Release 目录中的 DLL）；未设置时该组跳过。

## Windows UI 集成测试

环境变量（测试专用，不指向正式数据）：

```powershell
$env:DOPLLON_DATA_DIR='E:\devtools\dopllon-smoke'
$env:JAVA_HOME='E:\devtools\jre25\jdk-25.0.5.1+2-jre'
$env:DOPLLON_SCREENSHOT_DIR='E:\Dopllon-Launcher\docs\screenshots'
$env:DOPLLON_SMOKE_VERSION='26.4.1'
```

`integration_test/app_smoke_test.dart` 在真实 Windows 应用内：

1. 打开账户页，若没有离线账户则添加并设为活动账户，导出 `accounts.png`；
2. 回到首页，等待实例与 Java 25（`JAVA_HOME`）检测完成，导出 `home_installed.png`；
3. 打开游戏库，验证 26.4.1 实例并导出 `library.png`；
4. 打开模组路线图，导出 `mods.png`；
5. 打开设置 Java 段并导出 `settings.png`；切换到“下载”等待“下载源”“版本隔离（新安装）”，
   导出 `settings_downloads.png`；再切到“通用”看到“数据位置”；
6. 回首页点击 `home-launch-button`，通过真实 C++ 核心启动游戏，等待“游戏运行中”与
   `home-refresh-running` 刷新按钮，导出 `home_running.png`。

本轮输出（`E:\devtools\flutter_integration.log`）：

```
Building Windows application... 37.5s
√ Built build\windows\x64\runner\Debug\dopllon.exe
SCREENSHOT accounts.png -> E:\Dopllon-Launcher\docs\screenshots\accounts.png
SCREENSHOT home_installed.png -> E:\Dopllon-Launcher\docs\screenshots\home_installed.png
SCREENSHOT library.png -> E:\Dopllon-Launcher\docs\screenshots\library.png
SCREENSHOT mods.png -> E:\Dopllon-Launcher\docs\screenshots\mods.png
SCREENSHOT settings.png -> E:\Dopllon-Launcher\docs\screenshots\settings.png
SCREENSHOT settings_downloads.png -> E:\Dopllon-Launcher\docs\screenshots\settings_downloads.png
SCREENSHOT home_running.png -> E:\Dopllon-Launcher\docs\screenshots\home_running.png
13s +1: All tests passed!
```

截图通过测试内的 `RepaintBoundary.toImage` 捕获，不需要也不使用系统级 CUA 输入。截图
来自本轮最终 UI 代码（之后只修改了注释与文档）。

### 本轮界面与交互验证覆盖

- 已覆盖：① Material 3 **浅色**主题（`ColorScheme.fromSeed(0xFF1469E8)` 的语义角色）；
  ② `NavigationRail` 紧凑轨 + 标签，0 项选中的页面切换；③ 顶栏应用名、主题 / 关于 /
  窗口控制按钮；④ 首页启动卡片、Minecraft 文字标志、玩家档案（默认 Steve、`默认皮肤`、
  `未验证`、UUID）；⑤ Java 25 通过 `JAVA_HOME` 自动检测并显示；⑥ 游戏库列表与启动
  按钮；⑦ 模组路线图线索；⑧ 设置分区与“下载”分区（下载源分段按钮、官方源说明、
  游戏目录路径、选择目录 / 恢复默认、版本隔离开关）；⑨ “通用”数据位置分区；⑩ 离线
  启动流程与真实 PID 运行状态。
- 测试期间发现并修复：Java 检测为异步开始时首页提示“未检测到 Java”，集成测试急
  于断言；已在首页检测中显示“正在检测 Java…”，测试等待 `JAVA_HOME` 来源出现。
  另外首次 Debug 构建因 `flutter_secure_storage_windows` 依赖本机未安装的 ATL 头
  （`atlstr.h`）失败，替换为 `win32` FFI 的 Windows Credential Manager 后端后构建
  与测试通过，并删除未再使用的 Phosphor 字体。
- **未覆盖 / 不应宣称**：深色主题的自动化截图或视觉回归（本轮截图只覆盖浅色；主题
  仍可在顶栏实时切换）；真实 Microsoft / 皮肤站账号登录与真实皮肤拉取；皮肤上传 /
  披风管理；“缺少 client ID”的界面实际操作（仅有服务单元测试覆盖映射）；目录选择器
  的系统对话框在集成测试中只检查按钮存在，未实际点击并走完系统目录选择；BMCLAPI
  整套安装、在设置页切换下载源后的实际下载；新隔离目录实例的完整下载与启动；Linux / macOS
  构建与运行；屏幕阅读器流程。

## 进程独立性与真实启动

- 本轮集成测试通过首页按钮成功进入“游戏运行中”，`running.json` 与 PID 轮询按设计
  工作；启动后日志继续写入启动器数据目录。实例仍是旧 v0.1 共享布局记录，本轮验证了
  旧记录回退到 `<data>/minecraft` 并可被独立启动。
- C++ `detached process` 测试验证独立进程可自行启动、运行、写重定向日志并退出；
  控制器 `dispose()` 只取消定时轮询，不发送终止信号。
- 更早一轮真实的 26.4.1 启动中，Flutter 测试进程退出后，Java 游戏进程仍存活并被
  观察到约数分钟，之后由人工显式停止；本轮最终自动化在捕获运行状态截图后结束，未
  再次专门重复“杀启动器进程后探活”的时序检查。此项仍建议在发布前作为独立冒烟复测。

## 真实安装数据

`E:\devtools\dopllon-smoke` 的隔离实例由 Mojang 官方服务安装（经本地代理，带有限
重试）：

- 版本：**26.4.1**（正式版），要求 Java 25；
- 78 个核心文件 + 5404 个资源对象，合计 **5483 个受管文件**；
- `617,921,348 bytes`（约 589 MiB）；
- 首次下载在资产阶段遇到 TLS 握手失败；重试时从已校验缓存继续，148s 完成；
- 状态：`state/installed.json` 记录版本、Java major、文件数与字节数。

本轮未重新从零下载完整游戏；该数据沿用自基线验证。新安装的默认隔离布局由模型与
集成测试中的设置页覆盖，但“全新下载到隔离目录”仍需后续实测。

## Release 构建

见本次交付的构建输出（下方会在构建完成后记录命令结果）：

```powershell
flutter build windows --release --no-pub
```

实际结果（`CMAKE_BUILD_PARALLEL_LEVEL=2`、低于正常优先级）：

```
Building Windows application... 151.1s
√ Built build\windows\x64\runner\Release\dopllon.exe
```

产物：

- `build/windows/x64/runner/Release/dopllon.exe`
- `build/windows/x64/runner/Release/dopllon_core.dll`
- `file_selector_windows_plugin.dll`、`window_manager_plugin.dll` 等随包插件

本轮没有在正常桌面会话里双击 Release 可执行文件做人工目视复核；Release 编译成功
来自上述命令，交互行为来自 Debug 集成测试与同样的 Dart/C++ 源码。后续发布前应再
做一次 `dopllon.exe` 直接启动、安装与退出不动游戏的打包产物冒烟。

## 仍需注意

- 平台验证仅限 Windows x64；Linux / macOS 代码与工程骨架未在这两个平台构建，且这两个
  平台的安全凭据库尚未实现（会明确返回 `vault_unsupported`，不会退回明文）。
- Microsoft 登录需要一个允许公共客户端流（设备代码登录）的 Azure 公共客户端 ID；
  本仓库不包含真实 client ID。真实登录、进服与重启后刷新尚未端到端验证。
- 皮肤站登录要求 HTTPS 的 Yggdrasil API Root，例如 `littleskin.cn/api/yggdrasil` 等
  具体服务的实际可用性与表单默认值需以服务方文档为准；真实登录进入服务器尚未验证。
- `flutter test` 与构建请串行、一次只跑一个重型任务；并行编译 / 测试曾拖慢本机桌面，
  目标机器资源紧张时尤其避免并行。
- 开发时不要给 `.json` 夹具添加 SPDX 注释行；本项目只给代码文件加 SPDX 头。
