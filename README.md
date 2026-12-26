<p align="center">
  <img src="assets/branding/dopllon_logo.png" width="132" alt="Dopllon 海豚徽标">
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

Dopllon 目前聚焦 **Minecraft: Java Edition**：一键安装原版、Mod 管理、微软账户、
离线账户与皮肤站账户是首个产品方向；项目本身不止于 Minecraft，游戏提供方与实例模型
从第一天起就按“可扩展”来设计。

> **v0.1.0 是地基版本。** 这一个里程碑把原版安装、离线账户、Java 检测、启动与两条硬
> 约束（不覆盖已有文件、启动器退出不影响游戏进程）真正打通。微软账户、皮肤站账户和
> Mod 安装已在下一里程碑中，不会用假按钮假装完成。

![Dopllon 开始游戏页：官方 Minecraft 标志、启动按钮与右侧玩家皮肤档案](docs/screenshots/home_installed.png)

当前界面默认为深色主题：左侧是窄图标轨，中间是启动卡片与实例列表，右侧是 Minecraft
角色皮肤档案、运行环境与最近版本。界面只使用 Phosphor 通用图标与真实的
Minecraft / Java / Microsoft 标志，工作界面里不重复放置 Dopllon 徽标；更多取舍与
设计 token 见 [界面与设计](docs/design.md)。其他截图：
[游戏运行中](docs/screenshots/home_running.png) ·
[游戏库](docs/screenshots/library.png) ·
[账户](docs/screenshots/accounts.png) ·
[模组路线图](docs/screenshots/mods.png) ·
[设置](docs/screenshots/settings.png)。

## 已经能做什么

| 能力 | 状态 | 说明 |
| --- | --- | --- |
| Minecraft Java 原版安装 | ✅ 可用 | 从 Mojang 官方清单选择正式版/快照，解析平台规则，下载客户端、库、资源索引与 5000+ 资源对象；支持旧格式 native jar 解压。 |
| 离线账户 | ✅ 可用 | 3–16 位玩家名，本地生成 UUID v3（`OfflinePlayer:<name>`），可多账户切换。 |
| 启动游戏 | ✅ 可用 | C++ 核心构建 JVM/游戏参数，校验 Java 主版本，独立进程启动，日志重定向到启动器数据目录。 |
| Java 环境检测 | ✅ 可用 | 扫描 `JAVA_HOME`、`PATH`、启动器运行时目录与 Windows/macOS/Linux 常见目录；支持手动指定路径；解析 `java -version`。 |
| 玩家档案与皮肤预览 | ✅ 可用（离线路径） | 开始页显示当前账户的 Minecraft 全身角色、账户名、类型、UUID、皮肤模型与验证状态。离线账户没有云端皮肤，显示默认 Steve 并明确标注；在线账户接入后可按 UUID 拉取真实渲染。 |
| 版本选择 | ✅ 可用 | 支持搜索 / 正式版 / 快照筛选；记住当前安装目标。 |
| 文件保护 | ✅ 可用 | 已有文件只做只读校验，不匹配就停止并报告；新文件先验证 SHA-1，再原子发布到目标位置。 |
| 进程隔离 | ✅ 可用 | 启动器关闭或崩溃不结束游戏；重新打开后按持久化 PID 识别运行中的游戏，并阻止重复安装/启动。 |
| Microsoft 账户 | 🚧 路线图 | 计划 OAuth 设备代码 + Xbox Live/XSTS/Minecraft 令牌链，令牌存系统凭据库。 |
| 皮肤站 / Yggdrasil 账户 | 🚧 路线图 | 计划通过 authlib-injector 接入，可按实例选择验证服务器。 |
| Mod 安装 | 🚧 路线图 | 计划 Modrinth 搜索、Fabric/NeoForge 版本与依赖解析；复用无覆盖安装策略。 |

## 两条不可妥协的约束

1. **不覆盖已有游戏文件。** 启动器只创建缺失的新文件；安装前若发现目标位置已有同路径
   文件，会先以只读方式校验，内容不同就中止并提示，绝不替用户覆盖。所有状态、缓存、
   日志都在 Dopllon 自己的数据目录里。游戏运行期间，游戏自身对存档/配置的写入是游戏
   进程的正常行为，不是启动器的写入。
