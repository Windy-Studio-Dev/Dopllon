// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:async';
import 'dart:io';

import 'package:convert/convert.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../core/dopllon_core.dart';
import '../data/app_paths.dart';
import '../models/models.dart';
import 'network.dart';

class DownloadTask {
  const DownloadTask({
    required this.relativePath,
    required this.url,
    required this.sha1,
    required this.size,
    this.kind = '',
  });

  final String relativePath;
  final String url;
  final String sha1;
  final int size;
  final String kind;
}

class DownloadProgress {
  const DownloadProgress({
    required this.completedFiles,
    required this.totalFiles,
    required this.bytesDone,
    required this.bytesTotal,
    required this.currentPath,
  });

  final int completedFiles;
  final int totalFiles;
  final int bytesDone;
  final int bytesTotal;
  final String currentPath;

  double get fraction {
    if (bytesTotal > 0) {
      return (bytesDone / bytesTotal).clamp(0.0, 1.0).toDouble();
    }
    if (totalFiles > 0) {
      return (completedFiles / totalFiles).clamp(0.0, 1.0).toDouble();
    }
    return 1;
  }
}

class DownloadSummary {
  const DownloadSummary({
    required this.downloadedFiles,
    required this.skippedFiles,
    required this.bytesDownloaded,
  });

  final int downloadedFiles;
  final int skippedFiles;
  final int bytesDownloaded;
}

class DownloadConflictException extends LauncherException {
  DownloadConflictException(super.message) : super(code: 'file_conflict');
}

class _TransientDownloadFailure implements Exception {
  const _TransientDownloadFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Downloads new files into a destination root without ever replacing an
/// existing file.
///
/// Design:
///  * bytes go to a complete, SHA-1-verified cache entry first;
///  * a staging copy is atomically published via the native core, which uses
///    create-if-absent semantics;
///  * an existing destination is verified (read-only). A mismatch aborts with
///    a conflict instead of overwriting it.
class DownloadManager {
  DownloadManager({
    required this.paths,
    required this.core,
    required this.client,
    this.maxConcurrency = 16,
  });

  final AppPaths paths;
  final DopllonCore core;
  final http.Client client;

  /// Upper bound for parallel file transfers. [installFiles] accepts a
  /// per-call override so the user's performance setting applies immediately.
  int maxConcurrency;

  /// Per-file retry configuration for transient network failures.
  int retryAttempts = 4;
  Duration retryDelay = const Duration(milliseconds: 500);

  final Map<String, Future<void>> _contentLocks = <String, Future<void>>{};
  int _stageCounter = 0;

  String get _cacheDirectory => p.join(paths.cacheDir.path, 'downloads');

