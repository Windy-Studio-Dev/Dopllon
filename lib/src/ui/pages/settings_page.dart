// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_version.dart';
import '../../error_text.dart';
import '../../models/models.dart';
import '../../state/launcher_controller.dart';
import '../dialogs.dart';
import '../settings_sections.dart';
import '../widgets/common.dart';
import '../widgets/m3_cards.dart';
import '../widgets/minecraft_visuals.dart';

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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 48),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PageHeader(
                title: '设置',
                subtitle: 'Java、下载源与目录、版本隔离、外观与数据位置',
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in SettingsSection.values)
                    ChoiceChip(
                      key: ValueKey('settings-tab-${item.name}'),
                      avatar: Icon(item.icon, size: 18),
                      label: Text(item.label),
                      selected: item == section,
                      onSelected: (_) => onSelectSection(item),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              switch (section) {
                SettingsSection.java => _JavaSection(controller: controller),
                SettingsSection.game => _GameSection(controller: controller),
                SettingsSection.downloads => _DownloadsSection(
                  controller: controller,
                ),
                SettingsSection.general => _GeneralSection(
                  controller: controller,
                ),
                SettingsSection.appearance => _AppearanceSection(
                  controller: controller,
                ),
                SettingsSection.about => const _AboutSection(),
              },
              const SizedBox(height: 8),
              Text(
                '设置保存在启动器数据目录：${controller.paths.rootPath}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _JavaSection extends StatelessWidget {
  const _JavaSection({required this.controller});

  final LauncherController controller;

  Future<void> _refresh(BuildContext context) async {
    await controller.refreshJava();
    if (controller.javaError != null && context.mounted) {
      showAppSnackBar(context, controller.javaError!, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final runtimes = controller.javaRuntimes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card.outlined(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const BrandIconTile(brand: 'java', size: 48, iconSize: 28),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Java 环境',
                            style: text.headlineSmall?.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '只读取路径并运行 java -version，不下载、不修改 Java 安装',
                            style: text.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed: controller.javaDetecting
                          ? null
                          : () => _refresh(context),
                      icon: controller.javaDetecting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh, size: 18),
                      label: Text(controller.javaDetecting ? '检测中…' : '重新检测'),
                    ),
                  ],
                ),
              ),
              if (controller.javaError != null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Text(
                    '检测时出现问题：${controller.javaError}',
                    style: text.bodyMedium?.copyWith(color: scheme.error),
                  ),
                ),
              _ChoiceTile(
                selected: controller.settings.javaPath == null,
                title: '自动选择最合适的 Java',
                subtitle: '按游戏版本要求优先匹配主版本，再选择最接近的更高版本。',
                onTap: () => controller.setJavaPath(null),
              ),
              for (final runtime in runtimes)
                _ChoiceTile(
                  selected:
                      controller.configuredRuntime != null &&
                      controller.configuredRuntime!.executablePath ==
                          runtime.executablePath,
                  title: 'Java ${runtime.major} · ${runtime.version}',
                  subtitle: '${runtime.source} · ${runtime.executablePath}',
                  onTap: () => controller.setJavaPath(runtime.executablePath),
                ),
              if (runtimes.isEmpty && !controller.javaDetecting)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Text(
                    '没有检测到可用的 Java。可以在下方手动指定路径，或先安装适配版本的 Java。',
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () async {
                      final changed = await showManualJavaDialog(
                        context,
                        controller,
                      );
                      if (changed && context.mounted) {
                        showAppSnackBar(context, 'Java 路径已更新。');
                      }
                    },
                    icon: const Icon(Icons.folder_open_outlined, size: 18),
                    label: const Text('手动指定 Java 路径'),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const InfoBanner(
          icon: Icons.info_outline,
          title: '运行时选择说明',
          message:
              '启动器只使用检测到的已有 Java；手动指定可以是 java 可执行文件、bin 目录或 Java 主目录。'
              '内存等 JVM 参数不会写入游戏目录。',
        ),
      ],
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      selected: selected,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      leading: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        color: selected ? scheme.primary : scheme.onSurfaceVariant,
      ),
      title: Text(title),
      subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      onTap: onTap,
    );
  }
}

class _GameSection extends StatelessWidget {
  const _GameSection({required this.controller});

  final LauncherController controller;

  @override
  Widget build(BuildContext context) {
    return PaddedCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SettingHeading(
            icon: Icons.memory,
            title: '内存与性能',
            subtitle: '只作为 JVM 最大堆参数传给 Java，不会写入游戏 options.txt',
          ),
          const SizedBox(height: 18),
          _MemoryControl(controller: controller),
        ],
      ),
    );
  }
}

class _MemoryControl extends StatefulWidget {
  const _MemoryControl({required this.controller});

  final LauncherController controller;

  @override
  State<_MemoryControl> createState() => _MemoryControlState();
}

class _MemoryControlState extends State<_MemoryControl> {
  late double _value;

