// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../app_version.dart';
import '../core/dopllon_core.dart';
import '../data/app_paths.dart';
import '../models/models.dart';
import 'auth/auth_models.dart';
import 'minecraft_installer.dart';

class LaunchOutcome {
  const LaunchOutcome({required this.running});

  final RunningGame running;
}

/// Builds the Minecraft argv through the native core and hands it to the
/// detached process launcher. This service reads game files but never writes
/// inside the game instance.
class MinecraftLauncherService {
  MinecraftLauncherService({required this.paths, required this.core});

  final AppPaths paths;
  final DopllonCore core;

  Future<LaunchOutcome> launch({
    required InstalledInstance instance,
    required AccountRecord account,
    required JavaRuntime java,
    required int memoryMb,
    required LaunchCredentials credentials,
    String? gameDirectoryOverride,
    List<String> extraGameArguments = const [],
  }) async {
    final id = instance.versionId;
    final resolved = GamePaths.resolveInstance(
      instance.gameRoot,
      instance.gameDir,
      instance.isolated,
      paths.legacyGameRoot,
    );
    final layout = GamePaths(
      gameRoot: resolved.gameRoot,
      isolated: resolved.isolated,
    );
    final gameRoot = resolved.gameRoot;
    String gameDirectory = resolved.gameDir;
    final override = gameDirectoryOverride?.trim() ?? '';
    if (override.isNotEmpty) {
      gameDirectory = p.normalize(p.absolute(override));
    }
    final versionFile = File(layout.versionJsonPath(id));
    if (!await versionFile.exists()) {
      throw LauncherException(
        '找不到该版本的元数据，实例可能不完整，请重新执行安装',
        code: 'missing_version_json',
      );
    }
    Map<String, dynamic> versionJson;
    try {
      final decoded = jsonDecode(await versionFile.readAsString());
      if (decoded is Map<String, dynamic>) {
        versionJson = decoded;
      } else if (decoded is Map) {
        versionJson = decoded.map(
          (key, value) => MapEntry(key.toString(), value),
        );
      } else {
        throw const FormatException('根节点不是对象');
      }
    } on FormatException catch (error) {
      throw LauncherException(
        '版本元数据无法解析：${error.message}',
        code: 'invalid_version_json',
      );
    }

    if (!await Directory(gameRoot).exists() ||
        !await Directory(gameDirectory).exists()) {
      throw LauncherException(
        '游戏目录不存在，实例可能不完整，请重新安装',
        code: 'missing_game_directory',
      );
    }
    if (!await File(layout.clientJarPath(id)).exists()) {
      throw LauncherException(
        '找不到客户端核心文件，实例可能不完整，请重新安装',
        code: 'missing_client_jar',
      );
    }

    String? loggingConfigPath;
    final logging = versionJson['logging'];
    if (logging is Map) {
      final client = logging['client'];
      if (client is Map) {
        final file = client['file'];
        if (file is Map && file['id'] is String) {
          final candidate = layout.loggingConfigPath(file['id'] as String);
          if (await File(candidate).exists()) {
            loggingConfigPath = candidate;
          }
        }
      }
    }

    final nativesDirectory = paths.nativesPathFor(id);
    await Directory(nativesDirectory).create(recursive: true);

    final launch = core.buildMinecraftLaunch(
      versionJson,
      request: {
        'gameDir': gameDirectory,
        'assetsDir': layout.assetsPath,
        'librariesDir': layout.librariesPath,
        'nativesDir': nativesDirectory,
        'clientJar': layout.clientJarPath(id),
        'loggingConfigPath': ?loggingConfigPath,
        'account': {
          'name': account.name,
          'uuid': account.uuid,
          'accessToken': credentials.accessToken,
          'userType': credentials.userType,
          'clientId': '',
          'xuid': credentials.xuid,
        },
        'memoryMb': memoryMb.clamp(256, 65536),
        'launcherName': 'Dopllon',
        'launcherVersion': kDopllonVersion,
        'os': currentMinecraftOs(),
      },
    );
    if (launch.javaMajor > java.major) {
      throw LauncherException(
        '这个版本需要 Java ${launch.javaMajor}，当前运行时是 Java ${java.major}',
        code: 'java_too_old',
      );
    }

    final startedAt = DateTime.now();
    final logPath = paths.gameLogPath(id, startedAt);
    await paths.logsDir.create(recursive: true);
    final arguments = <String>[
      ...credentials.jvmArgs,
      ...launch.arguments,
      ...extraGameArguments,
    ];
    final pid = core.startProcess(
      executable: java.executablePath,
      arguments: arguments,
      workingDirectory: gameDirectory,
      logPath: logPath,
    );
    return LaunchOutcome(
      running: RunningGame(
        instanceId: id,
        pid: pid,
        startedAt: startedAt,
        logPath: logPath,
      ),
    );
  }

  String logRelativeToData(String logPath) {
    return p.relative(logPath, from: paths.rootPath);
  }
}
