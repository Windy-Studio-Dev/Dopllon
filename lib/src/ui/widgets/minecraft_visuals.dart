// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../l10n/app_strings.dart';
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
    required this.strings,
    this.onManage,
    this.onOpenFolder,
  });

  final InstalledInstance instance;
  final bool running;
  final bool isTarget;
  final VoidCallback onPlay;
  final VoidCallback? onManage;
  final VoidCallback? onOpenFolder;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(10),
              ),
              child: BrandIcon(
                'minecraft',
                size: 25,
                semanticLabel: 'Minecraft',
              ),
            ),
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
                          style: text.titleMedium?.copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (isTarget) ...[
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              size: 14,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              strings.targetTag,
                              style: text.labelSmall?.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 10,
                    runSpacing: 3,
                    children: [
                      _RowMeta(
                        icon: Icons.extension_outlined,
                        text: instance.type == 'release'
                            ? strings.instanceReleaseLabel
                            : strings.instanceSnapshotLabel,
                      ),
                      _RowMeta(
                        icon: Icons.terminal_outlined,
                        text: 'Java ${instance.javaMajor}',
                      ),
                      if (instance.lastPlayedAt != null)
                        _RowMeta(
                          icon: Icons.schedule_outlined,
                          text: formatRelative(
                            instance.lastPlayedAt,
                            chinese: strings.isZh,
                          ),
                        ),
                      if (instance.isolated)
                        _RowMeta(
                          icon: Icons.sd_storage_outlined,
                          text: strings.isolatedTag,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            if (onOpenFolder != null)
              IconButton(
                key: ValueKey('instance-folder-${instance.versionId}'),
                tooltip: strings.openFolder,
                onPressed: onOpenFolder,
                icon: const Icon(Icons.folder_open_outlined, size: 19),
              ),
            if (onManage != null)
              IconButton(
                key: ValueKey('instance-manage-${instance.versionId}'),
                tooltip: strings.instanceSettings,
                onPressed: onManage,
                icon: const Icon(Icons.tune_rounded, size: 18),
              ),
            if (running)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFF19A974),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      strings.runningLabel,
                      style: text.labelLarge?.copyWith(color: scheme.onSurface),
                    ),
                  ],
                ),
              )
            else
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: onPlay,
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: Text(strings.playGame),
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
