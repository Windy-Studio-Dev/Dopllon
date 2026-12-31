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
import 'pages/settings_page.dart';
import 'settings_sections.dart';
import 'widgets/common.dart';
import 'widgets/player_skin.dart';

class DopllonShell extends StatefulWidget {
  const DopllonShell({super.key, required this.controller});

  final LauncherController controller;

  @override
  State<DopllonShell> createState() => _DopllonShellState();
}

class _DopllonShellState extends State<DopllonShell> {
  // 0 play/home, 1 library, 2 mods, 3 accounts, 4 settings.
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
    final strings = AppStrings.resolve(controller.settings.language);
    return LayoutBuilder(
      builder: (context, constraints) {
        final extended = constraints.maxWidth >= 1080;
        return Scaffold(
          backgroundColor: scheme.surface,
          body: Row(
            children: [
              _Sidebar(
                controller: controller,
                strings: strings,
                extended: extended,
                selectedIndex: _index,
                onSelect: _selectIndex,
                onInstall: controller.busy ? null : _openInstallPicker,
              ),
              Expanded(
                child: Column(
                  children: [
                    _WindowActionsBar(
                      onTheme: _cycleTheme,
                      onAbout: () => _openSettings(SettingsSection.about),
                    ),
                    Expanded(
                      // Flat, calm surface: one neutral background for every
                      // page. No glow, gradient or extra decoration.
                      child: ColoredBox(
                        color: scheme.surface,
                        child: IndexedStack(
                          index: _index,
                          children: [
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
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A quiet, HMCL/PCL2-CE-inspired sidebar: white surface, grouped text
/// entries with small line icons, one light-blue selected state, and the
/// current account pinned at the bottom.
class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.controller,
    required this.strings,
    required this.extended,
    required this.selectedIndex,
    required this.onSelect,
    required this.onInstall,
  });

  final LauncherController controller;
  final AppStrings strings;
  final bool extended;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback? onInstall;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final account = controller.activeAccount;
    final entries = [
      (
        label: strings.home,
        icon: Icons.play_arrow_outlined,
        selectedIcon: Icons.play_arrow_rounded,
      ),
      (
        label: strings.library,
        icon: Icons.view_list_outlined,
        selectedIcon: Icons.view_list_rounded,
      ),
      (
        label: strings.mods,
        icon: Icons.extension_outlined,
        selectedIcon: Icons.extension_rounded,
      ),
    ];
    return Container(
      width: extended ? 232 : 76,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border(right: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: extended ? 16 : 0),
            child: extended
                ? Row(
                    children: [
                      const DopllonLogo(size: 32, radius: 9),
                      const SizedBox(width: 10),
                      Text(
                        'Dopllon',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ],
                  )
                : const Center(child: DopllonLogo(size: 34, radius: 9)),
          ),
          const SizedBox(height: 14),
          if (extended)
            _SidebarGroupLabel(strings.navGroupGame)
          else
            const SizedBox(height: 4),
          for (var i = 0; i < entries.length; i++)
            _SidebarDestination(
              key: ValueKey(['nav-home', 'nav-library', 'nav-mods'][i]),
              icon: entries[i].icon,
              selectedIcon: entries[i].selectedIcon,
              label: entries[i].label,
              extended: extended,
              selected: selectedIndex == i,
              onTap: () => onSelect(i),
              showRunningDot: i == 0 && controller.hasRunningGame,
            ),
          _SidebarDestination(
            key: const ValueKey('sidebar-install'),
            icon: Icons.add_rounded,
            selectedIcon: Icons.add_rounded,
            label: strings.installNewVersion,
            extended: extended,
            selected: false,
            enabled: onInstall != null,
            onTap: onInstall,
          ),
          if (extended)
            _SidebarGroupLabel(strings.navGroupAccount)
          else
            const SizedBox(height: 6),
          _SidebarDestination(
            key: const ValueKey('nav-accounts'),
            icon: Icons.person_outline_rounded,
            selectedIcon: Icons.person_rounded,
            label: strings.accounts,
            extended: extended,
            selected: selectedIndex == 3,
            onTap: () => onSelect(3),
          ),
          if (extended)
            _SidebarGroupLabel(strings.navGroupLauncher)
          else
            const SizedBox(height: 6),
          _SidebarDestination(
            key: const ValueKey('nav-settings'),
            icon: Icons.settings_outlined,
            selectedIcon: Icons.settings_rounded,
            label: strings.settings,
            extended: extended,
            selected: selectedIndex == 4,
            onTap: () => onSelect(4),
          ),
          const Spacer(),
          if (account == null)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: extended ? 12 : 8),
              child: extended
                  ? OutlinedButton.icon(
                      onPressed: () => onSelect(3),
                      icon: const Icon(
                        Icons.person_add_alt_1_outlined,
                        size: 17,
                      ),
                      label: Text(
                        strings.addAccount,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    )
                  : IconButton(
                      tooltip: strings.addAccount,
                      onPressed: () => onSelect(3),
                      icon: const Icon(Icons.person_add_alt_1_outlined),
                    ),
            )
          else
            _SidebarAccountCard(
              account: account,
              strings: strings,
              extended: extended,
              onTap: () => onSelect(3),
            ),
          const SizedBox(height: 14),
        ],
      ),
    );
  }
}

class _SidebarGroupLabel extends StatelessWidget {
  const _SidebarGroupLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
      child: Text(
        label.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _SidebarDestination extends StatelessWidget {
  const _SidebarDestination({
    super.key,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.extended,
    required this.selected,
    required this.onTap,
    this.enabled = true,
    this.showRunningDot = false,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool extended;
  final bool selected;
  final VoidCallback? onTap;
  final bool enabled;
  final bool showRunningDot;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final fg = selected
        ? scheme.primary
        : (enabled
              ? scheme.onSurface
              : scheme.onSurface.withValues(alpha: 0.38));
    final item = Padding(
      padding: EdgeInsets.symmetric(horizontal: extended ? 10 : 8, vertical: 1),
      child: Material(
        color: selected ? scheme.primaryContainer : Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: SizedBox(
            height: 38,
            child: Row(
              mainAxisAlignment: extended
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.center,
              children: [
                if (extended) const SizedBox(width: 10),
                Icon(selected ? selectedIcon : icon, size: 20, color: fg),
                if (extended) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(
                        color: fg,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
                if (showRunningDot)
                  Padding(
                    padding: EdgeInsets.only(right: extended ? 10 : 0),
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color(0xFF19A974),
                        shape: BoxShape.circle,
                      ),
                      child: SizedBox(width: 7, height: 7),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: extended ? item : Tooltip(message: label, child: item),
    );
  }
}

class _SidebarAccountCard extends StatelessWidget {
  const _SidebarAccountCard({
    required this.account,
    required this.strings,
    required this.extended,
    required this.onTap,
  });

  final AccountRecord account;
  final AppStrings strings;
  final bool extended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final avatar = Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: PlayerSkinRender(account: account, height: 32),
    );
    final card = Material(
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('sidebar-account'),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(extended ? 9 : 7),
          child: extended
              ? Row(
                  children: [
                    avatar,
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            account.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodyMedium?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            strings.accountKind(account.kind),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : Center(child: avatar),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: extended ? 10 : 8),
      child: Tooltip(message: strings.switchAccountTip, child: card),
    );
  }
}

/// Slim title bar: only a drag area, two quiet utility buttons and the
/// standard window controls. Content keeps its own page heading below.
class _WindowActionsBar extends StatelessWidget {
  const _WindowActionsBar({required this.onTheme, required this.onAbout});

  final VoidCallback onTheme;
  final VoidCallback onAbout;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final strings = AppStrings.resolve(
      Localizations.maybeLocaleOf(context)?.languageCode == 'zh'
          ? AppLanguage.zh
          : AppLanguage.en,
    );
    return SizedBox(
      height: 42,
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) =>
                  unawaited(_windowCall(windowManager.startDragging)),
              onDoubleTap: () => unawaited(_windowCall(_toggleMaximize)),
              child: const SizedBox.expand(),
            ),
          ),
          IconButton(
            key: const ValueKey('shell-theme-toggle'),
            tooltip: strings.themeToggleTip,
            iconSize: 19,
            onPressed: onTheme,
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
          ),
          IconButton(
            key: const ValueKey('shell-about'),
            tooltip: strings.aboutTip,
            iconSize: 19,
            onPressed: onAbout,
            icon: const Icon(Icons.help_outline_rounded),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: strings.minimizeTip,
            iconSize: 17,
            onPressed: () => unawaited(_windowCall(windowManager.minimize)),
            icon: const Icon(Icons.remove_rounded),
          ),
          IconButton(
            tooltip: strings.maximizeTip,
            iconSize: 16,
            onPressed: () => unawaited(_windowCall(_toggleMaximize)),
            icon: const Icon(Icons.crop_square_rounded),
          ),
          IconButton(
            tooltip: strings.closeTip,
            iconSize: 18,
            onPressed: () => unawaited(_windowCall(windowManager.close)),
            icon: const Icon(Icons.close_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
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
