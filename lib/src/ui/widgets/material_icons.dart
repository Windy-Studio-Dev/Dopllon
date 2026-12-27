// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

/// Canonical Material icon mapping for Dopllon.
///
/// Every constant is a plain [IconData] from the official Material icon set
/// shipped by `material_ui`. Regular icons use the outlined family; selected,
/// primary and filled affordances use the rounded/filled family from
/// [DopllonMaterialIconsFill]. No custom font family or self-drawn glyph is
/// involved, so the mapping stays compatible with the final [IconData] API.
///
/// The field names intentionally mirror the former Phosphor-oriented names so
/// `DopllonIcons` and `DopllonIconsFill` in `dopllon_icons.dart` remain pure
/// compatibility aliases. New code may use [Icons] directly; this class keeps
/// the chosen mapping documented and available in one place.
class DopllonMaterialIcons {
  DopllonMaterialIcons._();

  /// App window (`web_asset_outlined`).
  static const IconData appWindow = Icons.web_asset_outlined;

  /// Refresh / retry arrow (`refresh_outlined`).
  static const IconData arrowClockwise = Icons.refresh_outlined;

  /// External link (`open_in_new_outlined`).
  static const IconData arrowSquareOut = Icons.open_in_new_outlined;

  /// At sign / player handle (`alternate_email_outlined`).
  static const IconData at = Icons.alternate_email_outlined;

  /// Dropdown caret (`arrow_drop_down_outlined`).
  static const IconData caretDown = Icons.arrow_drop_down_outlined;

  /// Right-pointing caret (`arrow_right_outlined`).
  static const IconData caretRight = Icons.arrow_right_outlined;

  /// Sort / up-down caret (`unfold_more_outlined`).
  static const IconData caretUpDown = Icons.unfold_more_outlined;

  /// Check mark (`check_outlined`).
  static const IconData check = Icons.check_outlined;

  /// Circled check mark (`check_circle_outlined`).
  static const IconData checkCircle = Icons.check_circle_outlined;

  /// Hollow circle (`circle_outlined`).
  static const IconData circle = Icons.circle_outlined;

  /// Half-filled circle / contrast (`contrast_outlined`).
  static const IconData circleHalf = Icons.contrast_outlined;

  /// Incomplete circle / loading notch (`incomplete_circle_outlined`).
  static const IconData circleNotch = Icons.incomplete_circle_outlined;

  /// Clock / recent activity (`schedule_outlined`).
  static const IconData clock = Icons.schedule_outlined;

  /// Cloud download (`cloud_download_outlined`).
  static const IconData cloudArrowDown = Icons.cloud_download_outlined;

  /// Source code brackets (`code_outlined`).
  static const IconData code = Icons.code_outlined;

  /// Coffee cup (`coffee_outlined`).
  static const IconData coffee = Icons.coffee_outlined;

  /// Copy to clipboard (`copy_outlined`).
  static const IconData copy = Icons.copy_outlined;

  /// Processor / memory (`memory_outlined`).
  static const IconData cpu = Icons.memory_outlined;

  /// 3D cube (`view_in_ar_outlined`).
  static const IconData cube = Icons.view_in_ar_outlined;

  /// Horizontal three-dot overflow (`more_horiz_outlined`).
  static const IconData dotsThree = Icons.more_horiz_outlined;

  /// Simple download (`download_outlined`).
  static const IconData downloadSimple = Icons.download_outlined;

  /// Source file (`source_outlined`).
  static const IconData fileCode = Icons.source_outlined;

  /// Lab flask / snapshot (`science_outlined`).
  static const IconData flask = Icons.science_outlined;

  /// Open folder (`folder_open_outlined`).
  static const IconData folderOpen = Icons.folder_open_outlined;

  /// Filter funnel (`filter_alt_outlined`).
  static const IconData funnel = Icons.filter_alt_outlined;

  /// Game controller (`gamepad_outlined`).
  static const IconData gameController = Icons.gamepad_outlined;

  /// Settings gear (`settings_outlined`).
  static const IconData gearSix = Icons.settings_outlined;

