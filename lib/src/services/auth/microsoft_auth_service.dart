// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../models/models.dart';
import '../network.dart';
import 'auth_models.dart';
import 'token_vault.dart';

const String _defaultLoginBase = 'https://login.microsoftonline.com/consumers';
const String _defaultXboxLiveBase = 'https://user.auth.xboxlive.com';
const String _defaultXstsBase = 'https://xsts.auth.xboxlive.com';
const String _defaultMinecraftBase = 'https://api.minecraftservices.com';

const String _loginScope = 'XboxLive.signin offline_access';
const String _deviceCodeGrantType =
    'urn:ietf:params:oauth:grant-type:device_code';

const String _waitingForBrowserStatus = '正在等待浏览器授权…';
const String _verifyingXboxStatus = '正在验证 Xbox Live…';
const String _fetchingProfileStatus = '正在获取 Minecraft 档案…';

const Map<String, String> _formHeaders = <String, String>{
  'Content-Type': 'application/x-www-form-urlencoded',
  'Accept': 'application/json',
  'User-Agent': kDopllonUserAgent,
};

const Map<String, String> _jsonHeaders = <String, String>{
  'Content-Type': 'application/json',
  'Accept': 'application/json',
  'User-Agent': kDopllonUserAgent,
};

const Map<String, String> _xboxHeaders = <String, String>{
  'Content-Type': 'application/json',
  'Accept': 'application/json',
  'x-xbl-contract-version': '1',
  'User-Agent': kDopllonUserAgent,
};

/// Signs in with a Microsoft account and exchanges its token for a Minecraft
/// Java Edition session.
///
/// OAuth tokens are stored exclusively in the injected [TokenVault]. Returned
/// [AccountRecord] values contain only public profile information.
class MicrosoftAuthService {
  MicrosoftAuthService({
    required this.client,
    required this.vault,
    Future<void> Function(Duration)? sleep,
    String loginBase = _defaultLoginBase,
    String xboxLiveBase = _defaultXboxLiveBase,
    String xstsBase = _defaultXstsBase,
    String minecraftBase = _defaultMinecraftBase,
    this.requestTimeout = const Duration(seconds: 45),
  }) : sleep = sleep ?? _delayedSleep,
       loginBase = _trimTrailingSlashes(loginBase),
       xboxLiveBase = _trimTrailingSlashes(xboxLiveBase),
       xstsBase = _trimTrailingSlashes(xstsBase),
       minecraftBase = _trimTrailingSlashes(minecraftBase);

  static const String vaultKeyPrefix = 'dopllon.auth.microsoft.';
  static const Duration _refreshMargin = Duration(minutes: 2);

  final http.Client client;
  final TokenVault vault;

  /// Injectable for tests; must complete after at least [Duration] has passed
  /// from the caller's point of view. Production uses [Future.delayed].
  final Future<void> Function(Duration) sleep;

  final String loginBase;
  final String xboxLiveBase;
  final String xstsBase;
  final String minecraftBase;
  final Duration requestTimeout;

  static Future<void> _delayedSleep(Duration duration) =>
      Future<void>.delayed(duration);

  /// The canonical [TokenVault] key for a Microsoft account's token state.
  static String vaultKeyFor(AccountRecord account) =>
      '$vaultKeyPrefix${account.compactUuid.toLowerCase()}';

  /// Starts Microsoft's OAuth 2.0 device-code flow.
  Future<MicrosoftDeviceCodeInfo> requestDeviceCode({
    required String clientId,
  }) async {
    final normalizedClientId = _requireClientId(clientId);
    final response = await _send(
      () => client.post(
        Uri.parse('$loginBase/oauth2/v2.0/devicecode'),
        headers: _formHeaders,
        body: <String, String>{
          'client_id': normalizedClientId,
          'scope': _loginScope,
        },
      ),
    );
    final json = _tryDecodeObject(response);
    if (response.statusCode != 200) {
      final error = _nonEmptyString(json?['error'])?.toLowerCase();
      if (error == 'invalid_client' || error == 'unauthorized_client') {
        throw LauncherException(
          'Microsoft 应用 ID 无效或未启用设备码登录，请检查应用配置',
          code: 'oauth_error',
        );
      }
      if (response.statusCode >= 500) {
        throw LauncherException(
          'Microsoft 登录服务暂时不可用，请稍后重试',
          code: 'network_error',
        );
      }
      throw LauncherException(
        '无法启动 Microsoft 登录（HTTP ${response.statusCode}），请稍后重试',
        code: 'oauth_error',
      );
    }
    if (json == null) {
      throw _invalidResponse();
    }
    try {
      return MicrosoftDeviceCodeInfo.fromJson(json);
    } on FormatException {
      throw _invalidResponse();
    }
  }

