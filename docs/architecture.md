# Dopllon 架构

本文档说明 v0.1.0 的实际实现，以及后续功能必须遵守的边界。它不是“理想架构”的许愿单：
文中描述的安装、文件发布、进程隔离与测试均已落到代码中。

## 1. 目标与硬约束

Dopllon 的长期目标是跨平台、开源、以 Material 3 为界面的游戏启动器，不止于
Minecraft。当前里程碑只交付 Minecraft Java 原版的安装与启动。

以下约束优先于功能数量：

1. **不覆盖已有文件。** 启动器只创建缺失的新文件；遇到同名文件只做只读校验，内容不同
   就中止并报告。存档、`options.txt`、资源包、已有 mod、核心 jar 不得被启动器改写。
2. **游戏与启动器生命周期解耦。** 启动器正常退出、崩溃或被结束，都不能终止正在运行的
   游戏。启动器不通过管道、Job Object（在可脱离时）或父进程关系控制游戏。
3. **不可信输入按不可信处理。** 版本 JSON、资源索引、压缩包条目、路径与命令行都做
   边界检查；HTTPS、SHA-1、路径穿越与命令行转义不是可选项。
4. **可扩展但不虚报。** 未实现的功能明确标记为路线图，不用假按钮或假状态。

## 2. 组件总览

```
┌──────────────────────────── Flutter（Dart / Material 3）───────────────────────────┐
│ launcher_controller.dart   状态、安装/启动编排、运行中 PID 轮询（只读）              │
│ ┌──────────────┐ ┌────────────────────┐ ┌─────────────────┐ ┌─────────────────┐ │
│ │ UI 壳层/页面  │ │ LauncherStore      │ │ MojangRepository │ │ JavaDetector    │ │
│ │ shell/pages  │ │ JSON 状态持久化     │ │ 版本清单/版本 JSON │ │ -version 检测    │ │
│ └──────────────┘ └────────────────────┘ └─────────────────┘ └─────────────────┘ │
│ ┌──────────────────────────┐ ┌──────────────────────┐ ┌────────────────────────┐ │
│ │ MinecraftInstaller       │ │ DownloadManager       │ │ MinecraftLauncher      │ │
│ │ 安装流水线、资源展开、收尾 │ │ 缓存/暂存/校验/限流重试 │ │ 构建请求、启动、写日志  │ │
│ └──────────────────────────┘ └──────────────────────┘ └────────────────────────┘ │
│ ffi/dopllon_core.dart（C ABI 投影；类型化模型）                                  │
└──────────────────────────────────────┬──────────────────────────────────────────┘
                                       │ C ABI，JSON in/out，堆字符串由 dopllon_free 释放
┌──────────────────────────────────────┴──────────────────────────────────────────┐
│ C++20 核心（dopllon_core.dll / .so / .dylib）                                    │
│ api.cpp：C ABI、错误封装       md5.cpp：离线 UUID v3                              │
│ minecraft.cpp：规则、库解析、安装计划、启动 argv（纯函数，无网络、无磁盘写入）       │
│ process.cpp：无覆盖发布、独立进程启动、PID 存活探测（操作系统边界）                 │
└──────────────────────────────────────────────────────────────────────────────────┘
```

职责切分如下：

- **C++ 核心**处理确定性逻辑与操作系统边界：规则、classpath、占位符、UUID、无覆盖发布、
  启动进程与存活检查。核心不访问网络，也不实现下载重试或 UI 文案。
- **Dart 服务**处理异步 I/O 与流程编排：Mojang 请求、流式下载、哈希校验、资源索引展开、
  Java 检测、状态持久化。
- **Flutter 状态/界面**只依赖 Dart 模型，不直接拼装 Minecraft 命令行或接触 Mojang 协议
  细节。

## 3. 数据目录与所有权

`AppPaths` 是唯一决定路径的地方。默认根目录：

| 平台 | 根目录 |
| --- | --- |
| Windows | `%APPDATA%\Dopllon` |
| macOS | `~/Library/Application Support/Dopllon` |
| Linux | `$XDG_DATA_HOME/dopllon` 或 `~/.local/share/dopllon` |

`DOPLLON_DATA_DIR` 可覆盖根目录，用于隔离测试与冒烟。

