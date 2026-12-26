// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import '../widgets/dopllon_icons.dart';

import '../../error_text.dart';
import '../../models/models.dart';
import '../../state/launcher_controller.dart';
import '../dialogs.dart';
import '../widgets/common.dart';
import '../widgets/minecraft_visuals.dart';

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key, required this.controller});

  final LauncherController controller;

  Future<void> _addOffline(BuildContext context) async {
    final added = await showOfflineAccountDialog(context, controller);
    if (added && context.mounted) {
      showAppSnackBar(context, '离线账户已添加并设为当前账户。');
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
          '只会移除 Dopllon 保存的「${account.name}」账户记录，'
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
    final active = controller.activeAccount;
    final accounts = controller.accounts.accounts;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(40, 28, 40, 48),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PageHeader(title: '账户', subtitle: '管理你的游戏身份与登录方式'),
              const SizedBox(height: 20),
              if (active != null)
                _ActiveAccountPanel(account: active)
              else
                const InfoBanner(
                  icon: DopllonIcons.userPlus,
                  title: '还没有活动账户',
                  message:
                      '先添加一个离线账户。它只在本机生成 UUID，不向 Mojang 验证，'
                      '适合单人游戏和离线测试。',
                ),
              const SizedBox(height: 24),
              const SectionHeader(
                title: '添加账户',
                subtitle: '离线账户现在可用；微软账户与皮肤站账户会在后续里程碑接入。',
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final columns = width >= 980
                      ? 3
                      : width >= 640
                      ? 2
                      : 1;
                  const gap = 12.0;
                  final cardWidth = (width - gap * (columns - 1)) / columns;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      SizedBox(
                        width: cardWidth,
                        child: _ProviderCard(
                          icon: DopllonIcons.user,
                          title: '离线账户',
                          badge: '现在可用',
                          available: true,
                          description:
                              '用玩家名在本地生成 UUID，不连接 Mojang 验证服务器。'
                              '适合单人游戏、离线测试与局域网联机。',
                          button: FilledButton.icon(
                            onPressed: () => _addOffline(context),
                            icon: const Icon(DopllonIcons.userPlus, size: 18),
                            label: const Text('添加离线账户'),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: cardWidth,
                        child: _ProviderCard(
                          icon: DopllonIcons.appWindow,
                          brandIcon: 'microsoft',
                          title: 'Microsoft 账户',
                          badge: '下一里程碑',
                          description:
                              '通过 OAuth 设备代码登录，换取 Xbox Live、XSTS 与 '
                              'Minecraft 服务令牌。令牌将保存在系统凭据库中。',
                          button: FilledButton.tonalIcon(
                            onPressed: null,
                            icon: const Icon(DopllonIcons.lockKey, size: 18),
                            label: const Text('即将支持'),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: cardWidth,
                        child: _ProviderCard(
                          icon: DopllonIcons.globeHemisphereWest,
                          title: '皮肤站账户',
                          badge: '规划中',
                          description:
                              '通过 authlib-injector 接入 Yggdrasil 验证与皮肤站；'
                              '未来可为不同实例选择验证服务器。',
                          button: FilledButton.tonalIcon(
                            onPressed: null,
                            icon: const Icon(DopllonIcons.lockKey, size: 18),
                            label: const Text('即将支持'),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
              if (accounts.isNotEmpty) ...[
                const SizedBox(height: 24),
                SectionHeader(
                  title: '全部账户',
                  subtitle: '同一时间使用一个活动账户；切换不会改动任何游戏文件。',
                  trailing: StatusPill('${accounts.length} 个账户', dense: true),
                ),
                const SizedBox(height: 11),
                SurfaceCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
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
                          Divider(
                            height: 1,
                            indent: 10,
                            endIndent: 10,
                            color: scheme.outlineVariant.withValues(alpha: 0.7),
                          ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              const InfoBanner(
                icon: DopllonIcons.lockKey,
                title: '账户数据只在本机',
                message:
                    '离线账户只保存玩家名和由它生成的 UUID，不会发送到 Mojang。'
                    '未来微软与皮肤站令牌会存入系统凭据库，而不是明文状态文件。',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveAccountPanel extends StatelessWidget {
  const _ActiveAccountPanel({required this.account});

  final AccountRecord account;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Row(
        children: [
          InitialAvatar(name: account.name, size: 54),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const StatusPill(
                      '当前账户',
                      icon: DopllonIcons.checkCircle,
                      dense: true,
                    ),
                    Text(
                      '离线账户',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  account.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'UUID ${account.uuid}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                    letterSpacing: 0.15,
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

class _ProviderCard extends StatelessWidget {
  const _ProviderCard({
    required this.icon,
    required this.title,
    required this.badge,
    this.brandIcon,
    this.available = false,
    required this.description,
    required this.button,
  });

  final IconData icon;
  final String? brandIcon;
  final String title;
  final String badge;
  final bool available;
  final String description;
  final Widget button;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SurfaceCard(
      padding: const EdgeInsets.all(18),
      child: SizedBox(
        height: 236,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: brandIcon != null
                      ? BrandIcon(brandIcon!, size: 24)
                      : Icon(icon, size: 21, color: scheme.onSurfaceVariant),
                ),
                const Spacer(),
                StatusPill(
                  badge,
                  dense: true,
                  background: available
                      ? scheme.tertiaryContainer
                      : scheme.surfaceContainerHigh,
                  foreground: available
                      ? scheme.onTertiaryContainer
                      : scheme.onSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              description,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12.5,
                height: 1.55,
              ),
            ),
            const Spacer(),
            button,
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
    required this.onActivate,
    required this.onRemove,
  });

  final AccountRecord account;
  final bool isActive;
  final VoidCallback onActivate;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        children: [
          InitialAvatar(name: account.name, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        account.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (isActive) ...[
                      const SizedBox(width: 8),
                      const StatusPill(
                        '当前',
                        dense: true,
                        icon: DopllonIcons.check,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '离线账户 · ${account.uuid}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (!isActive)
            TextButton(onPressed: onActivate, child: const Text('设为当前')),
          IconButton(
            tooltip: '移除账户',
            onPressed: onRemove,
            icon: Icon(
              DopllonIcons.trash,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
