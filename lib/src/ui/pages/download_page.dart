// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import '../../error_text.dart';
import '../../l10n/app_strings.dart';
import '../../models/models.dart';
import '../../state/launcher_controller.dart';
import '../dialogs.dart';
import '../widgets/common.dart';

/// A proper download page: searchable/filterable version list that can
/// install a selected version directly. This is the same flow experienced
/// users expect from a desktop Minecraft launcher, without hiding it behind
/// a modal picker.
class DownloadPage extends StatefulWidget {
  const DownloadPage({super.key, required this.controller});

  final LauncherController controller;

  @override
  State<DownloadPage> createState() => _DownloadPageState();
}

class _DownloadPageState extends State<DownloadPage> {
  final _search = TextEditingController();
  String _filter = 'release';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(VersionSummary version) {
    switch (_filter) {
      case 'release':
        return version.isRelease;
      case 'snapshot':
        return !version.isRelease && version.type.contains('snapshot');
      default:
        return true;
    }
  }

  Future<void> _install(VersionSummary version) async {
    final controller = widget.controller;
    final strings = AppStrings.resolve(controller.settings.language);
    if (controller.busy) {
      return;
    }
    try {
      await controller.selectTargetVersion(version);
      await controller.installTarget();
      if (mounted) {
        showAppSnackBar(context, strings.installedSuccess);
      }
    } catch (error) {
      if (mounted) {
        showAppSnackBar(context, describeError(error), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final strings = AppStrings.resolve(controller.settings.language);
    final all = controller.versions;
    final query = _search.text.trim().toLowerCase();
    final versions = all
        .where(_matches)
        .where(
          (version) =>
              query.isEmpty || version.id.toLowerCase().contains(query),
        )
        .toList(growable: false);
    final installedIds = controller.installed
        .map((instance) => instance.versionId)
        .toSet();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 4, 32, 48),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(
                title: strings.downloadPageTitle,
                subtitle: strings.downloadPageSubtitle,
                trailing: OutlinedButton.icon(
                  key: const ValueKey('download-refresh'),
                  onPressed: controller.versionsLoading
                      ? null
                      : () => controller.refreshVersions(),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(strings.refreshList),
                ),
              ),
              const SizedBox(height: 14),
              if (controller.busy || controller.installError != null) ...[
                _InstallStatusCard(controller: controller, strings: strings),
                const SizedBox(height: 10),
              ],
              Card(
                color: scheme.surfaceContainerLowest,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: scheme.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 40,
                              child: TextField(
                                key: const ValueKey('download-search'),
                                controller: _search,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  hintText: strings.searchVersionsHint,
                                  prefixIcon: const Icon(
                                    Icons.search_rounded,
                                    size: 20,
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Wrap(
                            spacing: 6,
                            children: [
                              ChoiceChip(
                                label: Text(strings.filterAll),
                                selected: _filter == 'all',
                                onSelected: (_) =>
                                    setState(() => _filter = 'all'),
                              ),
                              ChoiceChip(
                                label: Text(strings.filterReleases),
                                selected: _filter == 'release',
                                onSelected: (_) =>
                                    setState(() => _filter = 'release'),
                              ),
                              ChoiceChip(
                                label: Text(strings.filterSnapshots),
                                selected: _filter == 'snapshot',
                                onSelected: (_) =>
                                    setState(() => _filter = 'snapshot'),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            strings.downloadVersionCount(versions.length),
                            style: text.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        height: 430,
                        child: controller.versionsError != null && all.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      controller.versionsError!,
                                      textAlign: TextAlign.center,
                                      style: text.bodyMedium?.copyWith(
                                        color: scheme.error,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    TextButton(
                                      onPressed: () =>
                                          controller.refreshVersions(),
                                      child: Text(strings.retry),
                                    ),
                                  ],
                                ),
                              )
                            : all.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (controller.versionsLoading) ...[
                                      const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                    ],
                                    Text(
                                      controller.versionsLoading
                                          ? strings.loadingVersions
                                          : strings.versionListLoading,
                                      style: text.bodyMedium,
                                    ),
                                  ],
                                ),
                              )
                            : versions.isEmpty
                            ? Center(
                                child: Text(
                                  strings.noMatchingVersions,
                                  style: text.bodyMedium,
                                ),
                              )
                            : ListView.separated(
                                itemCount: versions.length,
                                separatorBuilder: (_, _) => Divider(
                                  height: 1,
                                  color: scheme.outlineVariant.withValues(
                                    alpha: 0.65,
                                  ),
                                ),
                                itemBuilder: (context, index) {
                                  final version = versions[index];
                                  return _VersionRow(
                                    version: version,
                                    strings: strings,
                                    installed: installedIds.contains(
                                      version.id,
                                    ),
                                    isTarget:
                                        controller.targetVersion?.id ==
                                        version.id,
                                    busy: controller.busy,
                                    onInstall: () => _install(version),
                                    onLaunch: () => launchWithFeedback(
                                      context,
                                      controller,
                                      versionId: version.id,
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VersionRow extends StatelessWidget {
  const _VersionRow({
    required this.version,
    required this.strings,
    required this.installed,
    required this.isTarget,
    required this.busy,
    required this.onInstall,
    required this.onLaunch,
  });

  final VersionSummary version;
  final AppStrings strings;
  final bool installed;
  final bool isTarget;
  final bool busy;
  final VoidCallback onInstall;
  final VoidCallback onLaunch;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final type = version.isRelease
        ? strings.instanceReleaseLabel
        : (version.type.contains('snapshot')
              ? strings.instanceSnapshotLabel
              : version.type);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: Icon(
              installed
                  ? Icons.check_circle_rounded
                  : Icons.inventory_2_outlined,
              size: 19,
              color: installed ? scheme.primary : scheme.onSurfaceVariant,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      version.id,
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (isTarget) ...[
                      const SizedBox(width: 8),
                      Text(
                        strings.targetTag,
                        style: text.labelSmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  '$type · ${formatDate(version.releaseTime, chinese: strings.isZh)}'
                  '${installed ? ' · ${strings.installedTag}' : ''}',
                  style: text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (installed)
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: busy ? null : onLaunch,
              icon: const Icon(Icons.play_arrow_rounded, size: 18),
              label: Text(strings.playGame),
            )
          else
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: busy ? null : onInstall,
              icon: const Icon(Icons.download_rounded, size: 18),
              label: Text(strings.installVersionAction),
            ),
        ],
      ),
    );
  }
}

class _InstallStatusCard extends StatelessWidget {
  const _InstallStatusCard({required this.controller, required this.strings});

  final LauncherController controller;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final progress = controller.installProgress;
    final busy = controller.busy;
    final error = controller.installError;
    return Card(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: error != null ? scheme.error : scheme.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (busy)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Icon(Icons.error_outline_rounded, size: 22, color: scheme.error),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    error ??
                        strings.installingMinecraft(
                          controller.targetVersion?.id ?? '',
                        ),
                    style: text.bodyMedium?.copyWith(
                      color: error == null ? scheme.onSurface : scheme.error,
                    ),
                  ),
                  if (busy) ...[
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: progress?.clampedFraction,
                      minHeight: 4,
                    ),
                  ],
                ],
              ),
            ),
            if (error != null)
              TextButton(
                onPressed: () => installTargetWithFeedback(context, controller),
                child: Text(strings.retry),
              ),
          ],
        ),
      ),
    );
  }
}
