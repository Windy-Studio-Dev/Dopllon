// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../data/app_paths.dart';
import '../error_text.dart';
import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../state/launcher_controller.dart';
import 'widgets/common.dart';

/// Opens the per-instance settings dialog. Lets the user override memory,
/// Java, the working directory and (for non-custom directories) whether the
/// instance is isolated; nothing is moved or deleted on disk.
Future<void> showInstanceSettingsDialog(
  BuildContext context,
  LauncherController controller,
  String versionId,
) async {
  InstalledInstance? initial;
  for (final instance in controller.installed) {
    if (instance.versionId == versionId) {
      initial = instance;
      break;
    }
  }
  if (initial == null) {
    return;
  }
  await showDialog<bool>(
    context: context,
    builder: (dialogContext) =>
        _InstanceSettingsDialog(controller: controller, instance: initial!),
  );
}

class _InstanceSettingsDialog extends StatefulWidget {
  const _InstanceSettingsDialog({
    required this.controller,
    required this.instance,
  });

  final LauncherController controller;
  final InstalledInstance instance;

  @override
  State<_InstanceSettingsDialog> createState() =>
      _InstanceSettingsDialogState();
}

class _InstanceSettingsDialogState extends State<_InstanceSettingsDialog> {
  late int _memoryMb;
  String? _javaPath;
  String? _gameDirectory;
  late bool _isolated;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final options = widget.instance.launchOptions;
    final settings = widget.controller.settings;
    _memoryMb = options.memoryMb ?? settings.memoryMb;
    _javaPath = options.javaPath;
    _gameDirectory = options.gameDirectory;
    _isolated = widget.instance.isolated;
  }

  Future<void> _apply() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final controller = widget.controller;
      final instance = widget.instance;
      final memory = _memoryMb == controller.settings.memoryMb
          ? null
          : _memoryMb;
      String? normalizedDir;
      final trimmedDir = _gameDirectory?.trim() ?? '';
      if (trimmedDir.isNotEmpty) {
        normalizedDir = p.normalize(p.absolute(trimmedDir));
        final type = await FileSystemEntity.type(normalizedDir);
        if (type == FileSystemEntityType.file ||
            type == FileSystemEntityType.link) {
          throw LauncherException('这个路径是一个文件，请选择一个目录');
        }
        try {
          await Directory(normalizedDir).create(recursive: true);
        } on FileSystemException catch (error) {
          throw LauncherException('无法使用这个目录：${error.message}');
        }
      }
      final options = InstanceLaunchOptions(
        memoryMb: memory,
        javaPath: _javaPath,
        gameDirectory: normalizedDir,
      );
      final changedIsolation =
          normalizedDir == null && _isolated != instance.isolated;
      if (changedIsolation) {
        // Changing the isolation mode recomputes the default working directory
        // for this instance. Existing saves are never moved automatically.
        final layout = GamePaths(
          gameRoot: instance.gameRoot,
          isolated: _isolated,
        );
        await controller.updateInstanceOptions(
          instance.versionId,
          options,
          isolated: _isolated,
          gameDir: layout.gameDirFor(instance.versionId),
        );
      } else {
        await controller.updateInstanceOptions(instance.versionId, options);
      }
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = describeError(error);
        });
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _pickDirectory() async {
    try {
      final selected = await getDirectoryPath(
        initialDirectory:
            _gameDirectory ??
            widget.controller.resolvedGameDir(widget.instance),
        confirmButtonText: AppStrings.resolve(
          widget.controller.settings.language,
        ).directoryPickerTitle,
      );
      if (selected != null && mounted) {
        setState(() => _gameDirectory = selected);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = describeError(error));
      }
    }
  }

  Future<void> _openGameDirectory(String path) async {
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
      if (mounted) {
        setState(() => _error = describeError(error));
      }
    }
  }

  Future<void> _openLatestLog() async {
    final strings = AppStrings.resolve(widget.controller.settings.language);
    try {
      final directory = widget.controller.paths.logsDir;
      if (!await directory.exists()) {
        if (mounted) {
          showAppSnackBar(context, strings.instanceNoLog);
        }
        return;
      }
      File? latest;
      var latestModified = DateTime.fromMillisecondsSinceEpoch(0);
      final prefix = 'game-${widget.instance.versionId}-';
      await for (final entity in directory.list(followLinks: false)) {
        if (entity is! File) {
          continue;
        }
        final name = p.basename(entity.path);
        if (!name.startsWith(prefix) || !name.endsWith('.log')) {
          continue;
        }
        final modified = (await entity.stat()).modified;
        if (latest == null || modified.isAfter(latestModified)) {
          latest = entity;
          latestModified = modified;
        }
      }
      if (latest == null) {
        if (mounted) {
          showAppSnackBar(context, strings.instanceNoLog);
        }
        return;
      }
      if (Platform.isWindows) {
        await Process.start('notepad.exe', [latest.path]);
      } else if (Platform.isMacOS) {
        await Process.start('open', ['-t', latest.path]);
      } else if (Platform.isLinux) {
        await Process.start('xdg-open', [latest.path]);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = describeError(error));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.resolve(widget.controller.settings.language);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final runtimes = widget.controller.javaRuntimes;
    final effectiveDir =
        _gameDirectory ??
        (widget.instance.launchOptions.gameDirectory) ??
        widget.controller.resolvedGameDir(widget.instance);
    return AlertDialog(
      scrollable: true,
      icon: const Icon(Icons.tune),
      title: Text(
        '${strings.instanceSettings} · Minecraft ${widget.instance.versionId}',
      ),
      content: SizedBox(
        width: 520,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              strings.instanceSettingsSubtitle,
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            Text(strings.instanceMemory, style: text.labelLarge),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Slider(
                    value: _memoryMb.clamp(512, 65536).toDouble(),
                    min: 512,
                    max: 65536,
                    divisions: 127,
                    label: '$_memoryMb MB',
                    onChanged: (v) =>
                        setState(() => _memoryMb = (v / 512).round() * 512),
                  ),
                ),
                SizedBox(
                  width: 110,
                  child: Text('$_memoryMb MB', textAlign: TextAlign.end),
                ),
              ],
            ),
            TextButton(
              onPressed: _memoryMb == widget.controller.settings.memoryMb
                  ? null
                  : () => setState(
                      () => _memoryMb = widget.controller.settings.memoryMb,
                    ),
              child: Text(
                '${strings.inherited} (${widget.controller.settings.memoryMb} MB)',
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String?>(
              initialValue: _javaPath,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: strings.instanceJava,
                border: const OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text(
                    strings.inherited,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                for (final runtime in runtimes)
                  DropdownMenuItem<String?>(
                    value: runtime.executablePath,
                    child: Text(
                      'Java ${runtime.major} · ${strings.javaSourceLabel(runtime.source)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) => setState(() => _javaPath = value),
            ),
            const SizedBox(height: 14),
            Text(strings.instanceGameDir, style: text.labelLarge),
            const SizedBox(height: 6),
            SelectableText(
              effectiveDir,
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: _saving ? null : _pickDirectory,
                  icon: const Icon(Icons.folder_open_outlined, size: 18),
                  label: Text(strings.pickFolder),
                ),
                OutlinedButton(
                  onPressed: _gameDirectory == null
                      ? null
                      : () => setState(() => _gameDirectory = null),
                  child: Text(strings.restoreDefault),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('instance-open-folder'),
                  onPressed: () => _openGameDirectory(effectiveDir),
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: Text(strings.openFolder),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('instance-open-log'),
                  onPressed: _saving ? null : _openLatestLog,
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: Text(strings.instanceOpenLog),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(strings.instanceIsolated),
              subtitle: Text(strings.instanceIsolatedBody),
              value: _isolated,
              onChanged:
                  _gameDirectory != null ||
                      widget.controller.running?.instanceId ==
                          widget.instance.versionId
                  ? null
                  : (value) => setState(() => _isolated = value),
            ),
            if (_gameDirectory != null) ...[
              const SizedBox(height: 8),
              InfoBanner(
                icon: Icons.folder_open_outlined,
                title: strings.instanceGameDir,
                message: strings.instanceCustomDirMismatchHint,
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: text.bodyMedium?.copyWith(color: scheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: Text(strings.cancel),
        ),
        FilledButton(
          key: const ValueKey('instance-settings-apply'),
          onPressed: _saving || widget.controller.busy ? null : _apply,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(strings.applyInstance),
        ),
      ],
    );
  }
}
