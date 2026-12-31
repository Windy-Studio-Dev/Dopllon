// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dopllon/src/core/dopllon_core.dart';
import 'package:dopllon/src/data/app_paths.dart';
import 'package:dopllon/src/models/models.dart';
import 'package:dopllon/src/services/download_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

/// These tests exercise the real publish-without-replace path through the
/// native core. They are skipped in environments where the DLL was not built.
void main() {
  final corePath = Platform.environment['DOPLLON_CORE_LIBRARY'];
  final skipReason = corePath == null || corePath.isEmpty
      ? 'DOPLLON_CORE_LIBRARY is not set to a built dopllon_core library'
      : null;

  group('DownloadManager (native core integration)', () {
    late Directory tempDir;
    late AppPaths paths;
    late DopllonCore core;
    late http.Client client;
    late HttpServer server;
    final goodBytes = utf8.encode('dopllon-download-manager-test-payload');
    final badBytes = utf8.encode('this does not match the expected digest');
    late String goodSha1;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('dopllon_dm_test_');
      paths = AppPaths.at(tempDir);
      core = DopllonCore.open();
      client = http.Client();
      goodSha1 = sha1.convert(goodBytes).toString();
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) {
        if (request.uri.path == '/good.bin') {
          request.response
            ..statusCode = HttpStatus.ok
            ..add(goodBytes)
            ..close();
        } else if (request.uri.path == '/bad.bin') {
          request.response
            ..statusCode = HttpStatus.ok
            ..add(badBytes)
            ..close();
        } else {
          request.response
            ..statusCode = HttpStatus.notFound
            ..close();
        }
      });
    });

    tearDown(() async {
      await server.close(force: true);
      client.close();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    DownloadTask goodTask(String relativePath) => DownloadTask(
      relativePath: relativePath,
      url: 'http://127.0.0.1:${server.port}/good.bin',
      sha1: goodSha1,
      size: goodBytes.length,
      kind: 'test',
    );

    DownloadManager manager() => DownloadManager(
      paths: paths,
      core: core,
      client: client,
      maxConcurrency: 4,
    );

    test(
      'downloads, verifies, publishes and then skips identical files',
      () async {
        final destinationRoot = p.join(tempDir.path, 'game');
        final progress = <DownloadProgress>[];
        final first = await manager().installFiles(
          destinationRoot: destinationRoot,
          tasks: [goodTask('libraries/test/artifact.jar')],
          onProgress: progress.add,
        );
        final installed = File(
          p.join(destinationRoot, 'libraries', 'test', 'artifact.jar'),
        );
        expect(first.downloadedFiles, 1);
        expect(first.skippedFiles, 0);
        expect(await installed.readAsBytes(), goodBytes);
        expect(progress.last.completedFiles, 1);
        expect(progress.last.fraction, 1);

        // Re-running must verify the existing file and skip it, not redownload.
        final second = await manager().installFiles(
          destinationRoot: destinationRoot,
          tasks: [goodTask('libraries/test/artifact.jar')],
          onProgress: (_) {},
        );
        expect(second.downloadedFiles, 0);
        expect(second.skippedFiles, 1);
      },
      skip: skipReason,
    );

    test('refuses to overwrite an existing, different file', () async {
      final destinationRoot = p.join(tempDir.path, 'game');
      final destination = File(
        p.join(destinationRoot, 'libraries', 'test', 'artifact.jar'),
      );
      await destination.parent.create(recursive: true);
      await destination.writeAsString('user-owned-content');

      await expectLater(
        manager().installFiles(
          destinationRoot: destinationRoot,
          tasks: [goodTask('libraries/test/artifact.jar')],
          onProgress: (_) {},
        ),
        throwsA(isA<DownloadConflictException>()),
      );
      expect(await destination.readAsString(), 'user-owned-content');
    }, skip: skipReason);

    test('a bad checksum never reaches the destination', () async {
      final destinationRoot = p.join(tempDir.path, 'game');
      final badTask = DownloadTask(
        relativePath: 'libraries/test/bad.jar',
        url: 'http://127.0.0.1:${server.port}/bad.bin',
        sha1: goodSha1,
        size: badBytes.length,
        kind: 'test',
      );
      await expectLater(
        manager().installFiles(
          destinationRoot: destinationRoot,
          tasks: [badTask],
          onProgress: (_) {},
        ),
        throwsA(isA<LauncherException>()),
      );
      final destination = File(
        p.join(destinationRoot, 'libraries', 'test', 'bad.jar'),
      );
      expect(await destination.exists(), isFalse);
    }, skip: skipReason);

    test('rejects path traversal before touching the network', () async {
      await expectLater(
        manager().installFiles(
          destinationRoot: p.join(tempDir.path, 'game'),
          tasks: [goodTask('../escape.jar')],
          onProgress: (_) {},
        ),
        throwsA(isA<LauncherException>()),
      );
    }, skip: skipReason);

    test(
      'publishes into a game root on a different volume from the cache',
      () async {
        // Pick a destination root on another volume than the temp/cache
        // directory when possible (e.g. cache on C:, game root on E:).
        final candidate = Platform.isWindows
            ? (Platform.environment['DOPLLON_CROSS_VOLUME_ROOT'] ??
                  r'E:\devtools')
            : null;
        String destinationRoot = p.join(tempDir.path, 'game');
        if (candidate != null) {
          final drives = await Process.run('powershell', [
            '-NoProfile',
            '-Command',
            "Get-PSDrive -PSProvider FileSystem | Where-Object { \$_.Free -gt 500MB } | Select-Object -ExpandProperty Root",
          ]);
          final roots = drives.stdout
              .toString()
              .split(RegExp(r'\r?\n'))
              .map((line) => line.trim())
              .where((line) => line.length >= 2 && line.endsWith(r'\'))
              .toList();
          final tempDrive = p.rootPrefix(tempDir.path).toUpperCase();
          for (final root in roots) {
            if (root.toUpperCase() == tempDrive) {
              continue;
            }
            final target = p.join(root, 'dopllon_cross_volume_test');
            try {
              await Directory(target).create(recursive: true);
              final probe = File(p.join(target, '.probe'));
              await probe.writeAsString('', flush: true);
              await probe.delete();
              destinationRoot = target;
              break;
            } on FileSystemException {
              continue;
            }
          }
        }
        addTearDown(() async {
          if (destinationRoot != p.join(tempDir.path, 'game') &&
              Directory(destinationRoot).existsSync()) {
            await Directory(destinationRoot).delete(recursive: true);
          }
        });
        final destination = File(p.join(destinationRoot, 'assets', 'obj.bin'));
        if (await destination.exists()) {
          await destination.delete();
        }
        final summary = await manager().installFiles(
          destinationRoot: destinationRoot,
          tasks: [goodTask('assets/obj.bin')],
          onProgress: (_) {},
        );
        expect(summary.downloadedFiles, 1);
        expect(await destination.readAsBytes(), goodBytes);
        // No staging `.dopllon-stage-*` leftovers should remain next to it.
        final leftovers = Directory(p.join(destinationRoot, 'assets'))
            .list()
            .where((entry) => p.basename(entry.path).startsWith('.dopllon-'));
        expect(await leftovers.toList(), isEmpty);
        // A second install of a conflicting file is still refused.
        final conflicting = DownloadTask(
          relativePath: 'assets/obj.bin',
          url: 'http://127.0.0.1:${server.port}/good.bin',
          sha1: badBytes.isEmpty ? goodSha1 : 'a' * 40,
          size: goodBytes.length,
          kind: 'test',
        );
        // First check that the existing destination is handled by preflight:
        // a mismatching expected digest means our existing file does not match
        // the task -> conflict abort, destination unchanged.
        await expectLater(
          manager().installFiles(
            destinationRoot: destinationRoot,
            tasks: [conflicting],
            onProgress: (_) {},
          ),
          throwsA(isA<DownloadConflictException>()),
        );
        expect(await destination.readAsBytes(), goodBytes);
      },
      skip: skipReason,
    );
  });
}
