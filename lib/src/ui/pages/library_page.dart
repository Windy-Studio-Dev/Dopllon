// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_strings.dart';
import '../../state/launcher_controller.dart';
import '../dialogs.dart';
import '../instance_dialog.dart';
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
              PageHeader(
                title: strings.library,
                subtitle: instances.isEmpty
                    ? strings.librarySubtitle
                    : strings.libraryInstalledCount(instances.length),
                trailing: onInstallNew == null
                    ? null
                    : FilledButton.icon(
                        onPressed: controller.busy ? null : onInstallNew,
                        icon: const Icon(Icons.add, size: 20),
                        label: Text(strings.installNewVersion),
                      ),
              ),
              const SizedBox(height: 16),
              if (controller.busy) _InstallingNotice(controller: controller),
              if (instances.isEmpty)
                _EmptyLibrary(
                  strings: strings,
                  onInstall: onInstallNew ?? () => onNavigate(5),
                )
              else
                Column(
                  children: [
                    for (final instance in instances)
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
              const SizedBox(height: 16),
              InfoBanner(
                icon: Icons.shield_outlined,
                title: strings.libraryIsolationTitle,
                message: strings.libraryIsolationInfo,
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
              AppStrings.resolve(controller.settings.language)
                  .installingMinecraft(controller.targetVersion?.id ?? ''),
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
  const _EmptyLibrary({required this.strings, required this.onInstall});

  final AppStrings strings;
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
            strings.libraryEmpty,
            style: text.headlineSmall?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            strings.noInstalledSubtitle,
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onInstall,
            icon: const Icon(Icons.download_rounded, size: 20),
            label: Text(strings.installMinecraft),
          ),
        ],
      ),
    );
  }
}
