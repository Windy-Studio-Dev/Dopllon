// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:collection/collection.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../core/dopllon_core.dart';
import '../data/app_paths.dart';
import '../data/launcher_store.dart';
import '../models/models.dart';
import 'download_source.dart';
import 'download_manager.dart';
import 'mojang_repository.dart';

/// Describes the machine to the platform-rules engine in the C++ core.
Map<String, dynamic> currentMinecraftOs() {
  final abi = Abi.current().toString().toLowerCase();
  final arch = abi.contains('arm64')
      ? 'arm64'
      : abi.contains('x64')
      ? 'x64'
      : abi.contains('arm')
      ? 'arm'
      : 'x86';
  return {
    'name': Platform.isWindows
        ? 'windows'
        : Platform.isMacOS
        ? 'osx'
        : 'linux',
    'version': Platform.isWindows ? '10.0' : '',
    'arch': arch,
  };
}

/// Installs a vanilla Minecraft Java version into Dopllon's isolated instance.
///
/// The installer never overwrites an existing file. All downloads land in
/// launcher-owned cache/staging directories first and are published with
/// create-if-absent semantics after SHA-1 verification. The core C++ code
/// resolves platform rules and the required Java major version.
class MinecraftInstaller {
  MinecraftInstaller({
    required this.paths,
    required this.core,
    required this.repository,
    required this.store,
    required this.downloads,
  });

  final AppPaths paths;
  final DopllonCore core;
  final MojangRepository repository;
  final LauncherStore store;
  final DownloadManager downloads;

  static final RegExp _sha1Pattern = RegExp(r'^[0-9a-f]{40}$');
  static const DeepCollectionEquality _deepEquals = DeepCollectionEquality();

