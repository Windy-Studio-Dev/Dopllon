// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import 'widgets/dopllon_icons.dart';

import '../error_text.dart';
import '../models/models.dart';
import '../state/launcher_controller.dart';
import 'widgets/common.dart';
import 'widgets/minecraft_visuals.dart';

Future<bool> showOfflineAccountDialog(
  BuildContext context,
  LauncherController controller,
) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (_) => _OfflineAccountDialog(controller: controller),
  );
  return result ?? false;
}

class _OfflineAccountDialog extends StatefulWidget {
  const _OfflineAccountDialog({required this.controller});

  final LauncherController controller;

  @override
  State<_OfflineAccountDialog> createState() => _OfflineAccountDialogState();
}

class _OfflineAccountDialogState extends State<_OfflineAccountDialog> {
  final TextEditingController _nameController = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) {
      return;
    }
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '请输入玩家名');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.controller.addOfflineAccount(name);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = describeError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.all(24),
      titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 0),
      contentPadding: const EdgeInsets.fromLTRB(22, 16, 22, 8),
      actionsPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      title: Row(
        children: [
          const AppIconTile(icon: DopllonIcons.userPlus, size: 46),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '添加离线账户',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '本地生成 UUID，不向 Mojang 验证',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 430,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameController,
              autofocus: true,
              enabled: !_submitting,
              maxLength: 16,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              onChanged: (_) {
                if (_error != null) {
                  setState(() => _error = null);
                }
              },
              decoration: const InputDecoration(
                labelText: '玩家名',
                hintText: '例如 Steve',
                prefixIcon: Icon(DopllonIcons.at),
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '3–16 位，仅限英文字母、数字和下划线。离线账户适合单人游戏与离线测试；'
              '进入正版服务器仍需微软账户。',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12.5,
                height: 1.55,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: scheme.error.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: scheme.error.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  _error!,
                  style: TextStyle(
                    color: scheme.error,
                    fontSize: 12.5,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting
              ? null
              : () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_submitting) ...[
                Spinner(size: 14, color: scheme.onPrimary),
                const SizedBox(width: 8),
              ],
              Text(_submitting ? '正在添加…' : '添加并设为当前'),
            ],
          ),
        ),
      ],
    );
  }
}

Future<bool> showManualJavaDialog(
  BuildContext context,
  LauncherController controller,
) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (_) => _ManualJavaDialog(controller: controller),
  );
  return result ?? false;
}

class _ManualJavaDialog extends StatefulWidget {
  const _ManualJavaDialog({required this.controller});

  final LauncherController controller;

  @override
  State<_ManualJavaDialog> createState() => _ManualJavaDialogState();
}

class _ManualJavaDialogState extends State<_ManualJavaDialog> {
  late final TextEditingController _pathController;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _pathController = TextEditingController(
      text: widget.controller.settings.javaPath ?? '',
    );
  }

  @override
  void dispose() {
    _pathController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) {
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.controller.setJavaPath(_pathController.text);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = describeError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.all(24),
      titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 0),
      contentPadding: const EdgeInsets.fromLTRB(22, 16, 22, 8),
      actionsPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      title: Row(
        children: [
          const BrandIconTile(brand: 'java', size: 46, iconSize: 27),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '手动指定 Java',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '路径只用于检测和启动，不会被复制或改动',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 500,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _pathController,
              autofocus: true,
              enabled: !_submitting,
              onSubmitted: (_) => _submit(),
              onChanged: (_) {
                if (_error != null) {
                  setState(() => _error = null);
                }
              },
              decoration: const InputDecoration(
                labelText: 'Java 路径',
                hintText: r'C:\Program Files\Java\jdk-25\bin\java.exe',
                prefixIcon: Icon(DopllonIcons.folderOpen),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '可以填写 java 可执行文件、它的 bin 目录，或 Java 主目录。'
              '我们会运行 java -version 来确认路径可用。',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12.5,
                height: 1.55,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: scheme.error.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: scheme.error.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  _error!,
                  style: TextStyle(color: scheme.error, fontSize: 12.5),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting
              ? null
              : () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_submitting) ...[
                Spinner(size: 14, color: scheme.onPrimary),
                const SizedBox(width: 8),
              ],
              Text(_submitting ? '正在检测…' : '检测并使用'),
            ],
          ),
        ),
      ],
    );
  }
}

enum _VersionFilter { all, releases, snapshots }

Future<bool> chooseTargetVersion(
  BuildContext context,
  LauncherController controller,
) async {
  final picked = await showDialog<VersionSummary>(
    context: context,
    builder: (_) => _VersionPickerDialog(controller: controller),
  );
  if (picked == null || !context.mounted) {
    return false;
  }
  try {
    await controller.selectTargetVersion(picked);
    return true;
  } catch (error) {
    if (context.mounted) {
      showAppSnackBar(context, describeError(error), error: true);
    }
    return false;
  }
}

class _VersionPickerDialog extends StatefulWidget {
  const _VersionPickerDialog({required this.controller});

  final LauncherController controller;

  @override
  State<_VersionPickerDialog> createState() => _VersionPickerDialogState();
}

