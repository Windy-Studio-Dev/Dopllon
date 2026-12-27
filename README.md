<p align="center">
  <img src="assets/branding/dopllon_logo.png" width="132" alt="Dopllon 蓝色几何折叠徽标">
</p>

<h1 align="center">Dopllon</h1>
<p align="center"><strong>风起，游戏开始。</strong><br>
一个用 Flutter（Material 3）与 C++20 构建的开源跨平台游戏启动器。</p>

<p align="center">
  <a href="docs/architecture.md">架构</a> ·
  <a href="docs/design.md">设计</a> ·
  <a href="docs/verification.md">验证</a> ·
  <a href="docs/roadmap.md">路线图</a> ·
  <a href="#快速开始">快速开始</a> ·
  <a href="#当前边界">当前边界</a>
</p>

Dopllon 目前聚焦 **Minecraft: Java Edition**：一键安装原版、实例启动、离线账户，并在
当前里程碑接入 Microsoft 账户、皮肤站 / Yggdrasil 账户、下载源切换、游戏下载目录与
版本隔离。项目本身不止于 Minecraft，游戏提供方与实例模型从第一天起就按“可扩展”设计。

> **v0.1.0 是已经验证的地基基线。** 该版本打通了原版安装、离线账户、Java 检测、
> 独立进程启动与两条硬约束（不覆盖已有文件、启动器退出不影响游戏进程）。当前里程碑
> 在此基础上按严格的 Material Design 3 重做界面，并接入账户、下载源、下载目录与版本
> 隔离。实际验证范围见 [验证记录](docs/verification.md)；尚未端到端验证的部分仍明确
> 标为待验证。

界面以 **Material Design 3** 为统一设计系统：使用语义颜色角色（`ColorScheme.fromSeed`）、
标准 M3 组件、Material Icons 与字体层级；旧版固定深色分栏与自造图标已被取代。自定义
仅保留在游戏身份与任务所需的克制范围内；规则见 [界面与设计](docs/design.md)。
[docs/screenshots](docs/screenshots/) 的截图已由本轮的 Material 3 集成测试重新生成，
包括首页、游戏库、账户、设置、下载设置和运行状态。

## 已经能做什么

| 能力 | 状态 | 说明 |
| --- | --- | --- |
| 界面与主题 | ✅ 本轮已验证 | Material Design 3 主题、扩展导航轨、标准卡片/按钮/表单与 Material Icons；本轮集成测试通过，截图已更新。 |
| Minecraft Java 原版安装 | ✅ 可用（v0.1 已验证） | 从版本清单选择正式版/快照，解析平台规则，下载客户端、库、资源索引与 5000+ 资源对象；支持旧格式 native jar 解压。官方源路径已在上一里程碑验证。 |
| 离线账户 | ✅ 可用 | 3–16 位玩家名，本地生成 UUID v3（`OfflinePlayer:<name>`），可多账户切换。 |
| 启动游戏 | ✅ 可用 | C++ 核心构建 JVM/游戏参数，校验 Java 主版本，独立进程启动，日志重定向到启动器数据目录。 |
| Java 环境检测 | ✅ 可用 | 扫描 `JAVA_HOME`、`PATH`、启动器运行时目录与 Windows/macOS/Linux 常见目录；支持手动指定路径；解析 `java -version`。 |
| 玩家档案与皮肤预览 | ✅ 可用（离线路径） | 开始页显示当前账户的 Minecraft 全身角色、账户名、类型、UUID、皮肤模型与验证状态。离线账户没有云端皮肤，显示默认 Steve 并明确标注；Microsoft 账户路径按 UUID 拉取公开渲染，失败回退默认 Steve。 |
| 版本选择 | ✅ 可用 | 支持搜索 / 正式版 / 快照筛选；记住当前安装目标。 |
| 文件保护 | ✅ 可用 | 无论官方源还是镜像，已有文件只做只读校验，不匹配就停止并报告；新文件先验证 SHA-1，再原子发布到目标位置。 |
| 进程隔离 | ✅ 可用 | 启动器关闭或崩溃不结束游戏；重新打开后按持久化 PID 识别运行中的游戏，并阻止重复安装/启动。 |
| Microsoft 账户 | 🚧 服务与 UI 完成，待真实登录验证 | OAuth 2.0 设备代码 → Xbox Live → XSTS → Minecraft 服务令牌链；访问令牌与刷新令牌只存 Windows Credential Manager，不写进状态 JSON。设备代码、Xbox/XSTS/Minecraft 交换、刷新与错误已用 Mock HTTP 单元测试覆盖（13 项）。需要 Microsoft Azure 公共客户端 ID（构建参数或登录对话框填写）；真实账号登录未验证。 |
| 皮肤站 / Yggdrasil 账户 | 🚧 服务与 UI 完成，待真实站点验证 | 支持皮肤站 API Root 登录、保存 token、获取 authlib-injector（官方元数据 + SHA-256 校验）并在启动时注入。登录错误/缓存/启动参数已用单元测试覆盖。尚未用真实皮肤站账号做端到端验证。 |
| 下载源 | ✅ 设置与路由已验证 | 设置中可切换 Mojang 官方源与 BMCLAPI 镜像；设置页集成测试与 URL 重写单元测试通过。所有文件仍必须通过 Mojang 元数据中的 SHA-1 与大小校验；真实使用 BMCLAPI 完成整套安装仍待验证。 |
| 游戏下载目录 | ✅ 目录选择已验证 | 可用系统目录选择器选择后续安装的游戏根目录，只改变之后的安装位置，不移动已有实例；设置页集成测试与路径单元测试通过。更改目录后的全新安装仍待真实验证。 |
| 版本隔离 | ✅ 布局与设置已验证 | 新安装默认把游戏目录放在 `<游戏根目录>/instances/<versionId>/`，隔离存档、配置与 mod；`libraries/`、`assets/` 与版本文件继续共享。旧 v0.1 记录保持在旧共享布局并已由集成测试实际启动验证；新隔离实例的完整下载/启动仍待真实验证。 |
| Mod 安装 | 🚧 路线图 | 计划 Modrinth 搜索、Fabric/NeoForge 版本与依赖解析；复用无覆盖安装策略。 |