```
<root>/
  minecraft/                         # 隔离的“实例目录”；不是用户的 .minecraft
    versions/<id>/<id>.json|.jar
    libraries/...
    assets/indexes/*.json
    assets/log_configs/*
    assets/objects/<prefix>/<sha1>
    saves/ mods/ ...                 # 将来由游戏自身正常创建/写入，启动器不改
  natives/<id>/...                   # 旧式 native jar 的解压目标（启动器所有）
  state/
    settings.json
    accounts.json
    installed.json
    running.json
    manifests/<id>.json              # 安装清单，供未来安全卸载/修复使用
  cache/downloads/<sha1>.bin         # 校验通过的下载缓存
  tmp/                               # 发布前的临时文件；启动器所有
  logs/game-<id>-<time>.log          # 游戏 stdout/stderr 的追加日志
  runtimes/                          # 可选的 Java 运行时位置（当前只扫描）
```

**为什么实例在数据目录内？** 这是“不修改已有游戏文件”最容易验证的形式：Dopllon 的写入
范围与用户已有的 `.minecraft` 完全分离。代价是首版不能直接导入已有实例；这属于路线图。

`state/manifests/<id>.json` 记录每个游戏相对路径、SHA-1、大小、kind 与 native 解压文件。
当前没有“卸载”入口；记录清单是为了将来只在文件内容仍与清单一致时删除启动器自己创建的
文件，而不是删除用户改过的文件。

## 4. C ABI

公开声明的权威来源是 [`native/include/dopllon/core.h`](../native/include/dopllon/core.h)。
所有返回 `char*` 的函数返回 UTF-8 JSON，成功为 `{"ok": true, ...}`，失败为
`{"ok": false, "error": {"code": "...", "message": "..."}}`。调用方用 `dopllon_free` 释放；
`version` 指向静态字符串，不释放。

| 函数 | 作用 | 不做什么 |
| --- | --- | --- |
| `dopllon_core_version` | 核心语义版本 | — |
| `dopllon_offline_account(username)` | 校验玩家名，计算 `MD5("OfflinePlayer:"+name)`，设置 UUID v3 variant/version 位 | 不访问网络、不决定账户存储方式 |
| `dopllon_plan_minecraft(version_json, request_json)` | 规则过滤、安装下载计划、classpath 集合、javaMajor、natives 提取规则 | 不下载、不读写文件 |
| `dopllon_build_minecraft_launch(version_json, request_json)` | 解析继承外版本 JSON、构建 JVM/game argv、替换占位符、加入日志参数、返回 javaMajor | 不启动 Java |
| `dopllon_start_process(request_json)` | 独立进程启动，重定向输入/输出到 NUL/日志，返回 PID | 不等待、不捕获输出、不建立管道 |
| `dopllon_process_alive(pid)` | 只读探活 | 不向进程发信号、不终止进程 |
| `dopllon_publish_new_file(source, destination)` | 不覆盖目标地原子发布新文件；成功后消费 `source` | 不删除或覆盖已有目标 |

### 4.1 规则引擎

`minecraft.cpp` 实现 Mojang 客户端版本 JSON 的规则语义：

- `rules` 存在时默认不允许；按顺序遍历，最后一个匹配规则决定 `allow`/`disallow`。
- 一个规则中的 `os.name`、`os.arch`、`os.version`（ECMAScript 正则）与 `features`
  必须同时匹配。
- 特性（`has_custom_resolution`、`is_demo_user` 等）未给出即为 `false`；窗口尺寸请求会
  打开 `has_custom_resolution` 并补全 `resolution_width/height`。
- 架构名归一化：`amd64`/`x86_64` → `x64`，`aarch64` → `arm64`，`x86` 保持 `x86`。
- 支持旧式 `natives` + `classifiers` 选择（`${arch}` → 32/64）与 `extract.exclude`；
  现代把 native jar 当作普通 artifact 放进 classpath 的格式也支持。
- 不支持的元数据会显式失败：`inheritsFrom` → `unsupported_version`；仅有 `name` 的
  旧库格式 → `unsupported_version`；无 SHA-1、无 URL、非法相对路径 → `invalid_version`
  或 `unsafe_path`。

### 4.2 启动参数

