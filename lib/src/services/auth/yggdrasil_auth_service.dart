// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../models/models.dart';
import '../network.dart';
import 'auth_models.dart';
import 'authlib_injector.dart';
import 'token_vault.dart';

/// Validates and canonicalizes a Yggdrasil API root.
///
/// Only HTTPS roots are accepted. A single trailing slash is not significant,
/// so all returned roots have trailing slashes removed. Query strings,
/// fragments and embedded credentials are rejected.
String normalizeYggdrasilApiRoot(String input) {
  final trimmed = input.trim();
  final uri = Uri.tryParse(trimmed);
  if (trimmed.isEmpty ||
      trimmed.contains(RegExp(r'\s')) ||
      uri == null ||
      uri.scheme.toLowerCase() != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment) {
    throw LauncherException(
      '皮肤站点地址无效，请填写以 https:// 开头的完整地址',
      code: 'invalid_api_root',
    );
  }

  var path = uri.path;
  while (path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  final normalized = uri
      .replace(scheme: 'https', host: uri.host.toLowerCase(), path: path)
      .toString();
  return normalized.endsWith('/')
      ? normalized.substring(0, normalized.length - 1)
      : normalized;
}

/// Signs in to Yggdrasil-compatible skin sites and produces launch credentials
/// for them, including the authlib-injector agent argument.
class YggdrasilAuthService {
  YggdrasilAuthService({
    required this.client,
    required this.vault,
    required this.cacheDirectory,
    AuthlibInjectorProvisioner? provisioner,
    this.requestTimeout = const Duration(seconds: 45),
  }) : provisioner =
           provisioner ??
           AuthlibInjectorProvisioner(
             client: client,
             cacheDirectory: cacheDirectory,
             requestTimeout: requestTimeout,
           );

  static const String vaultKeyPrefix = 'dopllon.auth.yggdrasil.';

  final http.Client client;
  final TokenVault vault;
  final Directory cacheDirectory;
  final AuthlibInjectorProvisioner provisioner;
  final Duration requestTimeout;

  /// The canonical [TokenVault] key for a skin-site account's token state.
  static String vaultKeyFor(AccountRecord account) =>
      '$vaultKeyPrefix${account.id}';

  /// Authenticates with a Yggdrasil account and saves its access token in the
  /// vault. The password is sent only in this request and is never stored.
  Future<AccountRecord> signIn({
    required String apiRoot,
    required String username,
    required String password,
  }) async {
    final normalizedRoot = normalizeYggdrasilApiRoot(apiRoot);
    final normalizedUsername = username.trim();
    if (normalizedUsername.isEmpty || password.isEmpty) {
      throw LauncherException('请输入皮肤站账户的用户名和密码', code: 'missing_credentials');
    }

    final response = await _guardNetwork(
      () => client.post(
        Uri.parse('$normalizedRoot/authserver/authenticate'),
        headers: _jsonHeaders,
        body: jsonEncode(<String, dynamic>{
          'agent': <String, dynamic>{'name': 'Minecraft', 'version': 1},
          'username': normalizedUsername,
          'password': password,
          'requestUser': true,
        }),
      ),
    );
    final json = _tryDecodeObject(response);
    if (_isInvalidCredentials(response.statusCode, json)) {
      throw LauncherException('密码错误或账户不存在', code: 'invalid_credentials');
    }
    if (response.statusCode == 429) {
      throw LauncherException('皮肤站点请求过于频繁，请稍后重试', code: 'rate_limited');
    }
    if (response.statusCode >= 500) {
      throw LauncherException('皮肤站点暂时不可用，请稍后重试', code: 'server_error');
    }
    if (response.statusCode != 200) {
      throw LauncherException(
        '皮肤站点登录失败（HTTP ${response.statusCode}），请稍后重试',
        code: 'yggdrasil_login_failed',
      );
    }
    if (json == null) {
      throw _invalidResponse();
    }

    final accessToken = _nonEmptyString(json['accessToken']);
    if (accessToken == null) {
      throw _invalidResponse();
    }
    final rawClientToken = json['clientToken'];
    if (rawClientToken != null && rawClientToken is! String) {
      throw _invalidResponse();
    }
    final clientToken = rawClientToken is String ? rawClientToken.trim() : '';

    _YggdrasilProfile? profile;
    try {
      final selected = json['selectedProfile'];
      if (selected is Map) {
        profile = _YggdrasilProfile.fromJson(selected);
      } else if (selected != null) {
        throw const FormatException('selectedProfile 格式无效');
      }
      if (profile == null) {
        final available = json['availableProfiles'];
        if (available is List) {
          for (final entry in available) {
            if (entry is Map) {
              profile = _YggdrasilProfile.fromJson(entry);
              break;
            }
          }
        }
      }
    } on FormatException {
      throw _invalidResponse();
    }
    if (profile == null) {
      throw LauncherException(
        '该皮肤站点账户没有可用的 Minecraft 档案',
        code: 'profile_missing',
      );
    }

    final compact = profile.id;
    final rootUri = Uri.parse(normalizedRoot);
    final account = AccountRecord(
      id: 'skinSite:${rootUri.host}${rootUri.path}:$compact',
      name: profile.name,
      uuid: hyphenateUuid(compact),
      compactUuid: compact,
      kind: AccountKind.skinSite,
      createdAt: DateTime.now(),
      skinSiteApiRoot: normalizedRoot,
    );
    await _writeState(
      account,
      _YggdrasilTokenState(
        accessToken: accessToken,
        clientToken: clientToken,
        profileId: compact,
        profileName: profile.name,
      ),
    );
    return account;
  }

  /// Returns launch credentials for a skin-site account, provisioning the
  /// authlib-injector agent first if necessary.
  Future<LaunchCredentials> credentialsForLaunch(AccountRecord account) async {
    if (account.kind != AccountKind.skinSite) {
      throw LauncherException('该账户不是皮肤站账户', code: 'invalid_account');
    }
    final rawRoot = account.skinSiteApiRoot;
    if (rawRoot == null || rawRoot.trim().isEmpty) {
      throw LauncherException('该皮肤站账户缺少验证服务器地址，请重新登录', code: 'auth_required');
    }
    final normalizedRoot = normalizeYggdrasilApiRoot(rawRoot);
    final state = await _readState(account);
    if (state == null || state.accessToken.isEmpty) {
      throw LauncherException('需要重新登录该皮肤站账户', code: 'auth_required');
    }

    final jarPath = await provisioner.ensureJar();
    return LaunchCredentials(
      accessToken: state.accessToken,
      userType: 'mojang',
      xuid: '',
      jvmArgs: <String>['-javaagent:$jarPath=$normalizedRoot'],
    );
  }

  /// Invalidates the session at the skin site on a best-effort basis, then
  /// removes the local token state.
  Future<void> signOut(AccountRecord account) async {
    _YggdrasilTokenState? state;
    try {
      state = await _readState(account);
    } on Exception {
      state = null;
    }

    final rawRoot = account.skinSiteApiRoot;
    if (state != null &&
        state.accessToken.isNotEmpty &&
        rawRoot != null &&
        rawRoot.trim().isNotEmpty) {
      final tokenState = state;
      try {
        final normalizedRoot = normalizeYggdrasilApiRoot(rawRoot);
        await _guardNetwork(
          () => client.post(
            Uri.parse('$normalizedRoot/authserver/invalidate'),
            headers: _jsonHeaders,
            body: jsonEncode(<String, dynamic>{
              'accessToken': tokenState.accessToken,
              if (tokenState.clientToken.isNotEmpty)
                'clientToken': tokenState.clientToken,
            }),
          ),
        );
      } on Exception {
        // Sign-out still clears local state if the skin site is unavailable.
      }
    }
    await _clearState(account);
  }

  Future<_YggdrasilTokenState?> _readState(AccountRecord account) async {
    String? raw;
    try {
      raw = await vault.read(vaultKeyFor(account));
    } on LauncherException {
      rethrow;
    } on Exception {
      throw LauncherException('无法读取安全存储中的皮肤站登录凭据，请稍后重试', code: 'vault_error');
    }
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return null;
      }
      return _YggdrasilTokenState.fromJson(
        decoded.map((key, value) => MapEntry(key.toString(), value)),
      );
    } on FormatException {
      return null;
    }
  }

  Future<void> _writeState(
    AccountRecord account,
    _YggdrasilTokenState state,
  ) async {
    try {
      await vault.write(vaultKeyFor(account), jsonEncode(state.toJson()));
    } on LauncherException {
      rethrow;
    } on Exception {
      throw LauncherException('无法安全保存皮肤站登录凭据，请稍后重试', code: 'vault_error');
    }
  }

  Future<void> _clearState(AccountRecord account) async {
    try {
      await vault.delete(vaultKeyFor(account));
    } on Exception {
      // Signing out is best-effort; local state removal is the last step.
    }
  }

  Future<http.Response> _guardNetwork(
    Future<http.Response> Function() request,
  ) async {
    try {
      return await request().timeout(requestTimeout);
    } on TimeoutException {
      throw LauncherException('连接皮肤站点验证服务器超时，请检查网络后重试', code: 'network_error');
    } on http.ClientException {
      throw LauncherException('连接皮肤站点验证服务器失败，请检查网络后重试', code: 'network_error');
    } on IOException {
      throw LauncherException('连接皮肤站点验证服务器失败，请检查网络后重试', code: 'network_error');
    }
  }

  LauncherException _invalidResponse() {
    return LauncherException('皮肤站点返回了无效的登录响应，请稍后重试', code: 'invalid_response');
  }
}

