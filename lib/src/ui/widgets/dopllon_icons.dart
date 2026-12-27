// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

// Compatibility shim for the former Phosphor-backed icon API. Existing UI
// keeps importing this file; the canonical Material mapping lives in
// `material_icons.dart`.

import 'package:material_ui/material_ui.dart';

import 'material_icons.dart';

/// Legacy Dopllon icon names backed by official Material outlined icons.
///
/// Every field is a plain [IconData] constant so existing call sites keep
/// working without changes. The former regular weight maps to Material's
/// outlined family; see [DopllonMaterialIcons] for the documented mapping.
class DopllonIcons {
  DopllonIcons._();

  static const IconData appWindow = DopllonMaterialIcons.appWindow;
  static const IconData arrowClockwise = DopllonMaterialIcons.arrowClockwise;
  static const IconData arrowSquareOut = DopllonMaterialIcons.arrowSquareOut;
  static const IconData at = DopllonMaterialIcons.at;
  static const IconData caretDown = DopllonMaterialIcons.caretDown;
  static const IconData caretRight = DopllonMaterialIcons.caretRight;
  static const IconData caretUpDown = DopllonMaterialIcons.caretUpDown;
  static const IconData check = DopllonMaterialIcons.check;
  static const IconData checkCircle = DopllonMaterialIcons.checkCircle;
  static const IconData circle = DopllonMaterialIcons.circle;
  static const IconData circleHalf = DopllonMaterialIcons.circleHalf;
  static const IconData circleNotch = DopllonMaterialIcons.circleNotch;
  static const IconData clock = DopllonMaterialIcons.clock;
  static const IconData cloudArrowDown = DopllonMaterialIcons.cloudArrowDown;
  static const IconData code = DopllonMaterialIcons.code;
  static const IconData coffee = DopllonMaterialIcons.coffee;
  static const IconData copy = DopllonMaterialIcons.copy;
  static const IconData cpu = DopllonMaterialIcons.cpu;
  static const IconData cube = DopllonMaterialIcons.cube;
  static const IconData dotsThree = DopllonMaterialIcons.dotsThree;
  static const IconData downloadSimple = DopllonMaterialIcons.downloadSimple;
  static const IconData fileCode = DopllonMaterialIcons.fileCode;
  static const IconData flask = DopllonMaterialIcons.flask;
  static const IconData folderOpen = DopllonMaterialIcons.folderOpen;
  static const IconData funnel = DopllonMaterialIcons.funnel;
  static const IconData gameController = DopllonMaterialIcons.gameController;
  static const IconData gearSix = DopllonMaterialIcons.gearSix;
  static const IconData globe = DopllonMaterialIcons.globe;
  static const IconData globeHemisphereWest =
      DopllonMaterialIcons.globeHemisphereWest;
  static const IconData gridFour = DopllonMaterialIcons.gridFour;
  static const IconData hardDrives = DopllonMaterialIcons.hardDrives;
  static const IconData hourglass = DopllonMaterialIcons.hourglass;
  static const IconData house = DopllonMaterialIcons.house;
  static const IconData info = DopllonMaterialIcons.info;
  static const IconData link = DopllonMaterialIcons.link;
  static const IconData list = DopllonMaterialIcons.list;
  static const IconData lockKey = DopllonMaterialIcons.lockKey;
  static const IconData magnifyingGlass = DopllonMaterialIcons.magnifyingGlass;
  static const IconData minus = DopllonMaterialIcons.minus;
  static const IconData moon = DopllonMaterialIcons.moon;
  static const IconData package = DopllonMaterialIcons.package;
  static const IconData palette = DopllonMaterialIcons.palette;
  static const IconData pencilSimple = DopllonMaterialIcons.pencilSimple;
  static const IconData play = DopllonMaterialIcons.play;
  static const IconData plus = DopllonMaterialIcons.plus;
  static const IconData puzzlePiece = DopllonMaterialIcons.puzzlePiece;
  static const IconData question = DopllonMaterialIcons.question;
  static const IconData rocketLaunch = DopllonMaterialIcons.rocketLaunch;
  static const IconData shieldCheck = DopllonMaterialIcons.shieldCheck;
  static const IconData signOut = DopllonMaterialIcons.signOut;
  static const IconData square = DopllonMaterialIcons.square;
  static const IconData stack = DopllonMaterialIcons.stack;
  static const IconData stackSimple = DopllonMaterialIcons.stackSimple;
  static const IconData stop = DopllonMaterialIcons.stop;
  static const IconData sun = DopllonMaterialIcons.sun;
  static const IconData terminalWindow = DopllonMaterialIcons.terminalWindow;
  static const IconData trash = DopllonMaterialIcons.trash;
  static const IconData treeStructure = DopllonMaterialIcons.treeStructure;
  static const IconData user = DopllonMaterialIcons.user;
  static const IconData userCircle = DopllonMaterialIcons.userCircle;
  static const IconData userPlus = DopllonMaterialIcons.userPlus;
  static const IconData warning = DopllonMaterialIcons.warning;
  static const IconData warningCircle = DopllonMaterialIcons.warningCircle;
  static const IconData wrench = DopllonMaterialIcons.wrench;
  static const IconData x = DopllonMaterialIcons.x;
}