  Future<InstalledInstance> install(
    VersionSummary version, {
    required void Function(InstallProgress) onProgress,
    required String gameRoot,
    required bool isolateVersions,
    DownloadSource source = DownloadSource.official,
    int? concurrency,
    int? maxConcurrency,
    String? customGameDirectory,
  }) async {
    onProgress(
      InstallProgress(
        label: '获取版本信息',
        detail: '正在获取 Minecraft ${version.id} 的官方元数据…',
        fraction: 0.02,
        step: 1,
        totalSteps: 4,
      ),
    );

    final versionJson = await repository.fetchVersionJson(
      version,
      source: source,
    );
    final plainId = versionJson['id'];
    if (plainId is! String || plainId != version.id) {
      throw LauncherException('版本元数据与请求的版本不一致，已停止安装', code: 'version_mismatch');
    }

    final plan = core.planMinecraft(
      versionJson,
      request: {'os': currentMinecraftOs(), 'features': const <String, bool>{}},
    );
    if (plan.id != version.id) {
      throw LauncherException('安装计划的版本与请求不一致，已停止安装', code: 'plan_mismatch');
    }
    if (plan.artifacts.isEmpty) {
      throw LauncherException('安装计划为空，无法开始安装', code: 'empty_plan');
    }

    final id = plan.id;
    final normalizedGameRoot = p.normalize(p.absolute(gameRoot));
    final layout = GamePaths(
      gameRoot: normalizedGameRoot,
      isolated: isolateVersions,
    );
    final customDirectory = customGameDirectory?.trim() ?? '';
    final gameDirectory = customDirectory.isNotEmpty
        ? p.normalize(p.absolute(customDirectory))
        : layout.gameDirFor(id);
    try {
      await Directory(gameDirectory).create(recursive: true);
    } on FileSystemException catch (error) {
      throw LauncherException(
        '无法创建游戏目录 $gameDirectory：${error.message}',
        code: 'game_directory_unavailable',
      );
    }
    final gameFiles = <Map<String, dynamic>>[];
    final launcherFiles = <Map<String, dynamic>>[];

    onProgress(
      InstallProgress(
        label: '准备实例',
        detail: '版本解析完成，正在检查已有文件（不会覆盖任何现有文件）…',
        fraction: 0.05,
        step: 2,
        totalSteps: 4,
      ),
    );

    // The version document is the one artifact fetched by the Flutter layer
    // itself. It is still written through the same no-replace path.
    final versionFile = File(layout.versionJsonPath(id));
    final versionRecord = await _ensureVersionJson(versionFile, versionJson);
    gameFiles.add(versionRecord);

    final artifactTasks = plan.artifacts
        .where((artifact) => artifact.kind != 'versionJson')
        .map(
          (artifact) => DownloadTask(
            relativePath: artifact.path,
            url: source.rewriteFor(artifact.url, kind: artifact.kind),
            sha1: artifact.sha1,
            size: artifact.size,
            kind: artifact.kind,
          ),
        )
        .toList(growable: false);
    if (artifactTasks.isEmpty) {
      throw LauncherException('安装计划缺少核心文件', code: 'empty_plan');
    }
    for (final artifact in plan.artifacts) {
      if (artifact.kind == 'versionJson') {
        continue;
      }
      gameFiles.add(<String, dynamic>{
        'path': artifact.path,
        'sha1': artifact.sha1,
        'size': artifact.size,
        'kind': artifact.kind,
      });
    }

    final artifactSummary = await downloads.installFiles(
      destinationRoot: normalizedGameRoot,
      tasks: artifactTasks,
      concurrency: concurrency ?? maxConcurrency,
      onProgress: (progress) {
        onProgress(
          InstallProgress(
            label: '下载核心文件',
            detail: _downloadDetail(progress),
            fraction: 0.05 + progress.fraction * 0.35,
            step: 2,
            totalSteps: 4,
            filesDone: progress.completedFiles,
            filesTotal: progress.totalFiles,
            bytesDone: progress.bytesDone,
            bytesTotal: progress.bytesTotal,
          ),
        );
      },
    );

    // Read the downloaded asset index, then expand its objects into verified
    // asset downloads.
    final assetIndexFile = File(
      p.join(normalizedGameRoot, plan.assetIndexPath),
    );
    final assetIndex = await _readAssetIndex(assetIndexFile);
    final assetTasks = _assetTasksFromIndex(assetIndex, plan, source);
    for (final task in assetTasks) {
      gameFiles.add(<String, dynamic>{
        'path': task.relativePath,
        'sha1': task.sha1,
        'size': task.size,
        'kind': 'asset',
      });
    }

    onProgress(
      InstallProgress(
        label: '下载游戏资源',
        detail: '核心文件就绪，正在下载 ${assetTasks.length} 个资源对象…',
        fraction: 0.40,
        step: 3,
        totalSteps: 4,
        filesDone: assetSummaryCompleted(artifactSummary),
        filesTotal: artifactTasks.length + assetTasks.length,
      ),
    );
    final assetSummary = await downloads.installFiles(
      destinationRoot: normalizedGameRoot,
      tasks: assetTasks,
      concurrency: concurrency ?? maxConcurrency,
      onProgress: (progress) {
        onProgress(
          InstallProgress(
            label: '下载游戏资源',
            detail: _downloadDetail(progress),
            fraction: 0.40 + progress.fraction * 0.50,
            step: 3,
            totalSteps: 4,
            filesDone: artifactTasks.length + progress.completedFiles,
            filesTotal: artifactTasks.length + progress.totalFiles,
            bytesDone: progress.bytesDone,
            bytesTotal: progress.bytesTotal,
          ),
        );
      },
    );

    // Legacy manifests need native jars extracted into a launcher-owned
    // natives directory. Modern (1.19+) manifests put natives jars on the
    // classpath and this list is empty.
    onProgress(
      InstallProgress(
        label: '校验与收尾',
        detail: '资源下载完成，正在准备本地库与安装记录…',
        fraction: 0.92,
        step: 4,
        totalSteps: 4,
        filesDone: artifactTasks.length + assetTasks.length,
        filesTotal: artifactTasks.length + assetTasks.length,
      ),
    );
    final extracted = await _extractNatives(
      id,
      plan,
      gameRoot: normalizedGameRoot,
      onProgress: (detail, fraction) {
        onProgress(
          InstallProgress(
            label: '校验与收尾',
            detail: detail,
            fraction: fraction,
            step: 4,
            totalSteps: 4,
          ),
        );
      },
    );
    launcherFiles.addAll(extracted);

    final now = DateTime.now();
    final allGameFiles = gameFiles;
    final totalBytes =
        allGameFiles.fold<int>(
          0,
          (sum, file) => sum + ((file['size'] as num?)?.toInt() ?? 0),
        ) +
        launcherFiles.fold<int>(
          0,
          (sum, file) => sum + ((file['size'] as num?)?.toInt() ?? 0),
        );
    final instance = InstalledInstance(
      versionId: id,
      type: plan.type,
      javaMajor: plan.javaMajor,
      installedAt: now,
      fileCount: allGameFiles.length + launcherFiles.length,
      totalBytes: totalBytes,
      gameRoot: normalizedGameRoot,
      gameDir: gameDirectory,
      isolated: isolateVersions,
    );

    await store.saveInstallManifest(id, {
      'schemaVersion': 1,
      'versionId': id,
      'versionType': plan.type,
      'installedAt': now.toUtc().toIso8601String(),
      'gameRoot': normalizedGameRoot,
      'gameDir': gameDirectory,
      'isolated': isolateVersions,
      'downloadSource': source.name,
      'mainClass': plan.mainClass,
      'javaMajor': plan.javaMajor,
      'assetIndexId': plan.assetIndexId,
      'gameFiles': allGameFiles,
      'launcherFiles': launcherFiles,
      'artifactDownload': {
        'downloadedFiles': artifactSummary.downloadedFiles,
        'skippedFiles': artifactSummary.skippedFiles,
      },
      'assetDownload': {
        'downloadedFiles': assetSummary.downloadedFiles,
        'skippedFiles': assetSummary.skippedFiles,
      },
    });

    onProgress(
      InstallProgress(
        label: '安装完成',
        detail: 'Minecraft $id 已准备就绪，可以启动游戏。',
        fraction: 1,
        step: 4,
        totalSteps: 4,
        filesDone: instance.fileCount,
        filesTotal: instance.fileCount,
        bytesDone: totalBytes,
        bytesTotal: totalBytes,
      ),
    );
    return instance;
  }