启动构建以 `arguments.jvm` / `arguments.game` 为准，缺失时回退到旧式
`minecraftArguments` 并提供默认 JVM 参数。占位符按变量表一次替换（不做递归替换），包括
`classpath`、`classpath_separator`、`natives_directory`、`library_directory`、
`game_directory`、`assets_root`、`assets_index_name`、`auth_player_name`、`auth_uuid`
（去连字符）、`auth_access_token`、`auth_session`、`clientid`、`auth_xuid`、`user_type`、
`user_properties`、`version_name/type`、`launcher_name/version`、分辨率与 quick-play
占位符。记忆参数固定放在最前：`-Xms256M`、`-Xmx<memoryMb>M`；用户自定义 JVM 参数在
末尾，因此可覆盖它们。

`classpath` 顺序为元数据中允许的库（仅 `classpath == true` 的条目），最后添加客户端 jar。
旧式 native classifier jar 只在 `nativesJars` 中返回供解压，不进入 classpath。

## 5. 安装流水线

`LauncherController.installTarget` → `MinecraftInstaller.install`：

1. **获取元数据。** `MojangRepository` 只允许 HTTPS 且 host 非空的 URL；先拿版本清单，
   再拿目标版本的 JSON。JSON 解析失败或版本 id 不一致都停止。
2. **C++ 安装计划。** 传入当前系统的 `os` 与空 features；C++ 返回带 kind 的 artifacts：
   `versionJson`、`version`、`assetIndex`、`library` / `libraryNative`、`loggingConfig`，
   以及 assetIndex 路径、resourcesBaseUrl、javaMajor 与旧式 natives 提取规则。
3. **版本 JSON 落盘。** 如果 `versions/<id>/<id>.json` 已存在，只做语义比较；不同就抛
   `DownloadConflictException`，不写。缺失则在目标文件所在目录写 `.dopllon-version-*`
   临时文件，再调用 `publishNewFile`（发布后 finally 清理临时文件）。
4. **核心文件。** 下载 78 个左右的文件（客户端、库、资源索引、日志配置），经缓存 →
   暂存 → 发布。已存在且校验通过的文件被跳过，并计入 skipped。
5. **资源索引展开。** 读取已下载的 `assets/indexes/<id>.json`，校验每个对象 hash 为
   40 位小写十六进制，构造 `assets/objects/<前2位>/<hash>` 任务与
   `https://resources.download.minecraft.net/...` 地址；相同 hash 的重复对象只下一次。
   当前 26.4.1 索引为 5404 个对象、约 463 MB。
6. **旧式 natives。** 若计划里有 legacy native jar：用 `archive` 解码 ZIP，拒绝绝对路径、
   反斜杠、空段、`.`、`..`；应用 `extract.exclude`；写到 `<root>/natives/<id>/`。
   目标已存在时按 SHA-1 比较，不同就冲突。现代版本此列表为空，native jar 在 classpath 上。
7. **安装记录。** 写 `state/manifests/<id>.json`（文件清单）并返回
   `InstalledInstance`；控制器再持久化 `state/installed.json`。

### 5.1 下载缓存、暂存与发布

`DownloadManager` 的实际步骤：

1. 去重并校验任务：相对路径必须安全、SHA-1 必须是 40 位十六进制、URL 仅允许
   http/https 且 host 非空。之后不允许出现路径穿越。
2. **只读预检**：目标已存在则校验大小与 SHA-1；一致计为 skipped，不一致立刻抛
   `DownloadConflictException`，不碰文件。
3. 下载到 `<root>/cache/downloads/<sha1>.bin`：先写 `.part.<nonce>`，流式算 SHA-1，
   大小与摘要都正确后才改名为正式缓存条目。缓存文件本身也位于启动器数据目录。
4. 从缓存复制到**目标文件同级的** `.dopllon-stage-<sha>-<ts>-<n>.part`（不再落在数据
   目录），校验通过后调用 C ABI `dopllon_publish_new_file`；`finally` 删除暂存。Windows
   先用 `MoveFileExW` 且不带 REPLACE_EXISTING / MOVEFILE_REPLACE_EXISTING 标志；若返回
   `ERROR_NOT_SAME_DEVICE`（跨卷，错误 17 — 旧实现把暂存放在 C: 盘而目标可能在 E: 盘
   时就会失败），回退为 `CopyFileW(src, dst, TRUE)`（`bFailIfExists=TRUE`，绝不覆盖）
   成功后 `DeleteFileW(src)`。POSIX 用 `link` + `unlink`（无硬链接/`EXDEV` 的文件系统
   退回 `O_CREAT|O_EXCL` 复制）。任何情况下已存在的目标都不会被替换；并发出现的文件会
   使发布失败并转成冲突提示。旧式 natives 解压也改在目标目录内的 `.dopllon-native-*`
   临时目录，完成后清理。