  @override
  void initState() {
    super.initState();
    _value = widget.controller.settings.memoryMb.toDouble();
  }

  @override
  void didUpdateWidget(covariant _MemoryControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newValue = widget.controller.settings.memoryMb.toDouble();
    if (oldWidget.controller.settings.memoryMb !=
        widget.controller.settings.memoryMb) {
      _value = newValue;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final memory = _value.round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'JVM 最大堆内存',
              style: text.titleMedium?.copyWith(color: scheme.onSurface),
            ),
            const Spacer(),
            Text(
              '$memory MB',
              style: text.titleMedium?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        Slider(
          value: _value.clamp(512, 8192).toDouble(),
          min: 512,
          max: 8192,
          divisions: 30,
          label: '$memory MB',
          onChanged: (value) => setState(() => _value = value),
          onChangeEnd: (value) async {
            try {
              await widget.controller.setMemoryMb(value.round());
            } catch (error) {
              if (context.mounted) {
                showAppSnackBar(context, describeError(error), error: true);
              }
            }
          },
        ),
        Text(
          '范围 512–8192 MB，按 256 MB 调整。修改只影响下一次启动的 JVM 参数。',
          style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _DownloadsSection extends StatelessWidget {
  const _DownloadsSection({required this.controller});

  final LauncherController controller;

  Future<void> _pickDirectory(BuildContext context) async {
    try {
      final selected = await getDirectoryPath(
        initialDirectory: controller.gameDirectory,
        confirmButtonText: '选择目录',
      );
      if (selected == null) {
        return;
      }
      await controller.setGameDirectory(selected);
      if (context.mounted) {
        showAppSnackBar(context, '后续安装将使用新目录：${controller.gameDirectory}');
      }
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, describeError(error), error: true);
      }
    }
  }

  Future<void> _resetDirectory(BuildContext context) async {
    try {
      await controller.setGameDirectory(null);
      if (context.mounted) {
        showAppSnackBar(context, '已恢复默认下载目录。');
      }
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, describeError(error), error: true);
      }
    }
  }

