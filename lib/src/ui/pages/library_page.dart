// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import '../../state/launcher_controller.dart';
import '../dialogs.dart';
import '../widgets/common.dart';
import '../widgets/dopllon_icons.dart';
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
    final scheme = Theme.of(context).colorScheme;
    final instances = controller.installed;
    final subtitle = instances.isEmpty
        ? '还没有已安装的版本。选择一个版本开始安装。'
        : '已安装 ${instances.length} 个版本 · 运行状态与文件保护都在这里可见';
    final installAction = onInstallNew ?? () => onNavigate(0);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(34, 24, 34, 40),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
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
                        icon: const Icon(DopllonIcons.plus, size: 17),
                        label: const Text('安装新版本'),
                      ),
              ),
              const SizedBox(height: 22),
              if (controller.busy) ...[
                _InstallingNotice(controller: controller),
                const SizedBox(height: 14),
              ],
              if (instances.isEmpty)
                _EmptyLibrary(onInstall: installAction)
              else
                Column(
                  children: [
                    for (final instance in instances)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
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
              const SizedBox(height: 22),
              const InfoBanner(
                icon: DopllonIcons.shieldCheck,
                title: '文件保护与进程隔离',
                message:
                    '安装只会新增文件，遇到内容不同的已有文件会停止报告，不会覆盖；'
                    '已有存档、配置、资源包、mod 和核心 jar 都不会被启动器修改。'
                    '游戏由独立进程运行，关闭或崩溃退出启动器都不会结束游戏。',
              ),
              const SizedBox(height: 4),
              Text(
                '实例文件位置：${controller.paths.gameRoot}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.78),
                  fontSize: 11.5,
                ),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.20)),
      ),
      child: Row(
        children: [
          const Spinner(size: 16),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '正在安装 Minecraft ${controller.targetVersion?.id ?? ''}…',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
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
    return SurfaceCard(
      padding: const EdgeInsets.all(28),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const MinecraftWordmark(height: 44),
          const SizedBox(height: 20),
          Text(
            '还没有安装游戏',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 7),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Text(
              '选择一个 Minecraft Java 版版本开始安装。Dopllon 会写入自己的隔离实例，'
              '不会触碰你已有的 .minecraft、存档或模组。',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 13,
                height: 1.55,
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onInstall,
            icon: const Icon(DopllonIconsFill.downloadSimple, size: 17),
            label: const Text('安装 Minecraft'),
          ),
        ],
      ),
    );
  }
}