状态说明：`✅ 本轮已验证` 表示本轮有自动化测试或集成测试证据；`🚧` 表示代码已落地但
仍缺对应真实服务/整包流程的验证。具体证据与限制见 [验证记录](docs/verification.md)。

## 两条不可妥协的约束

1. **不覆盖已有游戏文件。** 启动器只创建缺失的新文件；安装前若发现目标位置已有同路径
   文件，会先以只读方式校验，内容不同就中止并提示，绝不替用户覆盖。所有状态、缓存、
   日志都在 Dopllon 自己的数据目录里；自定义游戏下载目录只改变游戏文件的位置，不会把
   这些启动器数据一起搬走。游戏运行期间，游戏自身对存档/配置的写入是游戏进程的正常
   行为，不是启动器的写入。
2. **游戏进程独立于启动器。** C++ 核心通过 `CreateProcessW`（Windows）或双 fork +
   `setsid`（POSIX）启动游戏，stdout/stderr 直接继承日志文件句柄，不依赖启动器的管道；
   启动器退出或崩溃不会向游戏发送终止信号。`dispose()` 只取消状态轮询定时器，从不
   `TerminateProcess` / `kill` 游戏。

更细的边界、失败模式与实现说明见 [架构文档](docs/architecture.md)。

## 快速开始

### 环境要求

- Windows 10/11 x64（当前唯一完成构建与实机验证的桌面平台）
- Flutter **3.50.4** / Dart **3.14.4**（stable）
- Visual Studio 2022 Build Tools，包含“使用 C++ 的桌面开发”、MSVC v143、
  Windows 11 SDK 与 CMake/Ninja 组件
- 最新正式版（写作时 26.4.1）需要 **Java 25**。Dopllon 只检测已有 Java，不自动下载。

Linux 与 macOS 的 Flutter 工程骨架已经生成，但 C++ 核心的构建接入与实机验证尚未完成，
请把它们当作路线图内容而不是可运行发布。

### 构建与运行（Windows）

```powershell
flutter pub get
flutter build windows --release
.\build\windows\x64\runner\Release\dopllon.exe
```

