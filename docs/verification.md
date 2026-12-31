# 验证记录

最近更新：2026-12-31（Asia/Shanghai）。记录 `v0.1.0` 基线上的 M1 第三/四轮改动：修复用户
实测发现的 Microsoft 登录 `invalid_request`、BMCLAPI 下 log4j 配置 404、中英混合与
界面审美反馈（第四轮按 HMCL / PCL2-CE 收敛为简洁白卡片 + 单一海蓝强调色）。第二轮（跨卷安装修复、性能设置、每实例设置、中英双语初版）的记录保留在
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
| Windows UI 集成测试 | `flutter test integration_test\app_smoke_test.dart -d windows --reporter expanded` | **1 passed**；10 张截图；含真实启动游戏、每实例设置、中英文检查、下载页与本地 Mod 管理 |
| Windows Release 构建 | `flutter build windows --release --no-pub` | **成功**（128.7 s；`app.so` 为 20:53 新产物） |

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
  `redirect_uri` 为 `http://localhost:<port>/`；授权码交换沿用同一 URI。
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

## 3. 界面重新收敛（参考 HMCL / PCL2-CE）

用户反馈上一版“还是不好看、高光太多、颜色莫名”，并明确要求参考 HMCL 与 PCL2-CE。
本轮查看了两项目的实际界面与源码（HMCL `MainPage` / `RootPage` 与 CSS；PCL2-CE
`MainWindow.axaml` / `PageLaunchLeft.axaml` 与主题），沿用其设计习惯重新收敛：

- **结构**：删除与开始页重复的“概览”；左侧 232 px **白色分组侧栏**（GAME / ACCOUNT /
  LAUNCHER 三组小号文字分类、细线图标 38 px 行高、单一浅蓝 `primaryContainer` 选中态、
  底部简单边框账户卡），导航含“下载”页；右侧 42 px 干净标题栏 + 纯 `surface`
  背景。窄窗口（<1080 px）侧栏自动收缩为 76 px 图标轨。
- **颜色**：去掉 vibrant 调色、蓝紫渐变、页面光晕、白色半透明高光胶囊。只有一个海蓝
  强调色 `#1469E8`（`primary`、浅蓝 `primaryContainer #E3EEFF`）与中性灰蓝 surface
  （`#F5F7FA`）、白卡片、`#DCE3EC` 细边框；成功状态只有一个小绿点，错误用 `error`。
- **字体与形状**：页标题回到 `headlineMedium`（约 28 px、w700），启动卡片版本名
  `titleLarge`（22 px）；卡片 16 px、输入 8 px、对话框 16 px、按钮 10 px 圆角；
  按钮恢复常规高度，不再使用巨大的白底渐变按钮。
- **开始页**（`home_page.dart`）：纯白边框**启动卡片**——64 px Minecraft 图标块、
  版本名、一行用 · 分隔的版本/安装/Java/上次启动信息、右侧蓝色启动按钮与版本下拉；
  进度/错误/缺 Java 等提示在卡片内。下方两张白卡：**玩家卡**（浅灰皮肤底板、名字、
  `离线账户 · 未验证 · 默认皮肤` 一行、UUID、管理）与**运行环境卡**（Java / 内存 /
  游戏目录）。再下方是简洁“已安装版本”列表（实例行 14 px 圆角、白底细边框、单色
  元信息、`当前` 蓝色小标记）。
- **其他页面**沿用统一的 16 px 白卡与灰色 surface：账户页、设置页、每实例对话框与
  模组页不再有彩色强调块。
- `docs/screenshots/` 的 10 张截图由集成测试重新生成（`home_installed.png`、
  `home_zh.png`、`accounts.png`、`instance_settings.png`、`download.png`、`mods.png`、
  `settings.png`、`settings_downloads.png`、`settings_performance.png`、
  `home_running.png`）；旧 `overview.png` / `overview_zh.png` 已删除。
- 截图与集成测试使用的账号名从 `DopllonSmoke` 改为更自然的 `Alex`（只改隔离的冒烟
  夹具 `E:\devtools\dopllon-smoke\state\accounts.json` 与 `tool/smoke_minecraft.dart`，
  不触碰用户的正式账号数据）。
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
截图 `home_installed.png`）→ 首页实例行打开每实例设置对话框（截图后取消）→ 下载页（搜索/筛选/版本列表，截图 `download.png`）→ 模组（本地 Mod 管理）
→ 设置（Java / 下载 / 性能 / 通用）→ 外观切换「简体中文」→ 开始游戏（断言
「管理」「离线账户」等并确认无英文碎片，截图 `home_zh.png`）→ 账户页（断言中文文案，
无 `Add account`）→ 返回开始页并点击 `home-launch-button` → 等待
`home-refresh-running`（真实启动游戏）→ `home_running.png`。

