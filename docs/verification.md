# 验证记录

最近更新：2026-12-26（Asia/Shanghai）。记录对应本仓库当前 `v0.1.0` 源码树。

## 环境

- Windows x64；Flutter **3.50.4** / Dart **3.14.4** stable。
- Visual Studio 2022 Build Tools（MSVC v143、Windows SDK、CMake、Ninja）。
- Temurin JRE **25.0.5.1+2**（用于 Minecraft 26.4.1 的 Java 25 要求）。
- 冒烟数据目录：`E:\devtools\dopllon-smoke`（隔离；不是用户的正式数据目录）。
- Debug 构建与 Release 构建都使用 `dopllon_core` 的 C++20 核心。本轮只串行执行
  构建/测试，没有并行编译多个目标。

## 结果汇总

| 检查项 | 命令 / 方式 | 结果 |
| --- | --- | --- |
| 静态分析 | `flutter analyze` | **No issues found** |
| C++ 核心测试 | `native/build/bin/dopllon_core_tests.exe`（CTest 同一二进制） | **457 checks, 0 failures**；7 个测试组全部通过 |
| Dart 模型/设置测试 | `flutter test test/models_test.dart --no-pub --concurrency=1` | **9 passed** |
| 下载器/原生核心集成测试 | `flutter test test/download_manager_test.dart --no-pub --concurrency=1` | **4 passed**（加载真实 `dopllon_core.dll`） |
| Windows UI 集成测试 | `flutter test integration_test/app_smoke_test.dart -d windows --reporter expanded` | **1 passed**；6 张截图；Debug 构建 39.3s |
| Windows Release 构建 | `flutter build windows --release --no-pub`（限制 2 并发、低于正常优先级） | **成功**；154.3s |
| 真实原版安装 | `dart run tool/smoke_minecraft.dart --install-only` | 26.4.1，**5483 个受管文件、617,921,348 bytes**，断点续传后 148s 完成 |
| 真实启动 | 集成测试从首页按钮触发；另见下方进程独立性记录 | 进入“游戏运行中”，PID 3184（本轮截图） |

## C++ 核心

测试分组：

1. offline account（离线 UUID 参考向量与校验）
2. latest Mojang fixture plan（真实 26.4.1 version JSON 的安装计划）
3. rules and install plan（平台规则、库过滤、资源索引与安全检查）
4. launch argument construction（现代 arguments、旧式 minecraftArguments 与占位符）
5. reject inherited and unsafe versions（拒绝 `inheritsFrom` 与不安全路径）
6. publish new file without replacing（不覆盖发布）
7. detached process（独立子进程启动、日志重定向与探活）

最终输出：`457 checks, 0 failure(s)`。

**本轮发现并修复的夹具问题**：此前批量插入 SPDX 头时，`native/tests/fixtures/version.json`
顶部被写入了三行 `//` 注释。JSON 不支持注释，解析在第一个 `/` 处抛异常，导致仅执行
57 项检查就中止。已移除非 JSON 行并保留 48 KB 的原始版本数据；纯数据文件不再加
SPDX 注释。修复后**无需重编译 C++**，直接重跑已构建测试二进制即恢复 457 项通过。

## Dart / Flutter 测试

### 模型与设置（9 项）

版本清单解析与按 ID 查找、manifest 缓存往返、拒绝坏 manifest、内存设置 clamp、
设置/账户 copyWith、离线账户 JSON 往返与活动账户选择、原生安装计划模型、启动参数
模型、Java 版本字符串解析（含 legacy 1.x、25、EA 版）。

### 下载管理器（4 项，真实原生核心）

使用本地 HTTP 服务与真实的 `dopllon_core.dll`：

- 下载 → SHA-1 校验 → 原子发布 → 再次安装相同文件时跳过；
- 已有内容不同的目标文件时拒绝覆盖；
- 摘要错误时不会把文件发布到目标；
- 路径穿越在访问网络前被拒绝。

将 `DOPLLON_CORE_LIBRARY` 指向 `native/build/bin/dopllon_core.dll`（或 Release 目录中
的 DLL）；未设置时该组按设计跳过。