  Future<DownloadSummary> installFiles({
    required String destinationRoot,
    required List<DownloadTask> tasks,
    required void Function(DownloadProgress) onProgress,
    int? concurrency,
  }) async {
    final ordered = _deduplicateAndValidate(tasks);
    await Directory(destinationRoot).create(recursive: true);
    await Directory(_cacheDirectory).create(recursive: true);

    final pending = <DownloadTask>[];
    var skippedFiles = 0;
    var bytesDone = 0;
    var existingBytes = 0;

    // Read-only preflight: verify every existing destination. Never overwrite.
    for (final task in ordered) {
      final destination = File(p.join(destinationRoot, task.relativePath));
      if (!await destination.exists()) {
        pending.add(task);
        continue;
      }
      if (!await _verifyFile(destination, task.sha1, task.size)) {
        throw DownloadConflictException(
          '目标位置已存在一个内容不同的文件，已停止安装且没有改动它：'
          '${task.relativePath}。请先检查该文件（可能是你自己的游戏文件），再重试。',
        );
      }
      // `skipped` is positional (section, asset): the `os` task carries the
      // relative `index.path` and is published at that path too.
      final actualSize = task.size > 0 ? task.size : await destination.length();
      existingBytes += actualSize;
      skippedFiles++;
    }

    if (pending.isEmpty) {
      onProgress(
        DownloadProgress(
          completedFiles: 0,
          totalFiles: 0,
          bytesDone: 0,
          bytesTotal: 0,
          currentPath: '',
        ),
      );
      return DownloadSummary(
        downloadedFiles: 0,
        skippedFiles: skippedFiles,
        bytesDownloaded: 0,
      );
    }

    final totalFiles = pending.length;
    final bytesTotal = pending.fold<int>(0, (sum, task) => sum + task.size);
    var completedFiles = 0;
    // Existing verified files already count toward progress so a resumed
    // install shows meaningful overall progress.
    bytesDone = existingBytes;
    var nextIndex = 0;
    var currentPath = pending.first.relativePath;
    Object? firstError;
    StackTrace? firstStackTrace;
    final emitClock = Stopwatch()..start();

    void emit({bool force = false}) {
      if (!force && emitClock.elapsedMilliseconds < 120) {
        return;
      }
      emitClock.reset();
      onProgress(
        DownloadProgress(
          completedFiles: completedFiles,
          totalFiles: totalFiles,
          bytesDone: bytesDone,
          bytesTotal: bytesTotal,
          currentPath: currentPath,
        ),
      );
    }

    Future<void> worker() async {
      while (true) {
        if (firstError != null || nextIndex >= pending.length) {
          return;
        }
        final task = pending[nextIndex++];
        currentPath = task.relativePath;
        try {
          await _installTask(
            task,
            destinationRoot,
            onBytes: (delta) {
              bytesDone += delta;
              emit();
            },
          );
          completedFiles++;
          emit();
        } catch (error, stackTrace) {
          firstError ??= error;
          firstStackTrace ??= stackTrace;
          return;
        }
      }
    }

    final requested = (concurrency ?? maxConcurrency).clamp(1, 32);
    final workers = requested;
    await Future.wait(List<Future<void>>.generate(workers, (_) => worker()));
    if (firstError != null) {
      Error.throwWithStackTrace(firstError!, firstStackTrace!);
    }
    emit(force: true);
    return DownloadSummary(
      downloadedFiles: completedFiles,
      skippedFiles: skippedFiles,
      bytesDownloaded: bytesDone,
    );
  }

  List<DownloadTask> _deduplicateAndValidate(List<DownloadTask> tasks) {
    final byPath = <String, DownloadTask>{};
    final sha1Pattern = RegExp(r'^[0-9a-f]{40}$');
    for (final task in tasks) {
      if (!_isSafeRelativePath(task.relativePath)) {
        throw LauncherException(
          '拒绝不安全的下载路径：${task.relativePath}',
          code: 'unsafe_path',
        );
      }
      if (!sha1Pattern.hasMatch(task.sha1)) {
        throw LauncherException(
          '下载任务缺少有效的 SHA-1：${task.relativePath}',
          code: 'invalid_checksum',
        );
      }
      final uri = Uri.tryParse(task.url);
      if (uri == null ||
          !(uri.scheme == 'https' || uri.scheme == 'http') ||
          uri.host.isEmpty) {
        throw LauncherException(
          '下载任务包含不受支持的地址：${task.relativePath}',
          code: 'invalid_url',
        );
      }
      final previous = byPath[task.relativePath];
      if (previous != null) {
        if (previous.sha1 != task.sha1 ||
            previous.url != task.url ||
            previous.size != task.size) {
          throw LauncherException(
            '下载计划对同一路径给出了冲突的条目：${task.relativePath}',
            code: 'conflicting_plan',
          );
        }
        continue;
      }
      byPath[task.relativePath] = task;
    }
    return byPath.values.toList(growable: false);
  }

  bool _isSafeRelativePath(String value) {
    if (value.isEmpty ||
        value.startsWith('/') ||
        value.contains('\\') ||
        value.contains(':') ||
        value.contains('\u0000')) {
      return false;
    }
    for (final segment in value.split('/')) {
      if (segment.isEmpty || segment == '.' || segment == '..') {
        return false;
      }
    }
    return true;
  }