本轮日志：

```
Building Windows application... 43.4s
√ Built build\windows\x64\runner\Debug\dopllon.exe
SCREENSHOT accounts.png -> E:\Dopllon-Launcher\docs\screenshots\accounts.png
SCREENSHOT home_installed.png -> E:\Dopllon-Launcher\docs\screenshots\home_installed.png
SCREENSHOT instance_settings.png -> E:\Dopllon-Launcher\docs\screenshots\instance_settings.png
SCREENSHOT mods.png -> E:\Dopllon-Launcher\docs\screenshots\mods.png
SCREENSHOT settings.png -> E:\Dopllon-Launcher\docs\screenshots\settings.png
SCREENSHOT settings_downloads.png -> E:\Dopllon-Launcher\docs\screenshots\settings_downloads.png
SCREENSHOT settings_performance.png -> E:\Dopllon-Launcher\docs\screenshots\settings_performance.png
SCREENSHOT home_zh.png -> E:\Dopllon-Launcher\docs\screenshots\home_zh.png
SCREENSHOT home_running.png -> E:\Dopllon-Launcher\docs\screenshots\home_running.png
00:20 +1: All tests passed!
```

截图通过测试内的 `RepaintBoundary.toImage` 捕获，不使用系统级鼠标/键盘输入。集成测试
使用隔离的 `E:\devtools\dopllon-smoke` 并把 `language` 临时设为 `en`、`javaPath` 指向
Temurin 25；测试结束后非正式数据之外的正式 `%APPDATA%\Dopllon` 未改动。

### Release 构建

```
flutter build windows --release --no-pub
Building Windows application... 128.7s
√ Built build\windows\x64\runner\Release\dopllon.exe
```

本轮 `build/windows/x64/runner/Release/data/app.so`（20:53:52）为新构建；`dopllon_core.dll`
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

## 7. 第五轮补充（2026-12-31 晚）

- **小屏适配**：`main.dart` 用 `screen_retriever` 取主显示器工作区：本机 1366×768 / 工作区
  1366×728 → 默认窗口 1280×680（集成测试截图 1264×671），最小 860×560。旧固定
  1360×860 会把窗口下半截挤出屏幕。宽度 <1080 px 时侧栏收缩为 76 px 图标轨；开始页
  内容宽度 <860 px 时玩家/环境卡改为单列。所有页面仍可纵向滚动。
- **字体**：`buildDopllonTheme` 按语言设置 Windows 原生字体：中文 `Microsoft YaHei UI`，
  英文 `Segoe UI`（回退 `Microsoft YaHei` / `Segoe UI`）；标题改为 `headlineMedium`
  与 w600–700，不再使用超粗标题，界面明显更接近原生桌面程序。
- **下载页**（新增 `download_page.dart`）：真实 `controller.versions` 列表，搜索框 +
  全部/正式版/快照筛选、版本数、安装状态、安装/启动按钮、刷新列表与安装进度/错误。
  集成测试打开该页并截图 `download.png`。
- **本地 Mod 管理**（重写 `mods_page.dart`）：列出所选实例 `mods/` 文件与大小、导入本地
  `.jar`（同名拒绝、不覆盖）、打开 Mod 文件夹、确认后删除单个文件；在线 Mod 搜索与
  加载器安装仍明确未接入。集成测试验证页面标题、导入按钮与实例名并截图 `mods.png`。
- **Microsoft 登录显示名**：内置公开客户端的 Microsoft 注册名是 **Prism Launcher**，
  登录页显示这个名字。账户页新增小字说明与「Microsoft OAuth 客户端」对话框：可填写
  自己在 Azure 注册的公共客户端 ID（启用“允许公共客户端流”）来显示自己的应用名；
  也可用 `DOPLLON_MS_CLIENT_ID`。内置 ID 的行为、回环路径与令牌交换未变——**仍未用
  真实账号完成整条登录链路**；要显示 Dopllon 需要在项目所有者的 Microsoft 账号下注册
  Azure 应用并提供客户端 ID，这一步不能由客户端代码自行完成。