  int assetSummaryCompleted(DownloadSummary summary) {
    return summary.downloadedFiles + summary.skippedFiles;
  }

  String _downloadDetail(DownloadProgress progress) {
    if (progress.totalFiles == 0) {
      return '已存在且校验一致，无需重新下载';
    }
    final fileNumber = (progress.completedFiles + 1).clamp(
      1,
      progress.totalFiles,
    );
    return '文件 $fileNumber / ${progress.totalFiles} · ${progress.currentPath}';
  }

  Future<Map<String, dynamic>> _ensureVersionJson(
    File versionFile,
    Map<String, dynamic> versionJson,
  ) async {
    final encoded = jsonEncode(versionJson);
    if (await versionFile.exists()) {
      try {
        final existing = jsonDecode(await versionFile.readAsString());
        if (existing is Map &&
            _deepEquals.equals(
              existing.map((key, value) => MapEntry(key.toString(), value)),
              versionJson,
            )) {
          final bytes = await versionFile.readAsBytes();
          return <String, dynamic>{
            'path': p.posix.join(
              'versions',
              versionJson['id'] as String,
              '${versionJson['id']}.json',
            ),
            'sha1': sha1.convert(bytes).toString(),
            'size': bytes.length,
            'kind': 'versionJson',
          };
        }
      } on FormatException {
        // Fall through to the conflict error below.
      }
      throw DownloadConflictException(
        '版本目录中已存在内容不同的 version JSON，已停止安装且没有改动它：'
        '${versionFile.path}',
      );
    }

    // Stage next to the destination so the native rename stays on one volume.
    final stageDirectory = versionFile.parent;
    await stageDirectory.create(recursive: true);
    final stage = File(
      p.join(
        stageDirectory.path,
        '.dopllon-version-${versionJson['id']}-${DateTime.now().microsecondsSinceEpoch}.json.part',
      ),
    );
    try {
      await stage.writeAsString(encoded, flush: true);
      core.publishNewFile(source: stage.path, destination: versionFile.path);
    } on CoreCallException catch (error) {
      if (error.code == 'destination_exists') {
        throw DownloadConflictException(
          '版本 JSON 在安装过程中被其他程序创建，已停止且没有覆盖它：'
          '${versionFile.path}',
        );
      }
      rethrow;
    } finally {
      if (await stage.exists()) {
        await stage.delete();
      }
    }
    final bytes = await versionFile.readAsBytes();
    return <String, dynamic>{
      'path': p.posix.join(
        'versions',
        versionJson['id'] as String,
        '${versionJson['id']}.json',
      ),
      'sha1': sha1.convert(bytes).toString(),
      'size': bytes.length,
      'kind': 'versionJson',
    };
  }

