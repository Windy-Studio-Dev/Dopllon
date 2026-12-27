// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import '../widgets/common.dart';
import '../widgets/m3_cards.dart';

class ModsPage extends StatelessWidget {
  const ModsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 48),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PageHeader(
                title: '模组',
                subtitle: 'Modrinth 搜索、加载器版本与依赖解析正在下一里程碑中。',
              ),
              const SizedBox(height: 18),
              Text(
                '首个 Mod 里程碑',
                style: text.headlineSmall?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '先完成可验证的最小闭环，不把未完成的功能伪装成可用。',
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
                      for (final item in _items)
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
                title: '为什么现在只展示规划',
                message: '原版安装、无覆盖写入、独立进程和 Java 检测是模组功能的地基。没有这些约束，模组安装只会把启动器变成另一个会悄悄改坏游戏目录的工具。',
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

const List<_RoadmapEntry> _items = [
  _RoadmapEntry(
    icon: Icons.search_outlined,
    title: 'Modrinth 搜索与一键安装',
    description: '按游戏版本、加载器与分类筛选项目；SHA-1 校验后把新文件安装到实例的 mods 目录。',
  ),
  _RoadmapEntry(
    icon: Icons.layers_outlined,
    title: 'Fabric / NeoForge 版本',
    description: '先支持一种加载器，再扩展版本继承解析。安装同样只新增文件，不触碰原版核心 jar。',
  ),
  _RoadmapEntry(
    icon: Icons.account_tree_outlined,
    title: '依赖解析与冲突提示',
    description: '列出缺失依赖与版本冲突，由用户确认安装；不静默安装，也不删除已有模组。',
  ),
  _RoadmapEntry(
    icon: Icons.shield_outlined,
    title: '只新增、不覆盖',
    description: 'mods 目录沿用同一套发布策略：遇到同名但内容不同的文件就停止；不修改配置文件。',
  ),
];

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
