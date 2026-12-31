// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_strings.dart';
import '../../models/models.dart';
import '../../state/launcher_controller.dart';
import '../dialogs.dart';
import '../instance_dialog.dart';
import '../settings_sections.dart';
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

  void _goSettings() {
    final open = onOpenSettings;
    if (open != null) {
      open(SettingsSection.game);
    } else {
      onNavigate(4);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final strings = AppStrings.resolve(controller.settings.language);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 48),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(title: strings.home, subtitle: _greeting(strings)),
              const SizedBox(height: 20),
              _LaunchHero(
                controller: controller,
                onNavigate: onNavigate,
                onOpenSettings: _goSettings,
              ),
              if (controller.running != null) ...[
                const SizedBox(height: 12),
                Card.outlined(
                  child: ListTile(
                    leading: const Icon(
                      Icons.circle,
                      color: Colors.teal,
                      size: 16,
                    ),
                    title: Text(strings.runningLabel),
                    subtitle: Text(
                      strings.runningProcess(controller.running!.pid),
                    ),
                    trailing: IconButton(
                      key: const ValueKey('home-refresh-running'),
                      tooltip: strings.refreshRunningTip,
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
                    strings.installedVersions,
                    style: text.headlineSmall?.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                  const Spacer(),
                  if (controller.installed.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => chooseTargetVersion(context, controller),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(strings.installNewVersion),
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
                          onManage: () => showInstanceSettingsDialog(
                            context,
                            controller,
                            instance.versionId,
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
  const _LaunchHero({
    required this.controller,
    required this.onNavigate,
    required this.onOpenSettings,
  });

  final LauncherController controller;
  final ValueChanged<int> onNavigate;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final target = controller.targetVersion;
    final installed = controller.installedTarget;
    final account = controller.activeAccount;

    final strings = AppStrings.resolve(controller.settings.language);
    String label = strings.loadingVersions;
    IconData icon = Icons.arrow_forward_rounded;
    VoidCallback? onPressed;
    bool showArrow = false;
    if (target == null) {
      if (controller.versionsLoading) {
        label = strings.loadingVersions;
        icon = Icons.sync;
      } else {
        label = strings.retryVersion;
        icon = Icons.refresh;
        onPressed = () => controller.refreshVersions();
      }
    } else if (controller.busy) {
      label = strings.installing;
      icon = Icons.sync;
    } else if (controller.launching) {
      label = strings.launching;
      icon = Icons.sync;
    } else if (controller.isRunningTarget) {
      label = strings.runningLabel;
      icon = Icons.check_circle;
    } else if (controller.hasRunningGame) {
      label = strings.anotherRunning;
      icon = Icons.hourglass_bottom;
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
                          ? strings.notSelectedVersion
                          : (target.isRelease
                                ? strings.releaseLabel
                                : strings.snapshotLabel),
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
                  text: installed != null
                      ? strings.installedTag
                      : strings.notInstalledTag,
                ),
              if (installed != null)
                _Meta(
                  icon: Icons.terminal_outlined,
                  text: 'Java ${installed.javaMajor}',
                ),
              if (installed?.lastPlayedAt != null)
                _Meta(
                  icon: Icons.schedule_outlined,
                  text: strings.lastPlayed(
                    formatRelative(installed?.lastPlayedAt),
                  ),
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
                  tooltip: strings.selectVersionTip,
                ),
              const Spacer(),
            ],
          ),
          if (account == null) ...[
            const SizedBox(height: 14),
            _InfoLine(
              icon: Icons.person_add_outlined,
              text: strings.selectAccountFirst,
            ),
          ],
          if (installed != null &&
              !controller.javaDetecting &&
              controller.preferredJava == null) ...[
            const SizedBox(height: 14),
            _InfoLine(
              icon: Icons.warning_amber_outlined,
              text: strings.javaMissingHint,
              actionLabel: strings.configureJava,
              onAction: onOpenSettings,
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
                child: Text(strings.retryInstall),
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
    final strings = AppStrings.resolve(controller.settings.language);
    if (account == null) {
      return Card.filled(
        child: ListTile(
          leading: const Icon(Icons.person_add_outlined, size: 32),
          title: Text(strings.noAccount),
          subtitle: Text(strings.noAccountBody),
          trailing: TextButton.icon(
            onPressed: () => onNavigate(4),
            icon: const Icon(Icons.chevron_right, size: 20),
            label: Text(strings.accounts),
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
    final strings = AppStrings.resolve(controller.settings.language);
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
                  : controller.javaDetecting && controller.javaRuntimes.isEmpty
                  ? strings.javaDetecting
                  : strings.javaNotFound,
              style: text.titleLarge?.copyWith(color: scheme.onSurface),
            ),
            subtitle: Text(
              java != null
                  ? '${java.source} · ${java.version}'
                  : strings.javaMissingSubtitle,
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            trailing: TextButton.icon(
              onPressed: () => onNavigate(4),
              icon: const Icon(Icons.chevron_right, size: 20),
              label: Text(strings.manageJava),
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
              '${controller.settings.memoryMb} MB · ${strings.memoryTitle}',
              style: text.titleLarge?.copyWith(color: scheme.onSurface),
            ),
            subtitle: Text(strings.memorySubtitle),
            trailing: TextButton.icon(
              onPressed: () => onNavigate(4),
              icon: const Icon(Icons.chevron_right, size: 20),
              label: Text(strings.settings),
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
              strings.gameDirectory,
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
              label: Text(strings.settings),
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
    final strings = AppStrings.resolve(
      context
              .findAncestorWidgetOfExactType<HomePage>()
              ?.controller
              .settings
              .language ??
          AppLanguage.system,
    );
    return PaddedCard(
      filled: true,
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const MinecraftWordmark(height: 44),
          const SizedBox(height: 18),
          Text(
            strings.noInstalled,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
          ),
          const SizedBox(height: 6),
          Text(
            strings.noInstalledSubtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: () => onNavigate(1),
            icon: const Icon(Icons.download_rounded, size: 20),
            label: Text(strings.playNow),
          ),
        ],
      ),
    );
  }
}
