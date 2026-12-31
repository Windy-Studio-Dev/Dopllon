// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:io';

import 'package:dopllon/src/data/app_paths.dart';
import 'package:dopllon/src/models/models.dart';
import 'package:dopllon/src/services/download_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  group('download & layout settings', () {
    test('new settings round-trip without losing defaults', () {
      final settings = AppSettings.fromJson({
        'memoryMb': 4096,
        'theme': 'light',
        'downloadSource': 'bmclapi',
        'gameDirectory': r'D:\Games\Dopllon',
        'isolateVersions': false,
        'microsoftClientId': '00000000-0000-0000-0000-000000000000',
      });
      expect(settings.downloadSource, DownloadSource.bmclapi);
      expect(settings.gameDirectory, r'D:\Games\Dopllon');
      expect(settings.isolateVersions, isFalse);
      expect(settings.microsoftClientId, isNotNull);

      final restored = AppSettings.fromJson(settings.toJson());
      expect(restored.downloadSource, DownloadSource.bmclapi);
      expect(restored.gameDirectory, r'D:\Games\Dopllon');
      expect(restored.isolateVersions, isFalse);
      expect(restored.microsoftClientId, settings.microsoftClientId);

      final cleared = settings.copyWith(
        gameDirectory: null,
        microsoftClientId: null,
      );
      expect(cleared.gameDirectory, isNull);
      expect(cleared.microsoftClientId, isNull);
    });

    test(
      'unknown source falls back to official and theme defaults to system',
      () {
        final settings = AppSettings.fromJson({
          'downloadSource': 'unknown',
          'theme': 'neon',
        });
        expect(settings.downloadSource, DownloadSource.official);
        expect(settings.theme, AppThemePreference.system);
        expect(settings.isolateVersions, isTrue);
      },
    );

    test('mirror keeps the log4j config on Mojang official host', () {
      const logConfig =
          'https://piston-data.mojang.com/v1/objects/39384bd14c0606d812afec88d8aff595b2587dd9/client-1.21.2.xml';
      // The generic BMCLAPI rewrite turns this into a missing /v1/objects URL
      // (HTTP 404); loggingConfig must stay on the official HTTPS host.
      expect(
        DownloadSource.bmclapi.rewriteFor(logConfig, kind: 'loggingConfig'),
        logConfig,
      );
      expect(
        DownloadSource.bmclapi.rewriteFor(logConfig, kind: 'client'),
        startsWith('https://bmclapi2.bangbang93.com/v1/objects/'),
      );
      expect(
        DownloadSource.official.rewriteFor(logConfig, kind: 'loggingConfig'),
        logConfig,
      );
    });

    test('source URL routing rewrites only known official hosts', () {
      expect(
        DownloadSource.official.rewrite(
          'https://piston-data.mojang.com/v1/objects/a/client.jar',
        ),
        'https://piston-data.mojang.com/v1/objects/a/client.jar',
      );
      expect(
        DownloadSource.bmclapi.manifestUrl,
        'https://bmclapi2.bangbang93.com/mc/game/version_manifest_v2.json',
      );
      expect(
        DownloadSource.bmclapi.rewrite(
          'https://libraries.minecraft.net/com/example/lib.jar',
        ),
        'https://bmclapi2.bangbang93.com/maven/com/example/lib.jar',
      );
      expect(
        DownloadSource.bmclapi.rewrite(
          'https://resources.download.minecraft.net/ab/abcdef',
        ),
        'https://bmclapi2.bangbang93.com/assets/ab/abcdef',
      );
      expect(
        DownloadSource.bmclapi.rewrite(
          'https://piston-data.mojang.com/v1/objects/a/client.jar',
        ),
        'https://bmclapi2.bangbang93.com/v1/objects/a/client.jar',
      );
      expect(
        DownloadSource.bmclapi.rewrite('https://example.invalid/keep.jar'),
        'https://example.invalid/keep.jar',
      );
      expect(
        DownloadSource.bmclapi.rewrite('http://libraries.minecraft.net/a.jar'),
        'http://libraries.minecraft.net/a.jar',
      );
    });

    test('legacy instances resolve to the old shared layout', () {
      final legacy = p.join(Directory.systemTemp.path, 'dopllon_legacy_mc');
      final resolved = GamePaths.resolveInstance('', '', false, legacy);
      final normalizedLegacy = p.normalize(p.absolute(legacy));
      expect(resolved.gameRoot, normalizedLegacy);
      expect(resolved.gameDir, normalizedLegacy);
      expect(resolved.isolated, isFalse);

      final root = p.join(Directory.systemTemp.path, 'dopllon_games');
      final gameDir = p.join(root, 'instances', '26.4.1');
      final newInstall = InstalledInstance(
        versionId: '26.4.1',
        type: 'release',
        javaMajor: 25,
        installedAt: DateTime.utc(2026),
        gameRoot: root,
        gameDir: gameDir,
        isolated: true,
      );
      final restored = InstalledInstance.fromJson(newInstall.toJson());
      expect(restored.gameRoot, root);
      expect(restored.gameDir, gameDir);
      expect(restored.isolated, isTrue);
      // The HMCL/PCL style layout for new isolated installs.
      final layout = GamePaths(gameRoot: restored.gameRoot, isolated: true);
      expect(
        layout.gameDirFor(restored.versionId),
        p.join(root, 'versions', '26.4.1', '.minecraft'),
      );
      // Existing Dopllon `instances/<id>` installs keep their recorded path.
      final legacyIsolated = GamePaths(
        gameRoot: root,
        isolated: true,
        isolatedBase: p.join(root, 'instances'),
      );
      expect(
        legacyIsolated.gameDirFor(restored.versionId),
        p.join(root, 'instances', '26.4.1'),
      );
    });
  });
}