  /// Polls the device-code flow to completion, then performs the Xbox Live,
  /// XSTS and Minecraft service exchanges.
  Future<AccountRecord> awaitLogin({
    required String clientId,
    required MicrosoftDeviceCodeInfo code,
    bool Function()? isCancelled,
    void Function(String status)? onStatus,
  }) async {
    final normalizedClientId = _requireClientId(clientId);

    void checkCancelled() {
      if (isCancelled?.call() ?? false) {
        throw LauncherException('已取消 Microsoft 登录', code: 'auth_cancelled');
      }
    }

    final token = await _pollForMicrosoftToken(
      clientId: normalizedClientId,
      code: code,
      checkCancelled: checkCancelled,
      onStatus: onStatus,
    );

    return _finishLogin(token: token, onStatus: onStatus);
  }

  /// Exchanges an authorization code obtained from the loopback browser flow
  /// (see [MicrosoftLoopbackAuth]) for Microsoft + Minecraft tokens. The
  /// redirect URI must be identical to the one sent to the authorization
  /// endpoint. Then completes the same Xbox Live → XSTS → Minecraft chain as
  /// [awaitLogin].
  Future<AccountRecord> loginWithAuthorizationCode({
    required String clientId,
    required String code,
    required String redirectUri,
    String? codeVerifier,
    bool Function()? isCancelled,
    void Function(String status)? onStatus,
  }) async {
    final normalizedClientId = _requireClientId(clientId);
    void checkCancelled() {
      if (isCancelled?.call() ?? false) {
        throw LauncherException('已取消 Microsoft 登录', code: 'auth_cancelled');
      }
    }

    checkCancelled();
    onStatus?.call('正在完成 Microsoft 登录…');
    final response = await _send(
      () => client.post(
        Uri.parse('$loginBase/oauth2/v2.0/token'),
        headers: _formHeaders,
        body: <String, String>{
          'grant_type': 'authorization_code',
          'client_id': normalizedClientId,
          'code': code,
          'redirect_uri': redirectUri,
          'scope': _loginScope,
          if (codeVerifier != null && codeVerifier.isNotEmpty)
            'code_verifier': codeVerifier,
        },
      ),
    );
    checkCancelled();
    final json = _tryDecodeObject(response);
    final error = _nonEmptyString(json?['error'])?.toLowerCase();
    if (response.statusCode != 200 || error != null) {
      if (error == 'invalid_grant') {
        throw LauncherException(
          'Microsoft 授权码已失效或被拒绝，请重新登录',
          code: 'auth_expired',
        );
      }
      if (error == 'access_denied' || error == 'authorization_declined') {
        throw LauncherException(
          '你已拒绝 Microsoft 账户授权，无法继续登录',
          code: 'auth_declined',
        );
      }
      if (error == 'invalid_client' || error == 'unauthorized_client') {
        throw LauncherException(
          'Microsoft 应用 ID 无效或未允许公共客户端流，请检查应用配置',
          code: 'oauth_error',
        );
      }
      if (response.statusCode >= 500) {
        throw LauncherException(
          'Microsoft 登录服务暂时不可用，请稍后重试',
          code: 'network_error',
        );
      }
      throw LauncherException(
        'Microsoft 登录未完成（HTTP ${response.statusCode}），请重新发起登录',
        code: error == null ? 'oauth_error' : 'invalid_response',
      );
    }
    final accessToken = _nonEmptyString(json?['access_token']);
    if (accessToken == null) {
      throw _invalidResponse();
    }
    final token = _MicrosoftOAuthToken(
      accessToken: accessToken,
      refreshToken: _nonEmptyString(json?['refresh_token']) ?? '',
      expiresAt: _expiryFromSeconds(_positiveIntValue(json?['expires_in'])),
    );
    return _finishLogin(token: token, onStatus: onStatus);
  }

