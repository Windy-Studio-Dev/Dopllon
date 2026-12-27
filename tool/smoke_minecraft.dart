// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

// End-to-end Minecraft smoke test for the native core + Dart services.
//
// This is a developer tool, not part of the shipped app. It performs real
// network downloads and writes only inside DOPLLON_DATA_DIR.
//
// Example (PowerShell):
//   $env:DOPLLON_DATA_DIR = 'E:\devtools\dopllon-smoke'
//   $env:DOPLLON_CORE_LIBRARY = 'E:\Dopllon-Launcher\build\windows\x64\runner\Release\dopllon_core.dll'
//   $env:HTTP_PROXY = 'http://127.0.0.1:7897'; $env:HTTPS_PROXY = $env:HTTP_PROXY
//   dart run tool/smoke_minecraft.dart --install-only
//   dart run tool/smoke_minecraft.dart --launch-only --java 'C:\...\bin\java.exe'
//
// Set --hold-seconds N to keep the launcher-side Dart process alive after the
// game starts. Killing that process is a direct check that the game survives.
import 'dart:async';
import 'dart:io';

import 'package:dopllon/src/core/dopllon_core.dart';
import 'package:dopllon/src/data/app_paths.dart';
import 'package:dopllon/src/data/launcher_store.dart';
import 'package:dopllon/src/models/models.dart';
import 'package:dopllon/src/services/auth/auth_models.dart';
import 'package:dopllon/src/services/download_manager.dart';
import 'package:dopllon/src/services/java_detector.dart';
import 'package:dopllon/src/services/minecraft_installer.dart';
import 'package:dopllon/src/services/minecraft_launcher.dart';
import 'package:dopllon/src/services/mojang_repository.dart';
import 'package:dopllon/src/services/network.dart';

String? _option(List<String> args, String name) {
  final index = args.indexOf(name);
  if (index >= 0 && index + 1 < args.length) {
    return args[index + 1];
  }
  return null;
}

