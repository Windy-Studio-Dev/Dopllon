// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/models.dart';
import 'download_source.dart';
import 'network.dart';

/// Read-only access to Mojang's public version metadata.
class MojangRepository {
  MojangRepository(this._client);

  static const String versionManifestUrl =
      'https://piston-meta.mojang.com/mc/game/version_manifest_v2.json';

  final http.Client _client;

  Future<VersionManifest> fetchVersionManifest({
    DownloadSource source = DownloadSource.official,
  }) async {
    final json = await _getJson(Uri.parse(source.manifestUrl));
    try {
      return VersionManifest.fromJson(json);
    } on FormatException catch (error) {
      throw LauncherException(
        '版本清单格式异常：${error.message}',
        code: 'invalid_manifest',
      );
    }
  }

  Future<Map<String, dynamic>> fetchVersionJson(
    VersionSummary version, {
    DownloadSource source = DownloadSource.official,
  }) async {
    return _getJson(_requireHttps(source.rewrite(version.url)));
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    http.Response response;
    try {
      response = await _client
          .get(
            uri,
            headers: const {
              'User-Agent': kDopllonUserAgent,
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 45));
    } on TimeoutException {
      throw LauncherException('请求超时，请检查网络后重试', code: 'network_timeout');
    } on SocketException catch (error) {
      throw LauncherException(
        '无法连接网络：${error.message}',
        code: 'network_unavailable',
      );
    } on HttpException catch (error) {
      throw LauncherException('网络请求失败：${error.message}', code: 'network_error');
    } on http.ClientException catch (error) {
      throw LauncherException('网络请求失败：${error.message}', code: 'network_error');
    }
    if (response.statusCode != 200) {
      throw LauncherException(
        '版本服务返回了异常状态（HTTP ${response.statusCode}）',
        code: 'http_${response.statusCode}',
      );
    }
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry(key.toString(), value));
      }
      throw const FormatException('根节点不是对象');
    } on FormatException catch (error) {
      throw LauncherException(
        '版本服务返回了无法解析的数据：${error.message}',
        code: 'invalid_response',
      );
    }
  }

  Uri _requireHttps(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != 'https' ||
        !uri.hasAuthority ||
        uri.host.isEmpty) {
      throw LauncherException('元数据中包含不受信任的下载地址', code: 'untrusted_url');
    }
    return uri;
  }
}