const Map<String, String> _jsonHeaders = <String, String>{
  'Content-Type': 'application/json',
  'Accept': 'application/json',
  'User-Agent': kDopllonUserAgent,
};

final RegExp _compactUuidPattern = RegExp(r'^[0-9a-fA-F]{32}$');

bool _isInvalidCredentials(int statusCode, Map<String, dynamic>? json) {
  if (statusCode == 401 || statusCode == 403) {
    return true;
  }
  return _nonEmptyString(json?['error']) == 'ForbiddenOperationException';
}

String? _nonEmptyString(Object? value) {
  if (value is String && value.trim().isNotEmpty) {
    return value.trim();
  }
  return null;
}

Map<String, dynamic>? _tryDecodeObject(http.Response response) {
  try {
    final decoded = jsonDecode(
      utf8.decode(response.bodyBytes, allowMalformed: true),
    );
    if (decoded is Map) {
      return decoded.map((key, value) => MapEntry(key.toString(), value));
    }
  } on FormatException {
    return null;
  }
  return null;
}

class _YggdrasilProfile {
  const _YggdrasilProfile({required this.id, required this.name});

  factory _YggdrasilProfile.fromJson(Map<dynamic, dynamic> json) {
    final id = _nonEmptyString(json['id']);
    final name = _nonEmptyString(json['name']);
    if (id == null || name == null || !_compactUuidPattern.hasMatch(id)) {
      throw const FormatException('皮肤站档案缺少有效的 id 或 name');
    }
    return _YggdrasilProfile(id: compactUuid(id), name: name);
  }

  final String id;
  final String name;
}

class _YggdrasilTokenState {
  const _YggdrasilTokenState({
    required this.accessToken,
    required this.clientToken,
    required this.profileId,
    required this.profileName,
  });

  factory _YggdrasilTokenState.fromJson(Map<String, dynamic> json) {
    final accessToken = _nonEmptyString(json['accessToken']);
    if (accessToken == null) {
      throw const FormatException('皮肤站登录状态缺少 accessToken');
    }
    return _YggdrasilTokenState(
      accessToken: accessToken,
      clientToken: _nonEmptyString(json['clientToken']) ?? '',
      profileId: _nonEmptyString(json['profileId']) ?? '',
      profileName: _nonEmptyString(json['profileName']) ?? '',
    );
  }

  final String accessToken;
  final String clientToken;
  final String profileId;
  final String profileName;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'accessToken': accessToken,
    'clientToken': clientToken,
    'profileId': profileId,
    'profileName': profileName,
  };
}
