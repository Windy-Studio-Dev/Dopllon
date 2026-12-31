// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../error_text.dart';
import '../../l10n/app_strings.dart';
import '../../models/models.dart';
import '../../state/launcher_controller.dart';
import '../dialogs.dart';
import '../widgets/common.dart';

/// Local mod manager for one installed instance.
///
/// It intentionally does only local file work: list the instance's `mods/`
/// folder, import .jar files without overwriting, open the folder and remove a
/// single file after confirmation. Loader installation and online mod search
/// remain future work and are described as such in the empty state.
class ModsPage extends StatefulWidget {
  const ModsPage({super.key, required this.controller});

  final LauncherController controller;

  @override
  State<ModsPage> createState() => _ModsPageState();
}

class _ModsPageState extends State<ModsPage> {
  InstalledInstance? _instance() {
    final controller = widget.controller;
    final target = controller.installedTarget;
    if (target != null) {
      return target;
    }
    final installed = controller.installed;
    return installed.isEmpty ? null : installed.first;
  }

  Directory _modsDirectory(InstalledInstance instance) {
    return Directory(
      p.join(widget.controller.resolvedGameDir(instance), 'mods'),
    );
  }

  List<File> _listMods(Directory directory) {
    if (!directory.existsSync()) {
      return const <File>[];
    }
    try {
      final files = directory
          .listSync(followLinks: false)
          .whereType<File>()
          .toList(growable: false);
      files.sort(
        (a, b) => p
            .basename(a.path)
            .toLowerCase()
            .compareTo(p.basename(b.path).toLowerCase()),
      );
      return files;
    } on FileSystemException {
      return const <File>[];
    }
  }

  Future<void> _openFolder(Directory directory) async {
    try {
      await directory.create(recursive: true);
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
        showAppSnackBar(context, describeError(error), error: true);
      }
    }
  }

  Future<void> _importMods(Directory directory) async {
    final strings = AppStrings.resolve(widget.controller.settings.language);
    try {
      final picked = await openFiles(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'Mods', extensions: ['jar']),
        ],
      );
      if (picked.isEmpty) {
        return;
      }
      await directory.create(recursive: true);
      var imported = 0;
      for (final file in picked) {
        final name = p.basename(file.path);
        final destination = File(p.join(directory.path, name));
        if (await destination.exists()) {
          if (mounted) {
            showAppSnackBar(context, strings.modsFileExists(name), error: true);
          }
          continue;
        }
        await File(file.path).copy(destination.path);
        imported++;
      }
      if (!mounted) {
        return;
      }
      if (imported > 0) {
        showAppSnackBar(context, strings.modsImportDone(imported));
        setState(() {});
      }
    } catch (error) {
      if (mounted) {
        showAppSnackBar(context, describeError(error), error: true);
      }
    }
  }

  Future<void> _removeMod(File file) async {
    final strings = AppStrings.resolve(widget.controller.settings.language);
    final name = p.basename(file.path);
    final confirmed = await showConfirmDialog(
      context,
      title: strings.modsRemoveTitle,
      message: strings.modsRemoveBody(name),
      confirmLabel: strings.modsRemoveAction,
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    try {
      await file.delete();
      if (mounted) {
        showAppSnackBar(context, strings.modsRemoved(name));
        setState(() {});
      }
    } catch (error) {
      if (mounted) {
        showAppSnackBar(context, describeError(error), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.resolve(widget.controller.settings.language);
    final instance = _instance();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 4, 32, 48),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (instance == null) ...[
                PageHeader(
                  title: strings.mods,
                  subtitle: strings.modsPageSubtitle,
                ),
                const SizedBox(height: 16),
                InfoBanner(
                  key: const ValueKey('mods-page'),
                  icon: Icons.extension_outlined,
                  title: strings.modsNoInstanceTitle,
                  message: strings.modsNoInstanceBody,
                ),
              ] else
                _ModsContent(
                  controller: widget.controller,
                  strings: strings,
                  instance: instance,
                  directory: _modsDirectory(instance),
                  files: _listMods(_modsDirectory(instance)),
                  onImport: () => _importMods(_modsDirectory(instance)),
                  onOpenFolder: () => _openFolder(_modsDirectory(instance)),
                  onRemove: _removeMod,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModsContent extends StatelessWidget {
  const _ModsContent({
    required this.controller,
    required this.strings,
    required this.instance,
    required this.directory,
    required this.files,
    required this.onImport,
    required this.onOpenFolder,
    required this.onRemove,
  });

  final LauncherController controller;
  final AppStrings strings;
  final InstalledInstance instance;
  final Directory directory;
  final List<File> files;
  final VoidCallback onImport;
  final VoidCallback onOpenFolder;
  final void Function(File file) onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Column(
      key: const ValueKey('mods-page'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: strings.mods,
          subtitle: strings.modsPageSubtitle,
          trailing: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const ValueKey('mods-open-folder'),
                onPressed: onOpenFolder,
                icon: const Icon(Icons.folder_open_outlined, size: 18),
                label: Text(strings.modsOpenFolderAction),
              ),
              FilledButton.icon(
                key: const ValueKey('mods-import'),
                onPressed: onImport,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(strings.modsImportAction),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Card(
          color: scheme.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: scheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Minecraft ${instance.versionId}',
                            style: text.titleMedium?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Tooltip(
                            message: directory.path,
                            child: Text(
                              directory.path,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      strings.modsFileCount(files.length),
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Divider(color: scheme.outlineVariant),
                if (files.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 26),
                    child: Column(
                      children: [
                        Icon(
                          Icons.folder_open_outlined,
                          size: 32,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          strings.modsEmptyTitle,
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: Text(
                            strings.modsEmptyBody,
                            textAlign: TextAlign.center,
                            style: text.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (var i = 0; i < files.length; i++) ...[
                    if (i > 0) Divider(color: scheme.outlineVariant),
                    _ModFileRow(
                      file: files[i],
                      onRemove: () => onRemove(files[i]),
                    ),
                  ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline_rounded,
              size: 17,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                strings.modsLocalOnlyNote,
                style: text.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ModFileRow extends StatelessWidget {
  const _ModFileRow({required this.file, required this.onRemove});

  final File file;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final name = p.basename(file.path);
    int size = 0;
    try {
      size = file.lengthSync();
    } on FileSystemException {
      // Keep the row readable even if the file vanished concurrently.
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4, right: 2),
      child: Row(
        children: [
          Icon(
            Icons.extension_outlined,
            size: 20,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  formatBytes(size),
                  style: text.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: AppStrings.resolve(
              Localizations.maybeLocaleOf(context)?.languageCode == 'zh'
                  ? AppLanguage.zh
                  : AppLanguage.en,
            ).modsRemoveAction,
            onPressed: onRemove,
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}
