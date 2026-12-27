# 第三方组件与素材声明

Dopllon 的**自有源码**以 LGPL-3.0-or-later 发布（见 [LICENSE](LICENSE) 与 [COPYING](COPYING)）。
下列第三方组件、字体、图标与游戏品牌素材保留各自的权利与许可；它们不因被本仓库引用
而改为 LGPL。

## 运行时与构建依赖

- **Flutter / Dart / Material UI**：BSD-3-Clause 及其子组件各自的许可，详见各依赖与
  Flutter SDK 的 `NOTICES`。
- **nlohmann/json**：MIT，见 `native/third_party/nlohmann/LICENSE.MIT`。
- **flutter_svg / vector_graphics / http / crypto / archive / window_manager 等**
  (`pubspec.lock`)：各自在 pub.dev 与包内声明的开源许可；分发二进制时应随 Flutter 的
  `NOTICES` 一并保留。
- Windows 构建使用 Microsoft Visual C++ 运行库与 Windows SDK，受 Microsoft 的许可约束。

## 图标库

### Material Icons（Flutter / Material UI）

- 用途：全部通用界面图标（导航、按钮、列表、提示等）。
- 来源：Flutter 的 `material_ui` 包内置 `Icons` 常量；应用不携带自绘图标字体。
- 许可：Apache 2.0（Material Icons），随 Flutter / Material UI 的分发许可一并保留。

### selfh.st/icons

- 用途：Minecraft 草方块图标（`assets/icons/minecraft.svg`）。
- 作者：selfh.st，https://github.com/selfhst/icons。
- 许可：**CC BY 4.0**，https://github.com/selfhst/icons/blob/main/LICENSE。
- 版权归属：selfh.st/icons 的对应作者。文件未修改，仅通过 Iconify
  (https://iconify.design) 取得。
- 说明：本项目按 CC BY 的要求在此标注作者、来源、许可链接与未修改状态。

### SVG Logos（Gil Barbara）

- 用途：官方 Java 咖啡杯标志（`assets/icons/java.svg`）与 Microsoft 四色标志
  （`assets/icons/microsoft.svg`）。
- 作者：Gil Barbara，https://github.com/gilbarbara/logos。
- 许可：**CC0 1.0**，https://github.com/gilbarbara/logos/blob/master/LICENSE.txt。
- 通过 Iconify 取得；图标本身未修改。Java 是 Oracle 的商标；Microsoft 与 Windows 是
  Microsoft 的商标。本项目与 Oracle、Microsoft 没有关联。

## Minecraft 品牌素材与默认皮肤

- **Minecraft 文字标志**：`assets/branding/minecraft_wordmark.png`，取自英文维基百科
  Minecraft 条目的文件 “Minecraft Logo (higher quality).png”（`upload.wikimedia.org`
  的原始 1024×176 版本）。
- **默认角色渲染**：`assets/skins/steve_body.png`，默认 Steve 皮肤的全身渲染图，取自
  https://mc-heads.net/body/MHF_Steve/200 。
- **权利归属**：Minecraft、Minecraft 标志、默认 Steve 皮肤及其渲染属于 Mojang
  Studios / Microsoft。它们仅用于标识与展示 Minecraft: Java Edition；**不在本项目
  LGPL-3.0-or-later 的授权范围内**，再分发或修改时请自行确认适用的商标与版权要求。
- Dopllon 与 Mojang Studios、Microsoft 没有关联，也未获得其认可。
- 应用自身品牌徽标是项目所有者设计的**蓝色几何折叠徽标**（折叠的立体方块），
  原始文件为 `assets/branding/dopllon_icon_source.png`；`dopllon_logo.png`、
  `dopllon_app_icon.png` 与 `windows/runner/resources/app_icon.ico` 由
  `tool/generate_brand_assets.py` 生成。旧版海豚徽标已全部移除。

## 运行时的第三方数据服务

- 离线账户的角色档案使用随应用分发的默认 Steve 渲染，**不会**因此向第三方发送数据。
- 目前只有 `microsoft` 类型的账户会让 `PlayerSkinRender` 向
  `https://mc-heads.net/body/<UUID>/<size>` 请求公开的皮肤渲染图。该请求只发送
  Minecraft UUID，不发送令牌、密码或登录状态；网络失败时回退到本地默认皮肤。
  离线账户和皮肤站账户当前使用随应用分发的默认 Steve 渲染，不请求第三方渲染服务。
- 版本清单与游戏文件下载直接访问 Mojang 的公开元数据/资源服务（见架构文档）；下载缓存
  只保存在启动器自己的数据目录中。
