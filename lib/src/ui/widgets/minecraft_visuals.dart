// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import 'common.dart';
import 'dopllon_icons.dart';

/// Established brand/game glyphs from bundled open icon sets:
/// Phosphor (UI icons), selfh.st/icons (Minecraft block), SVG Logos (Java,
/// Microsoft). See THIRD_PARTY_NOTICES.md for sources and licenses.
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

/// The official Minecraft block mark, shown at its natural colours. This is a
/// real game logo from an icon library, not a hand-drawn placeholder.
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
      filterQuality: FilterQuality.medium,
      semanticLabel: 'Minecraft',
    );
  }
}

/// A flat, neutral tile that carries the Minecraft grass-block logo. Used in
/// instance rows instead of invented cover art.
class MinecraftBlockBadge extends StatelessWidget {
  const MinecraftBlockBadge({super.key, this.size = 52, this.radius = 12});

  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: BrandIcon(
        'minecraft',
        size: size * 0.72,
        semanticLabel: 'Minecraft 草方块',
      ),
    );
  }
}

/// Neutral tile for a real brand logo, e.g. the official Java cup.
class BrandIconTile extends StatelessWidget {
  const BrandIconTile({
    super.key,
    required this.brand,
    this.size = 46,
    this.iconSize,
    this.radius,
  });

  final String brand;
  final double size;
  final double? iconSize;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(radius ?? size * 0.24),
      ),
      child: BrandIcon(brand, size: iconSize ?? size * 0.52),
    );
  }
}

/// A library-style row for an installed instance. It replaces the artificial
/// gradient "covers" so information stays readable and actions stay obvious.
class InstanceRow extends StatelessWidget {
  const InstanceRow({
    super.key,
    required this.instance,
    required this.running,
    required this.isTarget,
    required this.onPlay,
  });

  final InstalledInstance instance;
  final bool running;
  final bool isTarget;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SurfaceCard(
      padding: const EdgeInsets.all(12),
      radius: 14,
      borderColor: isTarget
          ? scheme.primary.withValues(alpha: 0.32)
          : scheme.outlineVariant.withValues(alpha: 0.8),
      child: Row(
        children: [
          const MinecraftBlockBadge(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Minecraft ${instance.versionId}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (isTarget) ...[
                      const SizedBox(width: 6),
                      Tooltip(
                        message: '当前目标版本',
                        child: Icon(
                          DopllonIconsFill.checkCircle,
                          size: 14,
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 10,
                  runSpacing: 3,
                  children: [
                    _RowMeta(
                      icon: DopllonIcons.package,
                      text: instance.type == 'release' ? '正式版' : '快照',
                    ),
                    _RowMeta(
                      icon: DopllonIcons.terminalWindow,
                      text: 'Java ${instance.javaMajor}',
                    ),
                    if (instance.lastPlayedAt != null)
                      _RowMeta(
                        icon: DopllonIcons.clock,
                        text: formatRelative(instance.lastPlayedAt),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (running)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFF43D58A),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '运行中',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            )
          else
            OutlinedButton.icon(
              onPressed: onPlay,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                visualDensity: VisualDensity.compact,
                foregroundColor: isTarget ? scheme.primary : scheme.onSurface,
                side: BorderSide(
                  color: isTarget
                      ? scheme.primary.withValues(alpha: 0.45)
                      : scheme.outlineVariant,
                ),
              ),
              icon: const Icon(DopllonIconsFill.play, size: 14),
              label: const Text('启动', style: TextStyle(fontSize: 12.5)),
            ),
        ],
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
        Icon(icon, size: 13, color: scheme.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11.5),
        ),
      ],
    );
  }
}
