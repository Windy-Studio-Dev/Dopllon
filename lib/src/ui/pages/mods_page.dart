// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_strings.dart';
import '../../state/launcher_controller.dart';
import '../widgets/common.dart';
import '../widgets/m3_cards.dart';

class ModsPage extends StatelessWidget {
  const ModsPage({super.key, required this.controller});

  final LauncherController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final strings = AppStrings.resolve(controller.settings.language);
    final items = <_RoadmapEntry>[
      _RoadmapEntry(
        icon: Icons.search_outlined,
        title: strings.modsSearchTitle,
        description: strings.modsSearchBody,
      ),
      _RoadmapEntry(
        icon: Icons.layers_outlined,
        title: strings.modsLoaderTitle,
        description: strings.modsLoaderBody,
      ),
      _RoadmapEntry(
        icon: Icons.account_tree_outlined,
        title: strings.modsDepsTitle,
        description: strings.modsDepsBody,
      ),
      _RoadmapEntry(
        icon: Icons.shield_outlined,
        title: strings.modsSafetyTitle,
        description: strings.modsSafetyBody,
      ),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 48),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(title: strings.mods, subtitle: strings.modsSubtitle),
              const SizedBox(height: 18),
              Text(
                strings.modsRoadmapTitle,
                style: text.headlineSmall?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                strings.modsRoadmapSubtitle,
                style: text.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 760 ? 2 : 1;
                  const gap = 12.0;
                  final cardWidth =
                      (constraints.maxWidth - gap * (columns - 1)) / columns;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final item in items)
                        SizedBox(
                          width: cardWidth,
                          child: _RoadmapCard(item: item),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              InfoBanner(
                icon: Icons.build_outlined,
                title: strings.modsWhyTitle,
                message: strings.modsWhyBody,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoadmapEntry {
  const _RoadmapEntry({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;
}

class _RoadmapCard extends StatelessWidget {
  const _RoadmapCard({required this.item});

  final _RoadmapEntry item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return PaddedCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(item.icon, size: 26, color: scheme.primary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: text.titleMedium?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  item.description,
                  style: text.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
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