Windows 的顶层 `windows/CMakeLists.txt` 会把 `native/` 作为 CMake 子工程编译成
`dopllon_core.dll`，并随可执行文件一起复制到 Release 目录；不需要手动预编译核心。
Release 包位于 `build\windows\x64\runner\Release\`。

`flutter build windows` 需要能调用 CMake/Ninja。可以把 Visual Studio 的 CMake 目录加入
`PATH`，或在 “x64 Native Tools Command Prompt for VS 2022” 中执行。

Microsoft 账户登录要求一个由使用者或发布者自行注册的 Azure 应用公共客户端 ID，并
允许公共客户端流（设备代码登录）；仓库不内置真实 client ID。可在 Microsoft 登录
对话框中填写，或在构建时注入：

```powershell
flutter build windows --release --dart-define=DOPLLON_MS_CLIENT_ID=<你的公共客户端 ID>
```

缺少可用的 client ID 时，Dopllon 会明确提示需要先配置，而不是发起一个必然失败的登录。

### 数据放在哪里

Windows 的启动器数据目录默认在 `%APPDATA%\Dopllon\`：

| 路径 | 内容 |
| --- | --- |
| `minecraft\` | 默认游戏根目录：共享的 `versions\`、`libraries\`、`assets\`；启用版本隔离的新安装还会在这里创建 `instances\<versionId>\`，存放该版本的存档、配置与 mod。不会使用或改动你已有的 `.minecraft`。 |
| `state\` | 设置、非敏感账户记录、实例列表与路径、运行中 PID、安装清单（`manifests\`）。不保存密码、访问令牌或刷新令牌。 |
| `logs\` | 启动器启动的游戏日志（`game-<version>-<time>.log`）。 |
| `cache\` / `tmp\` | 已校验的下载缓存和发布前临时文件；不属于游戏实例。 |
| `runtimes\` | 可选的启动器管理 Java 运行时位置；当前版本只扫描，不自动下载。 |

设置页可把**后续安装**的游戏根目录改到其他位置；已有实例继续使用各自记录的游戏目录，
不会被移动。无论游戏根目录在哪里，`state\`、`logs\`、`cache\`、`tmp\` 始终留在
Dopllon 自己的数据目录中。v0.1 的旧记录没有新路径字段，继续解析到
`minecraft\` 并使用该根目录下的共享游戏目录，不自动迁移。

Microsoft / 皮肤站凭据通过 `win32` FFI 保存在 Windows Credential Manager，不写入
`state\*.json`、日志或仓库；其他桌面平台的安全凭据库尚未实现，会明确报错而不是退化为
明文文件。可用环境变量 `DOPLLON_DATA_DIR` 覆盖启动器数据目录（用于测试与隔离环境）。

## Java 环境检测

设置页会扫描并显示：

- 已手动指定的 `java` 可执行文件 / `bin` 目录 / Java 主目录
- `DOPLLON_DATA_DIR`（默认 `%APPDATA%\Dopllon`）下的 `runtimes\**
- `JAVA_HOME`、`PATH`
- 常见位置（如 `C:\Program Files\Java`、`Eclipse Adoptium`、`Microsoft`、`Zulu` 等）

选择“自动选择”时，启动器会优先选择与版本要求主版本相同的 Java；没有完全匹配时再选
最接近的更高版本。也可以固定选择某个检测到的运行时，或手动输入路径。

## 开发与验证

```powershell
# 1) C++ 核心：编译 + 单元/集成测试
#    （在 “x64 Native Tools Command Prompt for VS 2022” 中执行，确保 cmake / ninja 可用）
cmake -S native -B native/build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build native/build
ctest --test-dir native/build --output-on-failure

# 2) Flutter 静态分析与 Dart/Flutter 测试
flutter pub get
flutter analyze
$env:DOPLLON_CORE_LIBRARY = (Resolve-Path .\build\windows\x64\runner\Release\dopllon_core.dll).Path
flutter test
```

`flutter test` 中与 `DownloadManager` 相关的用例会加载真实的 `dopllon_core.dll`，在没有
构建核心或未设置 `DOPLLON_CORE_LIBRARY` 时会自动跳过。C++ 测试覆盖：
离线 UUID 参考向量、当前 Mojang 版本清单解析、平台规则、启动参数、路径穿越拒绝、
不覆盖发布、进程独立启动等。

上一里程碑（v0.1.0）已记录的实际结果：C++ **457 checks / 0 failures**；两个 Dart
测试文件合计 **13 项通过**；Windows UI 集成测试通过并真实启动游戏，导出 6 张截图；
Windows Release 构建成功。完整命令、截图清单与尚未覆盖的部分见
[验证记录](docs/verification.md)。这些结果不覆盖当前里程碑新增的账户、M3 界面、下载源、
下载目录与版本隔离；新变化以路线图中的状态和后续验证证据为准。

一次真实的端到端冒烟（下载完整游戏并验证启动）可以使用开发者工具：

