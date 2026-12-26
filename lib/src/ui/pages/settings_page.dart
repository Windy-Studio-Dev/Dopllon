// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../widgets/dopllon_icons.dart';

import '../../app_version.dart';
import '../../error_text.dart';
import '../../models/models.dart';
import '../../state/launcher_controller.dart';
import '../dialogs.dart';
import '../settings_sections.dart';
import '../widgets/common.dart';
import '../widgets/minecraft_visuals.dart';
import '../widgets/settings_tab_bar.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.controller,
    required this.section,
    required this.onSelectSection,
  });

  final LauncherController controller;
  final SettingsSection section;
  final ValueChanged<SettingsSection> onSelectSection;

  Future<void> _setJava(BuildContext context, String? path) async {
    try {
      await controller.setJavaPath(path);
      if (context.mounted) {
        showAppSnackBar(
          context,
          path == null ? '已切换为自动选择 Java。' : '已选择该 Java 运行时。',
        );
      }
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, describeError(error), error: true);
      }
    }
  }

  Future<void> _manualJava(BuildContext context) async {
    final changed = await showManualJavaDialog(context, controller);
    if (changed && context.mounted) {
      showAppSnackBar(context, 'Java 路径已更新。');
    }
  }

  Future<void> _copy(BuildContext context, String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      showAppSnackBar(context, '已复制$label。');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final runtimes = controller.javaRuntimes;
    final detected = controller.configuredRuntime;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(40, 28, 40, 48),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PageHeader(title: '设置', subtitle: 'Java、游戏、外观与数据位置'),
              const SizedBox(height: 18),
              SettingsTabBar(section: section, onSelected: onSelectSection),
              const SizedBox(height: 20),
              if (section == SettingsSection.java) ...[
                // --------------------------------------------------------- Java
                SurfaceCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const BrandIconTile(
                            brand: 'java',
                            size: 46,
                            iconSize: 27,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Java 环境',
                                  style: TextStyle(
                                    color: scheme.onSurface,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '检测只读取路径并运行 java -version，不会下载或改动 Java',
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 12.5,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          OutlinedButton.icon(
                            onPressed: controller.javaDetecting
                                ? null
                                : () => controller.refreshJava(),
                            icon: controller.javaDetecting
                                ? const Spinner(size: 15)
                                : const Icon(
                                    DopllonIcons.arrowClockwise,
                                    size: 18,
                                  ),
                            label: Text(
                              controller.javaDetecting ? '检测中…' : '重新检测',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      if (controller.javaError != null) ...[
                        Text(
                          '检测时出现问题：${controller.javaError}',
                          style: TextStyle(
                            color: scheme.error,
                            fontSize: 12.5,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (controller.javaDetecting && runtimes.isEmpty)
                        Row(
                          children: [
                            const Spinner(size: 17),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Text(
                                '正在检查 JAVA_HOME、PATH、启动器运行时目录与常见安装位置…',
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 13,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        )
                      else if (runtimes.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD68A14)
                                .withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color(0xFFD68A14)
                                  .withValues(alpha: 0.22),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                DopllonIcons.warning,
                                color: Color(0xFFD68A14),
                                size: 21,
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Text(
                                  '没有检测到可用的 Java。请安装适合所玩 Minecraft 版本的 Java，'
                                  '然后点击“重新检测”；也可以手动指定 java 可执行文件或主目录。',
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 12.5,
                                    height: 1.55,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else ...[
                        _SelectionRow(
                          selected: controller.settings.javaPath == null,
                          title: '自动选择最合适的 Java',
                          subtitle:
                              '按游戏版本要求优先匹配主版本，例如需要 Java 25 时优先使用 Java 25。',
                          trailing: const StatusPill('推荐', dense: true),
                          onTap: () => _setJava(context, null),
                        ),
                        const SizedBox(height: 4),
                        for (final runtime in runtimes) ...[
                          _SelectionRow(
                            selected:
                                detected?.executablePath ==
                                runtime.executablePath,
                            title: 'Java ${runtime.major} · ${runtime.version}',
                            subtitle:
                                '${runtime.source} · ${runtime.executablePath}',
                            trailing:
                                detected?.executablePath ==
                                    runtime.executablePath
                                ? Icon(
                                    DopllonIcons.checkCircle,
                                    color: scheme.primary,
                                    size: 21,
                                  )
                                : null,
                            onTap: () =>
                                _setJava(context, runtime.executablePath),
                          ),
                          const SizedBox(height: 4),
                        ],
                        if (controller.configuredJavaMissing) ...[
                          const SizedBox(height: 6),
                          Text(
                            '已保存的手动 Java 路径当前不可用：${controller.settings.javaPath}。'
                            '启动时已回退到自动选择；也可以重新选择或重新指定路径。',
                            style: TextStyle(
                              color: const Color(0xFFD68A14),
                              fontSize: 12.5,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ],
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          TextButton.icon(
                            onPressed: () => _manualJava(context),
                            icon: const Icon(DopllonIcons.folderOpen, size: 18),
                            label: const Text('手动指定 Java 路径'),
                          ),
                          Text(
                            '修改后的 Java 会在下次启动游戏时生效。',
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
              ],
              if (section == SettingsSection.game) ...[
                // ------------------------------------------------------- Memory
                SurfaceCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SettingHeading(
                        icon: DopllonIcons.cpu,
                        title: '内存与性能',
                        subtitle: '只作为 JVM 最大堆参数传给 Java，不会写入或修改游戏的 options.txt',
                      ),
                      const SizedBox(height: 18),
                      _MemorySlider(controller: controller),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            DopllonIcons.info,
                            size: 16,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '建议不要超过物理内存的一半。更改会在下次启动游戏时生效；'
                              '手动在游戏里设置的视频选项不会被覆盖。',
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 12.5,
                                height: 1.55,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
              ],
              if (section == SettingsSection.appearance) ...[
                // -------------------------------------------------------- Theme
                SurfaceCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _SettingHeading(
                        icon: DopllonIcons.palette,
                        title: '外观',
                        subtitle: 'Material 3 主题会立即生效，并保存在启动器数据目录',
                      ),
                      const SizedBox(height: 16),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: SegmentedButton<AppThemePreference>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment<AppThemePreference>(
                              value: AppThemePreference.system,
                              icon: Icon(DopllonIcons.circleHalf),
                              label: Text('跟随系统'),
                            ),
                            ButtonSegment<AppThemePreference>(
                              value: AppThemePreference.light,
                              icon: Icon(DopllonIcons.sun),
                              label: Text('浅色'),
                            ),
                            ButtonSegment<AppThemePreference>(
                              value: AppThemePreference.dark,
                              icon: Icon(DopllonIcons.moon),
                              label: Text('深色'),
                            ),
                          ],
                          selected: {controller.settings.theme},
                          onSelectionChanged: (selection) async {
                            try {
                              await controller.setThemePreference(
                                selection.first,
                              );
                            } catch (error) {
                              if (context.mounted) {
                                showAppSnackBar(
                                  context,
                                  describeError(error),
                                  error: true,
                                );
                              }
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
              ],
              if (section == SettingsSection.general) ...[
                // ------------------------------------------ Data and protection
                SurfaceCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _SettingHeading(
                        icon: DopllonIcons.shieldCheck,
                        title: '数据与文件保护',
                        subtitle: 'Dopllon 只写自己的数据目录；游戏实例是一个完全独立的目录',
                      ),
                      const SizedBox(height: 18),
                      _PathRow(
                        label: '启动器数据目录',
                        path: controller.paths.rootPath,
                        onCopy: () => _copy(
                          context,
                          controller.paths.rootPath,
                          '启动器数据目录路径',
                        ),
                      ),
                      const SizedBox(height: 12),
                      _PathRow(
                        label: '隔离的游戏实例目录',
                        path: controller.paths.gameRoot,
                        onCopy: () => _copy(
                          context,
                          controller.paths.gameRoot,
                          '游戏实例目录路径',
                        ),
                      ),
                      const SizedBox(height: 16),
                      Divider(
                        color: scheme.outlineVariant.withValues(alpha: 0.75),
                      ),
                      const SizedBox(height: 14),
                      const _ProtectionLine(
                        text: '安装只新增文件；遇到内容不同的已有文件会停止并报告，绝不覆盖。',
                      ),
                      const _ProtectionLine(
                        text: '状态、日志、缓存和临时文件都在启动器数据目录内，不会写进你已有的 .minecraft。',
                      ),
                      const _ProtectionLine(
                        text: '游戏由 C++ 核心以独立进程启动；关闭或崩溃退出启动器都不会结束游戏。',
                      ),
                      const _ProtectionLine(
                        text: '游戏运行期间，启动器会依据保存的 PID 继续识别它，并阻止再次安装或启动同一实例。',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
              ],
              if (section == SettingsSection.about) ...[
                // -------------------------------------------------------- About
                SurfaceCard(
                  padding: const EdgeInsets.all(24),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxWidth < 640;
                      final logo = const DopllonLogo(
                        size: 76,
                        showShadow: true,
                      );
                      final details = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Dopllon',
                                style: TextStyle(
                                  color: scheme.onSurface,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              StatusPill('v$kDopllonVersion', dense: true),
                              StatusPill(
                                '原生核心 v${controller.core.version}',
                                dense: true,
                                background: scheme.surfaceContainerHigh,
                                foreground: scheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          Text(
                            'Windy Studio 的开源跨平台游戏启动器。首版聚焦 Minecraft Java 版，'
                            '但核心与实例模型为更多游戏留了位置。',
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 13,
                              height: 1.6,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: const [
                              StatusPill('Flutter', dense: true),
                              StatusPill('C++20', dense: true),
                              StatusPill('Material 3', dense: true),
                              StatusPill('LGPL-3.0-or-later', dense: true),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: SelectableText(
                                  kDopllonRepositoryUrl,
                                  style: TextStyle(
                                    color: scheme.primary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: '复制仓库地址',
                                onPressed: () => _copy(
                                  context,
                                  kDopllonRepositoryUrl,
                                  '仓库地址',
                                ),
                                icon: const Icon(DopllonIcons.copy, size: 18),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '第三方组件：nlohmann/json（MIT）。Minecraft 是 Mojang Studios 的商标；'
                            '本项目与 Mojang 或 Microsoft 没有关联。',
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 11.5,
                              height: 1.55,
                            ),
                          ),
                        ],
                      );
                      if (compact) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [logo, const SizedBox(height: 18), details],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          logo,
                          const SizedBox(width: 22),
                          Expanded(child: details),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingHeading extends StatelessWidget {
  const _SettingHeading({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppIconTile(icon: icon, size: 46),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SelectionRow extends StatelessWidget {
  const _SelectionRow({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? scheme.primary.withValues(alpha: 0.075)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Icon(
                selected ? DopllonIcons.checkCircle : DopllonIcons.circle,
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
                size: 22,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Tooltip(
                      message: subtitle,
                      child: Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 10), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

class _MemorySlider extends StatefulWidget {
  const _MemorySlider({required this.controller});

  final LauncherController controller;

  @override
  State<_MemorySlider> createState() => _MemorySliderState();
}

class _MemorySliderState extends State<_MemorySlider> {
  late double _value;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _value = widget.controller.settings.memoryMb.toDouble();
  }

  @override
  void didUpdateWidget(covariant _MemorySlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_dragging) {
      _value = widget.controller.settings.memoryMb.toDouble();
    }
  }

  Future<void> _commit(double value) async {
    setState(() => _value = value);
    try {
      await widget.controller.setMemoryMb(value.round());
    } catch (error) {
      if (mounted) {
        showAppSnackBar(context, describeError(error), error: true);
      }
    } finally {
      if (mounted) {
        setState(() => _dragging = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final megabytes = _value.round();
    return Column(
      children: [
        Row(
          children: [
            Text(
              'JVM 最大堆（-Xmx）',
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            Text(
              '$megabytes MB',
              style: TextStyle(
                color: scheme.primary,
                fontSize: 19,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
        Slider(
          value: _value.clamp(512, 8192).toDouble(),
          min: 512,
          max: 8192,
          divisions: 30,
          label: '$megabytes MB',
          onChanged: (value) {
            setState(() {
              _dragging = true;
              _value = value;
            });
          },
          onChangeEnd: _commit,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              Text(
                '512 MB',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11.5,
                ),
              ),
              const Spacer(),
              Text(
                '8 GB',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PathRow extends StatelessWidget {
  const _PathRow({
    required this.label,
    required this.path,
    required this.onCopy,
  });

  final String label;
  final String path;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.only(left: 13),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Row(
            children: [
              Expanded(
                child: SelectableText(
                  path,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 12.5,
                    height: 1.4,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
              IconButton(
                tooltip: '复制$label',
                onPressed: onCopy,
                icon: const Icon(DopllonIcons.copy, size: 18),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProtectionLine extends StatelessWidget {
  const _ProtectionLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1.5),
            child: Icon(
              DopllonIcons.checkCircle,
              size: 17,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12.5,
                height: 1.55,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