  Future<AccountRecord> _finishLogin({
    required _MicrosoftOAuthToken token,
    void Function(String status)? onStatus,
  }) async {
    onStatus?.call(_verifyingXboxStatus);
    final xbox = await _authenticateXbox(token.accessToken);
    final minecraft = await _loginToMinecraft(xbox);

    onStatus?.call(_fetchingProfileStatus);
    final profile = await _fetchMinecraftProfile(minecraft.accessToken);
    final compact = profile.id.toLowerCase();
    final account = AccountRecord(
      id: 'microsoft:$compact',
      name: profile.name,
      uuid: hyphenateUuid(compact),
      compactUuid: compact,
      kind: AccountKind.microsoft,
      createdAt: DateTime.now(),
    );

    await _writeState(
      account,
      _MicrosoftTokenState(
        refreshToken: token.refreshToken,
        msAccessToken: token.accessToken,
        msAccessExpiresAt: token.expiresAt,
        mcAccessToken: minecraft.accessToken,
        mcExpiresAt: minecraft.expiresAt,
        xuid: xbox.xuid,
      ),
    );
    return account;
  }

  /// Returns launch credentials, refreshing the Microsoft and Minecraft tokens
  /// when the cached Minecraft token is missing or about to expire.
  Future<LaunchCredentials> credentialsForLaunch(
    AccountRecord account, {
    required String clientId,
  }) async {
    final normalizedClientId = _requireClientId(clientId);
    if (account.kind != AccountKind.microsoft) {
      throw LauncherException('该账户不是 Microsoft 账户', code: 'invalid_account');
    }

    final stored = await _readState(account);
    if (stored == null) {
      throw LauncherException('需要重新登录 Microsoft 账户', code: 'auth_required');
    }

    if (stored.hasFreshMinecraftToken(DateTime.now().toUtc())) {
      return LaunchCredentials(
        accessToken: stored.mcAccessToken,
        userType: 'msa',
        xuid: stored.xuid,
        jvmArgs: const <String>[],
      );
    }

    if (stored.refreshToken.isEmpty) {
      await _clearState(account);
      throw LauncherException('需要重新登录 Microsoft 账户', code: 'auth_required');
    }

    final refreshed = await _refreshMicrosoftToken(
      account: account,
      clientId: normalizedClientId,
      refreshToken: stored.refreshToken,
    );
    final xbox = await _authenticateXbox(refreshed.accessToken);
    final minecraft = await _loginToMinecraft(xbox);

    await _writeState(
      account,
      _MicrosoftTokenState(
        refreshToken: refreshed.refreshToken,
        msAccessToken: refreshed.accessToken,
        msAccessExpiresAt: refreshed.expiresAt,
        mcAccessToken: minecraft.accessToken,
        mcExpiresAt: minecraft.expiresAt,
        xuid: xbox.xuid,
      ),
    );
    return LaunchCredentials(
      accessToken: minecraft.accessToken,
      userType: 'msa',
      xuid: xbox.xuid,
      jvmArgs: const <String>[],
    );
  }

  /// Removes this account's token state from the vault. Best effort.
  Future<void> signOut(AccountRecord account) async {
    await _clearState(account);
  }