  Future<void> _installTask(
    DownloadTask task,
    String destinationRoot, {
    required void Function(int delta) onBytes,
  }) async {
    final cacheFile = File(p.join(_cacheDirectory, '${task.sha1}.bin'));
    await _withContentLock(task.sha1, () async {
      var cached = false;
      if (await cacheFile.exists()) {
        cached = await _verifyFile(cacheFile, task.sha1, task.size);
        if (!cached) {
          await _deleteQuietly(cacheFile);
        }
      }
      if (cached) {
        onBytes(task.size > 0 ? task.size : await cacheFile.length());
        return;
      }
      try {
        await _downloadWithRetry(task, cacheFile, onBytes);
      } on LauncherException {
        rethrow;
      } on _TransientDownloadFailure catch (error) {
        throw LauncherException(
          '下载 ${task.relativePath} 失败：$error',
          code: 'download_failed',
        );
      }
    });

    final destinationPath = p.join(destinationRoot, task.relativePath);
    final destination = File(destinationPath);
    final stageDirectory = destination.parent;
    await stageDirectory.create(recursive: true);
    final stage = File(
      p.join(
        stageDirectory.path,
        '.dopllon-stage-${task.sha1}-${DateTime.now().microsecondsSinceEpoch}-${_stageCounter++}.part',
      ),
    );
    try {
      // Stage on the destination volume. A rename can never cross filesystems
      // (Windows ERROR_NOT_SAME_DEVICE / POSIX EXDEV), and keeping the staging
      // file beside its destination makes the C++ publish a same-volume atomic
      // rename with create-if-absent semantics. The stage is launcher-owned
      // and gets cleaned up in `finally`, even after a failed publish.
      await cacheFile.copy(stage.path);
      core.publishNewFile(source: stage.path, destination: destinationPath);
    } on CoreCallException catch (error) {
      if (error.code == 'destination_exists') {
        throw DownloadConflictException(
          '目标位置在安装过程中出现了文件，已停止且没有覆盖它：${task.relativePath}',
        );
      }
      if (error.code == 'publish_failed' || error.code == 'cross_device') {
        throw LauncherException(
          '无法将文件发布到游戏目录（${error.message}）。'
          '请检查目标磁盘空间与权限后重试：${task.relativePath}',
          code: 'publish_failed',
        );
      }
      rethrow;
    } on FileSystemException catch (error) {
      throw LauncherException(
        '无法在目标目录准备临时文件：${error.message}（${error.path ?? ''}）',
        code: 'staging_failed',
      );
    } finally {
      await _deleteQuietly(stage);
    }
  }

  Future<T> _withContentLock<T>(String key, Future<T> Function() action) async {
    final previous = _contentLocks[key];
    final completer = Completer<void>();
    _contentLocks[key] = completer.future;
    try {
      if (previous != null) {
        await previous;
      }
      return await action();
    } finally {
      completer.complete();
      if (identical(_contentLocks[key], completer.future)) {
        _contentLocks.remove(key);
      }
    }
  }

  Future<void> _downloadWithRetry(
    DownloadTask task,
    File cacheFile,
    void Function(int delta) onBytes,
  ) async {
    final attempts = retryAttempts.clamp(1, 12);
    _TransientDownloadFailure? lastFailure;
    for (var attempt = 1; attempt <= attempts; attempt++) {
      try {
        await _downloadOnce(task, cacheFile, onBytes);
        return;
      } on _TransientDownloadFailure catch (error) {
        lastFailure = error;
        if (attempt < attempts) {
          final delay = retryDelay.inMilliseconds;
          await Future<void>.delayed(
            Duration(milliseconds: delay * (1 << (attempt - 1).clamp(0, 2))),
          );
        }
      }
    }
    throw lastFailure ?? const _TransientDownloadFailure('下载在多次重试后仍然失败');
  }