5. 默认并发 12 个 worker（`maxConcurrency` 可变，设置范围 1–32）；最大重试次数取自
   `AppSettings.downloadRetries`（默认 3，+1 次尝试；0–8 可调）。网络超时、连接中断、
   TLS 握手失败、408/429/5xx 与摘要/大小不符会重试，退避 0.5 / 1 / 2 秒；非重试错误
   （如 404）立刻失败；worker 遇到错误后不再领取新任务，等在途任务结束再抛出首个错误。
   `LauncherController` 在设置更新后把 `retryAttempts` / `maxConcurrency` 写入共享的
   `DownloadManager`，下一批文件生效。
6. `onProgress` 是同步回调；控制器把高频进度合并为约 100ms 一次 UI 通知。

两条下载源特例：BMCLAPI 不镜像 `piston-data.mojang.com/v1/objects/...` 的 log4j
配置对象（直接请求会得到 404），因此 `DownloadSourceUrls.rewriteFor` 对
`kind == 'loggingConfig'` 保留 Mojang 官方 HTTPS URL（仍按元数据 SHA-1 校验），
其余核心文件照常走所选源；文件级 `rewrite` 逻辑不变。Microsoft 一键登录的内置公开
客户端 ID 只注册了根路径回环回调（`http://localhost:<port>/`），`MicrosoftLoopbackAuth.redirectPath`
的默认值因此是 `/`，此前 `/auth/callback` 会触发 Microsoft 的 `invalid_request`。

### 5.2 崩溃语义

- 下载过程中崩溃：最坏留下目标目录同级的 `.dopllon-*` 暂存或缓存 `.part` 文件；目标
  游戏目录不会出现“已发布但不完整”的正式文件。
- 发布前崩溃：目标文件要么不存在，要么之前就存在；不会出现“截断的新文件”。
- 核心文件完成、资源未完成时崩溃：没有 `installed.json` 记录；再次点击安装会预检并
  跳过已校验文件，继续补齐。C++ 测试与下载测试覆盖了“已有文件不覆盖”。
- 写 `state` JSON 使用临时文件 + rename（失败时短暂删旧再 rename 的降级仅作用于状态
  文件）。状态损坏会改名为 `.corrupt-<timestamp>` 后继续，不让启动失败。

## 6. 启动流水线

`LauncherController.launchInstance` 的顺序：

1. 拒绝正在安装或已有运行中实例的情况；启动前只读探活一次，清掉已退出的陈旧 PID。
2. 读取实例与活动账户；按每实例覆盖的 `javaPath`（若与已检测运行时匹配）→ 全局指定
   → 按 `instance.javaMajor` 匹配的顺序选 Java（见 §7）。内存取
   `instance.launchOptions.memoryMb ?? settings.memoryMb`；工作目录取每实例自定义目录，
   没有则用记录/计算的 `gameDir`。
3. `MinecraftLauncherService` 读取 `versions/<id>/<id>.json`；不存在、损坏、缺客户端
   jar/game 目录时明确失败。**此路径不回退去改任何游戏文件。**
4. 调用 C++ `dopllon_build_minecraft_launch`：传入工作目录、assetsDir、librariesDir、
   nativesDir、clientJar、可选 loggingConfigPath、离线账户（name/uuid/accessToken `0`/
   userType `legacy`）、memoryMb、launcherName/version、os。核心返回 `javaMajor`、
   `classpath`、`arguments`；Java 主版本不足则停止。
5. 日志路径为 `<root>/logs/game-<id>-<timestamp>.log`。调用 C++ `dopllon_start_process`。
6. 成功会立刻返回 PID；控制器写 `state/running.json`，更新实例 `lastPlayedAt`，启动
   2 秒周期的 **只读** 存活轮询。探活失败只清运行状态并取消定时器。
7. `LauncherController.dispose` 仅取消定时器、关闭 HTTP 客户端；没有停止游戏的 API。

### 6.1 Windows 进程启动细节（`native/src/process.cpp`）

- `CreateProcessW`，不经过 shell；参数按 Windows 命令行引号规则转义（处理引号前反斜杠
  加倍与末尾反斜杠）。
