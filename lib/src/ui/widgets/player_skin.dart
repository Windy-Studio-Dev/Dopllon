// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import 'common.dart';
import 'dopllon_icons.dart';

String accountKindLabel(AccountKind kind) {
  switch (kind) {
    case AccountKind.offline:
      return '离线账户';
    case AccountKind.microsoft:
      return 'Microsoft 账户';
    case AccountKind.skinSite:
      return '皮肤站账户';
  }
}

String accountVerificationLabel(AccountKind kind) {
  switch (kind) {
    case AccountKind.offline:
      return '未验证';
    case AccountKind.microsoft:
      return '来自 Microsoft 账户';
    case AccountKind.skinSite:
      return '由皮肤站提供';
  }
}

String accountSkinLabel(AccountKind kind) {
  switch (kind) {
    case AccountKind.offline:
      return '默认 · 经典';
    case AccountKind.microsoft:
      return 'Mojang 皮肤';
    case AccountKind.skinSite:
      return '皮肤站皮肤';
  }
}

/// Renders the account's Minecraft body. Offline identities legitimately have
/// no uploaded skin, so the bundled default Steve render is shown. Online
/// identities can resolve their real skin from the public render endpoint;
/// any network failure falls back to the local default.
class PlayerSkinRender extends StatelessWidget {
  const PlayerSkinRender({super.key, required this.account, this.height = 152});

  final AccountRecord account;
  final double height;

  Widget _defaultSkin() {
    return Image.asset(
      'assets/skins/steve_body.png',
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'Minecraft 默认皮肤',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (account.kind == AccountKind.offline) {
      return _defaultSkin();
    }
    final size = (height * 2).round();
    final url =
        'https://mc-heads.net/body/${Uri.encodeComponent(account.compactUuid)}/$size';
    return Image.network(
      url,
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      semanticLabel: '${account.name} 的 Minecraft 皮肤',
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : _defaultSkin(),
      errorBuilder: (context, error, stackTrace) => _defaultSkin(),
    );
  }
}

class PlayerProfileCard extends StatelessWidget {
  const PlayerProfileCard({
    super.key,
    required this.account,
    this.skinHeight = 152,
  });

  final AccountRecord account;
  final double skinHeight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      radius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              PlayerSkinRender(account: account, height: skinHeight),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      accountKindLabel(account.kind),
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _ProfileField(
                      label: '皮肤',
                      value: accountSkinLabel(account.kind),
                    ),
                    const SizedBox(height: 7),
                    _ProfileField(
                      label: '验证',
                      value: accountVerificationLabel(account.kind),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Divider(
            height: 1,
            color: scheme.outlineVariant.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Icon(
                DopllonIcons.lockKey,
                size: 13,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 5),
              Text(
                'UUID',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Tooltip(
            message: account.uuid,
            child: SelectableText(
              account.uuid,
              maxLines: 1,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 9.5,
                height: 1.3,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileField extends StatelessWidget {
  const _ProfileField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 10,
            height: 1.2,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 12,
            fontWeight: FontWeight.w500,
            height: 1.3,
          ),
        ),
      ],
    );
  }
}
