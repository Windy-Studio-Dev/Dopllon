// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:dopllon/src/data/app_paths.dart';
import 'package:dopllon/src/l10n/app_strings.dart';
import 'package:dopllon/src/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('language & localization', () {
    test('language preference parsing falls back to system', () {
      expect(AppLanguage.fromName('en'), AppLanguage.en);
      expect(AppLanguage.fromName('zh'), AppLanguage.zh);
      expect(AppLanguage.fromName('fr'), AppLanguage.system);
      expect(AppLanguage.fromName(null), AppLanguage.system);
    });

    test('AppStrings resolves system language from platform locale', () {
      expect(AppStrings.resolve(AppLanguage.en).language, 'en');
      expect(AppStrings.resolve(AppLanguage.zh).language, 'zh');
      expect(
        AppStrings.resolve(AppLanguage.system).isZh,
        AppStrings.resolve(AppLanguage.system).language == 'zh',
      );
      // Explicit languages are independent of the current platform locale.
      expect(AppStrings.resolve(AppLanguage.en).playGame, 'Play');
      expect(AppStrings.resolve(AppLanguage.zh).playGame, '启动游戏');
      expect(AppStrings.resolve(AppLanguage.en).settingsTitle, 'Settings');
      expect(AppStrings.resolve(AppLanguage.zh).settingsTitle, '设置');
    });

    test('English is the default for non-Chinese environments', () {
      expect(
        AppStrings.forPreference(
          AppLanguage.system,
          platformLanguage: 'en-US',
        ).language,
        'en',
      );
      expect(
        AppStrings.forPreference(
          AppLanguage.system,
          platformLanguage: 'de',
        ).language,
        'en',
      );
      expect(
        AppStrings.forPreference(
          AppLanguage.system,
          platformLocale: 'zh-CN',
        ).language,
        'zh',
      );
    });

    test('strings contain interpolated values', () {
      final en = AppStrings.resolve(AppLanguage.en);
      final zh = AppStrings.resolve(AppLanguage.zh);
      expect(en.installingMinecraft('26.4.1'), contains('26.4.1'));
      expect(en.greetingReady('Alex', '26.4.1'), contains('Alex'));
      expect(en.runningProcess(123), contains('123'));
      expect(zh.greetingReady('Alex', '26.4.1'), contains('26.4.1'));
    });
  });

  group('performance settings', () {
    test('settings round-trip all new performance fields', () {
      const settings = AppSettings(
        memoryMb: 6144,
        maxDownloadConcurrency: 8,
        downloadRetries: 2,
        jvmGc: GcProfile.zgc,
        jvmHugePages: true,
        maxGameWidth: 1920,
        maxGameHeight: 1080,
        fullscreen: true,
        glClearLauncher: 'std140',
        loginMode: LoginMode.deviceCode,
        notifyOnGameExit: false,
        confirmBeforeLaunch: true,
        showDateTimeInLogList: true,
        language: AppLanguage.en,
      );
      final restored = AppSettings.fromJson(settings.toJson());
      expect(restored.memoryMb, 6144);
      expect(restored.maxDownloadConcurrency, 8);
      expect(restored.downloadRetries, 2);
      expect(restored.jvmGc, GcProfile.zgc);
      expect(restored.jvmHugePages, isTrue);
      expect(restored.maxGameWidth, 1920);
      expect(restored.maxGameHeight, 1080);
      expect(restored.fullscreen, isTrue);
      expect(restored.glClearLauncher, 'std140');
      expect(restored.loginMode, LoginMode.deviceCode);
      expect(restored.notifyOnGameExit, isFalse);
      expect(restored.confirmBeforeLaunch, isTrue);
      expect(restored.showDateTimeInLogList, isTrue);
      expect(restored.language, AppLanguage.en);
    });

    test('untrusted performance values are clamped and unknown fallback', () {
      final parsed = AppSettings.fromJson({
        'memoryMb': 999999,
        'maxDownloadConcurrency': 999,
        'downloadRetries': 99,
        'jvmGc': 'parallel',
        'maxGameWidth': 999999,
        'loginMode': 'magic',
        'language': 'pig-latin',
      });
      expect(parsed.memoryMb, 65536);
      expect(parsed.maxDownloadConcurrency, 32);
      expect(parsed.downloadRetries, 8);
      expect(parsed.jvmGc, GcProfile.g1);
      expect(parsed.maxGameWidth, 16384);
      expect(parsed.maxGameHeight, isNull);
      expect(parsed.loginMode, LoginMode.browser);
      expect(parsed.language, AppLanguage.system);
      final defaultSettings = AppSettings.fromJson({'memoryMb': -50});
      expect(defaultSettings.memoryMb, 512);
      expect(defaultSettings.maxDownloadConcurrency, 12);
      expect(defaultSettings.loginMode, LoginMode.browser);
    });

    test('copyWith can clear nullable window size and OpenGL launcher', () {
      const settings = AppSettings(
        maxGameWidth: 1280,
        maxGameHeight: 720,
        glClearLauncher: 'legacy',
        memoryMb: 3072,
      );
      final cleared = settings.copyWith(
        maxGameWidth: null,
        maxGameHeight: null,
        glClearLauncher: null,
      );
      expect(cleared.maxGameWidth, isNull);
      expect(cleared.maxGameHeight, isNull);
      expect(cleared.glClearLauncher, isNull);
      expect(cleared.memoryMb, 3072);
      expect(cleared.copyWith(jvmGc: GcProfile.serial).jvmGc, GcProfile.serial);
      expect(GcProfile.g1.flag, '-XX:+UseG1GC');
      expect(GcProfile.zgc.flag, '-XX:+UseZGC');
      expect(GcProfile.serial.flag, '-XX:+UseSerialGC');
    });

    test('built-in Microsoft public client id is non-empty', () {
      expect(kBuiltinMinecraftClientId, isNotEmpty);
      expect(kBuiltinMinecraftClientId.length, greaterThan(20));
    });
  });

  group('per-instance launch options', () {
    test('round-trip overrides through the installed-instance JSON', () {
      final instance = InstalledInstance(
        versionId: '26.4.1',
        type: 'release',
        javaMajor: 25,
        installedAt: DateTime.utc(2026),
        gameRoot: r'E:\Games',
        gameDir: r'E:\Games\versions\26.4.1\.minecraft',
        isolated: true,
        launchOptions: const InstanceLaunchOptions(
          memoryMb: 4096,
          javaPath: r'C:\Java\bin\java.exe',
          gameDirectory: r'D:\Saves\26.4.1',
        ),
      );
      final restored = InstalledInstance.fromJson(instance.toJson());
      expect(restored.launchOptions.memoryMb, 4096);
      expect(restored.launchOptions.javaPath, r'C:\Java\bin\java.exe');
      expect(restored.launchOptions.gameDirectory, r'D:\Saves\26.4.1');
      expect(restored.launchOptions.hasOverrides, isTrue);
    });

    test('default overrides are omitted and null when absent', () {
      final plain = InstalledInstance(
        versionId: '1.20.1',
        type: 'release',
        javaMajor: 17,
        installedAt: DateTime.utc(2026),
      );
      final json = plain.toJson();
      expect(json.containsKey('launchOptions'), isFalse);
      final restored = InstalledInstance.fromJson(json);
      expect(restored.launchOptions.hasOverrides, isFalse);
      final fromWeird = InstanceLaunchOptions.fromJson({'memoryMb': 999999});
      expect(fromWeird.memoryMb, 65536);
    });

    test('new isolated installs use versions/<id>/.minecraft layout', () {
      final layout = GamePaths(gameRoot: r'E:\Minecraft', isolated: true);
      expect(
        layout.gameDirFor('26.4.1'),
        r'E:\Minecraft\versions\26.4.1\.minecraft',
      );
      final shared = GamePaths(gameRoot: r'E:\Minecraft', isolated: false);
      expect(shared.gameDirFor('26.4.1'), r'E:\Minecraft');
      // v0.1 and early M1 `instances/<id>` records keep their stored gameDir.
      final stored = GamePaths.resolveInstance(
        r'E:\Minecraft',
        r'E:\Minecraft\instances\26.4.1',
        true,
        r'E:\fallback',
      );
      expect(stored.gameDir, r'E:\Minecraft\instances\26.4.1');
      expect(stored.isolated, isTrue);
    });
  });
}