- 初始 flags：`CREATE_NEW_PROCESS_GROUP | CREATE_NO_WINDOW |
  CREATE_UNICODE_ENVIRONMENT`，并先尝试 `CREATE_BREAKAWAY_FROM_JOB`。若因
  `ERROR_ACCESS_DENIED` 被拒，则去掉该标志再试一次：正常桌面启动不在 Job 内，不受
  影响；如果外部宿主用不允许 breakaway 的 Job 强制包含启动器，操作系统本身不允许子
  进程脱离，这是该环境的边界。
- 使用 `STARTUPINFOEXW` + `PROC_THREAD_ATTRIBUTE_HANDLE_LIST`，只显式继承三个句柄：
  stdin 指向 NUL，stdout 与 stderr 分别指向同一日志文件的追加句柄。日志文件以
  `FILE_APPEND_DATA | GENERIC_WRITE | SYNCHRONIZE` 打开，共享读/写/删除。
- `bInheritHandles = TRUE` 但句柄列表限制继承面；不创建匿名管道，不创建 Job。
- 返回后关闭 `hProcess` / `hThread`；子进程继续运行。`dopllon_process_alive` 仅用
  `OpenProcess(SYNCHRONIZE | PROCESS_QUERY_LIMITED_INFORMATION)`、
  `WaitForSingleObject(..., 0)` 与 `GetExitCodeProcess` 判断；不调用任何终止 API。

POSIX 分支为 `pipe` + 两次 `fork` + `setsid`，孙进程重定向 stdin/stdout/stderr 到
`/dev/null` 与日志后 `execv`，中间进程把 PID 通过 CLOEXEC 管道交出并退出；启动器只
返回孙进程 PID。该分支尚未在 Linux/macOS 上实测。

### 6.2 为什么这能承受启动器崩溃

- 子进程没有父进程退出即终止的语义（Windows 默认如此；POSIX 经 `setsid` 且被 init/
  subreaper 接管）。
- 没有依赖于启动器进程的 stdio 管道 / socket；日志句柄已继承进子进程。
- 唯一的父子联系是启动器持有的状态文件和周期探活，二者都只读。
- 控制器没有“退出时结束游戏”的路径。`dispose` 只清理自身资源。

## 7. Java 环境检测

`JavaDetector` 只读路径并运行候选可执行文件的 `-version`（5 秒超时）：

1. 设置里明确保存的 `javaPath`（可为 `java`/`java.exe`、`bin` 目录或 Java 主目录；
   `javaw.exe` 会映射到同目录的 `java.exe`）。
2. `<root>/runtimes/**`（当前只扫描；未来自动准备的运行时也放这里）。
3. `JAVA_HOME`。
4. `PATH` 各目录下的 Java。
5. 常见供应商目录：Windows 的 Program Files / Program Files (x86) / LocalAppData
   下 Java、Eclipse Adoptium、Microsoft、Zulu、BellSoft、Amazon Corretto、Semeru、
   OpenJDK；macOS 的 `/Library/Java/JavaVirtualMachines` 等；Linux 的 `/usr/lib/jvm` 等。

从输出中匹配 `version "..."`：`1.x` 取次版本号，其余取开头数字（支持 `21-ea` 之类）。
结果按路径去重；显示主版本、版本串、来源与可执行文件路径。`javaForMajor(required)`
先返回精确主版本匹配（若有手动固定且匹配则优先）；否则手动固定且更高则用它；再否则选
最接近的更高主版本；低于要求或没有时返回 null。

当前**不下载 Java**。启动器不会修改 Java 安装或环境变量。

## 8. 安全与隐私

- **传输**：Mojang 元数据与版本 JSON 要求 HTTPS；资源条目 URL 由下载计划校验 scheme；
  资源基础 URL 也要求 HTTPS。`HttpClient` 支持 `HTTP(S)_PROXY` 环境变量（经
  `HttpClient.findProxyFromEnvironment`），尚无图形化代理设置。
- **完整性**：客户端、库、日志配置、资源索引与全部资源对象都带预期 SHA-1；下载先落
  缓存，只有大小/摘要通过才发布；现有文件只读校验。
- **路径**：C++ 核心只接受安全相对路径（无绝对路径、反斜杠、冒号、`.`、`..`、空段）；
  版本 id 与资产索引 id 只作安全路径段；下载目标根固定为实例目录；native ZIP 条目
  额外过滤并拒绝穿越。
- **写入**：无覆盖发布；日志/状态/缓存/临时目录均为启动器数据目录；实例不指向用户的
  `.minecraft`。
