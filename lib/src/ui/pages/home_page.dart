// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_strings.dart';
import '../../state/launcher_controller.dart';
import '../dialogs.dart';
import '../instance_dialog.dart';
import '../settings_sections.dart';
import '../widgets/common.dart';
import '../widgets/minecraft_visuals.dart';
import '../widgets/player_skin.dart';

/// The Play page: a tonal launch hero, a player card, a compact runtime card
/// and the installed-version list. The page is the primary surface of the
/// launcher; the overview dashboard from the previous iteration was removed
/// so the sidebar and the start page have one clear purpose each.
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
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final strings = AppStrings.resolve(controller.settings.language);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(36, 4, 36, 48),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(title: strings.home, subtitle: _greeting(strings)),
              const SizedBox(height: 22),
              _LaunchHero(controller: controller, onOpenSettings: _goSettings),
              if (controller.running != null) ...[
                const SizedBox(height: 14),
                _RunningBanner(controller: controller, strings: strings),
              ],
              const SizedBox(height: 18),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 920;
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
                        const SizedBox(height: 14),
                        environment,
                      ],
                    );
                  }
                  return IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 5, child: profile),
                        const SizedBox(width: 16),
                        Expanded(flex: 4, child: environment),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Text(
                    strings.installedVersions,
                    style: text.headlineSmall?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (controller.installed.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    _CountPill(count: controller.installed.length),
                  ],
                  const Spacer(),
                  if (controller.installed.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => chooseTargetVersion(context, controller),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(strings.installNewVersion),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (controller.installed.isEmpty)
                _EmptyLibrary(
                  strings: strings,
                  onInstall: () => chooseTargetVersion(context, controller),
                )
              else
                Column(
                  children: [
                    for (final instance in controller.installed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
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

class _CountPill extends StatelessWidget {
  const _CountPill({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$count',
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: scheme.onSecondaryContainer,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _LaunchHero extends StatelessWidget {
  const _LaunchHero({required this.controller, required this.onOpenSettings});

  final LauncherController controller;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;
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

    final progress = controller.installProgress;
    final showProgress =
        progress != null &&
        (controller.busy || controller.installError != null);
    final heroStart = isDark ? scheme.primaryContainer : scheme.primary;
    final heroEnd = Color.lerp(
      heroStart,
      scheme.tertiary,
      isDark ? 0.38 : 0.32,
    )!;
    final buttonForeground = isDark ? scheme.primaryContainer : scheme.primary;
    final onHero = Colors.white;
    final muted = Colors.white.withValues(alpha: 0.78);

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [heroStart, heroEnd],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -64,
              top: -92,
              child: IgnorePointer(
                child: Container(
                  width: 260,
                  height: 260,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Colors.white.withValues(alpha: 0.16),
                        Colors.white.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 10,
              bottom: -44,
              child: IgnorePointer(
                child: Transform.rotate(
                  angle: -0.16,
                  child: ExcludeSemantics(
                    child: BrandIcon(
                      'minecraft',
                      size: 234,
                      color: Colors.white.withValues(alpha: 0.13),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 22, 24, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const MinecraftWordmark(height: 18),
                      ),
                      const Spacer(),
                      _HeroStatusPill(
                        installed: installed != null,
                        label: installed != null
                            ? strings.installedTag
                            : strings.notInstalledTag,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    target == null
                        ? strings.notSelectedVersion
                        : 'Minecraft ${target.id}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.displaySmall?.copyWith(
                      color: onHero,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    target == null
                        ? strings.launchHeroSubtitle
                        : (target.isRelease
                              ? strings.releaseLabel
                              : strings.snapshotLabel),
                    style: text.bodyLarge?.copyWith(
                      color: muted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (target != null && installed != null) ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _HeroMeta(
                          icon: Icons.terminal_rounded,
                          text: 'Java ${installed.javaMajor}',
                        ),
                        if (installed.lastPlayedAt != null)
                          _HeroMeta(
                            icon: Icons.schedule_rounded,
                            text: strings.lastPlayed(
                              formatRelative(
                                installed.lastPlayedAt,
                                chinese: strings.isZh,
                              ),
                            ),
                          ),
                        if (installed.isolated)
                          _HeroMeta(
                            icon: Icons.sd_storage_rounded,
                            text: strings.isolatedTag,
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      FilledButton.icon(
                        key: const ValueKey('home-launch-button'),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: buttonForeground,
                          disabledBackgroundColor: Colors.white.withValues(
                            alpha: 0.24,
                          ),
                          disabledForegroundColor: Colors.white.withValues(
                            alpha: 0.8,
                          ),
                          minimumSize: const Size(216, 54),
                          padding: const EdgeInsets.symmetric(horizontal: 26),
                          textStyle: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: onPressed,
                        icon: Icon(icon, size: 22),
                        label: Text(label),
                      ),
                      if (showArrow) ...[
                        const SizedBox(width: 10),
                        IconButton(
                          key: const ValueKey('home-version-dropdown'),
                          tooltip: strings.selectVersionTip,
                          onPressed: () =>
                              chooseTargetVersion(context, controller),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.16,
                            ),
                            foregroundColor: Colors.white,
                            fixedSize: const Size(54, 54),
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.24),
                            ),
                          ),
                          icon: const Icon(Icons.expand_more_rounded, size: 26),
                        ),
                      ],
                    ],
                  ),
                  if (account == null) ...[
                    const SizedBox(height: 14),
                    _HeroNote(
                      icon: Icons.person_add_alt_1_outlined,
                      text: strings.selectAccountFirst,
                    ),
                  ],
                  if (installed != null &&
                      !controller.javaDetecting &&
                      controller.preferredJava == null) ...[
                    const SizedBox(height: 14),
                    _HeroNote(
                      icon: Icons.warning_amber_rounded,
                      text: strings.javaMissingHint,
                      actionLabel: strings.configureJava,
                      onAction: onOpenSettings,
                    ),
                  ],
                  if (showProgress) ...[
                    const SizedBox(height: 18),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: controller.installError == null
                            ? progress.clampedFraction
                            : null,
                        minHeight: 6,
                        color: Colors.white,
                        backgroundColor: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            controller.installError ??
                                '${progress.label} · ${progress.detail}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(
                              color: controller.installError == null
                                  ? muted
                                  : const Color(0xFFFFE0DC),
                              height: 1.4,
                            ),
                          ),
                        ),
                        if (controller.installError != null)
                          TextButton(
                            onPressed: controller.hasRunningGame
                                ? null
                                : () => installTargetWithFeedback(
                                    context,
                                    controller,
                                  ),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              disabledForegroundColor: Colors.white38,
                            ),
                            child: Text(strings.retryInstall),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroStatusPill extends StatelessWidget {
  const _HeroStatusPill({required this.installed, required this.label});

  final bool installed;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            installed
                ? Icons.check_circle_rounded
                : Icons.cloud_download_outlined,
            size: 15,
            color: installed
                ? const Color(0xFFB9F5D0)
                : scheme.primaryContainer,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _HeroMeta extends StatelessWidget {
  const _HeroMeta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white.withValues(alpha: 0.82)),
          const SizedBox(width: 5),
          Text(
            text,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Colors.white.withValues(alpha: 0.9),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroNote extends StatelessWidget {
  const _HeroNote({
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
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 17, color: Colors.white.withValues(alpha: 0.86)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: textTheme.bodySmall?.copyWith(
                color: Colors.white.withValues(alpha: 0.9),
                height: 1.35,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              child: Text(actionLabel!),
            ),
        ],
      ),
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
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.sports_esports_rounded,
              size: 18,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.runningLabel,
                  style: text.titleSmall?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  strings.runningProcess(running.pid),
                  style: text.bodySmall?.copyWith(
                    color: scheme.onPrimaryContainer.withValues(alpha: 0.78),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            key: const ValueKey('home-refresh-running'),
            tooltip: strings.refreshRunningTip,
            onPressed: controller.refreshRunningState,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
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
      borderRadius: BorderRadius.circular(24),
      side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
    );
    if (account == null) {
      return Card(
        color: scheme.surfaceContainerLow,
        shape: shape,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: scheme.primaryContainer,
                    child: Icon(
                      Icons.person_add_alt_1_outlined,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.noAccount,
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          strings.noAccountBody,
                          style: text.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: onManage,
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                  label: Text(strings.addAccount),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Card(
      color: scheme.surfaceContainerLow,
      shape: shape,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              width: 108,
              height: 132,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [scheme.secondaryContainer, scheme.primaryContainer],
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  Positioned(
                    right: -22,
                    top: -22,
                    child: Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: PlayerSkinRender(account: account, height: 126),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 18),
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
                          style: text.headlineSmall?.copyWith(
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
                    strings.accountKind(account.kind),
                    style: text.labelLarge?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      StatusPill(
                        strings.accountSkin(account.kind),
                        dense: true,
                        icon: Icons.brush_outlined,
                        background: scheme.secondaryContainer,
                        foreground: scheme.onSecondaryContainer,
                      ),
                      StatusPill(
                        strings.accountVerification(account.kind),
                        dense: true,
                        icon: Icons.verified_user_outlined,
                        background: scheme.surfaceContainerHigh,
                        foreground: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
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
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 4),
              child: Text(
                strings.environmentTitle,
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            _EnvironmentRow(
              leading: const BrandIcon('java', size: 21),
              label: strings.javaSection,
              value: java != null
                  ? 'Java ${java.major}'
                  : (controller.javaDetecting && controller.javaRuntimes.isEmpty
                        ? strings.javaDetecting
                        : strings.javaNotFound),
              detail: java == null
                  ? null
                  : '${strings.javaSourceLabel(java.source)} · ${java.version}',
              onTap: () => onOpen(SettingsSection.java),
            ),
            _EnvironmentRow(
              leading: Icon(
                Icons.memory_rounded,
                size: 21,
                color: scheme.primary,
              ),
              label: strings.memoryTitle,
              value: '${controller.settings.memoryMb} MB',
              onTap: () => onOpen(SettingsSection.game),
            ),
            _EnvironmentRow(
              leading: Icon(
                Icons.folder_open_rounded,
                size: 21,
                color: scheme.primary,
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
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.secondaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: leading,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: text.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (detail != null) ...[
                    const SizedBox(height: 1),
                    Text(
                      detail!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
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
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Row(
          children: [
            Container(
              width: 62,
              height: 62,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.secondaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: BrandIcon('minecraft', size: 38),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.noInstalled,
                    style: text.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    strings.noInstalledSubtitle,
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            FilledButton.icon(
              onPressed: onInstall,
              icon: const Icon(Icons.download_rounded, size: 19),
              label: Text(strings.installGame),
            ),
          ],
        ),
      ),
    );
  }
}