  Future<void> _changeSource(
    BuildContext context,
    DownloadSource source,
  ) async {
    try {
      await controller.setDownloadSource(source);
      if (context.mounted && controller.versionsError != null) {
        showAppSnackBar(
          context,
          '已保存下载源，但刷新版本列表失败：${controller.versionsError}',
          error: true,
        );
      }
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, describeError(error), error: true);
      }
    }
  }

  Future<void> _changeIsolation(BuildContext context, bool value) async {
    try {
      await controller.setIsolateVersions(value);
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, describeError(error), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaddedCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _SettingHeading(
                icon: Icons.cloud_download_outlined,
                title: '下载源',
                subtitle: '下载源只改变文件从哪台服务器获取，所有文件仍按 Mojang 元数据中的 SHA-1 校验',
              ),
              const SizedBox(height: 16),
              SegmentedButton<DownloadSource>(
                showSelectedIcon: true,
                segments: const [
                  ButtonSegment<DownloadSource>(
                    value: DownloadSource.official,
                    icon: Icon(Icons.verified_outlined),
                    label: Text('官方源（Mojang）'),
                  ),
                  ButtonSegment<DownloadSource>(
                    value: DownloadSource.bmclapi,
                    icon: Icon(Icons.public),
                    label: Text('BMCLAPI 镜像'),
                  ),
                ],
                selected: {controller.downloadSource},
                onSelectionChanged: (values) {
                  if (values.isNotEmpty) {
                    _changeSource(context, values.first);
                  }
                },
              ),
              const SizedBox(height: 12),
              Text(
                controller.downloadSource == DownloadSource.official
                    ? '默认使用 Mojang 官方服务。版本清单、库文件、客户端与资源文件都会从官方地址获取。'
                    : '使用 BMCLAPI 社区镜像（第三方）加速。版本元数据仍与官方 SHA-1 校验；镜像不可用时可在上方切回官方源。',
                style: text.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        PaddedCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _SettingHeading(
                icon: Icons.folder_open_outlined,
                title: '游戏下载目录',
                subtitle: '后续安装使用此目录；已安装的实例保留它们原来的位置，不会被移动或覆盖',
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SelectableText(
                  controller.gameDirectory,
                  key: const ValueKey('settings-game-dir-path'),
                  style: text.bodyMedium?.copyWith(
                    color: scheme.onSurface,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    key: const ValueKey('settings-game-dir-pick'),
                    onPressed: controller.busy
                        ? null
                        : () => _pickDirectory(context),
                    icon: const Icon(
                      Icons.drive_folder_upload_outlined,
                      size: 18,
                    ),
                    label: const Text('选择目录'),
                  ),
                  OutlinedButton(
                    onPressed: controller.busy
                        ? null
                        : () => _resetDirectory(context),
                    child: const Text('恢复默认'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '下载目录必须可写；启动器只会在这个目录中发布新文件。',
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Card.outlined(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile(
                key: const ValueKey('settings-isolation-switch'),
                value: controller.isolateVersions,
                onChanged: controller.busy
                    ? null
                    : (value) => _changeIsolation(context, value),
                title: const Text('版本隔离（新安装）'),
                subtitle: const Text(
                  '为每个新安装版本创建 instances/<版本> 目录，保存独立的存档、配置、资源包与模组。'
                  '库和资源仍共享；已安装实例保持安装时的设置。',
                ),
                secondary: const Icon(Icons.difference_outlined),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Text(
                  controller.isolateVersions
                      ? '开启时，新实例的游戏目录将是：${controller.gameDirectory}${Platform.pathSeparator}instances${Platform.pathSeparator}<版本>'
                      : '关闭时，新实例的游戏目录就是下载目录：${controller.gameDirectory}（多个版本共享存档与模组）',
                  style: text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GeneralSection extends StatelessWidget {
  const _GeneralSection({required this.controller});

  final LauncherController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaddedCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _SettingHeading(
                icon: Icons.folder_copy_outlined,
                title: '数据位置',
                subtitle: '启动器状态、缓存、日志与游戏目录分开管理；游戏实例是一个独立目录',
              ),
              const SizedBox(height: 14),
              _PathBlock(label: '启动器数据目录', value: controller.paths.rootPath),
              _PathBlock(label: '当前下载目录', value: controller.gameDirectory),
              _PathBlock(label: '启动器版本', value: 'v$kDopllonVersion'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const InfoBanner(
          icon: Icons.shield_outlined,
          title: '文件保护与独立进程',
          message:
              '安装只创建缺失的新文件，遇到内容不同的已有文件会停止并报告，绝不覆盖。'
              '游戏由独立进程启动，关闭或崩溃退出启动器不会结束游戏；所有状态、缓存和日志都在启动器数据目录。',
        ),
      ],
    );
  }
}

class _PathBlock extends StatelessWidget {
  const _PathBlock({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: text.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          SelectableText(
            value,
            style: text.bodyMedium?.copyWith(
              color: scheme.onSurface,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

class _AppearanceSection extends StatelessWidget {
  const _AppearanceSection({required this.controller});

  final LauncherController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return PaddedCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SettingHeading(
            icon: Icons.palette_outlined,
            title: '外观',
            subtitle: 'Material 3 主题会立即生效，并保存在启动器数据目录',
          ),
          const SizedBox(height: 16),
          SegmentedButton<AppThemePreference>(
            segments: const [
              ButtonSegment<AppThemePreference>(
                value: AppThemePreference.system,
                icon: Icon(Icons.brightness_auto_outlined),
                label: Text('跟随系统'),
              ),
              ButtonSegment<AppThemePreference>(
                value: AppThemePreference.light,
                icon: Icon(Icons.light_mode_outlined),
                label: Text('浅色'),
              ),
              ButtonSegment<AppThemePreference>(
                value: AppThemePreference.dark,
                icon: Icon(Icons.dark_mode_outlined),
                label: Text('深色'),
              ),
            ],
            selected: {controller.settings.theme},
            onSelectionChanged: (values) async {
              if (values.isEmpty) {
                return;
              }
              try {
                await controller.setThemePreference(values.first);
              } catch (error) {
                if (context.mounted) {
                  showAppSnackBar(context, describeError(error), error: true);
                }
              }
            },
          ),
          const SizedBox(height: 14),
          Text(
            '配色来自 Material 3 的种子色方案；卡片、按钮、输入框与图标均使用 Material 3 组件。',
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _AboutSection extends StatelessWidget {
  const _AboutSection();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return PaddedCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SettingHeading(
            icon: Icons.info_outline,
            title: 'Dopllon',
            subtitle: '一个用 Flutter Material 3 与 C++20 构建的开源游戏启动器',
          ),
          const SizedBox(height: 14),
          Text(
            '当前版本 v$kDopllonVersion。优先支持 Minecraft: Java Edition 的原版安装与启动，'
            '并保留微软账户、皮肤站账户、Mod 与更多游戏的可扩展架构。',
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          SelectableText(
            kDopllonRepositoryUrl,
            style: text.bodyMedium?.copyWith(
              color: scheme.primary,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 14),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(label: Text('Flutter')),
              Chip(label: Text('C++20')),
              Chip(label: Text('Material 3')),
              Chip(label: Text('LGPL-3.0-or-later')),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            '界面图标使用 Material Icons；Minecraft、Java 与 Microsoft 标志归各自权利人所有，'
            '仅用于标识对应游戏与平台。项目与 Mojang、Microsoft、Oracle 没有关联。',
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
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
    final text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: scheme.secondaryContainer,
          child: Icon(icon, color: scheme.onSecondaryContainer),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: text.titleLarge?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: text.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