  Future<_MicrosoftOAuthToken> _pollForMicrosoftToken({
    required String clientId,
    required MicrosoftDeviceCodeInfo code,
    required void Function() checkCancelled,
    void Function(String status)? onStatus,
  }) async {
    checkCancelled();
    onStatus?.call(_waitingForBrowserStatus);

    var pollSeconds = code.interval < 1 ? 1 : code.interval;
    var waited = Duration.zero;
    final expiresAfter = Duration(seconds: code.expiresIn);

    while (true) {
      checkCancelled();
      if (waited >= expiresAfter) {
        throw LauncherException(
          'Microsoft 设备授权码已过期，请重新获取验证码',
          code: 'auth_expired',
        );
      }

      final response = await _send(
        () => client.post(
          Uri.parse('$loginBase/oauth2/v2.0/token'),
          headers: _formHeaders,
          body: <String, String>{
            'grant_type': _deviceCodeGrantType,
            'client_id': clientId,
            'device_code': code.deviceCode,
          },
        ),
      );
      final json = _tryDecodeObject(response);
      final error = _nonEmptyString(json?['error'])?.toLowerCase();

      if (response.statusCode == 200 && error == null) {
        final accessToken = _nonEmptyString(json?['access_token']);
        if (accessToken == null) {
          throw _invalidResponse();
        }
        checkCancelled();
        return _MicrosoftOAuthToken(
          accessToken: accessToken,
          refreshToken: _nonEmptyString(json?['refresh_token']) ?? '',
          expiresAt: _expiryFromSeconds(_positiveIntValue(json?['expires_in'])),
        );
      }

      if (error == 'authorization_pending') {
        await _sleepAndCheck(Duration(seconds: pollSeconds), checkCancelled);
        waited += Duration(seconds: pollSeconds);
        continue;
      }
      if (error == 'slow_down') {
        pollSeconds += 5;
        await _sleepAndCheck(Duration(seconds: pollSeconds), checkCancelled);
        waited += Duration(seconds: pollSeconds);
        continue;
      }
      if (error == 'expired_token' || error == 'bad_verification_code') {
        throw LauncherException(
          'Microsoft 设备授权码已过期，请重新获取验证码',
          code: 'auth_expired',
        );
      }
      if (error == 'authorization_declined' || error == 'access_denied') {
        throw LauncherException(
          '你已拒绝 Microsoft 账户授权，无法继续登录',
          code: 'auth_declined',
        );
      }
      if (error == 'invalid_client' || error == 'unauthorized_client') {
        throw LauncherException(
          'Microsoft 应用 ID 无效或未启用设备码登录，请检查应用配置',
          code: 'oauth_error',
        );
      }
      if (response.statusCode >= 500) {
        throw LauncherException(
          'Microsoft 登录服务暂时不可用，请稍后重试',
          code: 'network_error',
        );
      }
      if (response.statusCode == 429) {
        throw LauncherException(
          'Microsoft 登录请求过于频繁，请稍后重试',
          code: 'oauth_error',
        );
      }
      if (response.statusCode >= 400 && response.statusCode < 500) {
        throw LauncherException(
          'Microsoft 登录未完成（HTTP ${response.statusCode}），请重新发起登录',
          code: error == null ? 'oauth_error' : 'invalid_response',
        );
      }
      throw _invalidResponse();
    }
  }

  Future<void> _sleepAndCheck(
    Duration duration,
    void Function() checkCancelled,
  ) async {
    await sleep(duration);
    checkCancelled();
  }

  Future<_MicrosoftOAuthToken> _refreshMicrosoftToken({
    required AccountRecord account,
    required String clientId,
    required String refreshToken,
  }) async {
    final response = await _send(
      () => client.post(
        Uri.parse('$loginBase/oauth2/v2.0/token'),
        headers: _formHeaders,
        body: <String, String>{
          'grant_type': 'refresh_token',
          'client_id': clientId,
          'refresh_token': refreshToken,
          'scope': _loginScope,
        },
      ),
    );
    final json = _tryDecodeObject(response);
    final error = _nonEmptyString(json?['error'])?.toLowerCase();

    if (response.statusCode == 200 && error == null) {
      final accessToken = _nonEmptyString(json?['access_token']);
      if (accessToken == null) {
        throw _invalidResponse();
      }
      return _MicrosoftOAuthToken(
        accessToken: accessToken,
        refreshToken: _nonEmptyString(json?['refresh_token']) ?? refreshToken,
        expiresAt: _expiryFromSeconds(_positiveIntValue(json?['expires_in'])),
      );
    }

    const reauthenticationErrors = <String>{
      'invalid_grant',
      'interaction_required',
      'login_required',
      'consent_required',
      'bad_token',
    };
    final isTransientStatus =
        response.statusCode == 408 || response.statusCode == 429;
    final rejected =
        (response.statusCode >= 400 &&
            response.statusCode < 500 &&
            !isTransientStatus) ||
        (error != null && reauthenticationErrors.contains(error));
    if (rejected) {
      await _clearState(account);
      throw LauncherException('需要重新登录 Microsoft 账户', code: 'auth_required');
    }

    if (response.statusCode >= 500) {
      throw LauncherException(
        'Microsoft 登录服务暂时不可用，请稍后重试',
        code: 'network_error',
      );
    }
    throw LauncherException(
      'Microsoft 登录状态刷新失败（HTTP ${response.statusCode}），请稍后重试',
      code: 'oauth_error',
    );
  }

