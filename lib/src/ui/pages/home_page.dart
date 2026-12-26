// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import '../widgets/dopllon_icons.dart';

import '../../error_text.dart';
import '../../models/models.dart';
import '../../state/launcher_controller.dart';
import '../dialogs.dart';
import '../widgets/common.dart';
import '../widgets/minecraft_visuals.dart';
import '../widgets/player_skin.dart';

/// Modern three-zone home: a slim icon rail is provided by the shell, this page
/// adds the main launch column and a contextual right panel for account,
/// runtime and recently published versions.
class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.controller,
    required this.onNavigate,
  });

  final LauncherController controller;
  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final showAside = constraints.maxWidth >= 980;
        final main = _HomeMain(controller: controller, onNavigate: onNavigate);
        if (!showAside) {
          return main;
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: main),
            _HomeAside(controller: controller, onNavigate: onNavigate),
          ],
        );
      },
    );
  }
}

class _HomeMain extends StatelessWidget {
  const _HomeMain({required this.controller, required this.onNavigate});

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
    final installed = controller.installed;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(34, 24, 34, 40),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(title: '继续游戏', subtitle: _greeting()),
              const SizedBox(height: 18),
              _ContinueCard(controller: controller, onNavigate: onNavigate),
              const SizedBox(height: 26),
              Row(
                children: [
                  Text(
                    '游戏库',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () async {
                      if (controller.busy || controller.manifest == null) {
                        return;
                      }
                      final selected = await chooseTargetVersion(
                        context,
                        controller,
                      );
                      if (selected && context.mounted) {
                        showAppSnackBar(context, '已选择目标版本，点击“安装游戏”开始下载。');
                      }
                    },
                    icon: const Icon(DopllonIcons.plus, size: 16),
                    label: const Text('安装新版本'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (installed.isEmpty)
                _EmptyLibraryHint(onNavigate: onNavigate)
              else
                Column(
                  children: [
                    for (final instance in installed)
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
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyLibraryHint extends StatelessWidget {
  const _EmptyLibraryHint({required this.onNavigate});

  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const MinecraftBlockBadge(size: 56, radius: 14),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '还没有安装游戏',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '选择一个 Minecraft Java 版版本开始安装，不会触碰已有存档。',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          TextButton(
            onPressed: () => onNavigate(1),
            child: const Text('查看游戏库'),
          ),
        ],
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.controller, required this.onNavigate});

  final LauncherController controller;
  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final target = controller.targetVersion;
    final installed = controller.installedTarget;
    final account = controller.activeAccount;
    final missingJava =
        installed != null &&
        !controller.javaDetecting &&
        controller.preferredJava == null;

    VoidCallback? mainOnTap;
    VoidCallback? arrowOnTap;
    var label = '获取版本';
    var icon = DopllonIconsFill.play;
    var showSpinner = false;
    var canOpenPicker = false;

    if (target == null) {
      if (controller.versionsLoading) {
        label = '正在获取版本…';
        showSpinner = true;
      } else {
        label = '重试获取版本';
        icon = DopllonIcons.arrowClockwise;
        mainOnTap = () => controller.refreshVersions();
      }
    } else {
      canOpenPicker = !controller.busy && !controller.launching;
      if (controller.busy) {
        label = '正在安装…';
        showSpinner = true;
      } else if (controller.launching) {
        label = '正在启动…';
        showSpinner = true;
      } else if (controller.isRunningTarget) {
        label = '游戏运行中';
        icon = DopllonIconsFill.checkCircle;
      } else if (controller.hasRunningGame) {
        label = '已有游戏在运行';
        icon = DopllonIcons.hourglass;
      } else if (installed != null) {
        label = '启动游戏';
        mainOnTap = () => launchWithFeedback(context, controller);
        arrowOnTap = () => chooseTargetVersion(context, controller);
      } else {
        label = '安装游戏';
        icon = DopllonIconsFill.downloadSimple;
        mainOnTap = () => installTargetWithFeedback(context, controller);
        arrowOnTap = () => chooseTargetVersion(context, controller);
      }
    }

    final progress = controller.installProgress;
    final showProgress =
        progress != null &&
        (controller.busy || controller.installError != null);

    final metaGroups = <Widget>[
      _MetaItem(
        icon: DopllonIcons.package,
        label: target == null
            ? '正在读取版本'
            : (target.isRelease ? '原版 · 正式版' : '原版 · 快照'),
      ),
      if (target != null)
        _MetaItem(
          icon: installed != null
              ? DopllonIcons.checkCircle
              : DopllonIcons.downloadSimple,
          label: installed != null ? '已安装' : '尚未安装',
        ),
      if (installed != null)
        _MetaItem(
          icon: DopllonIcons.terminalWindow,
          label: 'Java ${installed.javaMajor}',
        ),
      if (installed?.lastPlayedAt != null)
        _MetaItem(
          icon: DopllonIcons.clock,
          label: '上次启动 ${formatRelative(installed?.lastPlayedAt)}',
        ),
    ];

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const MinecraftWordmark(height: 36),
            Text(
              'Java 版 ${target?.id ?? '…'}',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (controller.isRunningTarget)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Color(0xFF43D58A),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '运行中',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 14, runSpacing: 5, children: metaGroups),
      ],
    );

    final playButton = _LaunchSplitButton(
      label: label,
      icon: icon,
      loading: showSpinner,
      hasTarget: target != null,
      onPrimary: mainOnTap,
      onArrow: canOpenPicker ? arrowOnTap : null,
    );

    return SurfaceCard(
      padding: const EdgeInsets.all(20),
      radius: 20,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 600;
          final row = Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: info),
              if (!compact) ...[
                const SizedBox(width: 14),
                const BrandIcon(
                  'minecraft',
                  size: 84,
                  semanticLabel: 'Minecraft 草方块',
                ),
                const SizedBox(width: 20),
                playButton,
              ],
            ],
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              row,
              if (compact) ...[
                const SizedBox(height: 16),
                Align(alignment: Alignment.centerLeft, child: playButton),
              ],
              if (installed != null && account == null) ...[
                const SizedBox(height: 14),
                Divider(
                  height: 1,
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                ),
                const SizedBox(height: 10),
                _NoticeLine(
                  icon: DopllonIcons.user,
                  text: '尚未添加账户，启动时会引导创建一个离线账户。',
                ),
              ],
              if (missingJava) ...[
                const SizedBox(height: 14),
                Divider(
                  height: 1,
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                ),
                const SizedBox(height: 10),
                _NoticeLine(
                  icon: DopllonIcons.warning,
                  text: '未检测到 Java ${installed.javaMajor}，启动前需要配置运行时。',
                  actionLabel: '配置 Java',
                  onAction: () => onNavigate(4),
                ),
              ],
              if (showProgress) ...[
                const SizedBox(height: 14),
                Divider(
                  height: 1,
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                ),
                const SizedBox(height: 12),
                _InlineInstallProgress(
                  controller: controller,
                  progress: progress,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: scheme.onSurfaceVariant),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _NoticeLine extends StatelessWidget {
  const _NoticeLine({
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
        Icon(icon, size: 16, color: scheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

class _InlineInstallProgress extends StatelessWidget {
  const _InlineInstallProgress({
    required this.controller,
    required this.progress,
  });

  final LauncherController controller;
  final InstallProgress progress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final error = controller.installError;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                error == null ? '正在准备游戏文件' : '安装未完成',
                style: TextStyle(
                  color: error == null ? scheme.onSurface : scheme.error,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              error == null
                  ? '${(progress.clampedFraction * 100).round()}%'
                  : '${progress.step}/${progress.totalSteps}',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: error == null ? progress.clampedFraction : null,
            minHeight: 4,
            backgroundColor: scheme.surfaceContainerHighest,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          error ?? '${progress.label} · ${progress.detail}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: error == null ? scheme.onSurfaceVariant : scheme.error,
            fontSize: 12,
            height: 1.45,
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            onPressed: controller.hasRunningGame
                ? null
                : () => installTargetWithFeedback(context, controller),
            icon: const Icon(DopllonIcons.arrowClockwise, size: 16),
            label: const Text('重试安装'),
          ),
        ],
      ],
    );
  }
}

class _LaunchSplitButton extends StatelessWidget {
  const _LaunchSplitButton({
    required this.label,
    required this.icon,
    required this.loading,
    required this.hasTarget,
    required this.onPrimary,
    required this.onArrow,
  });

  final String label;
  final IconData icon;
  final bool loading;
  final bool hasTarget;
  final VoidCallback? onPrimary;
  final VoidCallback? onArrow;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background = hasTarget
        ? (isDark ? const Color(0xFF328BFF) : const Color(0xFF1469E8))
        : scheme.surfaceContainerHigh;
    final foreground = hasTarget
        ? Colors.white
        : scheme.onSurfaceVariant.withValues(alpha: 0.75);
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
        boxShadow: hasTarget
            ? [
                BoxShadow(
                  color: const Color(0xFF0B5CCB).withValues(alpha: 0.28),
                  blurRadius: 18,
                  offset: const Offset(0, 7),
                ),
              ]
            : const [],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Material(
          color: Colors.transparent,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                key: const ValueKey('home-launch-button'),
                onTap: onPrimary,
                hoverColor: Colors.white.withValues(alpha: 0.10),
                child: SizedBox(
                  height: 48,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (loading)
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: foreground,
                            ),
                          )
                        else
                          Icon(icon, size: 18, color: foreground),
                        const SizedBox(width: 8),
                        Text(
                          label,
                          style: TextStyle(
                            color: foreground,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (hasTarget) ...[
                Container(
                  width: 1,
                  height: 24,
                  color: Colors.white.withValues(alpha: 0.24),
                ),
                Tooltip(
                  message: '选择版本',
                  child: InkWell(
                    key: const ValueKey('home-version-dropdown'),
                    onTap: onArrow,
                    hoverColor: Colors.white.withValues(alpha: 0.10),
                    child: SizedBox(
                      width: 36,
                      height: 48,
                      child: Icon(
                        DopllonIcons.caretDown,
                        size: 16,
                        color: foreground,
                      ),
                    ),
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

class _HomeAside extends StatelessWidget {
  const _HomeAside({required this.controller, required this.onNavigate});

  final LauncherController controller;
  final ValueChanged<int> onNavigate;

  Future<void> _selectVersion(
    BuildContext context,
    VersionSummary version,
  ) async {
    try {
      await controller.selectTargetVersion(version);
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, describeError(error), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final account = controller.activeAccount;
    final java = controller.preferredJava;
    final javaDetecting =
        controller.javaDetecting && controller.javaRuntimes.isEmpty;
    final versions = controller.versions.take(4).toList(growable: false);
    final targetId = controller.targetVersion?.id;
    final running = controller.running;

    return Container(
      width: 288,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F141C) : scheme.surfaceContainerLow,
        border: Border(left: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (running != null) ...[
              Material(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  key: const ValueKey('home-running-badge'),
                  onTap: controller.refreshRunningState,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: 0.8),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFF43D58A),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '游戏运行中',
                                style: TextStyle(
                                  color: scheme.onSurface,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'PID ${running.pid} · 独立进程',
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('home-refresh-running'),
                          tooltip: '重新检测运行状态',
                          onPressed: controller.refreshRunningState,
                          icon: const Icon(
                            DopllonIcons.arrowClockwise,
                            size: 17,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
            ],
            Row(
              children: [
                const Expanded(child: _AsideLabel('玩家档案')),
                TextButton(
                  onPressed: () => onNavigate(3),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  child: const Text('管理'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (account == null)
              SurfaceCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      DopllonIcons.user,
                      size: 28,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '还没有账户',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '添加账户后，这里会显示 Minecraft 皮肤与角色信息。',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonal(
                      onPressed: () => onNavigate(3),
                      child: const Text('前往账户'),
                    ),
                  ],
                ),
              )
            else
              PlayerProfileCard(account: account),
            const SizedBox(height: 14),
            Divider(color: scheme.outlineVariant.withValues(alpha: 0.75)),
            const SizedBox(height: 18),
            const _AsideLabel('运行环境'),
            const SizedBox(height: 6),
            _RuntimeRow(
              icon: DopllonIcons.terminalWindow,
              brandIcon: 'java',
              title: java != null
                  ? 'Java ${java.major}'
                  : javaDetecting
                  ? '检测中…'
                  : '未检测到 Java',
              subtitle: java != null
                  ? '${java.source} · ${java.version}'
                  : '需要为游戏版本配置运行时',
              onTap: () => onNavigate(4),
            ),
            _RuntimeRow(
              icon: DopllonIcons.hardDrives,
              title: '${controller.settings.memoryMb} MB 内存',
              subtitle: 'JVM 最大堆 · 可在设置中调整',
              onTap: () => onNavigate(4),
            ),
            const SizedBox(height: 14),
            Divider(color: scheme.outlineVariant.withValues(alpha: 0.75)),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(child: _AsideLabel('最近版本')),
                TextButton(
                  onPressed: controller.manifest == null || controller.busy
                      ? null
                      : () => chooseTargetVersion(context, controller),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  child: const Text('全部'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (controller.manifest == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  controller.versionsLoading ? '正在获取版本列表…' : '暂时无法获取版本列表。',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                    height: 1.45,
                  ),
                ),
              )
            else
              for (final version in versions)
                _AsideVersionRow(
                  version: version,
                  selected: version.id == targetId,
                  onTap: controller.busy
                      ? null
                      : () => _selectVersion(context, version),
                ),
          ],
        ),
      ),
    );
  }
}

class _AsideLabel extends StatelessWidget {
  const _AsideLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.7,
        height: 1.3,
      ),
    );
  }
}

class _RuntimeRow extends StatelessWidget {
  const _RuntimeRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.brandIcon,
  });

  final IconData icon;
  final String? brandIcon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: brandIcon == null
                  ? Icon(icon, size: 17, color: scheme.onSurfaceVariant)
                  : SizedBox(
                      width: 18,
                      height: 19,
                      child: BrandIcon(brandIcon!, size: 19),
                    ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AsideVersionRow extends StatelessWidget {
  const _AsideVersionRow({
    required this.version,
    required this.selected,
    required this.onTap,
  });

  final VersionSummary version;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: selected ? null : onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    version.id,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? scheme.primary : scheme.onSurface,
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${version.isRelease ? '正式版' : '快照'} · ${formatDate(version.releaseTime)}',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(
                DopllonIconsFill.checkCircle,
                size: 16,
                color: scheme.primary,
              ),
          ],
        ),
      ),
    );
  }
}