- **命令**：仅通过 `CreateProcessW` 传 argv 列表（不经过 shell）；Windows 引号规则；
  所有参数拒绝内嵌 NUL；核心没有 `system`/`popen` 调用。
- **账户隐私**：支持离线、Microsoft 与皮肤站 / Yggdrasil 三类账户。离线账户保存玩家名
  与本地 UUID，不向 Mojang 发送。开始页皮肤渲染对离线账户和皮肤站账户只读取随应用
  打包的默认 Steve 图，不产生网络请求；目前仅 `microsoft` 类型的账户向公开的
  `mc-heads.net` 渲染端点发送 UUID（不带令牌），失败回退到默认图。Microsoft 与皮肤站
  的访问 / 刷新令牌及 XSTS 相关材料只存在系统凭据库（当前 Windows 实现通过 `win32`
  FFI 直接调用 Windows Credential Manager；macOS Keychain 与 Linux libsecret 尚未
  实现，相应平台会明确失败），不进入 `state/*.json`、日志或 README。密码只用于当次
  Yggdrasil 登录请求，不保存。
- **更新/分发**：尚未实现自动更新、代码签名与可复现构建；这些进入路线图而不是当前
  安全承诺。

## 9. 可扩展性与“不止 Minecraft”

当前实现刻意保持以下切缝，方便后续把 Minecraft 作为第一个 `GameProvider` 而不是
唯一游戏：

- C++ 中 Minecraft 逻辑位于独立文件/命名空间 `dopllon::minecraft`；核心 API 名称带
  `minecraft` 前缀，不把具体游戏概念硬塞进通用进程/发布 API。
- Dart 侧 `DownloadManager`、`JavaDetector`、`LauncherStore`、`LauncherController` 的
  状态与安装动作已经按“实例 + 账户 + 运行时 + 运行中状态”建模；Minecraft 专属内容
  集中在 `MinecraftInstaller` / `MinecraftLauncherService` / Mojang 模型。
- 未来 `GameProvider` 的最小契约（计划中，尚未写接口）：`id`、`detectLocalVersions`、
  `planInstall`、`resolveLaunch`、`requiredRuntimes`、`resolveAccount`。UI 与控制器
  将改为依赖该契约；具体 provider 负责自己的元数据与规则。
- Mod 平台（Modrinth 等）是安装在实例上的“内容附加层”，不是另一套启动器。它必须复用
  同一实例目录、文件清单、无覆盖发布与运行中锁定。

## 10. 失败模式与保证

| 场景 | 行为 | 是否改已有游戏文件 |
| --- | --- | --- |
| 目标已有同内容文件 | 校验通过并跳过 | 否（只读） |
| 目标已有不同内容文件 | `DownloadConflictException`，安装中止，给出路径 | 否 |
| 下载到一半启动器崩溃 | 只留下数据目录中的临时/缓存文件；重新安装会校验并续补 | 否 |
| 元数据含 `../`、绝对路径或坏 SHA-1 | C++ 返回 `unsafe_path` / `invalid_version`，不下载 | 否 |
| 版本带 `inheritsFrom` | 返回 `unsupported_version`，不安装 | 否 |
| 游戏运行中尝试安装 | 控制器拒绝并说明原因 | 否 |
| 启动器崩溃/退出 | 游戏子进程继续运行，日志句柄仍有效 | 游戏自身写入照常 |
| 启动器重启时游戏仍在跑 | 读取 `running.json` 并探活，展示“运行中”，禁止重复安装/启动 | 否 |
| Java 版本不足/没有 | 启动前报错，指引设置页选择/安装 Java | 否 |
| 游戏自己退出 | 2 秒轮询内探活失败 → 清 `running.json` 与定时器 | 否 |

## 11. 测试与验证

- **C++**：`native/tests/core_tests.cpp`，**462 项断言**；fixture 为当前 Mojang 正式版
  JSON。覆盖离线 UUID 参考向量、真实清单安装计划、合成规则/库/特性/窗口、启动参数、
  继承版本与路径穿越拒绝、不覆盖发布（含 Windows 跨卷回退，自动选不同卷序列号的卷）、
  真正启动一个独立子进程并等待它自行退出。
