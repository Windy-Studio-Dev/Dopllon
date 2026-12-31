// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';

String accountKindLabel(AccountKind kind) {
  switch (kind) {
    case AccountKind.offline:
      return 'Offline';
    case AccountKind.microsoft:
      return 'Microsoft';
    case AccountKind.skinSite:
      return 'Skin site';
  }
}

String accountVerificationLabel(AccountKind kind) {
  switch (kind) {
    case AccountKind.offline:
      return 'Unverified';
    case AccountKind.microsoft:
      return 'Verified by Microsoft';
    case AccountKind.skinSite:
      return 'Verified by skin site';
  }
}

String accountSkinLabel(AccountKind kind) {
  switch (kind) {
    case AccountKind.offline:
      return 'Default skin';
    case AccountKind.microsoft:
      return 'Mojang skin';
    case AccountKind.skinSite:
      return 'Skin site character';
  }
}

/// Renders the account's Minecraft body. Offline identities legitimately have
/// no uploaded skin and show the bundled default Steve render. Microsoft
/// accounts resolve their Mojang skin via the public render endpoint, falling
/// back to the local default. Skin-site renders require an authlib-injector
/// session and currently fall back to the default asset.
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
    if (account.kind != AccountKind.microsoft) {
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

/// Material 3 profile block: name, skin/verification chips and UUID.
class PlayerProfileInfo extends StatelessWidget {
  const PlayerProfileInfo({
    super.key,
    required this.account,
    required this.onManage,
  });

  final AccountRecord account;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  account.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.headlineSmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(onPressed: onManage, child: const Text('Manage')),
            ],
          ),
          Text(
            accountKindLabel(account.kind),
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(
                avatar: const Icon(Icons.palette_outlined, size: 18),
                label: Text(accountSkinLabel(account.kind)),
                visualDensity: VisualDensity.compact,
              ),
              Chip(
                avatar: const Icon(Icons.verified_user_outlined, size: 18),
                label: Text(accountVerificationLabel(account.kind)),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.fingerprint,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Tooltip(
                  message: account.uuid,
                  child: SelectableText(
                    account.uuid,
                    maxLines: 2,
                    style: text.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