2. **游戏进程独立于启动器。** C++ 核心通过 `CreateProcessW`（Windows）或双 fork +
   `setsid`（POSIX）启动游戏，stdout/stderr 直接继承日志文件句柄，不依赖启动器的管道；
   启动器退出或崩溃不会向游戏发送终止信号。`dispose()` 只取消状态轮询定时器，从不
   `TerminateProcess` / `kill` 游戏。

更细的边界、失败模式与实现说明见 [架构文档](docs/architecture.md)。

## 快速开始

### 环境要求

- Windows 10/11 x64（本版本唯一完成构建与实机验证的桌面平台）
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

### 数据放在哪里

Windows 默认在 `%APPDATA%\Dopllon\`：

| 路径 | 内容 |
| --- | --- |
| `minecraft\` | 隔离的游戏实例：`versions\`、`libraries\`、`assets\`，以及游戏自己生成的 `saves\`、`mods\` 等。不会使用或改动你已有的 `.minecraft`。 |
| `state\` | 设置、账户、实例列表、运行中 PID、安装清单（`manifests\`）。 |
| `logs\` | 启动器启动的游戏日志（`game-<version>-<time>.log`）。 |
| `cache\` / `tmp\` | 已校验的下载缓存和发布前临时文件；不属于游戏实例。 |
| `runtimes\` | 可选的启动器管理 Java 运行时位置；当前版本只扫描，不自动下载。 |

可用环境变量 `DOPLLON_DATA_DIR` 覆盖数据目录（用于测试与隔离环境）。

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

最近一轮实际结果：C++ **457 checks / 0 failures**；两个 Dart 测试文件合计 **13 项
通过**；Windows UI 集成测试通过并导出 6 张截图；Release 构建成功。完整命令、截图
清单与尚未覆盖的部分见 [验证记录](docs/verification.md)。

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
- 还没有卸载、修复、实例复制、导入现有 `.minecraft`、自定义实例目录、自动更新和托盘。
- 还没有微软账户、皮肤站账户、皮肤上传/更换与披风管理、Mod 下载、服务器列表、世界管理。
- 角色皮肤预览已接入开始页，但当前唯一能创建的是离线账户，因此只实机验证了默认
  Steve 皮肤路径；在线账户的真实皮肤渲染要等 M1 登录接入后才会出现在用户界面。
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
  src/services/         Mojang 元数据、下载、安装、Java 检测、启动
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
  SHA-1 校验、Java 检测与用户提示。
- **安装阶段**：元数据 → C++ 安装计划 → 客户端/库/资源索引（下载缓存 + 校验）→
  资源对象（并发 12，带有限重试）→ 旧式 natives 解压 → 安装清单与实例状态。
- **启动阶段**：在 C++ 中解析同一份版本 JSON 并生成 argv → 校验 Java 主版本 → 启动
  独立子进程 → 写入状态目录的 `running.json`，仅轮询 PID、不接管子进程。
- **扩展性**：Minecraft 逻辑位于独立模块和 `native` 的纯函数中；界面不直接依赖
  Mojang 协议。后续将抽离 `GameProvider` 接口，使其他游戏、其他加载器和 Mod 平台能
  复用实例、下载、Java 检测与进程保护的公共基础。
- **界面**：默认深色、无装饰渐变的三区布局（图标轨 / 主内容 / 上下文栏）；通用图标
  使用 Phosphor，Minecraft 与 Java 使用正式品牌图形；角色档案从账户数据派生，离线
  账户明确显示默认皮肤，不做虚假承诺。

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

- 图标与品牌素材来自项目所有者提供的蓝青渐变海豚播放徽标，仓库内保留原始文件及可
  重新生成派生图标的脚本。
- 界面图标使用 [Phosphor Icons](https://phosphoricons.com)（MIT）；Minecraft 草方块
  来自 [selfh.st/icons](https://github.com/selfhst/icons)（CC BY 4.0）；Java 与
  Microsoft 标志来自 [SVG Logos](https://github.com/gilbarbara/logos)（CC0 1.0）。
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
(Material 3) and a C++20 core. The current milestone focuses on Minecraft: Java
Edition: vanilla installation, offline accounts, Java detection and detached
launching. The launcher never overwrites existing files and its game process is
independent of the launcher process. Microsoft/Yggdrasil sign-in and mod
management are on the roadmap. Windows is the only verified desktop target for
v0.1.0. Licensed under LGPL-3.0-or-later.

</details>