```powershell
$env:DOPLLON_DATA_DIR = 'E:\devtools\dopllon-smoke'
$env:DOPLLON_CORE_LIBRARY = (Resolve-Path .\build\windows\x64\runner\Release\dopllon_core.dll).Path
$env:JAVA_HOME = 'C:\Program Files\Eclipse Adoptium\jre-25...'
dart run tool/smoke_minecraft.dart --install-only --memory 1536
dart run tool/smoke_minecraft.dart --launch-only --java "$env:JAVA_HOME\bin\java.exe"
```

它会在独立数据目录里真实下载 26.4.1，创建离线账户并按 `--launch-only` 启动游戏。
**不要把 `DOPLLON_DATA_DIR` 指向你的正式数据目录。**

## 当前边界

- 只支持原版且直接可安装的版本格式。带 `inheritsFrom` 的继承式版本（Fabric/Forge/
  NeoForge 等）以及更老的“仅 name 的库格式”会被明确拒绝，不会假装安装成功。
- 只支持现代 `arguments` / `minecraftArguments` 启动清单；forge 安装器、OptiFine 等
  第三方修改流程尚未接入。
- 还没有卸载、修复、实例迁移/复制、导入现有 `.minecraft`、自动更新和托盘。更改游戏
  下载目录只影响后续安装，不会移动或整理已有实例。
- 皮肤上传/更换、披风管理、Mod 下载、服务器列表和世界管理尚未接入。
- Microsoft 登录需要使用者或发布者提供自己的 Azure 公共客户端 ID（允许公共客户端流）；
  皮肤站登录依赖具体 Yggdrasil 服务的可用性。服务、登录 UI 与 Windows Credential
  Manager 凭据存储已实现并通过 Mock HTTP/凭据库单元测试，但还没有用真实 Microsoft
  或皮肤站账号完成“登录 → 启动 → 进入服务器”的端到端验证。
- 本轮已通过设置页集成测试验证下载源、下载目录选择与版本隔离控件的存在和交互入口；
  BMCLAPI 整套安装、自定义目录的全新安装与隔离实例的实际启动仍待真实下载验证。
- 角色皮肤预览的离线路径已经可用，离线账户显示默认 Steve；Microsoft 账户会按 UUID
  请求公开渲染并在失败时回退。皮肤站账户目前回退到默认 Steve，真实皮肤站皮肤渲染
  尚未实现。
- 版本隔离只作用于启用该选项的新安装；v0.1 的旧记录继续使用 `minecraft\` 下的共享
  游戏目录，不会自动迁移。
- 还没有 Java 自动下载；请自行安装适配版本的 Java（或在设置中手动指定）。
- 界面目前为中文；英文与其他语言尚未接入。
- Windows 已完成实机验证；Linux/macOS 的平台工程和 C++ 核心中相应的 POSIX 代码已
  写出，但未在对应平台构建验证。Android/iOS 未在本次里程碑范围内。

## 项目结构

```
lib/                    Flutter 应用（Material 3 界面、状态、服务）
  src/core/             dart:ffi 绑定与 C ABI 封装
  src/data/             数据目录与 JSON 状态存储
  src/models/           领域模型
  src/services/         Mojang 元数据与下载源、下载、安装、Java 检测、启动、账户与安全存储
  src/state/            应用状态与编排
  src/ui/               主题、壳层、页面与组件
native/                 C++20 核心（CMake 工程、C ABI、测试）
  include/dopllon/      公开的稳定 C ABI 头文件
  src/                  版本解析、规则引擎、启动参数、MD5/UUID、进程/发布
  tests/                C++ 测试与当前版本 fixture