  /// Globe with meridians (`language_outlined`).
  static const IconData globe = Icons.language_outlined;

  /// Western-hemisphere globe (`public_outlined`).
  static const IconData globeHemisphereWest = Icons.public_outlined;

  /// Four-cell grid (`grid_view_outlined`).
  static const IconData gridFour = Icons.grid_view_outlined;

  /// Stacked drives (`storage_outlined`).
  static const IconData hardDrives = Icons.storage_outlined;

  /// Empty hourglass (`hourglass_empty_outlined`).
  static const IconData hourglass = Icons.hourglass_empty_outlined;

  /// Home (`home_outlined`).
  static const IconData house = Icons.home_outlined;

  /// Information (`info_outlined`).
  static const IconData info = Icons.info_outlined;

  /// Chain link (`link_outlined`).
  static const IconData link = Icons.link_outlined;

  /// Bulleted list (`list_outlined`).
  static const IconData list = Icons.list_outlined;

  /// Padlock / key (`lock_outlined`).
  static const IconData lockKey = Icons.lock_outlined;

  /// Search magnifier (`search_outlined`).
  static const IconData magnifyingGlass = Icons.search_outlined;

  /// Minus (`remove_outlined`).
  static const IconData minus = Icons.remove_outlined;

  /// Crescent moon (`dark_mode_outlined`).
  static const IconData moon = Icons.dark_mode_outlined;

  /// Package / box (`inventory_2_outlined`).
  static const IconData package = Icons.inventory_2_outlined;

  /// Artist palette (`palette_outlined`).
  static const IconData palette = Icons.palette_outlined;

  /// Pencil / edit (`edit_outlined`).
  static const IconData pencilSimple = Icons.edit_outlined;

  /// Play (`play_arrow_outlined`).
  static const IconData play = Icons.play_arrow_outlined;

  /// Plus (`add_outlined`).
  static const IconData plus = Icons.add_outlined;

  /// Puzzle piece / extension (`extension_outlined`).
  static const IconData puzzlePiece = Icons.extension_outlined;

  /// Question mark (`question_mark_outlined`).
  static const IconData question = Icons.question_mark_outlined;

  /// Rocket launch (`rocket_launch_outlined`).
  static const IconData rocketLaunch = Icons.rocket_launch_outlined;

  /// Verified shield (`verified_user_outlined`).
  static const IconData shieldCheck = Icons.verified_user_outlined;

  /// Sign out (`logout_outlined`).
  static const IconData signOut = Icons.logout_outlined;

  /// Square outline (`square_outlined`).
  static const IconData square = Icons.square_outlined;

  /// Stacked layers (`layers_outlined`).
  static const IconData stack = Icons.layers_outlined;

  /// Simple stack of layers (`layers_outlined`).
  static const IconData stackSimple = Icons.layers_outlined;

  /// Stop (`stop_outlined`).
  static const IconData stop = Icons.stop_outlined;

  /// Sun / light mode (`light_mode_outlined`).
  static const IconData sun = Icons.light_mode_outlined;

  /// Terminal window (`terminal_outlined`).
  static const IconData terminalWindow = Icons.terminal_outlined;

  /// Trash can (`delete_outlined`).
  static const IconData trash = Icons.delete_outlined;

  /// Tree structure / hierarchy (`account_tree_outlined`).
  static const IconData treeStructure = Icons.account_tree_outlined;

  /// Person (`person_outlined`).
  static const IconData user = Icons.person_outlined;

  /// Person in a circle (`account_circle_outlined`).
  static const IconData userCircle = Icons.account_circle_outlined;

  /// Add person (`person_add_outlined`).
  static const IconData userPlus = Icons.person_add_outlined;

  /// Warning triangle (`warning_amber_outlined`).
  static const IconData warning = Icons.warning_amber_outlined;

  /// Circled warning / error (`error_outlined`).
  static const IconData warningCircle = Icons.error_outlined;

  /// Wrench / tools (`build_outlined`).
  static const IconData wrench = Icons.build_outlined;

  /// Close (`close_outlined`).
  static const IconData x = Icons.close_outlined;
}

