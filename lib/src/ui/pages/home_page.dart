// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import '../../state/launcher_controller.dart';
import '../dialogs.dart';
import '../widgets/common.dart';
import '../widgets/m3_cards.dart';
import '../widgets/minecraft_visuals.dart';
import '../widgets/player_skin.dart';

/// Material 3 home screen: the launch hero, player profile, runtime and
/// installed-instance list. Icons and components come from the M3 theme.
class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.controller,
    required this.onNavigate,
  });

  final LauncherController controller;
  final ValueChanged<int> onNavigate;

  String _greeting() {
    final account = controller.activeAccount;
    final target = controller.targetVersion;
    final installed = controller.installedTarget;
    if (account == null) {
      return '选择版本、安装，然后开始游戏。';
    }
    if (installed != null && target != null) {
      return '${account.name}，Minecraft ${target.id} 已准备就绪。';
    }
    if (target != null) {
      return '${account.name}，当前目标为 Minecraft ${target.id}。';
    }
    return '${account.name}，正在获取版本信息…';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 48),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(title: '开始游戏', subtitle: _greeting()),
              const SizedBox(height: 20),
              _LaunchHero(controller: controller, onNavigate: onNavigate),
              if (controller.running != null) ...[
                const SizedBox(height: 12),
                Card.outlined(
                  child: ListTile(
                    leading: const Icon(
                      Icons.circle,
                      color: Colors.teal,
                      size: 16,
                    ),
                    title: const Text('游戏运行中'),
                    subtitle: Text('PID ${controller.running!.pid} · 独立进程'),
                    trailing: IconButton(
                      key: const ValueKey('home-refresh-running'),
                      tooltip: '重新检测运行状态',
                      onPressed: controller.refreshRunningState,
                      icon: const Icon(Icons.refresh),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              _PlayerProfileRow(controller: controller, onNavigate: onNavigate),
              const SizedBox(height: 20),
              _EnvironmentCard(controller: controller, onNavigate: onNavigate),
              const SizedBox(height: 20),
              Row(
                children: [
                  Text(
                    '已安装版本',
                    style: text.headlineSmall?.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                  const Spacer(),
                  if (controller.installed.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => chooseTargetVersion(context, controller),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('安装新版本'),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              if (controller.installed.isEmpty)
                _EmptyLibrary(onNavigate: onNavigate)
              else
                Column(
                  children: [
                    for (final instance in controller.installed)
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
            ],
          ),
        ),
      ),
    );
  }
}

class _LaunchHero extends StatelessWidget {
  const _LaunchHero({required this.controller, required this.onNavigate});

  final LauncherController controller;
  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final target = controller.targetVersion;
    final installed = controller.installedTarget;
    final account = controller.activeAccount;

    String label = '获取版本';
    IconData icon = Icons.arrow_forward_rounded;
    VoidCallback? onPressed;
    bool showArrow = false;
    if (target == null) {
      if (controller.versionsLoading) {
        label = '正在获取版本…';
        icon = Icons.sync;
      } else {
        label = '重试获取版本';
        icon = Icons.refresh;
        onPressed = () => controller.refreshVersions();
      }
    } else if (controller.busy) {
      label = '正在安装…';
      icon = Icons.sync;
    } else if (controller.launching) {
      label = '正在启动…';
      icon = Icons.sync;
    } else if (controller.isRunningTarget) {
      label = '游戏运行中';
      icon = Icons.check_circle;
    } else if (controller.hasRunningGame) {
      label = '已有游戏在运行';
      icon = Icons.hourglass_bottom;
    } else if (installed != null) {
      label = '启动游戏';
      icon = Icons.play_arrow_rounded;
      onPressed = () => launchWithFeedback(context, controller);
      showArrow = true;
    } else {
      label = '安装游戏';
      icon = Icons.download_rounded;
      onPressed = () => installTargetWithFeedback(context, controller);
      showArrow = true;
    }

    final progress = controller.installProgress;
    final showProgress =
        progress != null &&
        (controller.busy || controller.installError != null);

    return PaddedCard(
      filled: true,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const MinecraftWordmark(height: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Minecraft ${target?.id ?? '…'}',
                      style: text.headlineSmall?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      target == null
                          ? '尚未选择版本'
                          : (target.isRelease ? '正式版 · Java 版' : '快照 · Java 版'),
                      style: text.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              if (target != null)
                _Meta(
                  icon: Icons.storage_outlined,
                  text: installed != null ? '已安装' : '尚未安装',
                ),
              if (installed != null)
                _Meta(
                  icon: Icons.terminal_outlined,
                  text: 'Java ${installed.javaMajor}',
                ),
              if (installed?.lastPlayedAt != null)
                _Meta(
                  icon: Icons.schedule_outlined,
                  text: '上次启动 ${formatRelative(installed?.lastPlayedAt)}',
                ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              FilledButton.icon(
                key: const ValueKey('home-launch-button'),
                style: FilledButton.styleFrom(minimumSize: const Size(220, 52)),
                onPressed: onPressed,
                icon: Icon(icon, size: 22),
                label: Text(label),
              ),
              if (showArrow)
                IconButton.filledTonal(
                  key: const ValueKey('home-version-dropdown'),
                  onPressed: () => chooseTargetVersion(context, controller),
                  icon: const Icon(Icons.arrow_drop_down_rounded, size: 24),
                  tooltip: '选择版本',
                ),
              const Spacer(),
            ],
          ),
          if (account == null) ...[
            const SizedBox(height: 14),
            _InfoLine(
              icon: Icons.person_add_outlined,
              text: '尚未添加账户，启动时会引导创建一个离线账户。',
            ),
          ],
          if (installed != null &&
              !controller.javaDetecting &&
              controller.preferredJava == null) ...[
            const SizedBox(height: 14),
            _InfoLine(
              icon: Icons.warning_amber_outlined,
              text: '未检测到 Java ${installed.javaMajor}，启动前需要配置运行时。',
              actionLabel: '配置 Java',
              onAction: () => onNavigate(4),
            ),
          ],
          if (showProgress) ...[
            const SizedBox(height: 18),
            LinearProgressIndicator(
              value: controller.installError == null
                  ? progress.clampedFraction
                  : null,
              minHeight: 6,
            ),
            const SizedBox(height: 8),
            Text(
              controller.installError ??
                  '${progress.label} · ${progress.detail}',
              style: text.bodyMedium?.copyWith(
                color: controller.installError == null
                    ? scheme.onSurfaceVariant
                    : scheme.error,
              ),
            ),
            if (controller.installError != null)
              TextButton(
                onPressed: controller.hasRunningGame
                    ? null
                    : () => installTargetWithFeedback(context, controller),
                child: const Text('重试安装'),
              ),
          ],
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: scheme.onSurfaceVariant),
        const SizedBox(width: 6),
        Text(
          text,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 18, color: scheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

class _PlayerProfileRow extends StatelessWidget {
  const _PlayerProfileRow({required this.controller, required this.onNavigate});

  final LauncherController controller;
  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final account = controller.activeAccount;
    if (account == null) {
      return Card.filled(
        child: ListTile(
          leading: const Icon(Icons.person_add_outlined, size: 32),
          title: const Text('还没有账户'),
          subtitle: const Text('添加账户后，这里会显示 Minecraft 角色皮肤与账户信息。'),
          trailing: TextButton.icon(
            onPressed: () => onNavigate(3),
            icon: const Icon(Icons.chevron_right, size: 20),
            label: const Text('前往账户'),
          ),
        ),
      );
    }
    return Card.filled(
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: PlayerSkinRender(account: account, height: 156),
          ),
          SizedBox(
            height: 180,
            child: VerticalDivider(
              width: 1,
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
          Expanded(
            child: PlayerProfileInfo(
              account: account,
              onManage: () => onNavigate(3),
            ),
          ),
        ],
      ),
    );
  }
}

class _EnvironmentCard extends StatelessWidget {
  const _EnvironmentCard({required this.controller, required this.onNavigate});

  final LauncherController controller;
  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final java = controller.preferredJava;
    return Card.outlined(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.secondaryContainer,
                shape: BoxShape.circle,
              ),
              child: BrandIcon('java', size: 24),
            ),
            title: Text(
              java != null
                  ? 'Java ${java.major}'
                  : controller.javaDetecting &&
                        controller.javaRuntimes.isEmpty
                  ? '正在检测 Java…'
                  : '未检测到 Java',
              style: text.titleLarge?.copyWith(color: scheme.onSurface),
            ),
            subtitle: Text(
              java != null
                  ? '${java.source} · ${java.version}'
                  : '需要为游戏版本配置运行时',
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            trailing: TextButton.icon(
              onPressed: () => onNavigate(4),
              icon: const Icon(Icons.chevron_right, size: 20),
              label: const Text('管理 Java'),
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: Icon(
              Icons.memory,
              size: 28,
              color: scheme.onSurfaceVariant,
            ),
            title: Text(
              '${controller.settings.memoryMb} MB 内存',
              style: text.titleLarge?.copyWith(color: scheme.onSurface),
            ),
            subtitle: const Text('JVM 最大堆 · 可在设置中调整'),
            trailing: TextButton.icon(
              onPressed: () => onNavigate(4),
              icon: const Icon(Icons.chevron_right, size: 20),
              label: const Text('设置'),
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: Icon(
              Icons.folder_open_outlined,
              size: 28,
              color: scheme.onSurfaceVariant,
            ),
            title: Text(
              '游戏目录',
              style: text.titleLarge?.copyWith(color: scheme.onSurface),
            ),
            subtitle: Text(
              controller.gameDirectory,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            trailing: TextButton.icon(
              onPressed: () => onNavigate(4),
              icon: const Icon(Icons.chevron_right, size: 20),
              label: const Text('设置'),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.onNavigate});

  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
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
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
          ),
          const SizedBox(height: 6),
          Text(
            '选择一个 Minecraft Java 版版本开始安装。Dopllon 会写入自己的隔离目录，不会触碰你已有的存档或模组。',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: () => onNavigate(1),
            icon: const Icon(Icons.download_rounded, size: 20),
            label: const Text('查看游戏库'),
          ),
        ],
      ),
    );
  }
}
