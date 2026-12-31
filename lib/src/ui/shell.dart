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
    final strings = AppStrings.resolve(controller.settings.language);
    return LayoutBuilder(
      builder: (context, constraints) {
        final extended = constraints.maxWidth >= 1080;
        return Scaffold(
          body: Row(
            children: [
              _Sidebar(
                controller: controller,
                strings: strings,
                extended: extended,
                selectedIndex: _index,
                onSelect: _selectIndex,
                onInstall: controller.busy ? null : _openInstallPicker,
                onTheme: _cycleTheme,
                onAbout: () => _openSettings(SettingsSection.about),
              ),
              Expanded(
                child: Column(
                  children: [
                    const _WindowActionsBar(),
                    Expanded(
                      child: PageBackdrop(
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

/// Custom M3 sidebar: brand, primary install action, five destinations and a
/// live account summary pinned to the bottom. It replaces the stock
/// NavigationRail so the brand header and bottom account card can live inside
/// the same visual rail; selection and focus still use Material state layers.
class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.controller,
    required this.strings,
    required this.extended,
    required this.selectedIndex,
    required this.onSelect,
    required this.onInstall,
    required this.onTheme,
    required this.onAbout,
  });

  final LauncherController controller;
  final AppStrings strings;
  final bool extended;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback? onInstall;
  final VoidCallback onTheme;
  final VoidCallback onAbout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final account = controller.activeAccount;
    final entries = [
      (
        icon: Icons.play_circle_outline,
        selectedIcon: Icons.play_circle_fill,
        label: strings.home,
        key: 'nav-home',
      ),
      (
        icon: Icons.grid_view_outlined,
        selectedIcon: Icons.grid_view_rounded,
        label: strings.library,
        key: 'nav-library',
      ),
      (
        icon: Icons.extension_outlined,
        selectedIcon: Icons.extension_rounded,
        label: strings.mods,
        key: 'nav-mods',
      ),
      (
        icon: Icons.person_outline,
        selectedIcon: Icons.person_rounded,
        label: strings.accounts,
        key: 'nav-accounts',
      ),
      (
        icon: Icons.settings_outlined,
        selectedIcon: Icons.settings_rounded,
        label: strings.settings,
        key: 'nav-settings',
      ),
    ];
    return Container(
      width: extended ? 240 : 82,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(
          right: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.55),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 18),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: extended ? 18 : 0),
            child: extended
                ? Row(
                    children: [
                      const DopllonLogo(size: 40),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Dopllon',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.1,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              strings.appTagline,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : const Center(child: DopllonLogo(size: 40)),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: extended ? 16 : 16),
            child: extended
                ? SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      key: const ValueKey('sidebar-install'),
                      onPressed: onInstall,
                      icon: const Icon(Icons.add_rounded, size: 20),
                      label: Text(
                        strings.installNewVersion,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                : IconButton.filledTonal(
                    key: const ValueKey('sidebar-install'),
                    tooltip: strings.installNewVersion,
                    onPressed: onInstall,
                    icon: const Icon(Icons.add_rounded),
                  ),
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < entries.length; i++)
            _SidebarDestination(
              key: ValueKey(entries[i].key),
              icon: entries[i].icon,
              selectedIcon: entries[i].selectedIcon,
              label: entries[i].label,
              extended: extended,
              selected: selectedIndex == i,
              showRunningDot: i == 0 && controller.hasRunningGame,
              onTap: () => onSelect(i),
            ),
          const Spacer(),
          if (account == null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: extended
                  ? Material(
                      color: scheme.surfaceContainerHigh,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const ValueKey('sidebar-add-account'),
                        onTap: () => onSelect(3),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Icon(
                                Icons.person_add_alt_1_outlined,
                                size: 20,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  strings.addAccount,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: scheme.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : IconButton.filledTonal(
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
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  key: const ValueKey('shell-theme-toggle'),
                  tooltip: strings.themeToggleTip,
                  onPressed: onTheme,
                  icon: Icon(
                    isDark
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                  ),
                ),
                IconButton(
                  key: const ValueKey('shell-about'),
                  tooltip: strings.aboutTip,
                  onPressed: onAbout,
                  icon: const Icon(Icons.help_outline),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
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
    this.showRunningDot = false,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool extended;
  final bool selected;
  final VoidCallback onTap;
  final bool showRunningDot;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final fg = selected ? scheme.onSecondaryContainer : scheme.onSurfaceVariant;
    final item = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: extended ? 12 : 10,
        vertical: 2,
      ),
      child: Material(
        color: selected ? scheme.secondaryContainer : Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 46,
            child: Row(
              mainAxisAlignment: extended
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.center,
              children: [
                if (extended) const SizedBox(width: 14),
                Icon(selected ? selectedIcon : icon, size: 22, color: fg),
                if (extended) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelLarge?.copyWith(
                        color: selected
                            ? scheme.onSecondaryContainer
                            : scheme.onSurfaceVariant,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
                if (showRunningDot)
                  Padding(
                    padding: EdgeInsets.only(right: extended ? 14 : 0),
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Color(0xFF19A974),
                        shape: BoxShape.circle,
                      ),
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
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.secondaryContainer, scheme.primaryContainer],
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: PlayerSkinRender(account: account, height: 42),
    );
    final card = Material(
      color: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('sidebar-account'),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(extended ? 10 : 8),
          child: extended
              ? Row(
                  children: [
                    avatar,
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            account.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleSmall?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 1),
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
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                )
              : Center(child: avatar),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: extended ? 12 : 8),
      child: Tooltip(message: strings.switchAccountTip, child: card),
    );
  }
}

/// A slim first-party title bar. The entire left area drags the window (double
/// click maximizes); window buttons sit at the right edge with M3 icon buttons.
class _WindowActionsBar extends StatelessWidget {
  const _WindowActionsBar();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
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
            visualDensity: VisualDensity.compact,
            iconSize: 18,
            tooltip: AppStrings.resolve(
              Localizations.maybeLocaleOf(context)?.languageCode == 'zh'
                  ? AppLanguage.zh
                  : AppLanguage.en,
            ).minimizeTip,
            onPressed: () => unawaited(_windowCall(windowManager.minimize)),
            icon: const Icon(Icons.remove_rounded),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 17,
            tooltip: AppStrings.resolve(
              Localizations.maybeLocaleOf(context)?.languageCode == 'zh'
                  ? AppLanguage.zh
                  : AppLanguage.en,
            ).maximizeTip,
            onPressed: () => unawaited(_windowCall(_toggleMaximize)),
            icon: const Icon(Icons.crop_square_rounded),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 18,
            tooltip: AppStrings.resolve(
              Localizations.maybeLocaleOf(context)?.languageCode == 'zh'
                  ? AppLanguage.zh
                  : AppLanguage.en,
            ).closeTip,
            onPressed: () => unawaited(_windowCall(windowManager.close)),
            icon: const Icon(Icons.close_rounded),
          ),
          const SizedBox(width: 6),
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