## Windows UI 集成测试

环境变量（测试专用，不指向正式数据）：

```powershell
$env:DOPLLON_DATA_DIR='E:\devtools\dopllon-smoke'
$env:JAVA_HOME='E:\devtools\jre25\jdk-25.0.5.1+2-jre'
$env:DOPLLON_SCREENSHOT_DIR='E:\Dopllon-Launcher\docs\screenshots'
$env:DOPLLON_SMOKE_VERSION='26.4.1'
```

`integration_test/app_smoke_test.dart` 在真实 Windows 应用内：

1. 打开账户页，若没有离线账户则添加并设为活动账户；
2. 回到首页，等待实例与 Java 25 检测完成，导出 `home_installed.png`；
3. 打开游戏库，验证 26.4.1 实例并导出 `library.png`；
4. 打开模组路线图，导出 `mods.png`；
5. 打开设置 Java 段并切换到“通用”，导出 `settings.png`；
6. 回首页点击 `home-launch-button`，通过真实 C++ 核心启动游戏，等待
   “游戏运行中”与刷新按钮，导出 `home_running.png`。

本轮输出：

```
SCREENSHOT accounts.png -> docs\screenshots\accounts.png
SCREENSHOT home_installed.png -> docs\screenshots\home_installed.png
SCREENSHOT library.png -> docs\screenshots\library.png
SCREENSHOT mods.png -> docs\screenshots\mods.png
SCREENSHOT settings.png -> docs\screenshots\settings.png
SCREENSHOT home_running.png -> docs\screenshots\home_running.png
13s +1: All tests passed!
```

截图通过测试内的 `RepaintBoundary.toImage` 捕获，不需要也不使用系统级 CUA 输入。
界面验收图见 [design.md](design.md) 对应说明；这些图已是本轮最终 UI 代码（只读类
改了注释与文档之后未再改动 UI）。

### 界面与素材验证覆盖

- 已覆盖：无应用徽标的新窗口 chrome、左侧图标轨、首页启动卡片、官方 Minecraft
  文字标志/草方块、右侧玩家档案（离线账户：默认 Steve 渲染、`默认 · 经典`、
  `未验证`、UUID）、官方 Java 标志、游戏库列表、设置分段标签、启动后运行状态。
- 未覆盖（或不应宣称）：Microsoft/皮肤站登录与真实皮肤拉取（功能尚未实现）、皮肤
  上传/披风管理、浅色主题自动化截图、Linux/macOS 实机、屏幕阅读器流程。

## 进程独立性与真实启动

- 本轮集成测试通过界面按钮成功进入“游戏运行中”，`running.json` 与 PID 轮询按设计
  工作；启动后日志继续写入启动器数据目录。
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

## Release 构建

```
flutter build windows --release --no-pub
Building Windows application... 154.3s
√ Built build\windows\x64\runner\Release\dopllon.exe
```

产物：

- `build/windows/x64/runner/Release/dopllon.exe`
- `build/windows/x64/runner/Release/dopllon_core.dll`

本轮没有在正常桌面会话里双击 Release 可执行文件做人工目视复核；Release 编译成功
来自上述命令，交互行为来自 Debug 集成测试与同样的 Dart/C++ 源码。后续发布前应再
做一次 `dopllon.exe` 直接启动、安装与退出不动游戏的打包产物冒烟。

## 仍需注意

- 平台验证仅限 Windows x64；Linux/macOS 代码与工程骨架未在这两个平台构建。
- 当前唯一可创建的账户类型是离线账户；真实皮肤只在非离线账户路径中请求公开渲染
  服务，尚无在线登录可用来端到端验证该路径。
- `flutter test` 建议串行且一次只跑一个重型构建；在资源紧张的机器上同时跑 C++ 与
  Flutter 测试可能拖慢桌面甚至影响其他程序（本轮曾因此主动中止一个后台测试任务）。
- 开发时不要给 `.json` 夹具添加 SPDX 注释行；本项目只给代码文件加 SPDX 头。