  Future<_XboxSession> _authenticateXbox(String msAccessToken) async {
    final xblResponse = await _send(
      () => client.post(
        Uri.parse('$xboxLiveBase/user/authenticate'),
        headers: _xboxHeaders,
        body: jsonEncode(<String, dynamic>{
          'Properties': <String, dynamic>{
            'AuthMethod': 'RPS',
            'SiteName': 'user.auth.xboxlive.com',
            'RpsTicket': 'd=$msAccessToken',
          },
          'RelyingParty': 'http://auth.xboxlive.com',
          'TokenType': 'JWT',
        }),
      ),
    );
    final xblJson = _parseXboxResponse(xblResponse);
    final xblToken = _nonEmptyString(xblJson['Token']);
    final xblUhs = _extractXuid(xblJson);
    if (xblToken == null || xblUhs == null) {
      throw _invalidResponse('Xbox Live 返回了无效的身份验证响应');
    }

    final xstsResponse = await _send(
      () => client.post(
        Uri.parse('$xstsBase/xsts/authorize'),
        headers: _xboxHeaders,
        body: jsonEncode(<String, dynamic>{
          'Properties': <String, dynamic>{
            'SandboxId': 'RETAIL',
            'UserTokens': <String>[xblToken],
          },
          'RelyingParty': 'rp://api.minecraftservices.com/',
          'TokenType': 'JWT',
        }),
      ),
    );
    final xstsJson = _parseXboxResponse(xstsResponse);
    final xstsToken = _nonEmptyString(xstsJson['Token']);
    final xuid = _extractXuid(xstsJson);
    if (xstsToken == null || xuid == null) {
      throw _invalidResponse('Xbox Live 返回了无效的 XSTS 响应');
    }
    return _XboxSession(xuid: xuid, xstsToken: xstsToken);
  }

  Map<String, dynamic> _parseXboxResponse(http.Response response) {
    final json = _tryDecodeObject(response);
    final xerr = _intValue(json?['XErr']);
    if (xerr != null) {
      _throwXboxError(xerr);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw LauncherException(
        'Xbox Live 身份验证失败（HTTP ${response.statusCode}），请稍后重试',
        code: 'invalid_response',
      );
    }
    if (json == null) {
      throw _invalidResponse();
    }
    return json;
  }

  Never _throwXboxError(int xerr) {
    switch (xerr) {
      case 2148916233:
        throw LauncherException(
          '该 Microsoft 账户尚未创建 Xbox 账户，请先前往 xbox.com 完成 Xbox 账户设置',
          code: 'xbox_no_account',
        );
      case 2148916238:
        throw LauncherException(
          '该 Microsoft 账户是未成年人账户，需要由 Microsoft 家庭管理员授权后才能登录',
          code: 'xbox_child_account',
        );
      case 2148916235:
        throw LauncherException(
          'Xbox Live 在你所在的地区不可用，请检查 Microsoft 账户的地区设置',
          code: 'xbox_region',
        );
      default:
        throw LauncherException(
          'Xbox Live 身份验证失败（错误代码：$xerr），请稍后重试',
          code: 'xbox_error',
        );
    }
  }

  String? _extractXuid(Map<String, dynamic> json) {
    final displayClaims = json['DisplayClaims'];
    if (displayClaims is! Map) {
      return null;
    }
    final xui = displayClaims['xui'];
    if (xui is! List || xui.isEmpty || xui.first is! Map) {
      return null;
    }
    final first = xui.first as Map;
    return _nonEmptyString(first['uhs']);
  }

