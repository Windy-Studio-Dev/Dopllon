// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:dopllon/src/models/models.dart';
import 'package:dopllon/src/services/java_detector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('version metadata models', () {
    final manifestJson = {
      'latest': {'release': '26.4.1', 'snapshot': '26.4.1-rc-1'},
      'versions': [
        {
          'id': '26.4.1',
          'type': 'release',
          'url': 'https://example.invalid/26.4.1.json',
          'releaseTime': '2026-12-18T12:00:00+00:00',
        },
        {
          'id': '26.4.1-rc-1',
          'type': 'snapshot',
          'url': 'https://example.invalid/26.4.1-rc-1.json',
        },
      ],
    };

    test('parses latest ids, versions, and finds by id', () {
      final manifest = VersionManifest.fromJson(manifestJson);
      expect(manifest.latestRelease, '26.4.1');
      expect(manifest.latestSnapshot, '26.4.1-rc-1');
      expect(manifest.versions, hasLength(2));
      expect(manifest.latestReleaseVersion.id, '26.4.1');
      expect(manifest.findById('26.4.1')?.isRelease, isTrue);
      expect(manifest.findById('26.4.1-rc-1')?.isRelease, isFalse);
      expect(manifest.findById('missing'), isNull);
    });

    test('manifest cache round-trips through JSON', () {
      final manifest = VersionManifest.fromJson(manifestJson);
      final roundTripped = VersionManifest.fromJson(manifest.toJson());
      expect(roundTripped.latestRelease, manifest.latestRelease);
      expect(
        roundTripped.versions.map((v) => v.id),
        manifest.versions.map((v) => v.id),
      );
      expect(
        roundTripped.findById('26.4.1')?.releaseTime,
        manifest.findById('26.4.1')?.releaseTime,
      );
    });

    test('rejects a manifest without versions', () {
      expect(
        () => VersionManifest.fromJson({
          'latest': {'release': 'x'},
          'versions': const [],
        }),
        throwsFormatException,
      );
    });
  });

  group('settings and accounts', () {
    test('memory is clamped while loading untrusted settings', () {
      expect(AppSettings.fromJson({'memoryMb': 1}).memoryMb, 512);
      expect(AppSettings.fromJson({'memoryMb': 99999}).memoryMb, 65536);
      expect(AppSettings.fromJson({'memoryMb': 3072}).memoryMb, 3072);
      expect(
        AppSettings.fromJson({'theme': 'neon'}).theme,
        AppThemePreference.system,
      );
    });

    test('copyWith can clear nullable settings explicitly', () {
      const settings = AppSettings(
        javaPath: r'C:\Java\bin\java.exe',
        targetVersionId: '26.4.1',
      );
      final unchanged = settings.copyWith(memoryMb: 4096);
      expect(unchanged.javaPath, r'C:\Java\bin\java.exe');
      final cleared = settings.copyWith(javaPath: null, targetVersionId: null);
      expect(cleared.javaPath, isNull);
      expect(cleared.targetVersionId, isNull);
      expect(cleared.memoryMb, settings.memoryMb);
    });

    test('offline account round-trips with active selection', () {
      const identity = OfflineIdentity(
        name: 'Steve',
        uuid: '5627dd98-e6be-3c21-b8a8-e92344183641',
        compactUuid: '5627dd98e6be3c21b8a8e92344183641',
      );
      final account = AccountRecord.offline(identity);
      final restored = AccountRecord.fromJson(account.toJson());
      expect(restored.id, 'offline:5627dd98e6be3c21b8a8e92344183641');
      expect(restored.name, 'Steve');
      expect(restored.kind, AccountKind.offline);

      final state = AccountState(
        accounts: [restored],
        activeAccountId: restored.id,
      );
      expect(state.activeAccount?.name, 'Steve');
      final cleared = state.copyWith(activeAccountId: null);
      expect(cleared.activeAccount, isNull);
      expect(cleared.activeAccountId, isNull);
    });
  });

  group('install plan and launch models', () {
    test('parses a native install plan', () {
      final plan = MinecraftInstallPlan.fromJson({
        'id': '26.4.1',
        'type': 'release',
        'mainClass': 'net.minecraft.client.main.Main',
        'javaMajor': 25,
        'artifacts': [
          {'kind': 'versionJson', 'path': 'versions/26.4.1/26.4.1.json'},
          {
            'kind': 'version',
            'path': 'versions/26.4.1/26.4.1.jar',
            'url': 'https://example.invalid/client.jar',
            'sha1': 'a' * 40,
            'size': 42629497,
          },
        ],
        'natives': [
          {
            'jar': 'libraries/legacy.jar',
            'excludes': ['META-INF/', 'example/'],
          },
        ],
        'assetIndex': {'id': '36', 'path': 'assets/indexes/36.json'},
        'resourcesBaseUrl': 'https://resources.download.minecraft.net',
        'loggingArgument': r'-Dlog4j.configurationFile=${path}',
      });
      expect(plan.javaMajor, 25);
      expect(plan.artifacts, hasLength(2));
      expect(plan.artifacts[1].size, 42629497);
      expect(plan.natives.single.excludes, contains('example/'));
      expect(plan.assetIndexId, '36');
    });

    test('parses launch arguments', () {
      final args = LaunchArguments.fromJson({
        'javaMajor': 25,
        'classpath': ['a.jar', 'b.jar'],
        'jvmArgs': ['-Xmx4096M'],
        'mainClass': 'net.minecraft.client.main.Main',
        'gameArgs': ['--username', 'Steve'],
        'arguments': [
          '-Xmx4096M',
          'net.minecraft.client.main.Main',
          '--username',
          'Steve',
        ],
      });
      expect(args.javaMajor, 25);
      expect(args.mainClass, 'net.minecraft.client.main.Main');
      expect(args.arguments, contains('--username'));
      expect(args.classpath.last, 'b.jar');
    });
  });

  group('Java version parsing', () {
    test('handles legacy, modern, and early-access version strings', () {
      expect(JavaDetector.majorFromVersion('1.8.0_451'), 8);
      expect(JavaDetector.majorFromVersion('1.8.0'), 8);
      expect(JavaDetector.majorFromVersion('17.0.12'), 17);
      expect(JavaDetector.majorFromVersion('21-ea'), 21);
      expect(JavaDetector.majorFromVersion('25.0.5.1'), 25);
      expect(JavaDetector.majorFromVersion(''), 0);
      expect(JavaDetector.majorFromVersion('unknown'), 0);
    });
  });
}