/// Filled / rounded counterparts of [DopllonMaterialIcons].
///
/// These Material rounded-family icons are used for selected, primary and
/// filled affordances. Field names match [DopllonMaterialIcons] one-for-one.
class DopllonMaterialIconsFill {
  DopllonMaterialIconsFill._();

  static const IconData appWindow = Icons.web_asset_rounded;
  static const IconData arrowClockwise = Icons.refresh_rounded;
  static const IconData arrowSquareOut = Icons.open_in_new_rounded;
  static const IconData at = Icons.alternate_email_rounded;
  static const IconData caretDown = Icons.arrow_drop_down_rounded;
  static const IconData caretRight = Icons.arrow_right_rounded;
  static const IconData caretUpDown = Icons.unfold_more_rounded;
  static const IconData check = Icons.check_rounded;
  static const IconData checkCircle = Icons.check_circle_rounded;
  static const IconData circle = Icons.circle_rounded;
  static const IconData circleHalf = Icons.contrast_rounded;
  static const IconData circleNotch = Icons.incomplete_circle_rounded;
  static const IconData clock = Icons.schedule_rounded;
  static const IconData cloudArrowDown = Icons.cloud_download_rounded;
  static const IconData code = Icons.code_rounded;
  static const IconData coffee = Icons.coffee_rounded;
  static const IconData copy = Icons.copy_rounded;
  static const IconData cpu = Icons.memory_rounded;
  static const IconData cube = Icons.view_in_ar_rounded;
  static const IconData dotsThree = Icons.more_horiz_rounded;
  static const IconData downloadSimple = Icons.download_rounded;
  static const IconData fileCode = Icons.source_rounded;
  static const IconData flask = Icons.science_rounded;
  static const IconData folderOpen = Icons.folder_open_rounded;
  static const IconData funnel = Icons.filter_alt_rounded;
  static const IconData gameController = Icons.gamepad_rounded;
  static const IconData gearSix = Icons.settings_rounded;
  static const IconData globe = Icons.language_rounded;
  static const IconData globeHemisphereWest = Icons.public_rounded;
  static const IconData gridFour = Icons.grid_view_rounded;
  static const IconData hardDrives = Icons.storage_rounded;
  static const IconData hourglass = Icons.hourglass_full_rounded;
  static const IconData house = Icons.home_rounded;
  static const IconData info = Icons.info_rounded;
  static const IconData link = Icons.link_rounded;
  static const IconData list = Icons.list_rounded;
  static const IconData lockKey = Icons.lock_rounded;
  static const IconData magnifyingGlass = Icons.search_rounded;
  static const IconData minus = Icons.remove_rounded;
  static const IconData moon = Icons.dark_mode_rounded;
  static const IconData package = Icons.inventory_2_rounded;
  static const IconData palette = Icons.palette_rounded;
  static const IconData pencilSimple = Icons.edit_rounded;
  static const IconData play = Icons.play_arrow_rounded;
  static const IconData plus = Icons.add_rounded;
  static const IconData puzzlePiece = Icons.extension_rounded;
  static const IconData question = Icons.question_mark_rounded;
  static const IconData rocketLaunch = Icons.rocket_launch_rounded;
  static const IconData shieldCheck = Icons.verified_user_rounded;
  static const IconData signOut = Icons.logout_rounded;
  static const IconData square = Icons.square_rounded;
  static const IconData stack = Icons.layers_rounded;
  static const IconData stackSimple = Icons.layers_rounded;
  static const IconData stop = Icons.stop_rounded;
  static const IconData sun = Icons.light_mode_rounded;
  static const IconData terminalWindow = Icons.terminal_rounded;
  static const IconData trash = Icons.delete_rounded;
  static const IconData treeStructure = Icons.account_tree_rounded;
  static const IconData user = Icons.person_rounded;
  static const IconData userCircle = Icons.account_circle_rounded;
  static const IconData userPlus = Icons.person_add_rounded;
  static const IconData warning = Icons.warning_rounded;
  static const IconData warningCircle = Icons.error_rounded;
  static const IconData wrench = Icons.build_rounded;
  static const IconData x = Icons.close_rounded;
}
