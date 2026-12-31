// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_strings.dart';
import '../../models/models.dart';
import '../../state/launcher_controller.dart';
import '../settings_sections.dart';
import '../widgets/common.dart';
import '../widgets/m3_cards.dart';
import '../widgets/player_skin.dart';

/// Material 3 dashboard overview: a calm summary of the launcher state with
/// four status tiles (account, instances, Java, download source) and quick
/// actions. Kept intentionally simple: standard cards, list tiles and
/// filled-tonal buttons following the Material 3 guidance.
class OverviewPage extends StatelessWidget {
  const OverviewPage({
    super.key,
    required this.controller,
    required this.onNavigate,
    required this.onOpenSettings,
  });

  final LauncherController controller;
  final ValueChanged<int> onNavigate;
  final void Function([SettingsSection? section]) onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final strings = AppStrings.resolve(controller.settings.language);
    final account = controller.activeAccount;
    final installed = controller.installed;
    final java = controller.preferredJava;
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
                title: strings.overview,
                subtitle: strings.overviewSubtitle,
              ),
              const SizedBox(height: 18),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 900
                      ? 4
                      : (constraints.maxWidth >= 560 ? 2 : 1);
                  final width =
                      (constraints.maxWidth - 12 * (columns - 1)) / columns;
                  final tiles = [
                    _StatTile(
                      icon: Icons.person_outline,
                      label: strings.accounts,
                      value: account?.name ?? strings.noAccount,
                      detail: account == null
                          ? strings.overviewAddAccountHint
                          : accountKindLabel(account.kind),
                      onTap: () => onNavigate(4),
                    ),
                    _StatTile(
                      icon: Icons.videogame_asset_outlined,
                      label: strings.installedVersions,
                      value: '${installed.length}',
                      detail: installed.isEmpty
                          ? strings.notInstalledTag
                          : installed
                                .map((e) => e.versionId)
                                .take(2)
                                .join(' · '),
                      onTap: () => onNavigate(2),
                    ),
                    _StatTile(
                      icon: Icons.local_cafe_outlined,
                      label: strings.javaSection,
                      value: java == null
                          ? strings.overviewNotDetected
                          : 'Java ${java.major}',
                      detail: java == null
                          ? strings.overviewJavaHint
                          : java.source,
                      onTap: () => onOpenSettings(SettingsSection.java),
                    ),
                    _StatTile(
                      icon: Icons.download_outlined,
                      label: strings.downloadsSection,
                      value:
                          controller.downloadSource == DownloadSource.official
                          ? strings.overviewOfficial
                          : strings.overviewMirror,
                      detail:
                          '${controller.settings.memoryMb} MB · ${controller.settings.maxDownloadConcurrency}${strings.overviewParallelSuffix}',
                      onTap: () => onOpenSettings(SettingsSection.downloads),
                    ),
                  ];
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final tile in tiles)
                        SizedBox(width: width, child: tile),
                    ],
                  );
                },
              ),
              const SizedBox(height: 22),
              PaddedCard(
                filled: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: scheme.secondaryContainer,
                          child: Icon(
                            Icons.rocket_launch_outlined,
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strings.overviewQuickActions,
                                style: text.titleLarge,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                account == null
                                    ? strings.overviewAddAccountHint
                                    : '${account.name} · ${strings.overviewWelcomeBack}',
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
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        FilledButton.icon(
                          onPressed: () => onNavigate(1),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(strings.overviewStart),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () =>
                              onOpenSettings(SettingsSection.downloads),
                          icon: const Icon(Icons.folder_open_outlined),
                          label: Text(strings.overviewDirectories),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () => onOpenSettings(SettingsSection.game),
                          icon: const Icon(Icons.memory),
                          label: Text(strings.performanceSection),
                        ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              onOpenSettings(SettingsSection.appearance),
                          icon: const Icon(Icons.translate),
                          label: Text(strings.languageSection),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              PaddedCard(
                filled: false,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.verified_user_outlined, color: scheme.primary),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.overviewSafeTitle,
                            style: text.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            strings.overviewSafeBody,
                            style: text.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card.outlined(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: scheme.secondaryContainer,
                    child: Icon(
                      icon,
                      size: 18,
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      style: text.labelLarge?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                value,
                style: text.titleLarge?.copyWith(color: scheme.onSurface),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
