// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

enum SettingsSection { java, game, downloads, general, appearance, about }

extension SettingsSectionInfo on SettingsSection {
  String get label => switch (this) {
    SettingsSection.java => 'Java',
    SettingsSection.game => '游戏',
    SettingsSection.downloads => '下载',
    SettingsSection.general => '通用',
    SettingsSection.appearance => '外观',
    SettingsSection.about => '关于',
  };

  IconData get icon => switch (this) {
    SettingsSection.java => Icons.local_cafe_outlined,
    SettingsSection.game => Icons.tune,
    SettingsSection.downloads => Icons.download_outlined,
    SettingsSection.general => Icons.shield_outlined,
    SettingsSection.appearance => Icons.palette_outlined,
    SettingsSection.about => Icons.info_outline,
  };
}
