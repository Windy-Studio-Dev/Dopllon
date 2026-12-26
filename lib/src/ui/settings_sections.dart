// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

import 'widgets/dopllon_icons.dart';

enum SettingsSection { java, game, general, appearance, about }

extension SettingsSectionInfo on SettingsSection {
  String get label => switch (this) {
    SettingsSection.java => 'Java 管理',
    SettingsSection.game => '游戏设置',
    SettingsSection.general => '通用',
    SettingsSection.appearance => '外观',
    SettingsSection.about => '关于 Dopllon',
  };

  IconData get icon => switch (this) {
    SettingsSection.java => DopllonIcons.coffee,
    SettingsSection.game => DopllonIcons.cpu,
    SettingsSection.general => DopllonIcons.shieldCheck,
    SettingsSection.appearance => DopllonIcons.palette,
    SettingsSection.about => DopllonIcons.info,
  };

  String get group => switch (this) {
    SettingsSection.java || SettingsSection.game => '游戏',
    SettingsSection.general || SettingsSection.appearance => '启动器',
    SettingsSection.about => '帮助',
  };
}
