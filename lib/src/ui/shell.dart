// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import '../error_text.dart';
import '../models/models.dart';
import '../state/launcher_controller.dart';
import 'dialogs.dart';
import 'pages/accounts_page.dart';
import 'pages/home_page.dart';
import 'pages/library_page.dart';
import 'pages/mods_page.dart';
import 'pages/settings_page.dart';
import 'settings_sections.dart';
import 'widgets/common.dart';

class DopllonShell extends StatefulWidget {
  const DopllonShell({super.key, required this.controller});

  final LauncherController controller;

  @override
  State<DopllonShell> createState() => _DopllonShellState();
}

class _DopllonShellState extends State<DopllonShell> {
  int _index = 0;
  SettingsSection _settingsSection = SettingsSection.java;

  void _selectIndex(int index) {
    if (index == _index || index < 0 || index > 4) {
      return;
    }
    setState(() => _index = index);
  }

  void _openSettings([SettingsSection? section]) {
    setState(() {
      _index = 4;
      if (section != null) {
        _settingsSection = section;
      }
    });
  }

  Future<void> _openInstallPicker() async {
    final selected = await chooseTargetVersion(context, widget.controller);
    if (selected && mounted) {
      setState(() => _index = 0);
    }
  }

  Future<void> _cycleTheme() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    try {
      await widget.controller.setThemePreference(
        isDark ? AppThemePreference.light : AppThemePreference.dark,
      );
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final extended = constraints.maxWidth >= 1240;
        return Scaffold(
          body: Row(
            children: [
              NavigationRail(
                extended: extended,
                minExtendedWidth: 232,
                labelType: extended
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                selectedIndex: _index,
                onDestinationSelected: _selectIndex,
                leading: Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 16),
                  child: FloatingActionButton.small(
                    heroTag: 'rail-add-version',
                    tooltip: '安装新版本',
                    onPressed: controller.busy ? null : _openInstallPicker,
                    child: const Icon(Icons.add),
                  ),
                ),
                destinations: const [
                  NavigationRailDestination(
                    icon: Icon(Icons.home_outlined, key: ValueKey('nav-home')),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: Text('开始游戏'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(
                      Icons.videogame_asset_outlined,
                      key: ValueKey('nav-library'),
                    ),
                    selectedIcon: Icon(Icons.videogame_asset_rounded),
                    label: Text('游戏库'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(
                      Icons.extension_outlined,
                      key: ValueKey('nav-mods'),
                    ),
                    selectedIcon: Icon(Icons.extension_rounded),
                    label: Text('模组'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(
                      Icons.person_outline,
                      key: ValueKey('nav-accounts'),
                    ),
                    selectedIcon: Icon(Icons.person_rounded),
                    label: Text('账户'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(
                      Icons.settings_outlined,
                      key: ValueKey('nav-settings'),
                    ),
                    selectedIcon: Icon(Icons.settings_rounded),
                    label: Text('设置'),
                  ),
                ],
              ),
              VerticalDivider(
                width: 1,
                thickness: 1,
                color: scheme.outlineVariant,
              ),
              Expanded(
                child: Scaffold(
                  backgroundColor: scheme.surface,
                  appBar: _buildAppBar(context),
                  body: IndexedStack(
                    index: _index,
                    children: [
                      HomePage(
                        controller: controller,
                        onNavigate: _selectIndex,
                      ),
                      LibraryPage(
                        controller: controller,
                        onNavigate: _selectIndex,
                        onInstallNew: _openInstallPicker,
                      ),
                      const ModsPage(),
                      AccountsPage(controller: controller),
                      SettingsPage(
                        controller: controller,
                        section: _settingsSection,
                        onSelectSection: (section) {
                          setState(() => _settingsSection = section);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AppBar(
      automaticallyImplyLeading: false,
      titleSpacing: 24,
      title: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onPanStart: (_) => unawaited(_windowCall(windowManager.startDragging)),
        onDoubleTap: () => unawaited(_windowCall(_toggleMaximize)),
        child: const Text('Dopllon'),
      ),
      actions: [
        IconButton(
          key: const ValueKey('shell-theme-toggle'),
          tooltip: isDark ? '切换到浅色主题' : '切换到深色主题',
          onPressed: _cycleTheme,
          icon: Icon(
            isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
          ),
        ),
        IconButton(
          key: const ValueKey('shell-about'),
          tooltip: '关于与帮助',
          onPressed: () => _openSettings(SettingsSection.about),
          icon: const Icon(Icons.help_outline),
        ),
        const VerticalDivider(width: 1, indent: 18, endIndent: 18),
        IconButton(
          tooltip: '最小化',
          onPressed: () => unawaited(_windowCall(windowManager.minimize)),
          icon: const Icon(Icons.minimize),
        ),
        IconButton(
          tooltip: '最大化 / 还原',
          onPressed: () => unawaited(_windowCall(_toggleMaximize)),
          icon: const Icon(Icons.crop_square, size: 19),
        ),
        IconButton(
          tooltip: '关闭',
          onPressed: () => unawaited(_windowCall(windowManager.close)),
          icon: const Icon(Icons.close),
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}

Future<void> _windowCall(Future<void> Function() call) async {
  try {
    await call();
  } catch (_) {
    // Missing window plugin must never make the launcher unusable.
  }
}

Future<void> _toggleMaximize() async {
  if (await windowManager.isMaximized()) {
    await windowManager.unmaximize();
  } else {
    await windowManager.maximize();
  }
}
