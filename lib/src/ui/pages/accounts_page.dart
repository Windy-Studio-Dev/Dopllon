// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import '../../error_text.dart';
import '../../models/models.dart';
import '../../state/launcher_controller.dart';
import '../dialogs.dart';
import '../widgets/common.dart';
import '../widgets/minecraft_visuals.dart';
import '../widgets/player_skin.dart';

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key, required this.controller});

  final LauncherController controller;

  Future<void> _addOffline(BuildContext context) async {
    final added = await showOfflineAccountDialog(context, controller);
    if (added && context.mounted) {
      showAppSnackBar(context, '离线账户已添加并设为当前账户。');
    }
  }

  Future<void> _loginMicrosoft(BuildContext context) async {
    final added = await showMicrosoftLoginDialog(context, controller);
    if (added && context.mounted) {
      showAppSnackBar(context, 'Microsoft 账户已登录并设为当前账户。');
    }
  }

  Future<void> _loginSkinSite(BuildContext context) async {
    final added = await showSkinSiteLoginDialog(context, controller);
    if (added && context.mounted) {
      showAppSnackBar(context, '皮肤站账户已登录并设为当前账户。');
    }
  }

  Future<void> _activate(BuildContext context, AccountRecord account) async {
    try {
      await controller.setActiveAccount(account.id);
      if (context.mounted) {
        showAppSnackBar(context, '已切换到 ${account.name}。');
      }
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, describeError(error), error: true);
      }
    }
  }

  Future<void> _remove(BuildContext context, AccountRecord account) async {
    final confirmed = await showConfirmDialog(
      context,
      title: '移除账户？',
      message:
          '只会移除 Dopllon 保存的「${account.name}」账户记录和系统凭据库中的令牌；'
          '不会修改任何游戏存档、设置或模组。',
      confirmLabel: '移除账户',
      destructive: true,
    );
    if (!confirmed || !context.mounted) {
      return;
    }
    try {
      await controller.removeAccount(account.id);
      if (context.mounted) {
        showAppSnackBar(context, '已移除 ${account.name}。');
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
    final active = controller.activeAccount;
    final accounts = controller.accounts.accounts;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 48),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PageHeader(title: '账户', subtitle: '管理你的游戏身份与登录方式'),
              const SizedBox(height: 16),
              if (active != null)
                _ActiveAccountCard(account: active)
              else
                const InfoBanner(
                  icon: Icons.person_add_outlined,
                  title: '还没有活动账户',
                  message: '先添加一个离线账户，或登录 Microsoft 账户 / 皮肤站账户。',
                ),
              const SizedBox(height: 24),
              Text(
                '添加账户',
                style: text.headlineSmall?.copyWith(color: scheme.onSurface),
              ),
              const SizedBox(height: 4),
              Text(
                '离线、Microsoft 设备代码与 Yggdrasil 皮肤站登录均已接入；凭据只保存在系统安全凭据库。',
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
                          title: '离线账户',
                          badge: '本地',
                          description: '用玩家名在本地生成 UUID，不连接 Mojang 验证服务器。适合单人游戏、离线测试与局域网联机。',
                          button: FilledButton.tonalIcon(
                            onPressed: () => _addOffline(context),
                            icon: const Icon(
                              Icons.person_add_outlined,
                              size: 18,
                            ),
                            label: const Text('添加离线账户'),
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
                          title: 'Microsoft 账户',
                          badge: controller.microsoftClientId.isEmpty
                              ? '需应用 ID'
                              : '已配置',
                          description: '通过 OAuth 设备代码登录，换取 Xbox Live、XSTS 与 Minecraft 令牌。令牌仅保存在系统安全凭据库，不进入 state JSON。',
                          button: FilledButton.tonalIcon(
                            onPressed: () => _loginMicrosoft(context),
                            icon: const Icon(Icons.login, size: 18),
                            label: const Text('登录 Microsoft'),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: cardWidth,
                        child: _ProviderCard(
                          leading: const CircleAvatar(
                            child: Icon(Icons.public),
                          ),
                          title: '皮肤站账户',
                          badge: 'Yggdrasil',
                          description: '使用支持 Yggdrasil 协议的皮肤站账号。令牌保存在系统安全凭据库；启动时通过 authlib-injector 连接对应 API。',
                          button: FilledButton.tonalIcon(
                            onPressed: () => _loginSkinSite(context),
                            icon: const Icon(Icons.login, size: 18),
                            label: const Text('登录皮肤站'),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
              if (accounts.isNotEmpty) ...[
                const SizedBox(height: 26),
                Row(
                  children: [
                    Text(
                      '全部账户',
                      style: text.headlineSmall?.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Chip(label: Text('${accounts.length} 个账户')),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '同一时间使用一个活动账户；切换不会改动任何游戏文件。',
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
              const InfoBanner(
                icon: Icons.lock_outline,
                title: '账户数据与凭据',
                message:
                    '离线账户只保存玩家名和由它生成的 UUID。Microsoft 与皮肤站令牌保存在操作系统安全凭据库（Windows Credential Manager），'
                    '不会写入账户 JSON、日志或提交到仓库。',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveAccountCard extends StatelessWidget {
  const _ActiveAccountCard({required this.account});

  final AccountRecord account;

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
                      Chip(label: const Text('当前账户')),
                      Chip(label: Text(accountKindLabel(account.kind))),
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
      child: SizedBox(
        height: 266,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  leading,
                  const Spacer(),
                  Chip(label: Text(badge), labelStyle: text.labelSmall),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: text.titleLarge?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Text(
                  description,
                  style: text.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              SizedBox(width: double.infinity, child: button),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.account,
    required this.isActive,
    required this.onActivate,
    required this.onRemove,
  });

  final AccountRecord account;
  final bool isActive;
  final VoidCallback onActivate;
  final VoidCallback onRemove;

  IconData get _kindIcon => switch (account.kind) {
    AccountKind.offline => Icons.person_outline,
    AccountKind.microsoft => Icons.login,
    AccountKind.skinSite => Icons.public,
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListTile(
      leading: CircleAvatar(child: Icon(_kindIcon)),
      title: Text(account.name),
      subtitle: Text(
        '${accountKindLabel(account.kind)} · ${account.uuid}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isActive)
            Chip(label: Text('当前', style: text.labelSmall))
          else
            TextButton(onPressed: onActivate, child: const Text('设为当前')),
          IconButton(
            onPressed: onRemove,
            tooltip: '移除账户',
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }
}
