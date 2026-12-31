// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_version.dart';
import '../../error_text.dart';
import '../../l10n/app_strings.dart';
import '../../models/models.dart';
import '../../state/launcher_controller.dart';
import '../dialogs.dart';
import '../settings_sections.dart';
import '../widgets/common.dart';
import '../widgets/m3_cards.dart';
import '../widgets/minecraft_visuals.dart';

extension _SettingsSectionStrings on SettingsSection {
  String labelFor(AppStrings strings) => switch (this) {
    SettingsSection.java => strings.javaSection,
    SettingsSection.game => strings.gameSection,
    SettingsSection.downloads => strings.downloadsSection,
    SettingsSection.performance => strings.performanceSection,
    SettingsSection.general => strings.generalSection,
    SettingsSection.appearance => strings.appearanceSection,
    SettingsSection.about => strings.aboutSection,
  };
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.controller,
    required this.section,
    required this.onSelectSection,
  });

  final LauncherController controller;
  final SettingsSection section;
  final ValueChanged<SettingsSection> onSelectSection;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final strings = AppStrings.resolve(controller.settings.language);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 48),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(
                title: strings.settingsTitle,
                subtitle: strings.settingsSubtitle,
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in SettingsSection.values)
                    ChoiceChip(
                      key: ValueKey('settings-tab-${item.name}'),
                      avatar: Icon(item.icon, size: 18),
                      label: Text(item.labelFor(strings)),
                      selected: item == section,
                      onSelected: (_) => onSelectSection(item),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              switch (section) {
                SettingsSection.java => _JavaSection(controller: controller),
                SettingsSection.game => _GameSection(controller: controller),
                SettingsSection.downloads => _DownloadsSection(
                  controller: controller,
                ),
                SettingsSection.performance => _PerformanceSection(
                  controller: controller,
                ),
                SettingsSection.general => _GeneralSection(
                  controller: controller,
                ),
                SettingsSection.appearance => _AppearanceSection(
                  controller: controller,
                ),
                SettingsSection.about => const _AboutSection(),
              },
              const SizedBox(height: 8),
              Text(
                strings.settingsStoredAt(controller.paths.rootPath),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _JavaSection extends StatelessWidget {
  const _JavaSection({required this.controller});

  final LauncherController controller;

  Future<void> _refresh(BuildContext context) async {
    await controller.refreshJava();
    if (controller.javaError != null && context.mounted) {
      showAppSnackBar(context, controller.javaError!, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final strings = AppStrings.resolve(controller.settings.language);
    final runtimes = controller.javaRuntimes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card.outlined(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const BrandIconTile(brand: 'java', size: 48, iconSize: 28),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.javaRuntimeTitle,
                            style: text.headlineSmall?.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            strings.isZh
                                ? '只读取路径并运行 java -version，不下载、不修改 Java 安装'
                                : 'Only reads paths and runs java -version; never downloads or modifies Java.',
                            style: text.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed: controller.javaDetecting
                          ? null
                          : () => _refresh(context),
                      icon: controller.javaDetecting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh, size: 18),
                      label: Text(
                        controller.javaDetecting
                            ? 'Detecting…'
                            : 'Detect again',
                      ),
                    ),
                  ],
                ),
              ),
              if (controller.javaError != null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Text(
                    '检测时出现问题：${controller.javaError}',
                    style: text.bodyMedium?.copyWith(color: scheme.error),
                  ),
                ),
              _ChoiceTile(
                selected: controller.settings.javaPath == null,
                title: 'Automatically pick the best Java',
                subtitle: 'Matches the version requirement by major release, then picks the nearest newer build.',
                onTap: () => controller.setJavaPath(null),
              ),
              for (final runtime in runtimes)
                _ChoiceTile(
                  selected:
                      controller.configuredRuntime != null &&
                      controller.configuredRuntime!.executablePath ==
                          runtime.executablePath,
                  title: 'Java ${runtime.major} · ${runtime.version}',
                  subtitle: '${runtime.source} · ${runtime.executablePath}',
                  onTap: () => controller.setJavaPath(runtime.executablePath),
                ),
              if (runtimes.isEmpty && !controller.javaDetecting)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Text(
                    'No usable Java detected. Pick a path below or install a compatible Java runtime.',
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () async {
                      final changed = await showManualJavaDialog(
                        context,
                        controller,
                      );
                      if (changed && context.mounted) {
                        showAppSnackBar(context, 'Java path updated.');
                      }
                    },
                    icon: const Icon(Icons.folder_open_outlined, size: 18),
                    label: const Text('Set Java path manually'),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const InfoBanner(
          icon: Icons.info_outline,
          title: 'How Java is chosen',
          message: 'Dopllon only uses existing detected Java; a manual path can be java.exe, a bin folder, or a Java home. Heap and other JVM flags never get written into the game directory.',
        ),
      ],
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      selected: selected,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      leading: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        color: selected ? scheme.primary : scheme.onSurfaceVariant,
      ),
      title: Text(title),
      subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      onTap: onTap,
    );
  }
}

