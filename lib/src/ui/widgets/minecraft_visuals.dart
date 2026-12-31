// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../models/models.dart';
import 'common.dart';

/// Official game/brand glyphs from bundled open icon sets: the Minecraft block
/// comes from selfh.st/icons (CC BY 4.0) and Java/Microsoft from SVG Logos
/// (CC0). See THIRD_PARTY_NOTICES.md.
class BrandIcon extends StatelessWidget {
  const BrandIcon(
    this.name, {
    super.key,
    this.size = 24,
    this.color,
    this.semanticLabel,
  });

  final String name;
  final double size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/icons/$name.svg',
      width: size,
      height: size,
      semanticsLabel: semanticLabel,
      colorFilter: color == null
          ? null
          : ColorFilter.mode(color!, BlendMode.srcIn),
    );
  }
}

/// The official Minecraft wordmark. Used as the game identity on the launch
/// hero and empty states; it is not a decorative cover image.
class MinecraftWordmark extends StatelessWidget {
  const MinecraftWordmark({super.key, this.height = 38});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/branding/minecraft_wordmark.png',
      height: height,
      fit: BoxFit.contain,
      alignment: Alignment.centerLeft,
      semanticLabel: 'Minecraft',
    );
  }
}

/// A small Minecraft block mark on a tonal circle. It is a real logo, not a
/// hand-drawn placeholder.
class MinecraftBlockBadge extends StatelessWidget {
  const MinecraftBlockBadge({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: scheme.secondaryContainer,
      child: BrandIcon(
        'minecraft',
        size: size * 0.62,
        semanticLabel: 'Minecraft 草方块',
      ),
    );
  }
}

/// A neutral tile for a real brand logo, e.g. the official Java cup.
class BrandIconTile extends StatelessWidget {
  const BrandIconTile({
    super.key,
    required this.brand,
    this.size = 46,
    this.iconSize,
  });

  final String brand;
  final double size;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: scheme.secondaryContainer,
      child: BrandIcon(brand, size: iconSize ?? size * 0.52),
    );
  }
}

/// Material 3 instance row for an installed version. Icons and typography use
/// the M3 theme; no gradient covers are invented.
class InstanceRow extends StatelessWidget {
  const InstanceRow({
    super.key,
    required this.instance,
    required this.running,
    required this.isTarget,
    required this.onPlay,
    this.onManage,
  });

  final InstalledInstance instance;
  final bool running;
  final bool isTarget;
  final VoidCallback onPlay;
  final VoidCallback? onManage;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card.outlined(
      child: ListTile(
        leading: const MinecraftBlockBadge(),
        title: Row(
          children: [
            Flexible(
              child: Text(
                'Minecraft ${instance.versionId}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleLarge?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (isTarget) ...[
              const SizedBox(width: 8),
              const Icon(Icons.check_circle, size: 20, color: Colors.teal),
            ],
          ],
        ),
        subtitle: Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            _RowMeta(
              icon: Icons.extension_outlined,
              text: instance.type == 'release' ? 'Release' : 'Snapshot',
            ),
            _RowMeta(
              icon: Icons.terminal_outlined,
              text: 'Java ${instance.javaMajor}',
            ),
            if (instance.lastPlayedAt != null)
              _RowMeta(
                icon: Icons.schedule_outlined,
                text: formatRelative(instance.lastPlayedAt),
              ),
            if (instance.isolated)
              _RowMeta(icon: Icons.sd_storage_outlined, text: 'Isolated'),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onManage != null)
              IconButton(
                key: ValueKey('instance-manage-${instance.versionId}'),
                tooltip: 'Instance settings',
                onPressed: onManage,
                icon: const Icon(Icons.tune, size: 20),
              ),
            if (running)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: Colors.teal,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text('Running'),
                ],
              )
            else
              FilledButton.icon(
                onPressed: onPlay,
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: const Text('Play', style: TextStyle(fontSize: 13)),
              ),
          ],
        ),
      ),
    );
  }
}

class _RowMeta extends StatelessWidget {
  const _RowMeta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: scheme.onSurfaceVariant),
        const SizedBox(width: 5),
        Text(
          text,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: scheme.onSurfaceVariant, fontSize: 12.5),
        ),
      ],
    );
  }
}
