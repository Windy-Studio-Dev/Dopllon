// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import '../error_text.dart';
import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../state/launcher_controller.dart';
import 'dialogs.dart';
import 'pages/accounts_page.dart';
import 'pages/home_page.dart';
import 'pages/library_page.dart';
import 'pages/mods_page.dart';
import 'pages/overview_page.dart';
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
  // 0 overview, 1 home/play, 2 library, 3 mods, 4 accounts, 5 settings.
  int _index = 1;
  SettingsSection _settingsSection = SettingsSection.java;

  void _selectIndex(int index) {
    if (index == _index || index < 0 || index > 5) {
      return;
    }
    setState(() => _index = index);
  }

  void _openSettings([SettingsSection? section]) {
    setState(() {
      _index = 5;
      if (section != null) {
        _settingsSection = section;
      }
    });
  }

  Future<void> _openInstallPicker() async {
    final selected = await chooseTargetVersion(context, widget.controller);
    if (selected && mounted) {
      setState(() => _index = 1);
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
    final strings = AppStrings.resolve(controller.settings.language);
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
                    tooltip: strings.installNewVersion,
                    onPressed: controller.busy ? null : _openInstallPicker,
                    child: const Icon(Icons.add),
                  ),
                ),
                destinations: [
                  NavigationRailDestination(
                    icon: Icon(
                      Icons.dashboard_outlined,
                      key: const ValueKey('nav-overview'),
                    ),
                    selectedIcon: const Icon(Icons.dashboard_rounded),
                    label: Text(strings.overview),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(
                      Icons.home_outlined,
                      key: ValueKey('nav-home'),
                    ),
                    selectedIcon: const Icon(Icons.home_rounded),
                    label: Text(strings.home),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(
                      Icons.videogame_asset_outlined,
                      key: ValueKey('nav-library'),
                    ),
                    selectedIcon: const Icon(Icons.videogame_asset_rounded),
                    label: Text(strings.library),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(
                      Icons.extension_outlined,
                      key: ValueKey('nav-mods'),
                    ),
                    selectedIcon: const Icon(Icons.extension_rounded),
                    label: Text(strings.mods),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(
                      Icons.person_outline,
                      key: ValueKey('nav-accounts'),
                    ),
                    selectedIcon: const Icon(Icons.person_rounded),
                    label: Text(strings.accounts),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(
                      Icons.settings_outlined,
                      key: ValueKey('nav-settings'),
                    ),
                    selectedIcon: const Icon(Icons.settings_rounded),
                    label: Text(strings.settings),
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
                      OverviewPage(
                        controller: controller,
                        onNavigate: _selectIndex,
                        onOpenSettings: _openSettings,
                      ),
                      HomePage(
                        controller: controller,
                        onNavigate: _selectIndex,
                        onOpenSettings: _openSettings,
                      ),
                      LibraryPage(
                        controller: controller,
                        onNavigate: _selectIndex,
                        onInstallNew: _openInstallPicker,
                      ),
                      ModsPage(controller: controller),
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
    final strings = AppStrings.resolve(widget.controller.settings.language);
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
          tooltip: strings.themeToggleTip,
          onPressed: _cycleTheme,
          icon: Icon(
            isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
          ),
        ),
        IconButton(
          key: const ValueKey('shell-about'),
          tooltip: strings.aboutTip,
          onPressed: () => _openSettings(SettingsSection.about),
          icon: const Icon(Icons.help_outline),
        ),
        const VerticalDivider(width: 1, indent: 18, endIndent: 18),
        IconButton(
          tooltip: strings.minimizeTip,
          onPressed: () => unawaited(_windowCall(windowManager.minimize)),
          icon: const Icon(Icons.minimize),
        ),
        IconButton(
          tooltip: strings.maximizeTip,
          onPressed: () => unawaited(_windowCall(_toggleMaximize)),
          icon: const Icon(Icons.crop_square, size: 19),
        ),
        IconButton(
          tooltip: strings.closeTip,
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