class _VersionPickerDialogState extends State<_VersionPickerDialog> {
  late final List<VersionSummary> _versions;
  final TextEditingController _searchController = TextEditingController();
  _VersionFilter _filter = _VersionFilter.all;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _versions = widget.controller.versions;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<VersionSummary> get _filtered {
    final query = _query.trim().toLowerCase();
    return _versions
        .where((version) {
          if (_filter == _VersionFilter.releases && !version.isRelease) {
            return false;
          }
          if (_filter == _VersionFilter.snapshots && version.isRelease) {
            return false;
          }
          if (query.isNotEmpty && !version.id.toLowerCase().contains(query)) {
            return false;
          }
          return true;
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final targetId = widget.controller.targetVersion?.id;
    final installedIds = widget.controller.installed
        .map((item) => item.versionId)
        .toSet();
    final versions = _filtered;
    return AlertDialog(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.all(24),
      titlePadding: const EdgeInsets.fromLTRB(26, 24, 26, 0),
      contentPadding: const EdgeInsets.fromLTRB(22, 14, 22, 8),
      actionsPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
      title: Row(
        children: [
          const AppIconTile(icon: DopllonIcons.stackSimple, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '选择游戏版本',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '来自 Mojang 官方清单 · 共 ${_versions.length} 个版本',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 610,
        height: 500,
        child: Column(
          children: [
            TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: '搜索版本，例如 26.4 或 1.21',
                prefixIcon: const Icon(DopllonIcons.magnifyingGlass),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: '清空搜索',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(DopllonIcons.x),
                      ),
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: SegmentedButton<_VersionFilter>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: const [
                  ButtonSegment<_VersionFilter>(
                    value: _VersionFilter.all,
                    label: Text('全部'),
                  ),
                  ButtonSegment<_VersionFilter>(
                    value: _VersionFilter.releases,
                    label: Text('正式版'),
                  ),
                  ButtonSegment<_VersionFilter>(
                    value: _VersionFilter.snapshots,
                    label: Text('快照'),
                  ),
                ],
                selected: {_filter},
                onSelectionChanged: (selection) {
                  setState(() => _filter = selection.first);
                },
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: versions.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            DopllonIcons.magnifyingGlass,
                            size: 38,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '没有匹配的版本',
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.only(top: 4, bottom: 6),
                      itemCount: versions.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 4),
                      itemBuilder: (context, index) {
                        final version = versions[index];
                        final isCurrent = version.id == targetId;
                        return Material(
                          color: isCurrent
                              ? scheme.primary.withValues(alpha: 0.09)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => Navigator.of(context).pop(version),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  AppIconTile(
                                    icon: version.isRelease
                                        ? DopllonIcons.cube
                                        : DopllonIcons.flask,
                                    size: 38,
                                    color: scheme.surfaceContainerHigh,
                                    iconColor: scheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            Text(
                                              version.id,
                                              style: TextStyle(
                                                color: scheme.onSurface,
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            if (version.isRelease == false)
                                              const StatusPill(
                                                '快照',
                                                dense: true,
                                              ),
                                            if (installedIds.contains(
                                              version.id,
                                            ))
                                              StatusPill(
                                                '已安装',
                                                dense: true,
                                                background:
                                                    scheme.tertiaryContainer,
                                                foreground:
                                                    scheme.onTertiaryContainer,
                                              ),
                                            if (isCurrent)
                                              StatusPill(
                                                '当前目标',
                                                dense: true,
                                                background:
                                                    scheme.primaryContainer,
                                                foreground:
                                                    scheme.onPrimaryContainer,
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${version.isRelease ? '正式版' : '快照'} · ${formatDate(version.releaseTime)}',
                                          style: TextStyle(
                                            color: scheme.onSurfaceVariant,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    isCurrent
                                        ? DopllonIcons.checkCircle
                                        : DopllonIcons.caretRight,
                                    color: isCurrent
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
      ],
    );
  }
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final scheme = Theme.of(context).colorScheme;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20),
        ),
        content: Text(
          message,
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 13.5,
            height: 1.6,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: scheme.error,
                    foregroundColor: scheme.onError,
                  )
                : null,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

/// Runs an installation and surfaces failures as a styled snack bar. The home
/// page also keeps a persistent progress/error panel for the same operation.
Future<void> installTargetWithFeedback(
  BuildContext context,
  LauncherController controller,
) async {
  try {
    await controller.installTarget();
    if (context.mounted) {
      showAppSnackBar(context, '安装完成，可以启动游戏了。');
    }
  } catch (error) {
    if (context.mounted) {
      showAppSnackBar(context, describeError(error), error: true);
    }
  }
}

/// Launches an installed instance. If the only missing prerequisite is an
/// account, offers to add an offline one and retries automatically.
Future<void> launchWithFeedback(
  BuildContext context,
  LauncherController controller, {
  String? versionId,
}) async {
  Future<void> attempt() async {
    if (versionId == null) {
      await controller.launchTarget();
    } else {
      await controller.launchInstance(versionId);
    }
  }

  try {
    await attempt();
    if (context.mounted) {
      showAppSnackBar(context, '游戏已启动。关闭启动器不会结束游戏进程。');
    }
  } catch (error) {
    if (!context.mounted) {
      return;
    }
    final code = error is LauncherException ? error.code : null;
    if (code == 'no_account') {
      final added = await showOfflineAccountDialog(context, controller);
      if (!added || !context.mounted) {
        return;
      }
      try {
        await attempt();
        if (context.mounted) {
          showAppSnackBar(context, '游戏已启动。关闭启动器不会结束游戏进程。');
        }
      } catch (secondError) {
        if (context.mounted) {
          showAppSnackBar(context, describeError(secondError), error: true);
        }
      }
      return;
    }
    showAppSnackBar(context, describeError(error), error: true);
  }
}
