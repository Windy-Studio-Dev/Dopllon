// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import 'dopllon_icons.dart';

const String kLogoAsset = 'assets/branding/dopllon_logo.png';

String formatBytes(int bytes) {
  if (bytes <= 0) {
    return '0 B';
  }
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final precision = unit == 0 ? 0 : (value >= 100 ? 0 : 1);
  return '${value.toStringAsFixed(precision)} ${units[unit]}';
}

String formatDate(
  DateTime? date, {
  bool withTime = false,
  bool chinese = false,
}) {
  if (date == null) {
    return '—';
  }
  final local = date.toLocal();
  if (!withTime) {
    return chinese
        ? '${local.year}年${local.month}月${local.day}日'
        : '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
  }
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return chinese
      ? '${local.month}月${local.day}日 $hour:$minute'
      : '${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} $hour:$minute';
}

String formatRelative(DateTime? date, {bool chinese = false}) {
  if (date == null) {
    return chinese ? '尚未启动' : 'Never';
  }
  final local = date.toLocal();
  final difference = DateTime.now().difference(local);
  if (difference.isNegative || difference.inSeconds < 45) {
    return chinese ? '刚刚' : 'Just now';
  }
  if (difference.inMinutes < 60) {
    return chinese
        ? '${difference.inMinutes} 分钟前'
        : '${difference.inMinutes}m ago';
  }
  if (difference.inHours < 24) {
    return chinese ? '${difference.inHours} 小时前' : '${difference.inHours}h ago';
  }
  if (difference.inDays < 7) {
    return chinese ? '${difference.inDays} 天前' : '${difference.inDays}d ago';
  }
  return formatDate(local, chinese: chinese);
}

/// The Dopllon brand mark, presented on a Material tonal tile.
///
/// [showShadow] maps to Material elevation instead of a hand-drawn shadow.
class DopllonLogo extends StatelessWidget {
  const DopllonLogo({
    super.key,
    this.size = 44,
    this.radius,
    this.showShadow = false,
  });

  final double size;
  final double? radius;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final corner = radius ?? size * 0.28;
    return Material(
      color: scheme.surfaceContainerHighest,
      elevation: showShadow ? 2 : 0,
      shadowColor: scheme.shadow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(corner),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox.square(
        dimension: size,
        child: Padding(
          padding: EdgeInsets.all(size * 0.055),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(corner * 0.72),
            child: Image.asset(kLogoAsset, fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }
}

/// A Material 3 [Card] with built-in content padding and optional tap handling.
///
/// [color] overrides the default tonal `surfaceContainerLow` fill, [shadow]
/// selects between a level-1 elevated card and a flat tonal card, and
/// [borderColor] adds an optional outline. The [gradient] parameter is kept
/// for source compatibility but ignored: Material 3 cards use tonal fills
/// instead of decorative gradients.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
    this.radius = 16,
    this.color,
    this.gradient,
    this.borderColor,
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius;
  final Color? color;
  final Gradient? gradient;
  final Color? borderColor;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: borderColor == null
          ? BorderSide.none
          : BorderSide(color: borderColor!),
    );
    final content = Padding(padding: padding, child: child);
    return Card(
      margin: EdgeInsets.zero,
      elevation: shadow ? 1 : 0,
      color: color ?? scheme.surfaceContainerLow,
      shadowColor: scheme.shadow,
      surfaceTintColor: Colors.transparent,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? content
          : InkWell(onTap: onTap, customBorder: shape, child: content),
    );
  }
}

/// A compact, non-interactive Material chip used for status metadata.
///
/// [dense] uses the small label style and a tighter visual density while
/// preserving the Material 3 chip shape and ink-free surface. [background]
/// and [foreground] override the neutral `surfaceContainerHigh` default when
/// a semantic tone is needed.
class StatusPill extends StatelessWidget {
  const StatusPill(
    this.label, {
    super.key,
    this.icon,
    this.background,
    this.foreground,
    this.dense = false,
  });

  final String label;
  final IconData? icon;
  final Color? background;
  final Color? foreground;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bg = background ?? scheme.surfaceContainerHigh;
    final fg =
        foreground ??
        (background == null ? scheme.onSurfaceVariant : scheme.onSurface);
    final iconSize = dense ? 12.0 : 14.0;
    final labelStyle =
        (dense ? theme.textTheme.labelSmall : theme.textTheme.labelMedium)
            ?.copyWith(color: fg, fontWeight: FontWeight.w600, height: 1.2);
    return Chip(
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      labelStyle: labelStyle,
      labelPadding: EdgeInsets.only(
        left: icon == null ? 0 : (dense ? 3 : 4),
        right: 0,
      ),
      avatar: icon == null ? null : Icon(icon, size: iconSize, color: fg),
      avatarBoxConstraints: icon == null
          ? null
          : BoxConstraints.tightFor(width: iconSize, height: iconSize),
      backgroundColor: bg,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      padding: EdgeInsets.symmetric(horizontal: dense ? 7 : 9, vertical: 0),
      visualDensity: dense
          ? const VisualDensity(vertical: -4)
          : VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      clipBehavior: Clip.antiAlias,
    );
  }
}