/// Legacy Dopllon names backed by official Material rounded/filled icons.
///
/// These values retain the previous fill-weight API for selected and primary
/// affordances while resolving to Material's rounded family.
class DopllonIconsFill {
  DopllonIconsFill._();

  static const IconData appWindow = DopllonMaterialIconsFill.appWindow;
  static const IconData arrowClockwise =
      DopllonMaterialIconsFill.arrowClockwise;
  static const IconData arrowSquareOut =
      DopllonMaterialIconsFill.arrowSquareOut;
  static const IconData at = DopllonMaterialIconsFill.at;
  static const IconData caretDown = DopllonMaterialIconsFill.caretDown;
  static const IconData caretRight = DopllonMaterialIconsFill.caretRight;
  static const IconData caretUpDown = DopllonMaterialIconsFill.caretUpDown;
  static const IconData check = DopllonMaterialIconsFill.check;
  static const IconData checkCircle = DopllonMaterialIconsFill.checkCircle;
  static const IconData circle = DopllonMaterialIconsFill.circle;
  static const IconData circleHalf = DopllonMaterialIconsFill.circleHalf;
  static const IconData circleNotch = DopllonMaterialIconsFill.circleNotch;
  static const IconData clock = DopllonMaterialIconsFill.clock;
  static const IconData cloudArrowDown =
      DopllonMaterialIconsFill.cloudArrowDown;
  static const IconData code = DopllonMaterialIconsFill.code;
  static const IconData coffee = DopllonMaterialIconsFill.coffee;
  static const IconData copy = DopllonMaterialIconsFill.copy;
  static const IconData cpu = DopllonMaterialIconsFill.cpu;
  static const IconData cube = DopllonMaterialIconsFill.cube;
  static const IconData dotsThree = DopllonMaterialIconsFill.dotsThree;
  static const IconData downloadSimple =
      DopllonMaterialIconsFill.downloadSimple;
  static const IconData fileCode = DopllonMaterialIconsFill.fileCode;
  static const IconData flask = DopllonMaterialIconsFill.flask;
  static const IconData folderOpen = DopllonMaterialIconsFill.folderOpen;
  static const IconData funnel = DopllonMaterialIconsFill.funnel;
  static const IconData gameController =
      DopllonMaterialIconsFill.gameController;
  static const IconData gearSix = DopllonMaterialIconsFill.gearSix;
  static const IconData globe = DopllonMaterialIconsFill.globe;
  static const IconData globeHemisphereWest =
      DopllonMaterialIconsFill.globeHemisphereWest;
  static const IconData gridFour = DopllonMaterialIconsFill.gridFour;
  static const IconData hardDrives = DopllonMaterialIconsFill.hardDrives;
  static const IconData hourglass = DopllonMaterialIconsFill.hourglass;
  static const IconData house = DopllonMaterialIconsFill.house;
  static const IconData info = DopllonMaterialIconsFill.info;
  static const IconData link = DopllonMaterialIconsFill.link;
  static const IconData list = DopllonMaterialIconsFill.list;
  static const IconData lockKey = DopllonMaterialIconsFill.lockKey;
  static const IconData magnifyingGlass =
      DopllonMaterialIconsFill.magnifyingGlass;
  static const IconData minus = DopllonMaterialIconsFill.minus;
  static const IconData moon = DopllonMaterialIconsFill.moon;
  static const IconData package = DopllonMaterialIconsFill.package;
  static const IconData palette = DopllonMaterialIconsFill.palette;
  static const IconData pencilSimple = DopllonMaterialIconsFill.pencilSimple;
  static const IconData play = DopllonMaterialIconsFill.play;
  static const IconData plus = DopllonMaterialIconsFill.plus;
  static const IconData puzzlePiece = DopllonMaterialIconsFill.puzzlePiece;
  static const IconData question = DopllonMaterialIconsFill.question;
  static const IconData rocketLaunch = DopllonMaterialIconsFill.rocketLaunch;
  static const IconData shieldCheck = DopllonMaterialIconsFill.shieldCheck;
  static const IconData signOut = DopllonMaterialIconsFill.signOut;
  static const IconData square = DopllonMaterialIconsFill.square;
  static const IconData stack = DopllonMaterialIconsFill.stack;
  static const IconData stackSimple = DopllonMaterialIconsFill.stackSimple;
  static const IconData stop = DopllonMaterialIconsFill.stop;
  static const IconData sun = DopllonMaterialIconsFill.sun;
  static const IconData terminalWindow =
      DopllonMaterialIconsFill.terminalWindow;
  static const IconData trash = DopllonMaterialIconsFill.trash;
  static const IconData treeStructure = DopllonMaterialIconsFill.treeStructure;
  static const IconData user = DopllonMaterialIconsFill.user;
  static const IconData userCircle = DopllonMaterialIconsFill.userCircle;
  static const IconData userPlus = DopllonMaterialIconsFill.userPlus;
  static const IconData warning = DopllonMaterialIconsFill.warning;
  static const IconData warningCircle = DopllonMaterialIconsFill.warningCircle;
  static const IconData wrench = DopllonMaterialIconsFill.wrench;
  static const IconData x = DopllonMaterialIconsFill.x;
}
