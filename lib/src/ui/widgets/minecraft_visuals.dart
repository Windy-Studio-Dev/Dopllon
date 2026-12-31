// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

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