Future<void> main(List<String> args) async {
  final dataOverride = Platform.environment['DOPLLON_DATA_DIR'];
  if (dataOverride == null || dataOverride.trim().isEmpty) {
    stderr.writeln('Set DOPLLON_DATA_DIR to an isolated directory first.');
    exitCode = 2;
    return;
  }

  final installOnly = args.contains('--install-only');
  final launchOnly = args.contains('--launch-only');
  final memoryMb = int.tryParse(_option(args, '--memory') ?? '') ?? 1536;
  final holdSeconds = int.tryParse(_option(args, '--hold-seconds') ?? '') ?? 0;
  final sourceArg = _option(args, '--source') ?? 'official';
  final source = DownloadSource.fromName(sourceArg);
  final useIsolation = !args.contains('--no-isolation');
  final paths = AppPaths.resolve();
  final core = DopllonCore.open();
  final store = LauncherStore(paths);
  final httpClient = createNetworkClient();
  final repository = MojangRepository(httpClient);
  final downloads = DownloadManager(
    paths: paths,
    core: core,
    client: httpClient,
  );
  final installer = MinecraftInstaller(
    paths: paths,
    core: core,
    repository: repository,
    store: store,
    downloads: downloads,
  );
  final javaDetector = JavaDetector(paths);
  final launcher = MinecraftLauncherService(paths: paths, core: core);

  try {
    await store.ensureLayout();
    stdout.writeln('DATA ${paths.rootPath}');
    stdout.writeln('CORE ${core.version}');

    InstalledInstance? installed;
    if (!launchOnly) {
      final manifest = await repository.fetchVersionManifest(source: source);
      await store.saveManifestCache(manifest.toJson());
      final wantedId = _option(args, '--version') ?? manifest.latestRelease;
      final target = manifest.findById(wantedId);
      if (target == null) {
        throw LauncherException(
          'Version $wantedId is not in the Mojang manifest.',
        );
      }
      var lastPrint = DateTime.fromMillisecondsSinceEpoch(0);
      String lastLabel = '';
      final watch = Stopwatch()..start();
      installed = await installer.install(
        target,
        gameRoot: paths.legacyGameRoot,
        isolateVersions: useIsolation,
        source: source,
        onProgress: (progress) {
          final now = DateTime.now();
          final phaseChanged = progress.label != lastLabel;
          if (phaseChanged ||
              now.difference(lastPrint).inSeconds >= 3 ||
              progress.fraction >= 1) {
            lastPrint = now;
            lastLabel = progress.label;
            stdout.writeln(
              'PROGRESS ${(progress.clampedFraction * 100).toStringAsFixed(1)}% '
              'step ${progress.step}/${progress.totalSteps} '
              '${progress.label} | ${progress.detail}',
            );
          }
        },
      );
      stdout.writeln(
        'INSTALL_OK version=${installed.versionId} '
        'files=${installed.fileCount} bytes=${installed.totalBytes} '
        'elapsed=${watch.elapsed.inSeconds}s',
      );
      await store.saveInstalled([installed]);
      final previousSettings = await store.loadSettings();
      final settings = previousSettings.copyWith(
        memoryMb: memoryMb,
        targetVersionId: installed.versionId,
        gameDirectory: paths.legacyGameRoot,
        isolateVersions: useIsolation,
        downloadSource: source,
      );
      await store.saveSettings(settings);
    }

    if (installOnly) {
      stdout.writeln('INSTALL_ONLY_DONE');
      return;
    }

    installed ??= await _loadInstalled(store, _option(args, '--version'));
    if (installed == null) {
      throw LauncherException(
        'No installed instance in ${paths.rootPath}. Run --install-only first.',
      );
    }

    final accountState = await store.loadAccounts();
    final account =
        accountState.activeAccount ?? await _createAccount(core, store);
    stdout.writeln('ACCOUNT ${account.name} ${account.uuid}');

    final javaInput = _option(args, '--java');
    JavaRuntime? java;
    if (javaInput != null) {
      java = await javaDetector.probePath(javaInput, source: '冒烟测试');
    } else {
      final detected = await javaDetector.detect();
      for (final candidate in detected) {
        if (candidate.major >= installed.javaMajor) {
          java = candidate;
          break;
        }
      }
    }
    if (java == null) {
      throw LauncherException(
        'No suitable Java found. Pass --java <java executable>.',
      );
    }
    stdout.writeln('JAVA ${java.major} ${java.version} ${java.executablePath}');

    final settings = await store.loadSettings();
    final outcome = await launcher.launch(
      instance: installed,
      account: account,
      java: java,
      memoryMb: memoryMb > 0 ? memoryMb : settings.memoryMb,
      credentials: const LaunchCredentials(
        accessToken: '0',
        userType: 'legacy',
      ),
    );
    await store.saveRunning(outcome.running);
    stdout.writeln(
      'LAUNCHED pid=${outcome.running.pid} log=${outcome.running.logPath}',
    );
    if (holdSeconds > 0) {
      stdout.writeln('HOLDING ${holdSeconds}s');
      await Future<void>.delayed(Duration(seconds: holdSeconds));
    }
  } catch (error, stack) {
    stderr.writeln('SMOKE_FAILED $error');
    stderr.writeln(stack);
    exitCode = 1;
  } finally {
    httpClient.close();
  }
}

Future<InstalledInstance?> _loadInstalled(
  LauncherStore store,
  String? versionId,
) async {
  final all = await store.loadInstalled();
  if (versionId != null) {
    for (final item in all) {
      if (item.versionId == versionId) {
        return item;
      }
    }
    return null;
  }
  return all.isEmpty ? null : all.last;
}

Future<AccountRecord> _createAccount(
  DopllonCore core,
  LauncherStore store,
) async {
  final identity = core.offlineAccount('DopllonSmoke');
  final account = AccountRecord.offline(identity);
  await store.saveAccounts(
    AccountState(accounts: [account], activeAccountId: account.id),
  );
  return account;
}
