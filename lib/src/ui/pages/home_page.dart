// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../error_text.dart';
import '../../l10n/app_strings.dart';
import '../../state/launcher_controller.dart';
import '../dialogs.dart';
import '../instance_dialog.dart';
import '../settings_sections.dart';
import '../widgets/common.dart';
import '../widgets/minecraft_visuals.dart';
import '../widgets/player_skin.dart';

/// The Play page. Its layout follows the calm desktop-launcher pattern used by
/// HMCL and PCL2 Community Edition: a single quiet launch card, account and
/// environment information in plain bordered cards, and a simple instance
/// list. One blue accent on neutral surfaces; no decorative gradients.
class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.controller,
    required this.onNavigate,
    this.onOpenSettings,
  });

  final LauncherController controller;
  final ValueChanged<int> onNavigate;
  final void Function([SettingsSection? section])? onOpenSettings;

  String _greeting(AppStrings strings) {
    final account = controller.activeAccount;
    final target = controller.targetVersion;
    final installed = controller.installedTarget;
    if (account == null) {
      return strings.greetingNoAccount;
    }
    if (installed != null && target != null) {
      return strings.greetingReady(account.name, target.id);
    }
    if (target != null) {
      return strings.greetingTarget(account.name, target.id);
    }
    return strings.greetingLoading(account.name);
  }

  void _goSettings([SettingsSection section = SettingsSection.game]) {
    final open = onOpenSettings;
    if (open != null) {
      open(section);
    } else {
      onNavigate(4);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final strings = AppStrings.resolve(controller.settings.language);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 4, 32, 48),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(title: strings.home, subtitle: _greeting(strings)),
              const SizedBox(height: 18),
              _LaunchCard(
                controller: controller,
                onOpenSettings: () => _goSettings(SettingsSection.game),
              ),
              if (controller.running != null) ...[
                const SizedBox(height: 10),
                _RunningBanner(controller: controller, strings: strings),
              ],
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 860;
                  final profile = _PlayerProfileCard(
                    controller: controller,
                    strings: strings,
                    onManage: () => onNavigate(3),
                  );
                  final environment = _EnvironmentCard(
                    controller: controller,
                    strings: strings,
                    onOpen: (section) {
                      if (onOpenSettings != null) {
                        onOpenSettings!(section);
                      } else {
                        onNavigate(4);
                      }
                    },
                  );
                  if (!wide) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        profile,
                        const SizedBox(height: 10),
                        environment,
                      ],
                    );
                  }
                  return IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 5, child: profile),
                        const SizedBox(width: 12),
                        Expanded(flex: 4, child: environment),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Text(
                    strings.installedVersions,
                    style: text.titleLarge?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (controller.installed.isNotEmpty)
                    Text(
                      '${controller.installed.length}',
                      style: text.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  const Spacer(),
                  if (controller.installed.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => onNavigate(5),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(strings.installNewVersion),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              if (controller.installed.isEmpty)
                _EmptyLibrary(strings: strings, onInstall: () => onNavigate(5))
              else
                Column(
                  children: [
                    for (final instance in controller.installed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: InstanceRow(
                          instance: instance,
                          strings: strings,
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
                          onManage: () => showInstanceSettingsDialog(
                            context,
                            controller,
                            instance.versionId,
                          ),
                          onOpenFolder: () => _openInstanceFolder(
                            context,
                            controller.resolvedGameDir(instance),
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

Future<void> _openInstanceFolder(BuildContext context, String path) async {
  try {
    final directory = Directory(path);
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    if (Platform.isWindows) {
      await Process.start('explorer.exe', [
        directory.path,
      ], mode: ProcessStartMode.detached);
    } else if (Platform.isMacOS) {
      await Process.start('open', [directory.path]);
    } else if (Platform.isLinux) {
      await Process.start('xdg-open', [directory.path]);
    }
  } catch (error) {
    if (context.mounted) {
      showAppSnackBar(context, describeError(error), error: true);
    }
  }
}

class _LaunchCard extends StatelessWidget {
  const _LaunchCard({required this.controller, required this.onOpenSettings});

  final LauncherController controller;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final strings = AppStrings.resolve(controller.settings.language);
    final target = controller.targetVersion;
    final installed = controller.installedTarget;
    final account = controller.activeAccount;

    String label = strings.loadingVersions;
    IconData icon = Icons.arrow_forward_rounded;
    VoidCallback? onPressed;
    bool showArrow = false;
    if (target == null) {
      if (controller.versionsLoading) {
        label = strings.loadingVersions;
        icon = Icons.sync_rounded;
      } else {
        label = strings.retryVersion;
        icon = Icons.refresh_rounded;
        onPressed = () => controller.refreshVersions();
      }
    } else if (controller.busy) {
      label = strings.installing;
      icon = Icons.sync_rounded;
    } else if (controller.launching) {
      label = strings.launching;
      icon = Icons.sync_rounded;
    } else if (controller.isRunningTarget) {
      label = strings.runningLabel;
      icon = Icons.check_circle_rounded;
    } else if (controller.hasRunningGame) {
      label = strings.anotherRunning;
      icon = Icons.hourglass_bottom_rounded;
    } else if (installed != null) {
      label = strings.playGame;
      icon = Icons.play_arrow_rounded;
      onPressed = () => launchWithFeedback(context, controller);
      showArrow = true;
    } else {
      label = strings.installGame;
      icon = Icons.download_rounded;
      onPressed = () => installTargetWithFeedback(context, controller);
      showArrow = true;
    }

    final meta = <String>[
      if (target != null)
        target.isRelease ? strings.releaseLabel : strings.snapshotLabel,
      if (installed != null) strings.installedTag,
      if (installed != null) 'Java ${installed.javaMajor}',
      if (installed?.lastPlayedAt != null)
        strings.lastPlayed(
          formatRelative(installed!.lastPlayedAt, chinese: strings.isZh),
        ),
      if (installed?.isolated == true) strings.isolatedTag,
    ];
    final progress = controller.installProgress;
    final showProgress =
        progress != null &&
        (controller.busy || controller.installError != null);

    return Card(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const BrandIcon('minecraft', size: 42),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        target == null
                            ? strings.notSelectedVersion
                            : 'Minecraft ${target.id}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleLarge?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        meta.isEmpty
                            ? strings.launchHeroSubtitle
                            : meta.join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                _LaunchActions(
                  label: label,
                  icon: icon,
                  onPressed: onPressed,
                  showArrow: showArrow,
                  onPickVersion: () => chooseTargetVersion(context, controller),
                  tooltip: strings.selectVersionTip,
                ),
              ],
            ),
            if (account == null) ...[
              const SizedBox(height: 14),
              _NoticeLine(
                icon: Icons.person_add_alt_1_outlined,
                text: strings.selectAccountFirst,
              ),
            ],
            if (installed != null &&
                !controller.javaDetecting &&
                controller.preferredJava == null) ...[
              const SizedBox(height: 10),
              _NoticeLine(
                icon: Icons.warning_amber_rounded,
                text: strings.javaMissingHint,
                actionLabel: strings.configureJava,
                onAction: onOpenSettings,
              ),
            ],
            if (showProgress) ...[
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: controller.installError == null
                      ? progress.clampedFraction
                      : null,
                  minHeight: 4,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      controller.installError ??
                          '${progress.label} · ${progress.detail}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(
                        color: controller.installError == null
                            ? scheme.onSurfaceVariant
                            : scheme.error,
                        height: 1.4,
                      ),
                    ),
                  ),
                  if (controller.installError != null)
                    TextButton(
                      onPressed: controller.hasRunningGame
                          ? null
                          : () =>
                                installTargetWithFeedback(context, controller),
                      child: Text(strings.retryInstall),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LaunchActions extends StatelessWidget {
  const _LaunchActions({
    required this.label,
    required this.icon,
    required this.onPressed,
    required this.showArrow,
    required this.onPickVersion,
    required this.tooltip,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool showArrow;
  final VoidCallback onPickVersion;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton.icon(
          key: const ValueKey('home-launch-button'),
          style: FilledButton.styleFrom(
            minimumSize: const Size(148, 46),
            padding: const EdgeInsets.symmetric(horizontal: 22),
            textStyle: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          onPressed: onPressed,
          icon: Icon(icon, size: 20),
          label: Text(label),
        ),
        if (showArrow) ...[
          const SizedBox(width: 6),
          IconButton.outlined(
            key: const ValueKey('home-version-dropdown'),
            tooltip: tooltip,
            onPressed: onPickVersion,
            icon: const Icon(Icons.expand_more_rounded, size: 22),
          ),
        ],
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
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Icon(icon, size: 17, color: scheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.35,
            ),
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

class _RunningBanner extends StatelessWidget {
  const _RunningBanner({required this.controller, required this.strings});

  final LauncherController controller;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final running = controller.running!;
    return Card(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
        child: Row(
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                color: Color(0xFF19A974),
                shape: BoxShape.circle,
              ),
              child: SizedBox(width: 8, height: 8),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${strings.runningLabel} · ${strings.runningProcess(running.pid)}',
                style: text.bodyMedium?.copyWith(color: scheme.onSurface),
              ),
            ),
            IconButton(
              key: const ValueKey('home-refresh-running'),
              tooltip: strings.refreshRunningTip,
              onPressed: controller.refreshRunningState,
              icon: const Icon(Icons.refresh_rounded, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayerProfileCard extends StatelessWidget {
  const _PlayerProfileCard({
    required this.controller,
    required this.strings,
    required this.onManage,
  });

  final LauncherController controller;
  final AppStrings strings;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final account = controller.activeAccount;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: scheme.outlineVariant),
    );
    if (account == null) {
      return Card(
        color: scheme.surfaceContainerLowest,
        shape: shape,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                strings.noAccount,
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                strings.noAccountBody,
                style: text.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: onManage,
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                label: Text(strings.addAccount),
              ),
            ],
          ),
        ),
      );
    }
    return Card(
      color: scheme.surfaceContainerLowest,
      shape: shape,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 92,
              height: 112,
              alignment: Alignment.bottomCenter,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: PlayerSkinRender(account: account, height: 106),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          account.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleLarge?.copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: onManage,
                        child: Text(strings.manage),
                      ),
                    ],
                  ),
                  Text(
                    '${strings.accountKind(account.kind)} · '
                    '${strings.accountVerification(account.kind)} · '
                    '${strings.accountSkin(account.kind)}',
                    maxLines: 2,
                    style: text.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.fingerprint_rounded,
                        size: 15,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Tooltip(
                          message: account.uuid,
                          child: SelectableText(
                            account.uuid,
                            maxLines: 1,
                            style: text.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      ),
                    ],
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

class _EnvironmentCard extends StatelessWidget {
  const _EnvironmentCard({
    required this.controller,
    required this.strings,
    required this.onOpen,
  });

  final LauncherController controller;
  final AppStrings strings;
  final void Function(SettingsSection section) onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final java = controller.preferredJava;
    return Card(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 2),
              child: Text(
                strings.environmentTitle,
                style: text.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            _EnvironmentRow(
              leading: const BrandIcon('java', size: 20),
              label: strings.javaSection,
              value: java != null
                  ? 'Java ${java.major}'
                  : (controller.javaDetecting && controller.javaRuntimes.isEmpty
                        ? strings.javaDetecting
                        : strings.javaNotFound),
              detail: java == null
                  ? null
                  : '${strings.javaSourceLabel(java.source)} · ${java.version}',
              onTap: () => onOpen(SettingsSection.game),
            ),
            _EnvironmentRow(
              leading: Icon(
                Icons.memory_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
              label: strings.memoryTitle,
              value: '${controller.settings.memoryMb} MB',
              onTap: () => onOpen(SettingsSection.game),
            ),
            _EnvironmentRow(
              leading: Icon(
                Icons.folder_open_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
              label: strings.gameDirectory,
              value: controller.gameDirectory,
              tooltip: controller.gameDirectory,
              onTap: () => onOpen(SettingsSection.downloads),
            ),
          ],
        ),
      ),
    );
  }
}

class _EnvironmentRow extends StatelessWidget {
  const _EnvironmentRow({
    required this.leading,
    required this.label,
    required this.value,
    required this.onTap,
    this.detail,
    this.tooltip,
  });

  final Widget leading;
  final String label;
  final String value;
  final VoidCallback onTap;
  final String? detail;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    Widget row = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(8),
              ),
              child: leading,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: text.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (detail != null)
                    Text(
                      detail!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
    if (tooltip != null) {
      row = Tooltip(message: tooltip!, child: row);
    }
    return row;
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.strings, required this.onInstall});

  final AppStrings strings;
  final VoidCallback onInstall;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const BrandIcon('minecraft', size: 34),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.noInstalled,
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    strings.noInstalledSubtitle,
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            FilledButton.tonalIcon(
              onPressed: onInstall,
              icon: const Icon(Icons.download_rounded, size: 18),
              label: Text(strings.installGame),
            ),
          ],
        ),
      ),
    );
  }
}