  Future<_MinecraftToken> _loginToMinecraft(_XboxSession xbox) async {
    final response = await _send(
      () => client.post(
        Uri.parse('$minecraftBase/authentication/login_with_xbox'),
        headers: _jsonHeaders,
        body: jsonEncode(<String, dynamic>{
          'identityToken': 'XBL3.0 x=${xbox.xuid};${xbox.xstsToken}',
        }),
      ),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (response.statusCode >= 500) {
        throw LauncherException(
          'Minecraft 登录服务暂时不可用，请稍后重试',
          code: 'network_error',
        );
      }
      throw LauncherException(
        'Minecraft 登录失败（HTTP ${response.statusCode}），请稍后重试',
        code: 'minecraft_login_failed',
      );
    }
    final json = _tryDecodeObject(response);
    if (json == null) {
      throw _invalidResponse();
    }
    final accessToken = _nonEmptyString(json['access_token']);
    final expiresIn = _positiveIntValue(json['expires_in']);
    if (accessToken == null || expiresIn == null) {
      throw _invalidResponse('Minecraft 登录服务返回了无效的响应');
    }
    return _MinecraftToken(
      accessToken: accessToken,
      expiresAt: DateTime.now().toUtc().add(Duration(seconds: expiresIn)),
    );
  }

  Future<_MinecraftProfile> _fetchMinecraftProfile(String accessToken) async {
    final response = await _send(
      () => client.get(
        Uri.parse('$minecraftBase/minecraft/profile'),
        headers: <String, String>{
          'Authorization': 'Bearer $accessToken',
          'Accept': 'application/json',
          'User-Agent': kDopllonUserAgent,
        },
      ),
    );
    if (response.statusCode == 404) {
      throw LauncherException(
        '该 Microsoft 账户没有购买 Minecraft: Java Edition，无法登录',
        code: 'minecraft_not_owned',
      );
    }
    if (response.statusCode != 200) {
      if (response.statusCode >= 500) {
        throw LauncherException(
          'Minecraft 档案服务暂时不可用，请稍后重试',
          code: 'network_error',
        );
      }
      throw LauncherException(
        '无法获取 Minecraft 档案（HTTP ${response.statusCode}），请稍后重试',
        code: 'minecraft_profile_failed',
      );
    }
    final json = _tryDecodeObject(response);
    final id = _nonEmptyString(json?['id'])?.toLowerCase();
    final name = _nonEmptyString(json?['name']);
    if (id == null || !_compactUuidPattern.hasMatch(id) || name == null) {
      throw _invalidResponse('Minecraft 档案响应缺少有效的角色信息');
    }
    return _MinecraftProfile(id: id, name: name);
  }

  Future<_MicrosoftTokenState?> _readState(AccountRecord account) async {
    String? raw;
    try {
      raw = await vault.read(vaultKeyFor(account));
    } on LauncherException {
      rethrow;
    } on Exception {
      throw LauncherException(
        '无法读取安全存储中的 Microsoft 登录凭据，请稍后重试',
        code: 'vault_error',
      );
    }
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return null;
      }
      return _MicrosoftTokenState.fromJson(
        decoded.map((key, value) => MapEntry(key.toString(), value)),
      );
    } on FormatException {
      return null;
    }
  }

  Future<void> _writeState(
    AccountRecord account,
    _MicrosoftTokenState state,
  ) async {
    try {
      await vault.write(vaultKeyFor(account), jsonEncode(state.toJson()));
    } on LauncherException {
      rethrow;
    } on Exception {
      throw LauncherException(
        '无法安全保存 Microsoft 登录凭据，请稍后重试',
        code: 'vault_error',
      );
    }
  }

  Future<void> _clearState(AccountRecord account) async {
    try {
      await vault.delete(vaultKeyFor(account));
    } on Exception {
      // Signing out is best-effort; the caller must not be blocked by a
      // credential store that is already unavailable.
    }
  }

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(requestTimeout);
    } on TimeoutException {
      throw LauncherException(
        '连接 Microsoft 登录服务超时，请检查网络后重试',
        code: 'network_error',
      );
    } on http.ClientException {
      throw LauncherException(
        '连接 Microsoft 登录服务失败，请检查网络后重试',
        code: 'network_error',
      );
    } on IOException {
      throw LauncherException(
        '连接 Microsoft 登录服务失败，请检查网络后重试',
        code: 'network_error',
      );
    }
  }

  LauncherException _invalidResponse([String? message]) {
    return LauncherException(
      message ?? 'Microsoft 登录服务返回了无效的响应，请稍后重试',
      code: 'invalid_response',
    );
  }

  String _requireClientId(String clientId) {
    final normalized = clientId.trim();
    if (normalized.isEmpty) {
      throw LauncherException(
        '尚未配置 Microsoft 应用 ID，请先在设置中填写 Azure 应用（客户端）ID',
        code: 'microsoft_client_id_missing',
      );
    }
    return normalized;
  }
}