test/                   Dart / Flutter 测试
integration_test/       真实桌面应用的自动化流程（需预置冒烟实例）
tool/                   品牌素材、端到端冒烟工具
docs/                   设计、架构、路线图、验证记录与截图
THIRD_PARTY_NOTICES.md  第三方图标、字体、品牌素材与数据服务声明
```

## 设计要点速览

- **C++ 负责确定性逻辑和操作系统边界**：平台规则、启动参数、离线 UUID、无覆盖发布、
  独立进程启动 / PID 探测。
- **Flutter 负责交互与 I/O 编排**：Material 3 界面、状态、Mojang 元数据、流式下载、
  SHA-1 校验、Java 检测、账户服务、凭据安全存储与用户提示。
- **安装阶段**：从所选下载源取得元数据 → C++ 安装计划 → 客户端 / 库 / 资源索引
  （下载缓存 + SHA-1 校验）→ 资源对象（并发 12，带有限重试）→ 旧式 natives 解压 →
  安装清单与实例状态。新安装默认把游戏目录隔离到 `<游戏根目录>/instances/<id>/`，
  共享的库、资源与版本文件仍留在游戏根目录；更改目录或隔离选项不迁移旧实例。
- **启动阶段**：按账户类型取得凭据（离线、Microsoft 或 Yggdrasil；皮肤站账户按需注入
  authlib-injector）→ 在 C++ 中解析同一份版本 JSON 并生成 argv → 校验 Java 主版本 →
  以该实例记录的游戏目录启动独立子进程 → 写入状态目录的 `running.json`，仅轮询 PID、
  不接管子进程。
- **扩展性**：Minecraft 逻辑位于独立模块和 `native` 的纯函数中；界面不直接依赖
  Mojang 协议。后续将抽离 `GameProvider` 接口，使其他游戏、其他加载器和 Mod 平台能
  复用实例、下载、Java 检测与进程保护的公共基础。
- **界面**：按严格的 Material Design 3 重做，使用语义颜色角色、标准组件、Material
  图标与 `TextTheme`；旧版深色三区与固定右侧档案栏已被取代。Minecraft 与 Java 使用
  正式品牌图形；角色档案从账户数据派生，离线账户明确显示默认皮肤，不做虚假承诺。

## 参与贡献

欢迎围绕 [路线图](docs/roadmap.md) 中的里程碑提交 issue / PR。提交前请至少运行
`flutter analyze`、`flutter test` 和 `ctest --test-dir native/build --output-on-failure`。
涉及游戏文件的操作必须继续保持“只新增、不覆盖”和“子进程独立”两条约束。

## 许可证

Dopllon 以 **GNU Lesser General Public License v3.0 or later**
（`LGPL-3.0-or-later`）发布，Copyright © 2026 Windy Studio contributors。

- [LICENSE](LICENSE) 是 GNU LGPL v3 的完整文本。
- [COPYING](COPYING) 是 GNU GPL v3 的完整文本；LGPL v3 以它为基础并附加额外许可。
- 仓库内自有源码的 SPDX 标识为 `LGPL-3.0-or-later`。第三方组件
  `nlohmann/json` 保留自己的 MIT 许可；Flutter 生成的平台脚手架保留其原始许可。
- 如果分发修改后的 Dopllon，请按 LGPL 的要求提供相应源码与许可文本，并保留版权和
  许可声明。这里不是法律意见；有疑问请咨询专业人士。

## 致谢与声明

- 应用徽标是项目所有者新设计的**蓝色几何折叠徽标**；旧的海豚徽标已移除。源文件、
  派生的应用图标、透明徽标与 Windows `.ico` 均由 `tool/generate_brand_assets.py`
  从新原图生成。
- 通用界面图标使用 Material 3 内置的 Material Icons（不再携带 Phosphor 字体）。
  Minecraft 草方块来自 [selfh.st/icons](https://github.com/selfhst/icons)（CC BY 4.0）；
  Java 与 Microsoft 标志来自 [SVG Logos](https://github.com/gilbarbara/logos)（CC0 1.0）。
  Minecraft 文字标志与默认 Steve 渲染属于 Mojang Studios / Microsoft，仅用于
  标识和展示 Minecraft: Java Edition。
- 原生核心使用 [nlohmann/json](https://github.com/nlohmann/json)（MIT）。
- Minecraft 是 Mojang Studios / Microsoft 的商标；Dopllon 与 Mojang 或 Microsoft
  没有关联，也未获得其认可。
- 第三方素材不在 Dopllon 的 LGPL 授权范围内，完整来源与许可见
  [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。

<details>
<summary>English summary</summary>

Dopllon is an open-source, cross-platform game launcher built with Flutter
(Material 3) and a C++20 core, focused on Minecraft: Java Edition. The v0.1.0
baseline covers vanilla installation, offline accounts, Java detection, detached
launching, no-overwrite file handling, and per-instance state/cache/log
locations. The current milestone adds a Material 3 interface rework, Microsoft
device-code and skin-site/Yggdrasil sign-in services with UI, Mojang/BMCLAPI
download-source selection, a configurable game root for future installs, and
per-version game-directory isolation. Unit/mock tests and the Windows UI
integration flow pass; real online sign-in and full BMCLAPI/isolated installs
still need end-to-end checks. Microsoft sign-in requires an Azure public client
ID with device-code flow enabled; tokens are stored in Windows Credential
Manager through win32 FFI, never in plaintext state. Windows is the only
verified desktop platform. Mod management remains on the roadmap. Licensed
under LGPL-3.0-or-later.

</details>
