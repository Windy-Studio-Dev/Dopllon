// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import '../widgets/dopllon_icons.dart';

import '../widgets/common.dart';

class ModsPage extends StatelessWidget {
  const ModsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(34, 24, 34, 40),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PageHeader(
                title: '模组',
                subtitle: 'Modrinth 搜索、加载器版本与依赖解析正在下一里程碑中。',
              ),
              const SizedBox(height: 24),
              const SectionHeader(
                title: '首个 Mod 里程碑',
                subtitle: '先完成可验证的最小闭环，不把未完成的功能伪装成可用。',
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 820 ? 2 : 1;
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
              const SizedBox(height: 18),
              const InfoBanner(
                icon: DopllonIcons.wrench,
                title: '为什么现在只展示规划',
                message:
                    '原版安装、无覆盖写入、独立进程和 Java 检测是模组功能的地基。'
                    '没有这些约束，模组安装只会把启动器变成另一个会悄悄改坏游戏目录的工具。',
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Icon(
                    DopllonIcons.treeStructure,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '架构目标：游戏提供方（Game Provider）可插拔，而不是把 Minecraft 逻辑散布到整个应用中。',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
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
    icon: DopllonIcons.magnifyingGlass,
    title: 'Modrinth 搜索与一键安装',
    description: '按游戏版本、加载器与分类筛选项目；SHA-1 校验后把新文件安装到实例的 mods 目录。',
  ),
  _RoadmapEntry(
    icon: DopllonIcons.stack,
    title: 'Fabric / NeoForge 版本',
    description: '先支持一种加载器，再扩展版本继承解析。安装同样只新增文件，不触碰原版核心 jar。',
  ),
  _RoadmapEntry(
    icon: DopllonIcons.treeStructure,
    title: '依赖解析与冲突提示',
    description: '列出缺失依赖与版本冲突，由用户确认安装；不静默安装，也不删除已有模组。',
  ),
  _RoadmapEntry(
    icon: DopllonIcons.shieldCheck,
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
    return SurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(item.icon, color: scheme.primary, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  item.description,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                    height: 1.55,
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
