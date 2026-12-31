// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

enum SettingsSection {
  java,
  game,
  downloads,
  performance,
  general,
  appearance,
  about,
}

extension SettingsSectionInfo on SettingsSection {
  String get label => switch (this) {
    SettingsSection.java => 'Java',
    SettingsSection.game => 'Game',
    SettingsSection.downloads => 'Downloads',
    SettingsSection.performance => 'Performance',
    SettingsSection.general => 'General',
    SettingsSection.appearance => 'Appearance',
    SettingsSection.about => 'About',
  };

  IconData get icon => switch (this) {
    SettingsSection.java => Icons.local_cafe_outlined,
    SettingsSection.game => Icons.videogame_asset_outlined,
    SettingsSection.downloads => Icons.download_outlined,
    SettingsSection.performance => Icons.memory,
    SettingsSection.general => Icons.shield_outlined,
    SettingsSection.appearance => Icons.palette_outlined,
    SettingsSection.about => Icons.info_outline,
  };
}