final RegExp _compactUuidPattern = RegExp(r'^[0-9a-f]{32}$');

String _trimTrailingSlashes(String value) =>
    value.trim().replaceAll(RegExp(r'/+$'), '');

String? _nonEmptyString(Object? value) {
  if (value is String && value.trim().isNotEmpty) {
    return value.trim();
  }
  return null;
}

int? _positiveIntValue(Object? value) {
  final parsed = _intValue(value);
  return parsed != null && parsed > 0 ? parsed : null;
}

int? _intValue(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value.trim());
  }
  return null;
}

DateTime? _expiryFromSeconds(int? seconds) {
  if (seconds == null) {
    return null;
  }
  return DateTime.now().toUtc().add(Duration(seconds: seconds));
}

DateTime? _dateTimeFromJson(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) {
      return parsed.toUtc();
    }
  }
  throw const FormatException('Microsoft 登录状态包含无效的时间');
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

class _MicrosoftOAuthToken {
  const _MicrosoftOAuthToken({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
  });

  final String accessToken;
  final String refreshToken;
  final DateTime? expiresAt;
}

class _MicrosoftTokenState {
  const _MicrosoftTokenState({
    required this.refreshToken,
    required this.msAccessToken,
    required this.msAccessExpiresAt,
    required this.mcAccessToken,
    required this.mcExpiresAt,
    required this.xuid,
  });

  factory _MicrosoftTokenState.fromJson(Map<String, dynamic> json) {
    return _MicrosoftTokenState(
      refreshToken: _nonEmptyString(json['refreshToken']) ?? '',
      msAccessToken: _nonEmptyString(json['msAccessToken']) ?? '',
      msAccessExpiresAt: _dateTimeFromJson(json['msAccessExpiresAt']),
      mcAccessToken: _nonEmptyString(json['mcAccessToken']) ?? '',
      mcExpiresAt: _dateTimeFromJson(json['mcExpiresAt']),
      xuid: _nonEmptyString(json['xuid']) ?? '',
    );
  }

  final String refreshToken;
  final String msAccessToken;
  final DateTime? msAccessExpiresAt;
  final String mcAccessToken;
  final DateTime? mcExpiresAt;
  final String xuid;

  bool hasFreshMinecraftToken(DateTime now) {
    final expiresAt = mcExpiresAt;
    return mcAccessToken.isNotEmpty &&
        expiresAt != null &&
        expiresAt.isAfter(now.add(MicrosoftAuthService._refreshMargin));
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'refreshToken': refreshToken,
    'msAccessToken': msAccessToken,
    if (msAccessExpiresAt != null)
      'msAccessExpiresAt': msAccessExpiresAt!.toUtc().toIso8601String(),
    'mcAccessToken': mcAccessToken,
    if (mcExpiresAt != null)
      'mcExpiresAt': mcExpiresAt!.toUtc().toIso8601String(),
    'xuid': xuid,
  };
}

class _XboxSession {
  const _XboxSession({required this.xuid, required this.xstsToken});

  final String xuid;
  final String xstsToken;
}

class _MinecraftToken {
  const _MinecraftToken({required this.accessToken, required this.expiresAt});

  final String accessToken;
  final DateTime expiresAt;
}

class _MinecraftProfile {
  const _MinecraftProfile({required this.id, required this.name});

  final String id;
  final String name;
}