/// Soft, theme-derived page backdrop for the scrollable content area.
///
/// A faint primary wash at the top and a radial glow in the upper-right give
/// the content plane depth without competing with cards. It uses only color
/// scheme roles and adapts automatically to light and dark themes.
class PageBackdrop extends StatelessWidget {
  const PageBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark ? scheme.surface : scheme.surface;
    final wash = isDark
        ? scheme.primary.withValues(alpha: 0.10)
        : scheme.primary.withValues(alpha: 0.07);
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [wash, base.withValues(alpha: 0), base],
              stops: const [0, 0.36, 0.7],
            ),
          ),
        ),
        Positioned(
          top: -220,
          right: -140,
          child: IgnorePointer(
            child: Container(
              width: 520,
              height: 520,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    scheme.tertiary.withValues(alpha: isDark ? 0.12 : 0.08),
                    scheme.tertiary.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.displaySmall?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 16),
          Padding(padding: const EdgeInsets.only(top: 2), child: trailing!),
        ],
      ],
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    );
  }
}

/// A tonal informational banner built from a Material [Card].
///
/// [accent] tints the leading icon badge for semantic emphasis; when omitted
/// the banner uses the primary container role from the active color scheme.
class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.title,
    required this.message,
    this.icon = DopllonIcons.shieldCheck,
    this.accent,
  });

  final String title;
  final String message;
  final IconData icon;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final badgeColor = accent == null
        ? scheme.primaryContainer
        : accent!.withValues(alpha: 0.14);
    final badgeForeground = accent ?? scheme.onPrimaryContainer;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Material(
              color: badgeColor,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: SizedBox.square(
                dimension: 40,
                child: Icon(icon, color: badgeForeground, size: 20),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    message,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.5,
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

/// A tonal Material icon tile used for headings and dialog affordances.
///
/// [color] and [iconColor] override the neutral `surfaceContainerHighest` /
/// `onSurfaceVariant` defaults. The [gradient] parameter is retained for
/// source compatibility and ignored in favor of Material tonal fills.
class AppIconTile extends StatelessWidget {
  const AppIconTile({
    super.key,
    required this.icon,
    this.size = 48,
    this.gradient,
    this.color,
    this.iconColor,
  });

  final IconData icon;
  final double size;
  final Gradient? gradient;
  final Color? color;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: color ?? scheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox.square(
        dimension: size,
        child: Center(
          child: Icon(
            icon,
            size: size * 0.5,
            color: iconColor ?? scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// A Material [CircleAvatar] showing the first character of [name].
///
/// [foreground] overrides the `onPrimaryContainer` default. The [gradient]
/// parameter is kept for source compatibility but ignored in favor of the
/// tonal primary-container fill.
class InitialAvatar extends StatelessWidget {
  const InitialAvatar({
    super.key,
    required this.name,
    this.size = 46,
    this.gradient,
    this.foreground,
  });

  final String name;
  final double size;
  final Gradient? gradient;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final trimmed = name.trim();
    final initial = trimmed.isEmpty
        ? '?'
        : trimmed.characters.first.toUpperCase();
    final fg = foreground ?? scheme.onPrimaryContainer;
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: scheme.primaryContainer,
      foregroundColor: fg,
      child: Text(
        initial,
        style: theme.textTheme.titleMedium?.copyWith(
          color: fg,
          fontSize: size * 0.38,
          fontWeight: FontWeight.w600,
          height: 1,
        ),
      ),
    );
  }
}

class Spinner extends StatelessWidget {
  const Spinner({super.key, this.size = 16, this.color, this.strokeWidth = 2});

  final double size;
  final Color? color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CircularProgressIndicator(strokeWidth: strokeWidth, color: color),
    );
  }
}

void showAppSnackBar(
  BuildContext context,
  String message, {
  bool error = false,
  SnackBarAction? action,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) {
    return;
  }
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  final contentColor =
      theme.snackBarTheme.contentTextStyle?.color ?? scheme.onInverseSurface;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Row(
        children: [
          Icon(
            error ? DopllonIcons.warningCircle : DopllonIcons.info,
            size: 20,
            color: error ? scheme.errorContainer : contentColor,
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(message)),
        ],
      ),
      action: action,
      duration: Duration(seconds: error ? 6 : 3),
    ),
  );
}

class NoGlowScrollBehavior extends MaterialScrollBehavior {
  const NoGlowScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}

BoxShadow softShadow(BuildContext context) {
  return BoxShadow(
    color: Colors.black.withValues(
      alpha: Theme.of(context).brightness == Brightness.dark ? 0.22 : 0.06,
    ),
    blurRadius: 28,
    offset: const Offset(0, 12),
  );
}

Color withHeroAlpha(Color color, double alpha) =>
    color.withValues(alpha: alpha.clamp(0.0, 1.0).toDouble());

/// Slightly clamps a double for Slider/Animated values.
double clamp01(double value) => value.clamp(0.0, 1.0).toDouble();
