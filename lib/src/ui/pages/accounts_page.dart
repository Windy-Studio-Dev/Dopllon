// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import '../../error_text.dart';
import '../../l10n/app_strings.dart';
import '../../models/models.dart';
import '../../state/launcher_controller.dart';
import '../dialogs.dart';
import '../widgets/common.dart';
import '../widgets/minecraft_visuals.dart';
import '../widgets/player_skin.dart';

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key, required this.controller});

  final LauncherController controller;

  AppStrings get _s => AppStrings.resolve(controller.settings.language);

  Future<void> _addOffline(BuildContext context) async {
    final added = await showOfflineAccountDialog(context, controller);
    if (added && context.mounted) {
      showAppSnackBar(context, _s.offlineAdded);
    }
  }

  Future<void> _loginMicrosoft(BuildContext context) async {
    // One click opens the browser and completes on the loopback callback. The
    // dialog still handles device-code fallback configured in Settings.
    final added = await showMicrosoftLoginDialog(context, controller);
    if (added && context.mounted) {
      showAppSnackBar(context, _s.microsoftSignedIn);
    }
  }

  Future<void> _loginSkinSite(BuildContext context) async {
    final added = await showSkinSiteLoginDialog(context, controller);
    if (added && context.mounted) {
      showAppSnackBar(context, _s.skinSiteSignedIn);
    }
  }

  Future<void> _activate(BuildContext context, AccountRecord account) async {
    try {
      await controller.setActiveAccount(account.id);
      if (context.mounted) {
        showAppSnackBar(context, _s.switchedAccount(account.name));
      }
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, describeError(error), error: true);
      }
    }
  }

  Future<void> _remove(BuildContext context, AccountRecord account) async {
    final strings = _s;
    final confirmed = await showConfirmDialog(
      context,
      title: strings.removeAccountTitle,
      message: strings.removeAccountBody(account.name),
      confirmLabel: strings.removeAccountAction,
      destructive: true,
    );
    if (!confirmed || !context.mounted) {
      return;
    }
    try {
      await controller.removeAccount(account.id);
      if (context.mounted) {
        showAppSnackBar(context, strings.removedAccount(account.name));
      }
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
    final strings = _s;
    final active = controller.activeAccount;
    final accounts = controller.accounts.accounts;
    final isBrowser = controller.settings.loginMode == LoginMode.browser;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 48),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(
                title: strings.accounts,
                subtitle: strings.accountsSubtitle,
              ),
              const SizedBox(height: 16),
              if (active != null)
                _ActiveAccountCard(account: active, strings: strings)
              else
                InfoBanner(
                  icon: Icons.person_add_outlined,
                  title: strings.noActiveAccountTitle,
                  message: strings.noActiveAccountBody,
                ),
              const SizedBox(height: 24),
              Text(
                strings.addAccount,
                style: text.headlineSmall?.copyWith(color: scheme.onSurface),
              ),
              const SizedBox(height: 4),
              Text(
                strings.accountsProvidersHint,
                style: text.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final columns = width >= 920 ? 3 : (width >= 620 ? 2 : 1);
                  const gap = 12.0;
                  final cardWidth = (width - gap * (columns - 1)) / columns;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      SizedBox(
                        width: cardWidth,
                        child: _ProviderCard(
                          leading: const CircleAvatar(
                            child: Icon(Icons.person_outline),
                          ),
                          title: strings.offlineProviderTitle,
                          badge: strings.offlineBadge,
                          description: strings.offlineProviderBody,
                          button: FilledButton.tonalIcon(
                            onPressed: () => _addOffline(context),
                            icon: const Icon(
                              Icons.person_add_outlined,
                              size: 18,
                            ),
                            label: Text(strings.offlineProviderAction),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: cardWidth,
                        child: _ProviderCard(
                          leading: const BrandIconTile(
                            brand: 'microsoft',
                            size: 44,
                            iconSize: 24,
                          ),
                          title: strings.microsoftProviderTitle,
                          badge: isBrowser
                              ? strings.microsoftOneClickBadge
                              : strings.microsoftDeviceCodeBadge,
                          description: isBrowser
                              ? strings.microsoftProviderBodyBrowser
                              : strings.microsoftProviderBodyDeviceCode,
                          button: FilledButton.tonalIcon(
                            key: const ValueKey('microsoft-sign-in'),
                            onPressed: () => _loginMicrosoft(context),
                            icon: Icon(
                              isBrowser
                                  ? Icons.open_in_browser_outlined
                                  : Icons.login,
                              size: 18,
                            ),
                            label: Text(
                              isBrowser
                                  ? strings.microsoftSignInOneClick
                                  : strings.microsoftSignInDeviceCode,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: cardWidth,
                        child: _ProviderCard(
                          leading: const CircleAvatar(
                            child: Icon(Icons.public),
                          ),
                          title: strings.skinSiteProviderTitle,
                          badge: 'Yggdrasil',
                          description: strings.skinSiteProviderBody,
                          button: FilledButton.tonalIcon(
                            onPressed: () => _loginSkinSite(context),
                            icon: const Icon(Icons.login, size: 18),
                            label: Text(strings.skinSiteProviderAction),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      strings.microsoftClientBuiltinNotice,
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    key: const ValueKey('microsoft-client-settings'),
                    onPressed: () =>
                        showMicrosoftClientIdDialog(context, controller),
                    icon: const Icon(Icons.tune_rounded, size: 17),
                    label: Text(strings.microsoftClientSettingsTitle),
                  ),
                ],
              ),
              if (accounts.isNotEmpty) ...[
                const SizedBox(height: 26),
                Row(
                  children: [
                    Text(
                      strings.allAccounts,
                      style: text.headlineSmall?.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Chip(label: Text('${accounts.length}')),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  strings.allAccountsHint,
                  style: text.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                Card.outlined(
                  child: Column(
                    children: [
                      for (var index = 0; index < accounts.length; index++) ...[
                        _AccountRow(
                          account: accounts[index],
                          isActive: accounts[index].id == active?.id,
                          strings: strings,
                          onActivate: () => _activate(context, accounts[index]),
                          onRemove: () => _remove(context, accounts[index]),
                        ),
                        if (index != accounts.length - 1)
                          const Divider(height: 1),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              InfoBanner(
                icon: Icons.lock_outline,
                title: strings.accountSecurityTitle,
                message: strings.accountSecurityBody,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveAccountCard extends StatelessWidget {
  const _ActiveAccountCard({required this.account, required this.strings});

  final AccountRecord account;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card.filled(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            PlayerSkinRender(account: account, height: 96),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        account.name,
                        style: text.headlineSmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Chip(label: Text(strings.activeAccount)),
                      Chip(label: Text(strings.accountKind(account.kind))),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    account.uuid,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProviderCard extends StatelessWidget {
  const _ProviderCard({
    required this.leading,
    required this.title,
    required this.badge,
    required this.description,
    required this.button,
  });

  final Widget leading;
  final String title;
  final String badge;
  final String description;
  final Widget button;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card.outlined(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                leading,
                const Spacer(),
                Chip(label: Text(badge)),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: text.titleLarge?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              description,
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: button),
          ],
        ),
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.account,
    required this.isActive,
    required this.strings,
    required this.onActivate,
    required this.onRemove,
  });

  final AccountRecord account;
  final bool isActive;
  final AppStrings strings;
  final VoidCallback onActivate;
  final VoidCallback onRemove;

  IconData get _kindIcon => switch (account.kind) {
    AccountKind.offline => Icons.person_outline,
    AccountKind.microsoft => Icons.window_outlined,
    AccountKind.skinSite => Icons.public,
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          CircleAvatar(child: Icon(_kindIcon)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  account.name,
                  style: text.titleMedium,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${strings.accountKind(account.kind)} · ${account.compactUuid}',
                  style: text.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (isActive)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Icon(Icons.check_circle, size: 20),
            )
          else
            TextButton(onPressed: onActivate, child: Text(strings.switchTo)),
          IconButton(
            tooltip: strings.removeAccountAction,
            onPressed: onRemove,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }
}