class _GameSection extends StatelessWidget {
  const _GameSection({required this.controller});

  final LauncherController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final strings = AppStrings.resolve(controller.settings.language);
    final settings = controller.settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaddedCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SettingHeading(
                icon: Icons.memory,
                title: strings.memoryTitle,
                subtitle: strings.gameMemorySubtitle,
              ),
              const SizedBox(height: 18),
              _MemoryControl(controller: controller),
              const SizedBox(height: 8),
              Divider(color: scheme.outlineVariant),
              const SizedBox(height: 4),
              Text(
                strings.gameMoreInPerformance,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 2),
              Text(
                '${settings.jvmGc.flag} · ${settings.maxDownloadConcurrency} ${strings.downloadsSection}',
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MemoryControl extends StatefulWidget {
  const _MemoryControl({required this.controller});

  final LauncherController controller;

  @override
  State<_MemoryControl> createState() => _MemoryControlState();
}

class _MemoryControlState extends State<_MemoryControl> {
  late double _value;
  late TextEditingController _text;

  @override
  void initState() {
    super.initState();
    _value = widget.controller.settings.memoryMb.toDouble();
    _text = TextEditingController(
      text: widget.controller.settings.memoryMb.toString(),
    );
  }

  @override
  void didUpdateWidget(covariant _MemoryControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newValue = widget.controller.settings.memoryMb.toDouble();
    if (oldWidget.controller.settings.memoryMb !=
        widget.controller.settings.memoryMb) {
      _value = newValue;
      _text.text = newValue.round().toString();
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _commit(int value) async {
    final clamped = value.clamp(512, 65536);
    if (clamped == widget.controller.settings.memoryMb) {
      return;
    }
    try {
      await widget.controller.setMemoryMb(clamped);
    } catch (error) {
      if (mounted) {
        showAppSnackBar(context, describeError(error), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final strings = AppStrings.resolve(widget.controller.settings.language);
    final memory = _value.round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                strings.memoryPerformance,
                style: text.titleMedium?.copyWith(color: scheme.onSurface),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 96,
              height: 40,
              child: TextField(
                key: const ValueKey('memory-input'),
                controller: _text,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.end,
                decoration: const InputDecoration(
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  suffixText: 'MB',
                  isDense: true,
                ),
                onSubmitted: (typed) async {
                  final parsed = int.tryParse(typed.trim());
                  if (parsed != null) {
                    final clamped = parsed.clamp(512, 65536);
                    setState(() => _value = clamped.toDouble());
                    await _commit(clamped);
                  } else {
                    _text.text = memory.toString();
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Slider(
                key: const ValueKey('memory-slider'),
                value: _value.clamp(512, 65536).toDouble(),
                min: 512,
                max: 65536,
                divisions: 127,
                label: '$memory MB',
                onChanged: (value) {
                  final rounded = (value / 512).round() * 512;
                  setState(() {
                    _value = rounded.clamp(512, 65536).toDouble();
                    _text.text = _value.round().toString();
                  });
                },
                onChangeEnd: (value) async {
                  final rounded = (value / 512).round() * 512;
                  await _commit(rounded);
                },
              ),
            ),
          ],
        ),
        Row(
          children: [
            Text(
              '512 MB',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const Spacer(),
            Text(
              '64 GB',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          strings.memoryRangeHint,
          style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _PerformanceSection extends StatelessWidget {
  const _PerformanceSection({required this.controller});

  final LauncherController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final strings = AppStrings.resolve(controller.settings.language);
    final settings = controller.settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaddedCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SettingHeading(
                icon: Icons.speed,
                title: strings.performanceJvmTitle,
                subtitle: strings.performanceJvmSubtitle,
              ),
              const SizedBox(height: 16),
              Text(strings.gcLabel, style: text.labelLarge),
              const SizedBox(height: 8),
              SegmentedButton<GcProfile>(
                key: const ValueKey('gc-profile-segmented'),
                segments: const [
                  ButtonSegment(
                    value: GcProfile.g1,
                    label: Text('G1'),
                    icon: Icon(Icons.auto_graph_outlined, size: 18),
                  ),
                  ButtonSegment(
                    value: GcProfile.zgc,
                    label: Text('ZGC'),
                    icon: Icon(Icons.bolt_outlined, size: 18),
                  ),
                  ButtonSegment(
                    value: GcProfile.serial,
                    label: Text('Serial'),
                    icon: Icon(Icons.hourglass_empty_outlined, size: 18),
                  ),
                ],
                selected: {settings.jvmGc},
                onSelectionChanged: (values) {
                  if (values.isNotEmpty) {
                    controller.setGcProfile(values.first);
                  }
                },
              ),
              const SizedBox(height: 8),
              Text(
                strings.gcSubtitle,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                key: const ValueKey('performance-huge-pages'),
                contentPadding: EdgeInsets.zero,
                title: Text(strings.hugePagesLabel),
                value: settings.jvmHugePages,
                onChanged: (value) => controller.setJvmHugePages(value),
              ),
              SwitchListTile(
                key: const ValueKey('performance-confirm-launch'),
                contentPadding: EdgeInsets.zero,
                title: Text(strings.confirmLaunchLabel),
                value: settings.confirmBeforeLaunch,
                onChanged: (value) => controller.setConfirmBeforeLaunch(value),
              ),
              SwitchListTile(
                key: const ValueKey('performance-notify-exit'),
                contentPadding: EdgeInsets.zero,
                title: Text(strings.notifyExitLabel),
                value: settings.notifyOnGameExit,
                onChanged: (value) => controller.setNotifyOnGameExit(value),
              ),
              const SizedBox(height: 4),
              Divider(color: scheme.outlineVariant),
              const SizedBox(height: 8),
              _WindowSizeEditor(controller: controller, strings: strings),
              TextButton.icon(
                onPressed: controller.settings.fullscreen
                    ? null
                    : () => controller.setFullscreen(true),
                icon: const Icon(Icons.fullscreen, size: 18),
                label: Text(
                  controller.settings.fullscreen
                      ? strings.fullscreenOnLabel
                      : strings.fullscreenOffLabel,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        PaddedCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SettingHeading(
                icon: Icons.download_outlined,
                title: strings.performanceDownloadTitle,
                subtitle: strings.performanceDownloadSubtitle,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.downloadConcurrency,
                      style: text.titleMedium?.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 190,
                    child: OutlinedButton.icon(
                      key: const ValueKey('download-concurrency-add'),
                      onPressed:
                          controller.settings.maxDownloadConcurrency >= 32
                          ? null
                          : () => controller.setMaxDownloadConcurrency(
                              controller.settings.maxDownloadConcurrency + 1,
                            ),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(
                        '${controller.settings.maxDownloadConcurrency}',
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('download-concurrency-sub'),
                    tooltip: strings.inherited,
                    onPressed: controller.settings.maxDownloadConcurrency <= 1
                        ? null
                        : () => controller.setMaxDownloadConcurrency(
                            controller.settings.maxDownloadConcurrency - 1,
                          ),
                    icon: const Icon(Icons.remove),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Slider(
                value: controller.settings.maxDownloadConcurrency.toDouble(),
                min: 1,
                max: 32,
                divisions: 31,
                label: '${controller.settings.maxDownloadConcurrency}',
                onChanged: (value) {
                  controller.setMaxDownloadConcurrency(value.round());
                },
              ),
              Text(
                strings.downloadConcurrencyHint,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.downloadRetries,
                      style: text.titleMedium?.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('download-retries-sub'),
                    onPressed: controller.settings.downloadRetries <= 0
                        ? null
                        : () => controller.setDownloadRetries(
                            controller.settings.downloadRetries - 1,
                          ),
                    icon: const Icon(Icons.remove),
                  ),
                  SizedBox(
                    width: 32,
                    child: Text(
                      '${controller.settings.downloadRetries}',
                      textAlign: TextAlign.center,
                      style: text.titleMedium,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('download-retries-add'),
                    onPressed: controller.settings.downloadRetries >= 8
                        ? null
                        : () => controller.setDownloadRetries(
                            controller.settings.downloadRetries + 1,
                          ),
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              Text(
                strings.downloadRetriesHint,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              Divider(color: scheme.outlineVariant),
              const SizedBox(height: 12),
              Text(strings.loginModeLabel, style: text.labelLarge),
              const SizedBox(height: 8),
              SegmentedButton<LoginMode>(
                key: const ValueKey('login-mode-segmented'),
                segments: [
                  ButtonSegment(
                    value: LoginMode.browser,
                    label: Text(strings.loginModeBrowser),
                    icon: const Icon(Icons.open_in_browser_outlined, size: 18),
                  ),
                  ButtonSegment(
                    value: LoginMode.deviceCode,
                    label: Text(strings.loginModeDeviceCode),
                    icon: const Icon(Icons.pin_outlined, size: 18),
                  ),
                ],
                selected: {settings.loginMode},
                onSelectionChanged: (values) {
                  if (values.isNotEmpty) {
                    controller.setLoginMode(values.first);
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Card.outlined(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.translate),
                title: Text(strings.languageLabel),
                subtitle: Text(_languageLabel(settings.language)),
                trailing: DropdownButton<AppLanguage>(
                  key: const ValueKey('language-dropdown'),
                  value: settings.language,
                  underline: const SizedBox.shrink(),
                  items: [
                    DropdownMenuItem(
                      value: AppLanguage.system,
                      child: Text(strings.languageSystem),
                    ),
                    DropdownMenuItem(
                      value: AppLanguage.zh,
                      child: Text('简体中文'),
                    ),
                    DropdownMenuItem(
                      value: AppLanguage.en,
                      child: Text('English'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      controller.setLanguage(value);
                    }
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        PaddedCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SettingHeading(
                icon: Icons.science_outlined,
                title: strings.glClearLauncherLabel,
                subtitle: strings.glClearLauncherHint,
              ),
              const SizedBox(height: 12),
              _InlineTextSetting(
                label: strings.glClearLauncherLabel,
                initialValue: settings.glClearLauncher ?? '',
                hint: 'default · legacy · std140',
                onApply: (value) => controller.setGlClearLauncher(value),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _languageLabel(AppLanguage language) => switch (language) {
    AppLanguage.system => AppStrings.resolve(language).languageSystem,
    AppLanguage.zh => '简体中文',
    AppLanguage.en => 'English',
  };
}

class _WindowSizeEditor extends StatefulWidget {
  const _WindowSizeEditor({required this.controller, required this.strings});

  final LauncherController controller;
  final AppStrings strings;

  @override
  State<_WindowSizeEditor> createState() => _WindowSizeEditorState();
}

class _WindowSizeEditorState extends State<_WindowSizeEditor> {
  late final TextEditingController _widthController;
  late final TextEditingController _heightController;

  @override
  void initState() {
    super.initState();
    _widthController = TextEditingController(
      text: widget.controller.settings.maxGameWidth?.toString() ?? '',
    );
    _heightController = TextEditingController(
      text: widget.controller.settings.maxGameHeight?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _widthController.dispose();
    _heightController.dispose();
    super.dispose();
  }

  void _apply() {
    final width = int.tryParse(_widthController.text.trim());
    final height = int.tryParse(_heightController.text.trim());
    widget.controller.setGameWindowSize(
      width: width?.clamp(256, 16384),
      height: height?.clamp(256, 16384),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.strings.windowSizeLabel, style: text.titleMedium),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('game-width-input'),
                controller: _widthController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Width',
                  hintText: '1280',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                key: const ValueKey('game-height-input'),
                controller: _heightController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Height',
                  hintText: '720',
                ),
              ),
            ),
            const SizedBox(width: 12),
            FilledButton.tonal(
              key: const ValueKey('apply-window-size'),
              onPressed: _apply,
              child: Text(widget.strings.applyButton),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          widget.strings.windowSizeHint,
          style: text.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _InlineTextSetting extends StatefulWidget {
  const _InlineTextSetting({
    required this.label,
    required this.initialValue,
    required this.hint,
    required this.onApply,
  });

  final String label;
  final String initialValue;
  final String hint;
  final Future<void> Function(String value) onApply;

  @override
  State<_InlineTextSetting> createState() => _InlineTextSettingState();
}

class _InlineTextSettingState extends State<_InlineTextSetting> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void didUpdateWidget(covariant _InlineTextSetting oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialValue != widget.initialValue &&
        _controller.text != widget.initialValue) {
      _controller.text = widget.initialValue;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.forPreference(
      AppLanguage.system,
      platformLanguage: Localizations.maybeLocaleOf(context)?.languageCode,
    );
    return Row(
      children: [
        Expanded(
          child: TextField(
            key: const ValueKey('gl-clear-launcher-input'),
            controller: _controller,
            decoration: InputDecoration(
              labelText: widget.label,
              hintText: widget.hint,
            ),
          ),
        ),
        const SizedBox(width: 12),
        FilledButton.tonal(
          onPressed: () => widget.onApply(_controller.text.trim()),
          child: Text(strings.applyButton),
        ),
      ],
    );
  }
}

class _DownloadsSection extends StatelessWidget {
  const _DownloadsSection({required this.controller});

  final LauncherController controller;

  Future<void> _pickDirectory(BuildContext context) async {
    final strings = AppStrings.resolve(controller.settings.language);
    try {
      final selected = await getDirectoryPath(
        initialDirectory: controller.gameDirectory,
        confirmButtonText: strings.directoryPickerTitle,
      );
      if (selected == null) {
        return;
      }
      await controller.setGameDirectory(selected);
      if (context.mounted) {
        showAppSnackBar(
          context,
          strings.directoryChangedTo(controller.gameDirectory),
        );
      }
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, describeError(error), error: true);
      }
    }
  }

  Future<void> _resetDirectory(BuildContext context) async {
    try {
      await controller.setGameDirectory(null);
      if (context.mounted) {
        showAppSnackBar(
          context,
          AppStrings.resolve(controller.settings.language)
              .defaultDirectoryRestored,
        );
      }
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, describeError(error), error: true);
      }
    }
  }

  Future<void> _changeSource(
    BuildContext context,
    DownloadSource source,
  ) async {
    try {
      await controller.setDownloadSource(source);
      if (context.mounted && controller.versionsError != null) {
        showAppSnackBar(
          context,
          AppStrings.resolve(controller.settings.language)
              .sourceRefreshFailed(controller.versionsError!),
          error: true,
        );
      }
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, describeError(error), error: true);
      }
    }
  }

  Future<void> _changeIsolation(BuildContext context, bool value) async {
    try {
      await controller.setIsolateVersions(value);
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, describeError(error), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final strings = AppStrings.resolve(controller.settings.language);
    final isolateExample =
        '${controller.gameDirectory}${Platform.pathSeparator}versions${Platform.pathSeparator}<${strings.versionWord}>${Platform.pathSeparator}.minecraft';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaddedCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SettingHeading(
                icon: Icons.cloud_download_outlined,
                title: strings.downloadSourceTitle,
                subtitle: strings.downloadSourceSubtitle,
              ),
              const SizedBox(height: 16),
              SegmentedButton<DownloadSource>(
                key: const ValueKey('download-source-segmented'),
                showSelectedIcon: true,
                segments: [
                  ButtonSegment<DownloadSource>(
                    value: DownloadSource.official,
                    icon: const Icon(Icons.verified_outlined),
                    label: Text(strings.downloadSourceOfficial),
                  ),
                  ButtonSegment<DownloadSource>(
                    value: DownloadSource.bmclapi,
                    icon: const Icon(Icons.public),
                    label: Text(strings.downloadSourceMirror),
                  ),
                ],
                selected: {controller.downloadSource},
                onSelectionChanged: (values) {
                  if (values.isNotEmpty) {
                    _changeSource(context, values.first);
                  }
                },
              ),
              const SizedBox(height: 12),
              Text(
                controller.downloadSource == DownloadSource.official
                    ? strings.downloadSourceOfficialBody
                    : strings.downloadSourceMirrorBody,
                style: text.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        PaddedCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SettingHeading(
                icon: Icons.folder_open_outlined,
                title: strings.gameDownloadDirectory,
                subtitle: strings.gameDownloadDirectorySubtitle,
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SelectableText(
                  controller.gameDirectory,
                  key: const ValueKey('settings-game-dir-path'),
                  style: text.bodyMedium?.copyWith(
                    color: scheme.onSurface,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    key: const ValueKey('settings-game-dir-pick'),
                    onPressed: controller.busy
                        ? null
                        : () => _pickDirectory(context),
                    icon: const Icon(
                      Icons.drive_folder_upload_outlined,
                      size: 18,
                    ),
                    label: Text(strings.chooseDirectory),
                  ),
                  OutlinedButton(
                    onPressed: controller.busy
                        ? null
                        : () => _resetDirectory(context),
                    child: Text(strings.restoreDefault),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                strings.gameDownloadDirectoryHint,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Card.outlined(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile(
                key: const ValueKey('settings-isolation-switch'),
                value: controller.isolateVersions,
                onChanged: controller.busy
                    ? null
                    : (value) => _changeIsolation(context, value),
                title: Text(strings.isolationNewInstalls),
                subtitle: Text(strings.isolationNewInstallsBody),
                secondary: const Icon(Icons.difference_outlined),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Text(
                  controller.isolateVersions
                      ? strings.isolationExampleOn(isolateExample)
                      : strings.isolationExampleOff(controller.gameDirectory),
                  style: text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GeneralSection extends StatelessWidget {
  const _GeneralSection({required this.controller});

  final LauncherController controller;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.resolve(controller.settings.language);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaddedCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SettingHeading(
                icon: Icons.folder_copy_outlined,
                title: strings.dataLocationTitle,
                subtitle: strings.dataLocationSubtitle,
              ),
              const SizedBox(height: 14),
              _PathBlock(
                label: strings.launcherDataDir,
                value: controller.paths.rootPath,
              ),
              _PathBlock(
                label: strings.currentDownloadDir,
                value: controller.gameDirectory,
              ),
              _PathBlock(
                label: strings.launcherVersion,
                value: 'v$kDopllonVersion',
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        InfoBanner(
          icon: Icons.shield_outlined,
          title: strings.fileProtectionTitle,
          message: strings.fileProtectionBody,
        ),
      ],
    );
  }
}

class _PathBlock extends StatelessWidget {
  const _PathBlock({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: text.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          SelectableText(
            value,
            style: text.bodyMedium?.copyWith(
              color: scheme.onSurface,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

class _AppearanceSection extends StatelessWidget {
  const _AppearanceSection({required this.controller});

  final LauncherController controller;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.resolve(controller.settings.language);
    return PaddedCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SettingHeading(
            icon: Icons.palette_outlined,
            title: strings.appearanceSection,
            subtitle: strings.appearanceSubtitle,
          ),
          const SizedBox(height: 16),
          SegmentedButton<AppThemePreference>(
            key: const ValueKey('theme-mode-segmented'),
            segments: [
              ButtonSegment<AppThemePreference>(
                value: AppThemePreference.system,
                icon: const Icon(Icons.brightness_auto_outlined),
                label: Text(strings.themeSystem),
              ),
              ButtonSegment<AppThemePreference>(
                value: AppThemePreference.light,
                icon: const Icon(Icons.light_mode_outlined),
                label: Text(strings.themeLight),
              ),
              ButtonSegment<AppThemePreference>(
                value: AppThemePreference.dark,
                icon: const Icon(Icons.dark_mode_outlined),
                label: Text(strings.themeDark),
              ),
            ],
            selected: {controller.settings.theme},
            onSelectionChanged: (values) async {
              if (values.isEmpty) {
                return;
              }
              try {
                await controller.setThemePreference(values.first);
              } catch (error) {
                if (context.mounted) {
                  showAppSnackBar(context, describeError(error), error: true);
                }
              }
            },
          ),
          const SizedBox(height: 16),
          Divider(color: Theme.of(context).colorScheme.outlineVariant),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.translate),
            title: Text(strings.languageLabel),
            subtitle: Text(strings.languageHint),
            trailing: DropdownButton<AppLanguage>(
              key: const ValueKey('language-dropdown'),
              value: controller.settings.language,
              underline: const SizedBox.shrink(),
              items: [
                DropdownMenuItem(
                  value: AppLanguage.system,
                  child: Text(strings.languageSystem),
                ),
                const DropdownMenuItem(
                  value: AppLanguage.zh,
                  child: Text('简体中文'),
                ),
                const DropdownMenuItem(
                  value: AppLanguage.en,
                  child: Text('English'),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  controller.setLanguage(value);
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AboutSection extends StatelessWidget {
  const _AboutSection();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return PaddedCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SettingHeading(
            icon: Icons.info_outline,
            title: 'Dopllon',
            subtitle: 'Flutter Material 3 · C++20',
          ),
          const SizedBox(height: 14),
          Text(
            'Open-source game launcher · v$kDopllonVersion · LGPL-3.0-or-later\n'
            'Dopllon is not affiliated with Mojang, Microsoft or Oracle.',
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          SelectableText(
            kDopllonRepositoryUrl,
            style: text.bodyMedium?.copyWith(
              color: scheme.primary,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 14),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(label: Text('Flutter')),
              Chip(label: Text('C++20')),
              Chip(label: Text('Material 3')),
              Chip(label: Text('LGPL-3.0-or-later')),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'UI icons: Material Icons. Minecraft, Java and Microsoft marks belong to their respective owners.',
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _SettingHeading extends StatelessWidget {
  const _SettingHeading({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: scheme.secondaryContainer,
          child: Icon(icon, color: scheme.onSecondaryContainer),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: text.titleLarge?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: text.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
