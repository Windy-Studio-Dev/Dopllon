// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../models/models.dart';
import '../network.dart';

/// The official metadata document for the latest authlib-injector build.
const String kDefaultAuthlibInjectorMetadataUrl =
    'https://authlib-injector.yushi.moe/artifact/latest.json';

const int _defaultMaxJarBytes = 32 * 1024 * 1024;
final RegExp _sha256Pattern = RegExp(r'^[0-9a-fA-F]{64}$');

const Map<String, String> _downloadHeaders = <String, String>{
  'Accept': 'application/java-archive, application/octet-stream, */*',
  'User-Agent': kDopllonUserAgent,
};

const Map<String, String> _metadataHeaders = <String, String>{
  'Accept': 'application/json',
  'User-Agent': kDopllonUserAgent,
};

/// Downloads, verifies and caches the authlib-injector Java agent.
///
/// Everything is written below `cacheDirectory/authlib-injector`; the game
/// directory and game JARs are never touched.
class AuthlibInjectorProvisioner {
  AuthlibInjectorProvisioner({
    required this.client,
    required this.cacheDirectory,
    this.metadataUrl = kDefaultAuthlibInjectorMetadataUrl,
    this.requestTimeout = const Duration(seconds: 45),
    this.maxJarBytes = _defaultMaxJarBytes,
  });

  final http.Client client;
  final Directory cacheDirectory;
  final String metadataUrl;
  final Duration requestTimeout;
  final int maxJarBytes;

  Future<String>? _pending;

  /// Launcher-owned cache directory. Never point this at a game directory.
  Directory get cacheDir =>
      Directory(p.join(cacheDirectory.path, 'authlib-injector'));

  /// Absolute path of the verified agent JAR.
  String get jarPath => p.join(cacheDir.path, 'authlib-injector.jar');

  /// Sidecar recording the SHA-256 of the archived metadata.
  File get metadataFile => File(p.join(cacheDir.path, 'metadata.json'));

  /// Ensures a locally verified JAR exists and returns its path.
  ///
  /// A JAR whose digest matches the locally recorded upstream SHA-256 is
  /// reused without any network request. Concurrent calls on this instance
  /// share one provisioning attempt.
  Future<String> ensureJar() {
    return _pending ??= _ensureJar().whenComplete(() {
      _pending = null;
    });
  }

  Future<String> _ensureJar() async {
    final reused = await _reuseVerifiedCache();
    if (reused != null) {
      return reused;
    }

    final artifact = await _fetchMetadata();
    final target = File(jarPath);
    if (await _fileMatchesSha256(target, artifact.sha256)) {
      await _writeMetadataRecord(artifact);
      return target.path;
    }

    final bytes = await _downloadJar(artifact.downloadUri);
    final actualSha256 = sha256.convert(bytes).toString();
    if (actualSha256 != artifact.sha256) {
      throw LauncherException(
        'authlib-injector 下载文件校验失败（SHA-256 不匹配），请稍后重试',
        code: 'authlib_checksum_mismatch',
      );
    }

    try {
      await cacheDir.create(recursive: true);
      await _writeAtomically(target, bytes);
      await _writeAtomically(
        metadataFile,
        utf8.encode(jsonEncode(artifact.toJson())),
      );
    } on FileSystemException {
      throw LauncherException(
        '无法写入 authlib-injector 缓存，请检查磁盘空间和目录权限',
        code: 'cache_write_failed',
      );
    }
    return target.path;
  }

  Future<String?> _reuseVerifiedCache() async {
    final target = File(jarPath);
    try {
      if (!await metadataFile.exists() || !await target.exists()) {
        return null;
      }
      if (await target.length() > maxJarBytes) {
        return null;
      }
      final decoded = jsonDecode(await metadataFile.readAsString());
      if (decoded is! Map) {
        return null;
      }
      final artifact = _AuthlibArtifact.fromJson(
        decoded.map((key, value) => MapEntry(key.toString(), value)),
      );
      if (await _fileMatchesSha256(target, artifact.sha256)) {
        return target.path;
      }
      return null;
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  Future<_AuthlibArtifact> _fetchMetadata() async {
    final uri = Uri.tryParse(metadataUrl.trim());
    if (uri == null ||
        uri.scheme.toLowerCase() != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      throw LauncherException(
        'authlib-injector 元数据地址必须使用 HTTPS',
        code: 'invalid_response',
      );
    }

    final response = await _guardNetwork(
      () => client.get(uri, headers: _metadataHeaders),
    );
    if (response.statusCode != 200) {
      throw LauncherException(
        '获取 authlib-injector 版本信息失败（HTTP ${response.statusCode}），请稍后重试',
        code: 'authlib_metadata_failed',
      );
    }

    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) {
        throw const FormatException('元数据不是 JSON 对象');
      }
      return _AuthlibArtifact.fromJson(
        decoded.map((key, value) => MapEntry(key.toString(), value)),
      );
    } on FormatException {
      throw LauncherException(
        'authlib-injector 版本信息格式无效，或下载地址不是 HTTPS',
        code: 'invalid_response',
      );
    }
  }