  Future<void> _downloadOnce(
    DownloadTask task,
    File cacheFile,
    void Function(int delta) onBytes,
  ) async {
    final part = File(
      '${cacheFile.path}.part.${DateTime.now().microsecondsSinceEpoch}',
    );
    var received = 0;
    var reported = 0;
    IOSink? sink;
    void report(int delta) {
      if (delta == 0) {
        return;
      }
      reported += delta;
      onBytes(delta);
    }

    try {
      final request = http.Request('GET', Uri.parse(task.url))
        ..headers['User-Agent'] = kDopllonUserAgent
        ..headers['Accept'] = '*/*';
      final http.StreamedResponse response;
      try {
        response = await client
            .send(request)
            .timeout(const Duration(seconds: 45));
      } on TimeoutException {
        throw const _TransientDownloadFailure('连接超时');
      } on SocketException catch (error) {
        throw _TransientDownloadFailure('无法连接服务器：${error.message}');
      } on HttpException catch (error) {
        throw _TransientDownloadFailure('HTTP 连接失败：${error.message}');
      } on HandshakeException catch (error) {
        throw _TransientDownloadFailure('TLS 握手失败：${error.message}');
      } on TlsException catch (error) {
        throw _TransientDownloadFailure('TLS 连接失败：${error.message}');
      } on http.ClientException catch (error) {
        throw _TransientDownloadFailure('HTTP 连接失败：${error.message}');
      }

      if (response.statusCode != 200) {
        try {
          await response.stream.drain<void>();
        } catch (_) {
          // Best-effort drain only. The status code is the useful error here.
        }
        final status = response.statusCode;
        if (status == 408 || status == 429 || status >= 500) {
          throw _TransientDownloadFailure('服务器暂时不可用（HTTP $status）');
        }
        throw LauncherException(
          '下载 ${task.relativePath} 失败（HTTP $status）',
          code: 'download_http_$status',
        );
      }

      sink = part.openWrite();
      final digestSink = AccumulatorSink<Digest>();
      final digestInput = sha1.startChunkedConversion(digestSink);
      try {
        await for (final chunk in response.stream.timeout(
          const Duration(seconds: 60),
        )) {
          sink.add(chunk);
          digestInput.add(chunk);
          received += chunk.length;
          report(chunk.length);
        }
        await sink.flush();
        await sink.close();
        sink = null;
        digestInput.close();
      } on TimeoutException {
        throw const _TransientDownloadFailure('下载数据流超时');
      } on SocketException catch (error) {
        throw _TransientDownloadFailure('下载连接中断：${error.message}');
      } on HttpException catch (error) {
        throw _TransientDownloadFailure('下载连接中断：${error.message}');
      } on HandshakeException catch (error) {
        throw _TransientDownloadFailure('TLS 握手中断：${error.message}');
      } on TlsException catch (error) {
        throw _TransientDownloadFailure('TLS 连接中断：${error.message}');
      } on http.ClientException catch (error) {
        throw _TransientDownloadFailure('下载连接中断：${error.message}');
      } finally {
        if (sink != null) {
          try {
            await sink.close();
          } catch (_) {
            // The error that interrupted the stream is more useful.
          }
        }
      }

      final events = digestSink.events;
      if (events.isEmpty) {
        throw const _TransientDownloadFailure('下载未产生可校验的数据');
      }
      final actualSha1 = events.single.toString();
      if (task.size > 0 && received != task.size) {
        throw _TransientDownloadFailure(
          '文件大小不一致（预期 ${task.size}，实际 $received）',
        );
      }
      if (actualSha1 != task.sha1) {
        throw const _TransientDownloadFailure('SHA-1 校验失败');
      }

      if (await cacheFile.exists()) {
        await _deleteQuietly(cacheFile);
      }
      await part.rename(cacheFile.path);
    } catch (error) {
      if (reported != 0) {
        onBytes(-reported);
      }
      if (error is _TransientDownloadFailure || error is LauncherException) {
        rethrow;
      }
      if (error is FileSystemException) {
        throw LauncherException(
          '写入下载缓存失败：${error.message}',
          code: 'cache_write_failed',
        );
      }
      rethrow;
    } finally {
      await _deleteQuietly(part);
    }
  }

  Future<bool> _verifyFile(
    File file,
    String expectedSha1,
    int expectedSize,
  ) async {
    try {
      if (!await file.exists()) {
        return false;
      }
      if (expectedSize > 0 && await file.length() != expectedSize) {
        return false;
      }
      final digest = await sha1.bind(file.openRead()).first;
      return digest.toString() == expectedSha1;
    } on FileSystemException {
      return false;
    }
  }

  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } on FileSystemException {
      // Leftover launcher-owned temp files are harmless.
    }
  }
}
