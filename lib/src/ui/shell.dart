// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'widgets/dopllon_icons.dart';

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

  Future<void> _toggleTheme() async {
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: Column(
        children: [
          const _AppTitleBar(),
          Expanded(
            child: Row(
              children: [
                _NavRail(
                  selectedIndex: _index,
                  isDark: isDark,
                  onSelect: _selectIndex,
                  onOpenSettings: _openSettings,
                  onToggleTheme: _toggleTheme,
                ),
                Expanded(
                  child: IndexedStack(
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _windowCall(Future<void> Function() call) async {
  try {
    await call();
  } catch (_) {
    // A missing window plugin must never make the launcher unusable.
  }
}

Future<void> _toggleMaximize() async {
  if (await windowManager.isMaximized()) {
    await windowManager.unmaximize();
  } else {
    await windowManager.maximize();
  }
}

class _AppTitleBar extends StatelessWidget {
  const _AppTitleBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      color: Theme.of(context).scaffoldBackgroundColor,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onPanStart: (_) => unawaited(_windowCall(windowManager.startDragging)),
        onDoubleTap: () => unawaited(_windowCall(_toggleMaximize)),
        child: Row(
          children: [
            const Spacer(),
            _TitleBarButton(
              icon: DopllonIcons.minus,
              tooltip: '最小化',
              onTap: () => unawaited(_windowCall(windowManager.minimize)),
            ),
            _TitleBarButton(
              icon: DopllonIcons.square,
              tooltip: '最大化 / 还原',
              onTap: () => unawaited(_windowCall(_toggleMaximize)),
              size: 15,
            ),
            _TitleBarButton(
              icon: DopllonIcons.x,
              tooltip: '关闭',
              onTap: () => unawaited(_windowCall(windowManager.close)),
            ),
          ],
        ),
      ),
    );
  }
}

class _TitleBarButton extends StatelessWidget {
  const _TitleBarButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.size = 16,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        hoverColor: scheme.surfaceContainerHigh,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Icon(icon, color: scheme.onSurfaceVariant, size: size),
        ),
      ),
    );
  }
}

class _NavRail extends StatelessWidget {
  const _NavRail({
    required this.selectedIndex,
    required this.isDark,
    required this.onSelect,
    required this.onOpenSettings,
    required this.onToggleTheme,
  });

  final int selectedIndex;
  final bool isDark;
  final ValueChanged<int> onSelect;
  final VoidCallback onOpenSettings;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final railColor = isDark
        ? const Color(0xFF10151D)
        : scheme.surfaceContainerLow;
    return Container(
      width: 68,
      decoration: BoxDecoration(
        color: railColor,
        border: Border(right: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          _RailButton(
            key: const ValueKey('nav-home'),
            icon: DopllonIcons.house,
            selectedIcon: DopllonIconsFill.house,
            tooltip: '主页',
            selected: selectedIndex == 0,
            onTap: () => onSelect(0),
          ),
          const SizedBox(height: 6),
          _RailButton(
            key: const ValueKey('nav-library'),
            icon: DopllonIcons.gameController,
            selectedIcon: DopllonIconsFill.gameController,
            tooltip: '游戏库',
            selected: selectedIndex == 1,
            onTap: () => onSelect(1),
          ),
          const SizedBox(height: 6),
          _RailButton(
            key: const ValueKey('nav-mods'),
            icon: DopllonIcons.puzzlePiece,
            selectedIcon: DopllonIconsFill.puzzlePiece,
            tooltip: '模组',
            selected: selectedIndex == 2,
            onTap: () => onSelect(2),
          ),
          const SizedBox(height: 6),
          _RailButton(
            key: const ValueKey('nav-accounts'),
            icon: DopllonIcons.userCircle,
            selectedIcon: DopllonIconsFill.userCircle,
            tooltip: '账户',
            selected: selectedIndex == 3,
            onTap: () => onSelect(3),
          ),
          const Spacer(),
          _RailButton(
            key: const ValueKey('rail-theme'),
            icon: isDark ? DopllonIcons.sun : DopllonIcons.moon,
            tooltip: isDark ? '切换到浅色主题' : '切换到深色主题',
            onTap: onToggleTheme,
          ),
          const SizedBox(height: 6),
          _RailButton(
            key: const ValueKey('nav-settings'),
            icon: DopllonIcons.gearSix,
            selectedIcon: DopllonIconsFill.gearSix,
            tooltip: '设置',
            selected: selectedIndex == 4,
            onTap: onOpenSettings,
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _RailButton extends StatelessWidget {
  const _RailButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.selectedIcon,
    this.selected = false,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String tooltip;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = selected ? scheme.primary : scheme.onSurfaceVariant;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: selected
            ? scheme.primary.withValues(alpha: 0.16)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          hoverColor: scheme.surfaceContainerHigh.withValues(alpha: 0.75),
          child: SizedBox(
            width: 46,
            height: 46,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  selected ? (selectedIcon ?? icon) : icon,
                  size: 23,
                  color: foreground,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