- **Dart/Flutter 单元与集成测试**：`test/models_test.dart`（模型、设置、清单缓存、
  Java 版本解析）；`test/settings_source_test.dart`（下载源、路径与隔离布局、旧记录
  兼容）；`test/l10n_settings_test.dart`（语言解析、性能字段、每实例选项、新隔离布局）；
  `test/loopback_auth_test.dart`（回环 OAuth+PKCE、授权码交换，6 项）；`test/auth_test.dart`
  （Microsoft 设备代码、Xbox / XSTS / Minecraft 交换、刷新、过期与错误、Yggdrasil 登录
  与 authlib-injector 校验，共 25 项）；`test/windows_vault_test.dart`（真实 Windows
  Credential Manager 读写、覆盖与删除）；`test/download_manager_test.dart` 使用本地 HTTP
  服务与真实 `dopllon_core.dll`，覆盖下载→校验→发布、重复跳过、已有文件冲突、坏摘要
  不落目标、路径穿越、不同卷的目标（共 5 项）。本轮 Dart/Flutter 测试合计 **62 项**。
  `integration_test/app_smoke_test.dart` 驱动真实桌面应用走账户→首页→每实例
  设置→下载页→模组→设置（含下载、性能）→切换中文并检查首页/账户页→启动的流程，并导出 10 张
  UI 截图（需预置冒烟实例与 Java）。
- **真实冒烟**：`tool/smoke_minecraft.dart --install-only` 在独立数据目录完整下载当前
  正式版 26.4.1（5483 个受管文件、约 618 MB），`--launch-only` 以离线账户启动独立
  Java 进程。具体结果与限制见 `docs/verification.md`。
- **界面**：本轮集成流程从真实 Windows 应用走账户→首页（含玩家皮肤档案）→每实例
  设置→下载页→模组→设置（游戏/Java、下载、性能、外观）→切中文（断言中文首页、
  账户页且没有遗留英文标签）→启动，并导出十张截图。界面与图标规则见 `docs/design.md`。

## 12. 当前已知缺口

- 继承式版本与加载器（Fabric/NeoForge 等）未支持；`inheritsFrom` 会被明确拒绝。
- 没有卸载/修复：清单已写，但清理逻辑需要额外的“仅删除清单且内容一致的文件”设计与测试。
- Java 不自动下载；仅检测与手动指定。
- Linux/macOS 只有 POSIX 核心代码和 Flutter 脚手架，未构建/实机验证；移动端未开始。
- UI 已支持 English / 简体中文并可在设置中切换（`AppStrings`；`system` 跟随平台，
  非中文平台默认英文）；其它语种未接入。无代理图形设置、无自动更新/代码签名。
- 版本隔离按版本 ID 使用 `<游戏根目录>/versions/<versionId>/.minecraft/`；支持每实例
  覆盖内存、Java、工作目录与隔离方式、打开游戏文件夹；尚无多实例重命名、“创建实例/
  复制实例”或迁移已有实例的界面。新隔离实例的完整下载/启动尚未做真实端到端验证；
  关闭隔离时仍使用共享游戏根目录。
- Microsoft（回环浏览器一键登录 + 设备代码回退；内置公开客户端 ID）与皮肤站/Yggdrasil
  登录服务、UI 与 Windows 凭据库已实现并通过 Mock / 回环单元测试，真实账号登录进入
  服务器仍待发布前验证。Mod 网络与安装代码尚未实现。

## 13. 许可证与第三方

自有源码采用 LGPL-3.0-or-later；见仓库根目录 `LICENSE` 与 `COPYING`。第三方
`nlohmann/json` 为 MIT，许可证随 `native/third_party/nlohmann/LICENSE.MIT` 保存。
通用界面图标使用 Flutter / Material 3 的 Material Icons（Apache 2.0）；历史 Phosphor
字体已移除。`selfh.st/icons` 的 Minecraft 草方块为 CC BY 4.0；SVG Logos 的 Java /
Microsoft 图标为 CC0 1.0。应用徽标为项目所有者提供的蓝色几何折叠徽标。
Minecraft 文字标志、默认 Steve 皮肤与游戏品牌属于 Mojang Studios / Microsoft，不在
本项目 LGPL 授权范围内。完整声明见 `THIRD_PARTY_NOTICES.md`。Flutter 生成的平台
脚手架保留其原始许可与 NOTICES。

## 14. 界面层速览

