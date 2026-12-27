// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:io';
import 'dart:ui' as ui;

import 'package:dopllon/app.dart';
import 'package:dopllon/main.dart' as app;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// Drives the real Windows app with Flutter's own widget tester. It needs a
/// data directory seeded by `tool/smoke_minecraft.dart --install-only` and a
/// suitable JAVA_HOME (or system Java). It never uses OS-level input.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final screenshotDir = Directory(
    Platform.environment['DOPLLON_SCREENSHOT_DIR'] ?? 'docs/screenshots',
  );
  final seedVersion = Platform.environment['DOPLLON_SMOKE_VERSION'] ?? '26.4.1';

  Future<void> pumpUntil(
    WidgetTester tester,
    bool Function() condition, {
    Duration timeout = const Duration(seconds: 40),
    required String description,
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 200));
      if (condition()) {
        return;
      }
    }
    fail('Timed out waiting for: $description');
  }

  Future<void> capture(WidgetTester tester, String name) async {
    await screenshotDir.create(recursive: true);
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(DopllonApp.rootBoundaryKey),
    );
    final image = await boundary.toImage(pixelRatio: 1.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) {
      fail('Could not encode screenshot $name');
    }
    final file = File(p.join(screenshotDir.path, name));
    await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
    image.dispose();
    // ignore: avoid_print
    print('SCREENSHOT $name -> ${file.path}');
  }

  Finder key(String value) => find.byKey(ValueKey(value));

  testWidgets('home, accounts, library, mods, settings and launch flow', (
    tester,
  ) async {
    await app.main();
    await tester.pump();
    await pumpUntil(
      tester,
      () =>
          key('home-launch-button').evaluate().isNotEmpty &&
          find.text('启动游戏').evaluate().isNotEmpty,
      timeout: const Duration(seconds: 60),
      description: 'seeded installed Minecraft target and launch button',
    );
    expect(tester.takeException(), isNull);

    // ---- Accounts: add an offline account through the real dialog.
    await tester.tap(key('nav-accounts'));
    await tester.pump(const Duration(milliseconds: 350));
    await pumpUntil(
      tester,
      () => find.textContaining('管理你的游戏身份').evaluate().isNotEmpty,
      description: 'accounts page',
    );
    if (find.text('当前账户').evaluate().isEmpty) {
      await tester.tap(find.text('添加离线账户').first);
      await tester.pump(const Duration(milliseconds: 300));
      await pumpUntil(
        tester,
        () => find.text('添加并设为当前').evaluate().isNotEmpty,
        description: 'offline account dialog',
      );
      await tester.enterText(find.byType(TextField).last, 'DopllonSmoke');
      await tester.pump();
      await tester.tap(find.text('添加并设为当前'));
      await pumpUntil(
        tester,
        () =>
            find.byType(AlertDialog).evaluate().isEmpty &&
            find.text('当前账户').evaluate().isNotEmpty,
        description: 'offline account dialog to close and become active',
      );
    }
    await capture(tester, 'accounts.png');
    expect(tester.takeException(), isNull);

    // ---- Home: back via the in-app title bar.
    await tester.tap(key('nav-home'));
    await tester.pump(const Duration(milliseconds: 350));
    await pumpUntil(
      tester,
      () =>
          key('home-launch-button').evaluate().isNotEmpty &&
          find.text('启动游戏').evaluate().isNotEmpty,
      description: 'home page with installed target',
    );
    await pumpUntil(
      tester,
      () =>
          find.text('Java 25').evaluate().isNotEmpty &&
          find.textContaining('JAVA_HOME').evaluate().isNotEmpty,
      description: 'Java 25 runtime detected from JAVA_HOME',
    );
    await capture(tester, 'home_installed.png');
    expect(tester.takeException(), isNull);

    // ---- Library.
    await tester.tap(key('nav-library'));
    await tester.pump(const Duration(milliseconds: 350));
    await pumpUntil(
      tester,
      () => find.text('Minecraft $seedVersion').evaluate().isNotEmpty,
      description: 'installed instance card',
    );
    await capture(tester, 'library.png');
    expect(tester.takeException(), isNull);

    // ---- Mods roadmap.
    await tester.tap(key('nav-mods'));
    await tester.pump(const Duration(milliseconds: 350));
    await pumpUntil(
      tester,
      () => find.text('首个 Mod 里程碑').evaluate().isNotEmpty,
      description: 'mods roadmap page',
    );
    await capture(tester, 'mods.png');
    expect(tester.takeException(), isNull);

    // ---- Settings: Java, downloads and general sections.
    await tester.tap(key('nav-settings'));
    await tester.pump(const Duration(milliseconds: 350));
    await pumpUntil(
      tester,
      () => find.text('Java 环境').evaluate().isNotEmpty,
      description: 'Java settings section',
    );
    await capture(tester, 'settings.png');
    expect(tester.takeException(), isNull);
    await tester.tap(key('settings-tab-downloads'));
    await tester.pump(const Duration(milliseconds: 350));
    await pumpUntil(
      tester,
      () =>
          find.text('下载源').evaluate().isNotEmpty &&
          find.text('版本隔离（新安装）').evaluate().isNotEmpty,
      description: 'download settings section',
    );
    await capture(tester, 'settings_downloads.png');
    expect(tester.takeException(), isNull);
    await tester.tap(key('settings-tab-general'));
    await tester.pump(const Duration(milliseconds: 350));
    await pumpUntil(
      tester,
      () => find.text('数据位置').evaluate().isNotEmpty,
      description: 'general settings section',
    );
    expect(tester.takeException(), isNull);

    // ---- Launch from the home launch button via the app's own UI.
    await tester.tap(key('nav-home'));
    await tester.pump(const Duration(milliseconds: 350));
    await pumpUntil(
      tester,
      () => key('home-launch-button').evaluate().isNotEmpty,
      description: 'home launch button',
    );
    await tester.tap(key('home-launch-button'));
    await tester.pump(const Duration(milliseconds: 250));

    final launchDeadline = DateTime.now().add(const Duration(seconds: 35));
    var launched = false;
    String? launchError;
    while (DateTime.now().isBefore(launchDeadline)) {
      await tester.pump(const Duration(milliseconds: 250));
      if (find.text('游戏运行中').evaluate().isNotEmpty &&
          key('home-refresh-running').evaluate().isNotEmpty) {
        launched = true;
        break;
      }
      final snackBars = find.byType(SnackBar);
      if (snackBars.evaluate().isNotEmpty) {
        final messages = tester
            .widgetList<Text>(
              find.descendant(of: snackBars, matching: find.byType(Text)),
            )
            .map((text) => text.data ?? '')
            .where((text) => text.isNotEmpty)
            .join(' ');
        if (messages.contains('无法') ||
            messages.contains('失败') ||
            messages.contains('没有') ||
            messages.contains('未检测到') ||
            messages.contains('停止') ||
            messages.contains('没有可用')) {
          launchError = messages;
          break;
        }
      }
    }
    expect(launchError, isNull, reason: 'Launch failed with UI message');
    expect(launched, isTrue, reason: 'Game did not enter the running state');
    await capture(tester, 'home_running.png');
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(minutes: 8)));
}
