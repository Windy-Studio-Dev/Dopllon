// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_strings.dart';
import '../../state/launcher_controller.dart';
import '../dialogs.dart';
import '../instance_dialog.dart';
import '../settings_sections.dart';
import '../widgets/player_skin.dart';

/// The Play page. Deliberately minimal: one quiet card with the player's
/// Minecraft character, the selected version and the primary Play action.
/// Everything else lives in the sidebar or settings.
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
    final strings = AppStrings.resolve(controller.settings.language);
    return LayoutBuilder(
      builder: (context, constraints) {
        final minHeight = math.max(0.0, constraints.maxHeight - 52);
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 4, 32, 48),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: _PlayCard(
                  controller: controller,
                  strings: strings,
                  onOpenSettings: () => _goSettings(SettingsSection.game),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PlayCard extends StatelessWidget {
  const _PlayCard({
    required this.controller,
    required this.strings,
    required this.onOpenSettings,
  });

  final LauncherController controller;
  final AppStrings strings;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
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
        target.isRelease
            ? strings.instanceReleaseLabel
            : strings.instanceSnapshotLabel,
      if (installed != null) strings.installedTag,
    ];
    final progress = controller.installProgress;
    final showProgress =
        progress != null &&
        (controller.busy || controller.installError != null);

    final Widget avatar = account == null
        ? Image.asset(
            'assets/skins/steve_body.png',
            height: 164,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            semanticLabel: 'Minecraft',
          )
        : PlayerSkinRender(account: account, height: 164);

    return Card(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 118,
                  height: 176,
                  alignment: Alignment.bottomCenter,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: avatar,
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        account == null ? strings.noAccount : account.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        target == null
                            ? strings.notSelectedVersion
                            : 'Minecraft ${target.id}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.headlineSmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (meta.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          meta.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          FilledButton.icon(
                            key: const ValueKey('home-launch-button'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(148, 46),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                              ),
                              textStyle: text.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onPressed: onPressed,
                            icon: Icon(icon, size: 20),
                            label: Text(label),
                          ),
                          if (showArrow) ...[
                            const SizedBox(width: 6),
                            IconButton.outlined(
                              key: const ValueKey('home-version-dropdown'),
                              tooltip: strings.selectVersionTip,
                              onPressed: () =>
                                  chooseTargetVersion(context, controller),
                              icon: const Icon(
                                Icons.expand_more_rounded,
                                size: 22,
                              ),
                            ),
                          ],
                          if (installed != null) ...[
                            const SizedBox(width: 6),
                            IconButton(
                              key: ValueKey(
                                'instance-manage-${installed.versionId}',
                              ),
                              tooltip: strings.instanceSettings,
                              onPressed: () => showInstanceSettingsDialog(
                                context,
                                controller,
                                installed.versionId,
                              ),
                              icon: const Icon(Icons.tune_rounded, size: 20),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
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
            if (controller.running != null) ...[
              const SizedBox(height: 14),
              _RunningRow(controller: controller, strings: strings),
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

class _RunningRow extends StatelessWidget {
  const _RunningRow({required this.controller, required this.strings});

  final LauncherController controller;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final running = controller.running!;
    return Row(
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
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
        IconButton(
          key: const ValueKey('home-refresh-running'),
          tooltip: strings.refreshRunningTip,
          onPressed: controller.refreshRunningState,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }
}