  Future<Uint8List> _downloadJar(Uri downloadUri) async {
    final request = http.Request('GET', downloadUri)
      ..headers.addAll(_downloadHeaders);
    final response = await _guardNetwork(() => client.send(request));
    if (response.statusCode != 200) {
      await response.stream.listen(null).cancel();
      throw LauncherException(
        '下载 authlib-injector 失败（HTTP ${response.statusCode}），请稍后重试',
        code: 'authlib_download_failed',
      );
    }
    return _readLimitedBody(response);
  }

  Future<Uint8List> _readLimitedBody(http.StreamedResponse response) async {
    final contentLength = response.contentLength;
    if (contentLength != null && contentLength > maxJarBytes) {
      await response.stream.listen(null).cancel();
      throw _tooLargeException();
    }

    final builder = BytesBuilder(copy: false);
    var total = 0;
    try {
      await for (final chunk in response.stream.timeout(requestTimeout)) {
        total += chunk.length;
        if (total > maxJarBytes) {
          throw _tooLargeException();
        }
        builder.add(chunk);
      }
    } on TimeoutException {
      throw _networkException();
    } on http.ClientException {
      throw _networkException();
    } on IOException {
      throw _networkException();
    }
    return builder.takeBytes();
  }

  LauncherException _tooLargeException() {
    return LauncherException(
      'authlib-injector 文件大小超过允许的上限，已停止下载',
      code: 'authlib_download_too_large',
    );
  }

  LauncherException _networkException() {
    return LauncherException(
      '连接 authlib-injector 下载服务失败或超时，请检查网络后重试',
      code: 'network_error',
    );
  }

  Future<void> _writeMetadataRecord(_AuthlibArtifact artifact) async {
    try {
      await _writeAtomically(
        metadataFile,
        utf8.encode(jsonEncode(artifact.toJson())),
      );
    } on FileSystemException {
      throw LauncherException(
        '无法写入 authlib-injector 缓存，请检查磁盘空间和目录权限',
        code: 'cache_write_failed',
      );
    }
  }

  Future<void> _writeAtomically(File target, List<int> bytes) async {
    await target.parent.create(recursive: true);
    final temporary = File(
      '${target.path}.${DateTime.now().microsecondsSinceEpoch}.$pid.tmp',
    );
    try {
      await temporary.writeAsBytes(bytes, flush: true);
      if (await target.exists()) {
        await target.delete();
      }
      await temporary.rename(target.path);
    } finally {
      try {
        if (await temporary.exists()) {
          await temporary.delete();
        }
      } on FileSystemException {
        // Best-effort cleanup; the original write error is more useful.
      }
    }
  }

  Future<bool> _fileMatchesSha256(File file, String expectedSha256) async {
    try {
      if (!await file.exists() || await file.length() > maxJarBytes) {
        return false;
      }
      final bytes = await file.readAsBytes();
      return sha256.convert(bytes).toString() == expectedSha256;
    } on FileSystemException {
      return false;
    }
  }

  Future<T> _guardNetwork<T>(Future<T> Function() request) async {
    try {
      return await request().timeout(requestTimeout);
    } on TimeoutException {
      throw _networkException();
    } on http.ClientException {
      throw _networkException();
    } on IOException {
      throw _networkException();
    }
  }
}

class _AuthlibArtifact {
  const _AuthlibArtifact({
    required this.version,
    required this.downloadUri,
    required this.sha256,
  });

  factory _AuthlibArtifact.fromJson(Map<String, dynamic> json) {
    final version = _nonEmptyString(json['version']);
    final downloadUrl = _nonEmptyString(json['download_url']);
    final checksums = json['checksums'];
    final rawSha256 = checksums is Map
        ? _nonEmptyString(checksums['sha256'])
        : null;
    if (version == null ||
        downloadUrl == null ||
        rawSha256 == null ||
        !_sha256Pattern.hasMatch(rawSha256)) {
      throw const FormatException('authlib-injector 元数据缺少必要字段');
    }

    final downloadUri = Uri.tryParse(downloadUrl);
    if (downloadUri == null ||
        downloadUri.scheme.toLowerCase() != 'https' ||
        downloadUri.host.isEmpty ||
        downloadUri.userInfo.isNotEmpty) {
      throw const FormatException('authlib-injector 下载地址不是安全的 HTTPS 地址');
    }

    return _AuthlibArtifact(
      version: version,
      downloadUri: downloadUri,
      sha256: rawSha256.toLowerCase(),
    );
  }

  final String version;
  final Uri downloadUri;
  final String sha256;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'version': version,
    'download_url': downloadUri.toString(),
    'checksums': <String, dynamic>{'sha256': sha256},
  };
}

String? _nonEmptyString(Object? value) {
  if (value is String && value.trim().isNotEmpty) {
    return value.trim();
  }
  return null;
}