- 本轮重新运行：`flutter analyze` 无问题；Dart 单测 62 passed（带真实 `dopllon_core.dll`）；
  UI 集成测试 1 passed（37.2 s 构建、10 张截图）；Release 构建成功 128.7 s，`app.so`
  20:53:52。C++ 未改，仍 462 checks / 0 failures。
- 第一次 Release 构建因残留 MSBuild / java 进程使 Dart 无法创建 worker 线程
  （`Could not start thread DartWorker: 22`）而失败；停掉残留进程后重跑成功，代码无改动。

## 8. 第六轮：小而美收敛

- **导航精简**：侧栏只保留 GAME 分组的开始游戏 / 下载 / 模组与 LAUNCHER 分组的设置；
  “游戏库”删除（已安装版本与每实例设置直接在开始页）；“账户”不再占导航项，由底部
  账户卡或开始页“管理”进入。`shell.dart` 中已删除 `LibraryPage`、`nav-library`、
  `nav-accounts`，账户页与设置页保留。
- **设置从 7 个分区合并为 5 个**：游戏（内存 + Java 运行时）、下载、性能、外观、关于
  （数据位置 + 关于）。`SettingsSection` 只剩 `game / downloads / performance /
  appearance / about`。设置标题去掉 48 px 圆头像，改为 19 px 线图标 + `titleMedium`
  的紧凑标题；删去 Game 区底部的 `-XX:+UseG1GC · 12 Downloads` 技术摘要。
- **更多直接操作**：开始页每个实例行新增文件夹按钮（直接打开该实例游戏目录）；实例
  设置对话框新增“查看最新日志”，在系统编辑器中打开该实例最新的 `game-<id>-*.log`。
- **统一**：所有页面内容顶部留白统一为 4 px、最大宽度 1100；截图移除 `library.png`，
  当前 10 张。
- **验证**：`dart analyze` 无问题；单次低优先级集成测试 1 passed（43.4 s 构建，10 张
  截图，00:20）。为了不再压这台低配机，**本轮没有重跑 Release 构建**；本轮修改不含
  下载/安装/账户逻辑，所以之前 62 项单测 / 462 C++ checks 的结论仍对应相关代码路径，
  但最新 UI 提交未做 Release 打包。

## 9. 第七轮：首页与侧栏的极简收敛（2026-12-31 晚）

- **开始页只剩一张启动卡**：去掉 `PageHeader` 标题/问候、玩家档案卡（`Manage`/`Offline`/UUID、
  `玩家/环境` 并排卡）、运行环境卡（Java/内存/目录三行）、`Installed versions` 列表与空状态卡。
  现在页面只有一张居中、最大 720 px 的白色边框卡：左侧 118×176 的 Minecraft 人物
  （离线显示 Steve，Microsoft 账户拉取公开皮肤），右侧依次是账户名、`Minecraft 26.4.1`、
  `正式版 · 已安装` 状态、**启动游戏** 蓝色按钮、版本下拉按钮、实例设置图标按钮；
  进度条/错误/缺账户与 Java 提示、运行中状态（带刷新）按需出现在卡片内。
  删除了 `InstanceRow` 与 `_RowMeta`（已无使用处）。
- **侧栏瘦身**：移除左上角 Dopllon 徽标与“Dopllon”名称、GAME/LAUNCHER 分组文字，改为
  开始游戏 / 下载 / 模组、细分隔线、设置；左下角账户卡只保留账户名与账户类型文字，
  不再显示 Minecraft 人物头像（窄图标轨显示普通 person 图标）。`player_skin.dart`
  仍供账户页与首页人物使用。
- **集成测试同步**：原来在首页断言的 Java 25 来源信息移到设置页 Java 区域；中文首页
  断言改为 `Alex` + `离线账户`（来自侧栏文字卡），不再要求 `管理`；`instance-manage-26.4.1`
  实例设置按钮仍在首页启动卡上，流程无需绕路。
- **本轮验证**：`dart format`、`dart analyze` 无问题；单次低优先级集成测试 **1 passed**
  （39.8 s Debug 构建，10 张截图，00:19）。按用户“低配电脑不要压”的要求，
  **本轮没有运行 Release 构建、全量单元测试或 C++ 测试**；最新 UI 尚未打包为 Release。
