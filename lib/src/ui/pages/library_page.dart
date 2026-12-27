// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import '../../state/launcher_controller.dart';
import '../dialogs.dart';
import '../widgets/common.dart';
import '../widgets/m3_cards.dart';
import '../widgets/minecraft_visuals.dart';

class LibraryPage extends StatelessWidget {
  const LibraryPage({
    super.key,
    required this.controller,
    required this.onNavigate,
    this.onInstallNew,
  });

  final LauncherController controller;
  final ValueChanged<int> onNavigate;
  final VoidCallback? onInstallNew;

  @override
  Widget build(BuildContext context) {
    final instances = controller.installed;
    final subtitle = instances.isEmpty
        ? '还没有已安装的版本。选择一个版本开始安装。'
        : '已安装 ${instances.length} 个版本 · 每个版本使用独立或共享的游戏目录';
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 48),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(
                title: '游戏库',
                subtitle: subtitle,
                trailing: onInstallNew == null
                    ? null
                    : FilledButton.icon(
                        onPressed: controller.busy ? null : onInstallNew,
                        icon: const Icon(Icons.add, size: 20),
                        label: const Text('安装新版本'),
                      ),
              ),
              const SizedBox(height: 16),
              if (controller.busy) _InstallingNotice(controller: controller),
              if (instances.isEmpty)
                _EmptyLibrary(onInstall: onInstallNew ?? () => onNavigate(0))
              else
                Column(
                  children: [
                    for (final instance in instances)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: InstanceRow(
                          instance: instance,
                          running:
                              controller.running?.instanceId ==
                              instance.versionId,
                          isTarget:
                              controller.targetVersion?.id ==
                              instance.versionId,
                          onPlay: () => launchWithFeedback(
                            context,
                            controller,
                            versionId: instance.versionId,
                          ),
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: 16),
              InfoBanner(
                icon: Icons.shield_outlined,
                title: '文件保护与版本隔离',
                message:
                    '安装只新增文件，遇到内容不同的已有文件会停止报告，绝不覆盖；已有存档、模组与核心 jar 都不会被启动器修改。'
                    '版本隔离为新安装版本创建独立目录，不会迁移已安装实例的存档。',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InstallingNotice extends StatelessWidget {
  const _InstallingNotice({required this.controller});

  final LauncherController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PaddedCard(
      filled: true,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '正在安装 Minecraft ${controller.targetVersion?.id ?? ''}…',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.onInstall});

  final VoidCallback onInstall;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return PaddedCard(
      filled: true,
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const MinecraftWordmark(height: 44),
          const SizedBox(height: 18),
          Text(
            '还没有安装游戏',
            style: text.headlineSmall?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '选择一个 Minecraft Java 版版本开始安装。Dopllon 会写入自己的隔离目录，不会触碰你已有的存档或模组。',
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onInstall,
            icon: const Icon(Icons.download_rounded, size: 20),
            label: const Text('安装 Minecraft'),
          ),
        ],
      ),
    );
  }
}