- `lib/src/ui/shell.dart`：简洁壳层。白色分组侧栏（Dopllon 徽标与名称、GAME /
  LAUNCHER 分类、开始游戏 / 下载 / 模组 / 设置、底部当前账户卡进入账户页），
  ≥1080 px 为 232 px 展开侧栏，窄窗口收缩为 76 px
  图标栏；右侧是 42 px 干净标题栏（空白拖动区、主题/帮助与窗口按钮），下方直接是
  纯 `surface` 背景，没有页面光晕。与开始页重复的“概览”和“游戏库”已删除；
  账户也不占侧栏导航项。
- `lib/src/ui/theme.dart`：以海洋蓝 `0xFF1469E8` 为唯一强调色，`primaryContainer`
  用极浅蓝；其余是中性灰蓝 surface / outline。不启用 vibrant，不使用紫/粉装饰色。
  卡片 16 px、输入 8 px、对话框 16 px、按钮 10 px 圆角；没有装饰性渐变或彩色阴影。
- `lib/src/ui/pages/home_page.dart`：可滚动简洁首页——白色边框启动卡片（Minecraft
  图标块、22 px 版本标题、一行版本/安装/Java/上次启动信息、蓝色启动按钮和版本下拉）；
  并排的白色玩家卡片（浅灰皮肤底板、账户名与一行类型/验证/皮肤说明）与运行环境卡
  （Java、内存、游戏目录）；已安装版本列表与空状态；启动结果由控制器管理，UI 不
  持有 Java 进程对象。窄窗口自动改为单列。
- `lib/src/ui/pages/download_page.dart`：独立下载页。读取 `controller.versions`
  渲染可搜索、可筛选（全部/正式版/快照）的版本列表，显示安装状态与日期，未安装行
  提供“安装”（会先选择目标再调用 `installTarget`），已安装行提供“启动”；顶部显示
  安装进度/错误。安装仍完全走既有的校验、无覆盖发布与跨卷回退流程。
- `lib/src/ui/pages/mods_page.dart`：本地 Mod 管理（所选实例 `mods/` 目录）。列出
  `.jar` 文件名与大小、导入本地文件（同名拒绝）、打开文件夹、确认后删除单个文件；
  不进行网络下载，也没有加载器安装的假入口。
- `lib/main.dart`：启动时用 `screen_retriever` 读取主显示器工作区，窗口限制为工作区
  内（1366×768 屏默认 1280×680，最小 860×560），避免旧 1360×860 窗口超出笔记本屏幕。
- `lib/src/ui/theme.dart` 的 `buildDopllonTheme` 接受界面语言：Windows 上中文用
  `Microsoft YaHei UI`、英文用 `Segoe UI`；并保留 `Microsoft YaHei` 回退。
- `lib/src/ui/pages/settings_page.dart`：设置合并为 5 个分区：游戏（内存 + Java）、
  下载、性能、外观、关于（数据位置 + 关于）；“下载”分区提供官方源 / BMCLAPI 分段
  切换、系统目录选择、恢复默认与
  版本隔离开关；“性能”分区提供 GC、大页、窗口大小、全屏、启动确认、退出提醒、下载
  并发/重试、Microsoft 登录方式与语言入口，并标明作用范围。
- `lib/src/ui/instance_dialog.dart`：每实例设置对话框（内存、Java、工作目录、隔离方式、
  打开游戏文件夹、查看最新日志），通过 `LauncherController.updateInstanceOptions`
  原子保存。开始页的实例行还直接提供文件夹按钮。
- `lib/src/ui/pages/accounts_page.dart`、`lib/src/ui/dialogs.dart`：账户页与各登录 /
  离线账户 / 版本选择 / Java 路径对话框，包含 Microsoft 回环浏览器一键登录（默认）、
  设备代码回退（打开浏览器、复制代码、取消/超时/错误）、皮肤站 Yggdrasil 表单，以及
  「Microsoft OAuth 客户端」对话框（填写自己 Azure 应用的客户端 ID，替换内置公开
  客户端在登录页显示的 Prism Launcher 名称）。
- `lib/src/l10n/app_strings.dart`：English / 简体中文字符串表与语言解析；
  `lib/src/services/auth/microsoft_loopback_auth.dart`：本机回环 OAuth + PKCE。
- `lib/src/ui/widgets/minecraft_visuals.dart`、`player_skin.dart`：官方 Minecraft
  标志、真实图标、实例列表行与角色皮肤卡；UI 只读取账户与实例模型。
- `lib/src/ui/widgets/material_icons.dart`、`dopllon_icons.dart`：Material Icons
  映射及其兼容 shim（全部界面使用内置 Material 图标，不依赖 Phosphor 字体）。