  Future<Map<String, dynamic>> _readAssetIndex(File file) async {
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry(key.toString(), value));
      }
    } on FormatException catch (error) {
      throw LauncherException(
        '资源索引格式异常：${error.message}',
        code: 'invalid_asset_index',
      );
    } on FileSystemException catch (error) {
      throw LauncherException(
        '无法读取资源索引：${error.message}',
        code: 'missing_asset_index',
      );
    }
    throw LauncherException('资源索引格式异常：根节点不是对象', code: 'invalid_asset_index');
  }

  List<DownloadTask> _assetTasksFromIndex(
    Map<String, dynamic> assetIndex,
    MinecraftInstallPlan plan,
    DownloadSource source,
  ) {
    final objects = assetIndex['objects'];
    if (objects is! Map) {
      throw LauncherException('资源索引缺少 objects 映射', code: 'invalid_asset_index');
    }
    var base = source.rewrite(plan.resourcesBaseUrl);
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    final baseUri = Uri.tryParse(base);
    if (baseUri == null || baseUri.scheme != 'https' || baseUri.host.isEmpty) {
      throw LauncherException('资源下载地址不受信任，已停止安装', code: 'untrusted_asset_url');
    }

    final byPath = <String, DownloadTask>{};
    for (final entry in objects.entries) {
      final value = entry.value;
      if (value is! Map) {
        continue;
      }
      final hash = (value['hash'] is String)
          ? (value['hash'] as String).toLowerCase()
          : '';
      if (!_sha1Pattern.hasMatch(hash)) {
        throw LauncherException(
          '资源 ${entry.key} 的哈希格式无效',
          code: 'invalid_asset_hash',
        );
      }
      final size = value['size'] is num ? (value['size'] as num).toInt() : 0;
      if (size < 0) {
        throw LauncherException(
          '资源 ${entry.key} 的大小无效',
          code: 'invalid_asset_size',
        );
      }
      final prefix = hash.substring(0, 2);
      final relativePath = 'assets/objects/$prefix/$hash';
      byPath.putIfAbsent(
        relativePath,
        () => DownloadTask(
          relativePath: relativePath,
          url: '$base/$prefix/$hash',
          sha1: hash,
          size: size,
          kind: 'asset',
        ),
      );
    }
    return byPath.values.toList(growable: false);
  }

  Future<List<Map<String, dynamic>>> _extractNatives(
    String versionId,
    MinecraftInstallPlan plan, {
    required String gameRoot,
    required void Function(String detail, double fraction) onProgress,
  }) async {
    if (plan.natives.isEmpty) {
      return const <Map<String, dynamic>>[];
    }
    final destinationRoot = paths.nativesPathFor(versionId);
    final results = <Map<String, dynamic>>[];
    for (var jarIndex = 0; jarIndex < plan.natives.length; jarIndex++) {
      final extraction = plan.natives[jarIndex];
      onProgress(
        '正在解压本地库 ${p.basename(extraction.jarPath)}…',
        0.92 + 0.04 * (jarIndex / plan.natives.length),
      );
      final jar = File(p.join(gameRoot, extraction.jarPath));
      if (!await jar.exists()) {
        throw LauncherException(
          '缺少本地库文件：${extraction.jarPath}',
          code: 'missing_native_jar',
        );
      }
      final Archive archive;
      try {
        archive = ZipDecoder().decodeBytes(await jar.readAsBytes());
      } catch (error) {
        throw LauncherException(
          '无法读取本地库 ${extraction.jarPath}：$error',
          code: 'invalid_native_jar',
        );
      }
      for (final entry in archive) {
        if (!entry.isFile) {
          continue;
        }
        final name = entry.name;
        if (name.isEmpty ||
            name.startsWith('/') ||
            name.contains('\\') ||
            name
                .split('/')
                .any((part) => part.isEmpty || part == '.' || part == '..')) {
          throw LauncherException(
            '本地库包含不安全的路径：$name',
            code: 'unsafe_native_path',
          );
        }
        if (extraction.excludes.any((prefix) => name.startsWith(prefix))) {
          continue;
        }
        final content = entry.content;
        if (content is! List<int>) {
          continue;
        }
        final bytes = content is Uint8List
            ? content
            : Uint8List.fromList(content);
        final digest = sha1.convert(bytes).toString();
        final relativeToData = p.posix.join('natives', versionId, name);
        final target = File(p.join(destinationRoot, name));
        if (await target.exists()) {
          final existingDigest = sha1
              .convert(await target.readAsBytes())
              .toString();
          if (existingDigest != digest) {
            throw DownloadConflictException(
              '本地库目标位置已有不同内容的文件，已停止且没有覆盖它：$relativeToData',
            );
          }
        } else {
          final stageDirectory = File(target.path).parent;
          await stageDirectory.create(recursive: true);
          final stage = File(
            p.join(
              stageDirectory.path,
              '.dopllon-native-${sha1.convert(utf8.encode('$versionId/$name/$digest')).toString().substring(0, 12)}.part',
            ),
          );
          try {
            await stage.writeAsBytes(bytes, flush: true);
            core.publishNewFile(source: stage.path, destination: target.path);
          } on CoreCallException catch (error) {
            if (error.code == 'destination_exists') {
              throw DownloadConflictException(
                '本地库目标位置在解压过程中出现了文件，已停止且没有覆盖它：$relativeToData',
              );
            }
            rethrow;
          } finally {
            if (await stage.exists()) {
              await stage.delete();
            }
          }
        }
        results.add(<String, dynamic>{
          'path': relativeToData,
          'sha1': digest,
          'size': bytes.length,
          'kind': 'native',
        });
      }
    }
    return results;
  }
}
