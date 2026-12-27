// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dopllon/src/models/models.dart';
import 'package:dopllon/src/services/auth/auth_models.dart';
import 'package:dopllon/src/services/auth/authlib_injector.dart';
import 'package:dopllon/src/services/auth/microsoft_auth_service.dart';
import 'package:dopllon/src/services/auth/token_vault.dart';
import 'package:dopllon/src/services/auth/yggdrasil_auth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

const String _msClientId = 'unit-test-microsoft-client-id';
const String _minecraftUuid = '0123456789abcdef0123456789abcdef';
const String _otherUuid = 'fedcba9876543210fedcba9876543210';
const String _xuid = 'test-xuid-2535400000000001';
const String _msAccessToken = 'test-ms-access-token';
const String _msRefreshToken = 'test-ms-refresh-token';
const String _mcAccessToken = 'test-minecraft-access-token';
const String _xblToken = 'test-xbox-live-token';
const String _xstsToken = 'test-xsts-token';
const String _testDeviceCode = 'test-device-code';
const String _testUserCode = 'TEST-CODE';
const String _loginBase = 'https://login.microsoftonline.com/consumers';
const String _xblUrl = 'https://user.auth.xboxlive.com/user/authenticate';
const String _xstsUrl = 'https://xsts.auth.xboxlive.com/xsts/authorize';
const String _mcLoginUrl =
    'https://api.minecraftservices.com/authentication/login_with_xbox';
const String _mcProfileUrl =
    'https://api.minecraftservices.com/minecraft/profile';
const String _skinSiteRoot = 'https://skin.example.test/api';
const String _yggAccessToken = 'test-yggdrasil-access-token';
const String _yggClientToken = 'test-yggdrasil-client-token';
const String _yggPassword = 'fake-yggdrasil-password-for-tests';
const String _yggMetadataUrl = 'https://mock.test/authlib/latest.json';
const String _yggJarUrl = 'https://mock.test/authlib/authlib-injector.jar';

const MicrosoftDeviceCodeInfo _deviceCodeInfo = MicrosoftDeviceCodeInfo(
  deviceCode: _testDeviceCode,
  userCode: _testUserCode,
  verificationUri: 'https://example.test/device',
  expiresIn: 900,
  interval: 1,
  message: '请在浏览器中完成测试授权',
);

http.Response _jsonResponse(Object body, {int status = 200}) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: const <String, String>{
      'content-type': 'application/json; charset=utf-8',
    },
  );
}

Map<String, dynamic> _jsonRequest(http.Request request) {
  final decoded = jsonDecode(utf8.decode(request.bodyBytes));
  return (decoded as Map).cast<String, dynamic>();
}

String? _header(http.Request request, String name) {
  final wanted = name.toLowerCase();
  for (final entry in request.headers.entries) {
    if (entry.key.toLowerCase() == wanted) {
      return entry.value;
    }
  }
  return null;
}

void _expectXboxHeaders(http.Request request) {
  expect(_header(request, 'content-type'), startsWith('application/json'));
  expect(_header(request, 'accept'), 'application/json');
  expect(_header(request, 'x-xbl-contract-version'), '1');
}

http.Response _xblSuccess({String token = _xblToken, String uhs = _xuid}) {
  return _jsonResponse(<String, dynamic>{
    'Token': token,
    'DisplayClaims': <String, dynamic>{
      'xui': <Map<String, dynamic>>[
        <String, dynamic>{'uhs': uhs},
      ],
    },
  });
}

http.Response _xstsSuccess({String token = _xstsToken, String uhs = _xuid}) {
  return _xblSuccess(token: token, uhs: uhs);
}

http.Response _msTokenSuccess({
  String accessToken = _msAccessToken,
  String refreshToken = _msRefreshToken,
  int expiresIn = 3600,
}) {
  return _jsonResponse(<String, dynamic>{
    'access_token': accessToken,
    'refresh_token': refreshToken,
    'expires_in': expiresIn,
    'token_type': 'Bearer',
  });
}

http.Response _mcLoginSuccess({
  String accessToken = _mcAccessToken,
  int expiresIn = 3600,
}) {
  return _jsonResponse(<String, dynamic>{
    'access_token': accessToken,
    'expires_in': expiresIn,
  });
}

AccountRecord _microsoftAccount({String name = 'Steve'}) {
  return AccountRecord(
    id: 'microsoft:$_minecraftUuid',
    name: name,
    uuid: hyphenateUuid(_minecraftUuid),
    compactUuid: _minecraftUuid,
    kind: AccountKind.microsoft,
    createdAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
  );
}

String _skinSiteId(String apiRoot, String compactUuid) {
  final uri = Uri.parse(apiRoot);
  return 'skinSite:${uri.host}${uri.path}:$compactUuid';
}

AccountRecord _yggdrasilAccount({
  String name = 'Steve',
  String apiRoot = _skinSiteRoot,
  String compactUuid = _minecraftUuid,
}) {
  return AccountRecord(
    id: _skinSiteId(apiRoot, compactUuid),
    name: name,
    uuid: hyphenateUuid(compactUuid),
    compactUuid: compactUuid,
    kind: AccountKind.skinSite,
    createdAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
    skinSiteApiRoot: apiRoot,
  );
}

Future<Directory> _tempDirectory() async {
  final directory = await Directory.systemTemp.createTemp('dopllon_auth_test_');
  addTearDown(() async {
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });
  return directory;
}

Matcher _throwsLauncher(String code, {String? messageContains}) {
  var matcher = isA<LauncherException>().having(
    (error) => error.code,
    'code',
    code,
  );
  if (messageContains != null) {
    matcher = matcher.having(
      (error) => error.message,
      'message',
      contains(messageContains),
    );
  }
  return throwsA(matcher);
}

void main() {
  group('auth models and UUID helpers', () {
    test('LaunchCredentials provides sensible defaults', () {
      const credentials = LaunchCredentials();
      expect(credentials.accessToken, isEmpty);
      expect(credentials.userType, 'msa');
      expect(credentials.xuid, isEmpty);
      expect(credentials.jvmArgs, isEmpty);
    });

    test('MicrosoftDeviceCodeInfo parses defaults and optional fields', () {
      final basic = MicrosoftDeviceCodeInfo.fromJson(<String, dynamic>{
        'device_code': 'device',
        'user_code': 'USER',
        'verification_uri': 'https://example.test/device',
        'expires_in': 900,
        'message': '登录提示',
      });
      expect(basic.interval, 5);
      expect(basic.expiresIn, 900);
      expect(basic.message, '登录提示');
      expect(basic.verificationUriComplete, isNull);

      final complete = MicrosoftDeviceCodeInfo.fromJson(<String, dynamic>{
        'device_code': 'device-2',
        'user_code': 'USER-2',
        'verification_uri': 'https://example.test/device',
        'verification_uri_complete': 'https://example.test/device?code=USER-2',
        'expires_in': '600',
        'interval': 7,
      });
      expect(complete.interval, 7);
      expect(complete.expiresIn, 600);
      expect(
        complete.verificationUriComplete,
        'https://example.test/device?code=USER-2',
      );
      expect(complete.message, contains('USER-2'));
    });

    test('MicrosoftDeviceCodeInfo rejects incomplete responses', () {
      expect(
        () => MicrosoftDeviceCodeInfo.fromJson(<String, dynamic>{}),
        throwsFormatException,
      );
      expect(
        () => MicrosoftDeviceCodeInfo.fromJson(<String, dynamic>{
          'device_code': 'device',
          'user_code': 'USER',
          'verification_uri': 'https://example.test/device',
          'expires_in': 0,
        }),
        throwsFormatException,
      );
      expect(
        () => MicrosoftDeviceCodeInfo.fromJson(<String, dynamic>{
          'device_code': 'device',
          'user_code': 'USER',
          'verification_uri': 'https://example.test/device',
          'expires_in': 900,
          'interval': -1,
        }),
        throwsFormatException,
      );
    });

    test('UUID helpers validate and round-trip canonical values', () {
      expect(
        hyphenateUuid(_minecraftUuid),
        '01234567-89ab-cdef-0123-456789abcdef',
      );
      expect(
        hyphenateUuid(_minecraftUuid.toUpperCase()),
        '01234567-89ab-cdef-0123-456789abcdef',
      );
      expect(
        compactUuid('01234567-89AB-CDEF-0123-456789ABCDEF'),
        _minecraftUuid,
      );
      expect(() => hyphenateUuid('not-a-uuid'), throwsFormatException);
      expect(() => compactUuid('not-a-uuid'), throwsFormatException);
    });
  });

  group('MicrosoftAuthService', () {
    test('requestDeviceCode validates the client id and sends the device-code form', () async {
      var calls = 0;
      final guarded = MicrosoftAuthService(
        client: MockClient((request) async {
          calls++;
          return _jsonResponse(<String, dynamic>{});
        }),
        vault: MemoryTokenVault(),
      );

      await expectLater(
        guarded.requestDeviceCode(clientId: '   '),
        _throwsLauncher(
          'microsoft_client_id_missing',
          messageContains: '尚未配置 Microsoft 应用 ID',
        ),
      );
      await expectLater(
        guarded.awaitLogin(clientId: '', code: _deviceCodeInfo),
        _throwsLauncher('microsoft_client_id_missing'),
      );
      await expectLater(
        guarded.credentialsForLaunch(_microsoftAccount(), clientId: '  '),
        _throwsLauncher('microsoft_client_id_missing'),
      );
      expect(calls, 0);

      final service = MicrosoftAuthService(
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.toString(), '$_loginBase/oauth2/v2.0/devicecode');
          expect(
            _header(request, 'content-type'),
            startsWith('application/x-www-form-urlencoded'),
          );
          expect(request.bodyFields, <String, String>{
            'client_id': _msClientId,
            'scope': 'XboxLive.signin offline_access',
          });
          return _jsonResponse(<String, dynamic>{
            'device_code': 'new-device-code',
            'user_code': 'NEW-CODE',
            'verification_uri': 'https://microsoft.com/devicelogin',
            'verification_uri_complete':
                'https://microsoft.com/devicelogin?code=NEW-CODE',
            'expires_in': 600,
            'interval': 2,
            'message': '设备码登录测试提示',
          });
        }),
        vault: MemoryTokenVault(),
      );
      final info = await service.requestDeviceCode(
        clientId: '  $_msClientId  ',
      );
      expect(info.deviceCode, 'new-device-code');
      expect(info.userCode, 'NEW-CODE');
      expect(info.verificationUri, 'https://microsoft.com/devicelogin');
      expect(info.interval, 2);
      expect(info.expiresIn, 600);
      expect(info.message, '设备码登录测试提示');
      expect(
        info.verificationUriComplete,
        'https://microsoft.com/devicelogin?code=NEW-CODE',
      );
    });

    test('completes the full flow, keeps tokens only in the vault, and reuses a fresh session', () async {
      final vault = MemoryTokenVault();
      final requests = <http.Request>[];
      final tokenRequests = <http.Request>[];
      final statuses = <String>[];
      final sleeps = <Duration>[];
      final client = MockClient((request) async {
        requests.add(request);
        final url = request.url.toString();
        if (url == '$_loginBase/oauth2/v2.0/devicecode') {
          return _jsonResponse(<String, dynamic>{
            'device_code': 'flow-device-code',
            'user_code': 'FLOW-CODE',
            'verification_uri': 'https://microsoft.com/devicelogin',
            'expires_in': 900,
            'interval': 1,
            'message': '设备码登录测试提示',
          });
        }
        if (url == '$_loginBase/oauth2/v2.0/token') {
          tokenRequests.add(request);
          expect(request.method, 'POST');
          expect(
            _header(request, 'content-type'),
            startsWith('application/x-www-form-urlencoded'),
          );
          expect(request.bodyFields['grant_type'], isNot('refresh_token'));
          expect(
            request.bodyFields['grant_type'],
            'urn:ietf:params:oauth:grant-type:device_code',
          );
          expect(request.bodyFields['client_id'], _msClientId);
          expect(request.bodyFields['device_code'], 'flow-device-code');
          if (tokenRequests.length == 1) {
            return _jsonResponse(<String, dynamic>{
              'error': 'authorization_pending',
            }, status: 400);
          }
          if (tokenRequests.length == 2) {
            return _jsonResponse(<String, dynamic>{
              'error': 'slow_down',
            }, status: 400);
          }
          expect(tokenRequests.length, 3);
          return _msTokenSuccess();
        }
        if (url == _xblUrl) {
          expect(request.method, 'POST');
          _expectXboxHeaders(request);
          expect(_jsonRequest(request), <String, dynamic>{
            'Properties': <String, dynamic>{
              'AuthMethod': 'RPS',
              'SiteName': 'user.auth.xboxlive.com',
              'RpsTicket': 'd=$_msAccessToken',
            },
            'RelyingParty': 'http://auth.xboxlive.com',
            'TokenType': 'JWT',
          });
          return _xblSuccess();
        }
        if (url == _xstsUrl) {
          expect(request.method, 'POST');
          _expectXboxHeaders(request);
          expect(_jsonRequest(request), <String, dynamic>{
            'Properties': <String, dynamic>{
              'SandboxId': 'RETAIL',
              'UserTokens': <String>[_xblToken],
            },
            'RelyingParty': 'rp://api.minecraftservices.com/',
            'TokenType': 'JWT',
          });
          return _xstsSuccess();
        }
        if (url == _mcLoginUrl) {
          expect(request.method, 'POST');
          expect(_jsonRequest(request), <String, dynamic>{
            'identityToken': 'XBL3.0 x=$_xuid;$_xstsToken',
          });
          return _mcLoginSuccess();
        }
        if (url == _mcProfileUrl) {
          expect(request.method, 'GET');
          expect(_header(request, 'authorization'), 'Bearer $_mcAccessToken');
          return _jsonResponse(<String, dynamic>{
            'id': _minecraftUuid,
            'name': 'Steve',
          });
        }
        fail('Unexpected Microsoft request: $url');
      });
      final service = MicrosoftAuthService(
        client: client,
        vault: vault,
        sleep: (duration) async {
          sleeps.add(duration);
        },
      );

      final code = await service.requestDeviceCode(clientId: _msClientId);
      final account = await service.awaitLogin(
        clientId: _msClientId,
        code: code,
        onStatus: statuses.add,
      );

      expect(account.id, 'microsoft:$_minecraftUuid');
      expect(account.name, 'Steve');
      expect(account.compactUuid, _minecraftUuid);
      expect(account.uuid, '01234567-89ab-cdef-0123-456789abcdef');
      expect(account.kind, AccountKind.microsoft);
      expect(account.skinSiteApiRoot, isNull);
      expect(statuses, <String>[
        '正在等待浏览器授权…',
        '正在验证 Xbox Live…',
        '正在获取 Minecraft 档案…',
      ]);
      expect(sleeps, <Duration>[
        const Duration(seconds: 1),
        const Duration(seconds: 6),
      ]);

      final accountJson = account.toJson();
      expect(accountJson.keys.toSet(), <String>{
        'id',
        'name',
        'uuid',
        'compactUuid',
        'kind',
        'createdAt',
      });
      final encodedAccount = jsonEncode(accountJson);
      for (final secret in <String>[
        _msAccessToken,
        _msRefreshToken,
        _mcAccessToken,
        _xblToken,
        _xstsToken,
      ]) {
        expect(encodedAccount, isNot(contains(secret)));
      }

      final stateKey = MicrosoftAuthService.vaultKeyFor(account);
      expect(vault.values.keys.toList(), <String>[stateKey]);
      final rawState = await vault.read(stateKey);
      expect(rawState, isNotNull);
      final state = jsonDecode(rawState!) as Map<String, dynamic>;
      expect(state['refreshToken'], _msRefreshToken);
      expect(state['msAccessToken'], _msAccessToken);
      expect(state['mcAccessToken'], _mcAccessToken);
      expect(state['xuid'], _xuid);
      expect(state['msAccessExpiresAt'], isA<String>());
      final mcExpiresAt = DateTime.parse(state['mcExpiresAt'] as String);
      expect(
        mcExpiresAt.isAfter(
          DateTime.now().toUtc().add(const Duration(minutes: 2)),
        ),
        isTrue,
      );

      final requestsBeforeLaunch = requests.length;
      final credentials = await service.credentialsForLaunch(
        account,
        clientId: _msClientId,
      );
      expect(requests.length, requestsBeforeLaunch);
      expect(credentials.accessToken, _mcAccessToken);
      expect(credentials.userType, 'msa');
      expect(credentials.xuid, _xuid);
      expect(credentials.jvmArgs, isEmpty);

      await service.signOut(account);
      expect(vault.values, isEmpty);
      expect(requests.length, requestsBeforeLaunch);
      await expectLater(
        service.credentialsForLaunch(account, clientId: _msClientId),
        _throwsLauncher('auth_required', messageContains: '重新登录 Microsoft 账户'),
      );
      expect(requests.length, requestsBeforeLaunch);
    });

    test('maps XSTS XErr responses to stable user-facing errors', () async {
      const cases = <int, String>{
        2148916233: 'xbox_no_account',
        2148916238: 'xbox_child_account',
        2148916235: 'xbox_region',
        2148916999: 'xbox_error',
      };
      for (final entry in cases.entries) {
        final vault = MemoryTokenVault();
        final client = MockClient((request) async {
          final url = request.url.toString();
          if (url == '$_loginBase/oauth2/v2.0/token') {
            return _msTokenSuccess();
          }
          if (url == _xblUrl) {
            return _xblSuccess();
          }
          if (url == _xstsUrl) {
            return _jsonResponse(<String, dynamic>{
              'XErr': entry.key,
            }, status: 401);
          }
          fail('Unexpected Microsoft request after XSTS failure: $url');
        });
        final service = MicrosoftAuthService(
          client: client,
          vault: vault,
          sleep: (duration) async =>
              fail('Unexpected polling sleep: $duration'),
        );

        await expectLater(
          service.awaitLogin(clientId: _msClientId, code: _deviceCodeInfo),
          _throwsLauncher(entry.value),
        );
        expect(vault.values, isEmpty);
      }
    });

    test(
      'reports profile 404 as Minecraft not owned without saving state',
      () async {
        final vault = MemoryTokenVault();
        var profileRequested = false;
        final client = MockClient((request) async {
          final url = request.url.toString();
          if (url == '$_loginBase/oauth2/v2.0/token') {
            return _msTokenSuccess();
          }
          if (url == _xblUrl) {
            return _xblSuccess();
          }
          if (url == _xstsUrl) {
            return _xstsSuccess();
          }
          if (url == _mcLoginUrl) {
            return _mcLoginSuccess();
          }
          if (url == _mcProfileUrl) {
            profileRequested = true;
            return _jsonResponse(<String, dynamic>{
              'error': 'NOT_FOUND',
            }, status: 404);
          }
          fail('Unexpected Microsoft request: $url');
        });
        final service = MicrosoftAuthService(
          client: client,
          vault: vault,
          sleep: (duration) async =>
              fail('Unexpected polling sleep: $duration'),
        );

        await expectLater(
          service.awaitLogin(clientId: _msClientId, code: _deviceCodeInfo),
          _throwsLauncher(
            'minecraft_not_owned',
            messageContains: '没有购买 Minecraft: Java Edition',
          ),
        );
        expect(profileRequested, isTrue);
        expect(vault.values, isEmpty);
      },
    );

    test('maps terminal polling errors without sleeping', () async {
      const cases = <String, String>{
        'expired_token': 'auth_expired',
        'authorization_declined': 'auth_declined',
      };
      for (final entry in cases.entries) {
        final client = MockClient((request) async {
          expect(request.url.toString(), '$_loginBase/oauth2/v2.0/token');
          return _jsonResponse(<String, dynamic>{
            'error': entry.key,
          }, status: 400);
        });
        final service = MicrosoftAuthService(
          client: client,
          vault: MemoryTokenVault(),
          sleep: (duration) async =>
              fail('Unexpected polling sleep: $duration'),
        );
        await expectLater(
          service.awaitLogin(clientId: _msClientId, code: _deviceCodeInfo),
          _throwsLauncher(entry.value),
        );
      }
    });

    test('cancellation after the polling wait stops the flow', () async {
      var cancelled = false;
      var tokenCalls = 0;
      final client = MockClient((request) async {
        tokenCalls++;
        expect(request.url.toString(), '$_loginBase/oauth2/v2.0/token');
        return _jsonResponse(<String, dynamic>{
          'error': 'authorization_pending',
        }, status: 400);
      });
      final service = MicrosoftAuthService(
        client: client,
        vault: MemoryTokenVault(),
        sleep: (duration) async {
          expect(duration, const Duration(seconds: 1));
          cancelled = true;
        },
      );

      await expectLater(
        service.awaitLogin(
          clientId: _msClientId,
          code: _deviceCodeInfo,
          isCancelled: () => cancelled,
        ),
        _throwsLauncher('auth_cancelled', messageContains: '取消'),
      );
      expect(tokenCalls, 1);
    });

    test(
      'refreshes an expired Minecraft token and rotates vault state',
      () async {
        final vault = MemoryTokenVault();
        final account = _microsoftAccount();
        final stateKey = MicrosoftAuthService.vaultKeyFor(account);
        const oldRefreshToken = 'test-old-refresh-token';
        const newMsAccessToken = 'test-refreshed-ms-access-token';
        const newRefreshToken = 'test-rotated-refresh-token';
        const newXstsToken = 'test-refreshed-xsts-token';
        const newXuid = 'test-refreshed-xuid';
        const newMcAccessToken = 'test-refreshed-minecraft-token';
        final oldExpiry = DateTime.now()
            .toUtc()
            .subtract(const Duration(minutes: 5))
            .toIso8601String();
        await vault.write(
          stateKey,
          jsonEncode(<String, dynamic>{
            'refreshToken': oldRefreshToken,
            'msAccessToken': 'test-old-ms-access-token',
            'msAccessExpiresAt': oldExpiry,
            'mcAccessToken': 'test-old-minecraft-token',
            'mcExpiresAt': oldExpiry,
            'xuid': 'test-old-xuid',
          }),
        );
        final accountBefore = account.toJson();
        final requests = <http.Request>[];
        final client = MockClient((request) async {
          requests.add(request);
          final url = request.url.toString();
          if (url == '$_loginBase/oauth2/v2.0/token') {
            expect(request.method, 'POST');
            expect(request.bodyFields, <String, String>{
              'grant_type': 'refresh_token',
              'client_id': _msClientId,
              'refresh_token': oldRefreshToken,
              'scope': 'XboxLive.signin offline_access',
            });
            return _msTokenSuccess(
              accessToken: newMsAccessToken,
              refreshToken: newRefreshToken,
            );
          }
          if (url == _xblUrl) {
            _expectXboxHeaders(request);
            expect(
              (_jsonRequest(request)['Properties'] as Map)['RpsTicket'],
              'd=$newMsAccessToken',
            );
            return _xblSuccess();
          }
          if (url == _xstsUrl) {
            _expectXboxHeaders(request);
            return _xstsSuccess(token: newXstsToken, uhs: newXuid);
          }
          if (url == _mcLoginUrl) {
            expect(_jsonRequest(request), <String, dynamic>{
              'identityToken': 'XBL3.0 x=$newXuid;$newXstsToken',
            });
            return _mcLoginSuccess(accessToken: newMcAccessToken);
          }
          if (url == _mcProfileUrl) {
            fail('The refresh path must not fetch the profile');
          }
          fail('Unexpected Microsoft refresh request: $url');
        });
        final service = MicrosoftAuthService(
          client: client,
          vault: vault,
          sleep: (duration) async =>
              fail('Unexpected polling sleep: $duration'),
        );

        final credentials = await service.credentialsForLaunch(
          account,
          clientId: _msClientId,
        );
        expect(
          requests.map((request) => request.url.toString()).toList(),
          <String>[
            '$_loginBase/oauth2/v2.0/token',
            _xblUrl,
            _xstsUrl,
            _mcLoginUrl,
          ],
        );
        expect(credentials.accessToken, newMcAccessToken);
        expect(credentials.userType, 'msa');
        expect(credentials.xuid, newXuid);
        expect(credentials.jvmArgs, isEmpty);
        expect(account.toJson(), accountBefore);

        final rawState = await vault.read(stateKey);
        expect(rawState, isNotNull);
        expect(rawState, isNot(contains(oldRefreshToken)));
        expect(rawState, isNot(contains('test-old-minecraft-token')));
        final state = jsonDecode(rawState!) as Map<String, dynamic>;
        expect(state['refreshToken'], newRefreshToken);
        expect(state['msAccessToken'], newMsAccessToken);
        expect(state['mcAccessToken'], newMcAccessToken);
        expect(state['xuid'], newXuid);
        expect(
          DateTime.parse(state['mcExpiresAt'] as String)
              .isAfter(DateTime.now().toUtc().add(const Duration(minutes: 2))),
          isTrue,
        );

        final requestCount = requests.length;
        final secondCredentials = await service.credentialsForLaunch(
          account,
          clientId: _msClientId,
        );
        expect(secondCredentials.accessToken, newMcAccessToken);
        expect(requests.length, requestCount);
      },
    );

    test(
      'invalid_grant clears stale state and never leaks the refresh token',
      () async {
        final vault = MemoryTokenVault();
        final account = _microsoftAccount();
        final stateKey = MicrosoftAuthService.vaultKeyFor(account);
        const oldRefreshToken = 'test-revoked-refresh-token';
        final oldExpiry = DateTime.now()
            .toUtc()
            .subtract(const Duration(minutes: 5))
            .toIso8601String();
        await vault.write(
          stateKey,
          jsonEncode(<String, dynamic>{
            'refreshToken': oldRefreshToken,
            'msAccessToken': 'test-old-ms-access-token',
            'mcAccessToken': 'test-old-minecraft-token',
            'mcExpiresAt': oldExpiry,
            'xuid': 'test-old-xuid',
          }),
        );
        var requestCount = 0;
        final client = MockClient((request) async {
          requestCount++;
          expect(request.url.toString(), '$_loginBase/oauth2/v2.0/token');
          return _jsonResponse(<String, dynamic>{
            'error': 'invalid_grant',
            'error_description':
                'The refresh token $oldRefreshToken was revoked',
          }, status: 400);
        });
        final service = MicrosoftAuthService(client: client, vault: vault);

        LauncherException? caught;
        try {
          await service.credentialsForLaunch(account, clientId: _msClientId);
        } on LauncherException catch (error) {
          caught = error;
        }
        expect(caught, isNotNull);
        expect(caught!.code, 'auth_required');
        expect(caught.message, contains('重新登录 Microsoft 账户'));
        expect(caught.message, isNot(contains(oldRefreshToken)));
        expect(caught.toString(), isNot(contains(oldRefreshToken)));
        expect(requestCount, 1);
        expect(vault.values, isEmpty);
      },
    );

    test('maps transport failures to network_error', () async {
      final service = MicrosoftAuthService(
        client: MockClient((request) async {
          throw http.ClientException('offline', request.url);
        }),
        vault: MemoryTokenVault(),
      );
      await expectLater(
        service.requestDeviceCode(clientId: _msClientId),
        _throwsLauncher('network_error', messageContains: '检查网络'),
      );
    });
  });

  group('normalizeYggdrasilApiRoot', () {
    test('canonicalizes HTTPS roots and removes trailing slashes', () {
      expect(
        normalizeYggdrasilApiRoot('  https://Skin.Example.test/api///  '),
        'https://skin.example.test/api',
      );
      expect(
        normalizeYggdrasilApiRoot('https://skin.example.test/'),
        'https://skin.example.test',
      );
      expect(
        normalizeYggdrasilApiRoot('https://skin.example.test'),
        'https://skin.example.test',
      );
      expect(
        normalizeYggdrasilApiRoot('https://skin.example.test:8443/api'),
        'https://skin.example.test:8443/api',
      );
    });

    test('rejects non-HTTPS, malformed and ambiguous roots', () {
      const invalidRoots = <String>[
        '',
        '   ',
        'http://skin.example.test/api',
        'skin.example.test/api',
        'https://',
        'https://skin example.test/api',
        'https://user:demo@skin.example.test/api',
        'https://skin.example.test/api?token=unsafe',
        'https://skin.example.test/api#fragment',
      ];
      for (final input in invalidRoots) {
        expect(
          () => normalizeYggdrasilApiRoot(input),
          _throwsLauncher('invalid_api_root'),
          reason: 'Input should be rejected: $input',
        );
      }
    });
  });

  group('YggdrasilAuthService', () {
    test(
      'signs in, chooses selectedProfile and stores tokens only in the vault',
      () async {
        final cacheDirectory = await _tempDirectory();
        final vault = MemoryTokenVault();
        var requestCount = 0;
        final client = MockClient((request) async {
          requestCount++;
          expect(request.method, 'POST');
          expect(
            request.url.toString(),
            'https://skin.example.test/api/authserver/authenticate',
          );
          expect(
            _header(request, 'content-type'),
            startsWith('application/json'),
          );
          expect(_jsonRequest(request), <String, dynamic>{
            'agent': <String, dynamic>{'name': 'Minecraft', 'version': 1},
            'username': 'steve@example.test',
            'password': _yggPassword,
            'requestUser': true,
          });
          return _jsonResponse(<String, dynamic>{
            'accessToken': _yggAccessToken,
            'clientToken': _yggClientToken,
            'selectedProfile': <String, dynamic>{
              'id': _minecraftUuid.toUpperCase(),
              'name': 'SelectedSteve',
            },
            'availableProfiles': <Map<String, dynamic>>[
              <String, dynamic>{'id': _otherUuid, 'name': 'FirstAlex'},
              <String, dynamic>{'id': _minecraftUuid, 'name': 'SelectedSteve'},
            ],
          });
        });
        final service = YggdrasilAuthService(
          client: client,
          vault: vault,
          cacheDirectory: cacheDirectory,
        );

        final account = await service.signIn(
          apiRoot: ' https://Skin.Example.test/api/ ',
          username: 'steve@example.test',
          password: _yggPassword,
        );
        expect(account.id, 'skinSite:skin.example.test/api:$_minecraftUuid');
        expect(account.name, 'SelectedSteve');
        expect(account.compactUuid, _minecraftUuid);
        expect(account.uuid, '01234567-89ab-cdef-0123-456789abcdef');
        expect(account.kind, AccountKind.skinSite);
        expect(account.skinSiteApiRoot, _skinSiteRoot);
        expect(requestCount, 1);

        final accountJson = account.toJson();
        expect(accountJson['skinSiteApiRoot'], _skinSiteRoot);
        final encodedAccount = jsonEncode(accountJson);
        expect(encodedAccount, isNot(contains(_yggAccessToken)));
        expect(encodedAccount, isNot(contains(_yggClientToken)));
        expect(encodedAccount, isNot(contains(_yggPassword)));

        final stateKey = YggdrasilAuthService.vaultKeyFor(account);
        expect(vault.values.keys.toList(), <String>[stateKey]);
        final rawState = await vault.read(stateKey);
        expect(rawState, isNotNull);
        expect(rawState, isNot(contains(_yggPassword)));
        final state = jsonDecode(rawState!) as Map<String, dynamic>;
        expect(state['accessToken'], _yggAccessToken);
        expect(state['clientToken'], _yggClientToken);
        expect(state['profileId'], _minecraftUuid);
        expect(state['profileName'], 'SelectedSteve');
      },
    );

    test(
      'falls back to the first available profile when no profile is selected',
      () async {
        final cacheDirectory = await _tempDirectory();
        final vault = MemoryTokenVault();
        final client = MockClient((request) async {
          return _jsonResponse(<String, dynamic>{
            'accessToken': _yggAccessToken,
            'clientToken': _yggClientToken,
            'availableProfiles': <Map<String, dynamic>>[
              <String, dynamic>{'id': _otherUuid, 'name': 'Alex'},
              <String, dynamic>{'id': _minecraftUuid, 'name': 'Steve'},
            ],
          });
        });
        final service = YggdrasilAuthService(
          client: client,
          vault: vault,
          cacheDirectory: cacheDirectory,
        );

        final account = await service.signIn(
          apiRoot: _skinSiteRoot,
          username: 'alex@example.test',
          password: _yggPassword,
        );
        expect(account.name, 'Alex');
        expect(account.compactUuid, _otherUuid);
        expect(account.id, 'skinSite:skin.example.test/api:$_otherUuid');
        expect(account.uuid, hyphenateUuid(_otherUuid));
        expect(vault.values, hasLength(1));
      },
    );

    test(
      'maps wrong credentials to a friendly error without storing state',
      () async {
        final cacheDirectory = await _tempDirectory();
        final vault = MemoryTokenVault();
        final client = MockClient((request) async {
          return _jsonResponse(<String, dynamic>{
            'error': 'ForbiddenOperationException',
            'errorMessage': 'Invalid credentials.',
          }, status: 403);
        });
        final service = YggdrasilAuthService(
          client: client,
          vault: vault,
          cacheDirectory: cacheDirectory,
        );

        await expectLater(
          service.signIn(
            apiRoot: _skinSiteRoot,
            username: 'steve@example.test',
            password: 'wrong-fake-password',
          ),
          _throwsLauncher('invalid_credentials', messageContains: '密码错误或账户不存在'),
        );
        expect(vault.values, isEmpty);
      },
    );

    test('requires a stored token before provisioning authlib-injector', () async {
      final cacheDirectory = await _tempDirectory();
      final account = _yggdrasilAccount();
      var networkCalls = 0;
      final client = MockClient((request) async {
        networkCalls++;
        fail(
          'No network call is expected without a stored token: ${request.url}',
        );
      });
      final service = YggdrasilAuthService(
        client: client,
        vault: MemoryTokenVault(),
        cacheDirectory: cacheDirectory,
      );

      await expectLater(
        service.credentialsForLaunch(account),
        _throwsLauncher('auth_required', messageContains: '重新登录'),
      );
      expect(networkCalls, 0);
      expect(
        await Directory(p.join(cacheDirectory.path, 'authlib-injector'))
            .exists(),
        isFalse,
      );
    });

    test('launches with the cached agent argument, then signs out', () async {
      final cacheDirectory = await _tempDirectory();
      final vault = MemoryTokenVault();
      final jarBytes = utf8.encode('fake authlib-injector jar for tests');
      final sha256Hex = sha256.convert(jarBytes).toString();
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        final url = request.url.toString();
        if (url == '$_skinSiteRoot/authserver/authenticate') {
          return _jsonResponse(<String, dynamic>{
            'accessToken': _yggAccessToken,
            'clientToken': _yggClientToken,
            'selectedProfile': <String, dynamic>{
              'id': _minecraftUuid,
              'name': 'Steve',
            },
          });
        }
        if (url == kDefaultAuthlibInjectorMetadataUrl) {
          expect(request.method, 'GET');
          return _jsonResponse(<String, dynamic>{
            'version': '1.2.8-test',
            'download_url': _yggJarUrl,
            'checksums': <String, dynamic>{'sha256': sha256Hex},
          });
        }
        if (url == _yggJarUrl) {
          expect(request.method, 'GET');
          return http.Response.bytes(
            jarBytes,
            200,
            headers: const <String, String>{
              'content-type': 'application/java-archive',
            },
          );
        }
        if (url == '$_skinSiteRoot/authserver/invalidate') {
          expect(request.method, 'POST');
          expect(_jsonRequest(request), <String, dynamic>{
            'accessToken': _yggAccessToken,
            'clientToken': _yggClientToken,
          });
          return http.Response('', 204);
        }
        fail('Unexpected Yggdrasil request: $url');
      });
      final service = YggdrasilAuthService(
        client: client,
        vault: vault,
        cacheDirectory: cacheDirectory,
      );

      final account = await service.signIn(
        apiRoot: _skinSiteRoot,
        username: 'steve@example.test',
        password: _yggPassword,
      );
      final credentials = await service.credentialsForLaunch(account);
      final jarPath = p.join(
        cacheDirectory.path,
        'authlib-injector',
        'authlib-injector.jar',
      );
      expect(credentials.accessToken, _yggAccessToken);
      expect(credentials.userType, 'mojang');
      expect(credentials.xuid, '');
      expect(credentials.jvmArgs, <String>[
        '-javaagent:$jarPath=$_skinSiteRoot',
      ]);
      expect(await File(jarPath).readAsBytes(), jarBytes);
      expect(requests.length, 3);

      final secondCredentials = await service.credentialsForLaunch(account);
      expect(secondCredentials.jvmArgs, credentials.jvmArgs);
      expect(secondCredentials.accessToken, _yggAccessToken);
      expect(requests.length, 3);

      await service.signOut(account);
      expect(requests.length, 4);
      expect(vault.values, isEmpty);
    });

    test('maps transport failures to network_error', () async {
      final cacheDirectory = await _tempDirectory();
      final client = MockClient((request) async {
        throw http.ClientException('offline', request.url);
      });
      final service = YggdrasilAuthService(
        client: client,
        vault: MemoryTokenVault(),
        cacheDirectory: cacheDirectory,
      );
      await expectLater(
        service.signIn(
          apiRoot: _skinSiteRoot,
          username: 'steve@example.test',
          password: _yggPassword,
        ),
        _throwsLauncher('network_error', messageContains: '检查网络'),
      );
    });
  });

  group('AuthlibInjectorProvisioner', () {
    test('downloads metadata and a verified JAR, then reuses the local cache offline', () async {
      final cacheDirectory = await _tempDirectory();
      final jarBytes = utf8.encode('fake authlib-injector jar for cache tests');
      final sha256Hex = sha256.convert(jarBytes).toString();
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        final url = request.url.toString();
        if (url == _yggMetadataUrl) {
          expect(request.method, 'GET');
          return _jsonResponse(<String, dynamic>{
            'version': '1.2.8-test',
            'download_url': _yggJarUrl,
            'checksums': <String, dynamic>{'sha256': sha256Hex},
          });
        }
        if (url == _yggJarUrl) {
          expect(request.method, 'GET');
          return http.Response.bytes(jarBytes, 200);
        }
        fail('Unexpected authlib request: $url');
      });
      final provisioner = AuthlibInjectorProvisioner(
        client: client,
        cacheDirectory: cacheDirectory,
        metadataUrl: _yggMetadataUrl,
      );

      final jarPath = await provisioner.ensureJar();
      final expectedPath = p.join(
        cacheDirectory.path,
        'authlib-injector',
        'authlib-injector.jar',
      );
      expect(jarPath, expectedPath);
      expect(p.isWithin(cacheDirectory.path, jarPath), isTrue);
      expect(await File(jarPath).readAsBytes(), jarBytes);
      expect(await provisioner.metadataFile.exists(), isTrue);
      expect(requests.length, 2);
      final archivedMetadata = jsonDecode(
        await provisioner.metadataFile.readAsString(),
      ) as Map<String, dynamic>;
      expect(archivedMetadata['version'], '1.2.8-test');
      expect((archivedMetadata['checksums'] as Map)['sha256'], sha256Hex);

      expect(await provisioner.ensureJar(), jarPath);
      expect(requests.length, 2);
      final offlineProvisioner = AuthlibInjectorProvisioner(
        client: MockClient((request) async {
          fail('Unexpected network call on a valid cache: ${request.url}');
        }),
        cacheDirectory: cacheDirectory,
        metadataUrl: _yggMetadataUrl,
      );
      expect(await offlineProvisioner.ensureJar(), jarPath);
      expect(requests.length, 2);
    });

    test('rejects a JAR whose SHA-256 does not match the metadata', () async {
      final cacheDirectory = await _tempDirectory();
      final jarBytes = utf8.encode('tampered authlib-injector download');
      final wrongSha256 = sha256
          .convert(utf8.encode('expected content'))
          .toString();
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        final url = request.url.toString();
        if (url == _yggMetadataUrl) {
          return _jsonResponse(<String, dynamic>{
            'version': '1.2.8-test',
            'download_url': _yggJarUrl,
            'checksums': <String, dynamic>{'sha256': wrongSha256},
          });
        }
        if (url == _yggJarUrl) {
          return http.Response.bytes(jarBytes, 200);
        }
        fail('Unexpected authlib request: $url');
      });
      final provisioner = AuthlibInjectorProvisioner(
        client: client,
        cacheDirectory: cacheDirectory,
        metadataUrl: _yggMetadataUrl,
      );

      await expectLater(
        provisioner.ensureJar(),
        _throwsLauncher(
          'authlib_checksum_mismatch',
          messageContains: 'SHA-256 不匹配',
        ),
      );
      expect(requests.length, 2);
      expect(await File(provisioner.jarPath).exists(), isFalse);
      expect(await provisioner.metadataFile.exists(), isFalse);
    });

    test('enforces HTTPS for download URLs without fetching the JAR', () async {
      final cacheDirectory = await _tempDirectory();
      final requests = <http.Request>[];
      final provisioner = AuthlibInjectorProvisioner(
        client: MockClient((request) async {
          requests.add(request);
          return _jsonResponse(<String, dynamic>{
            'version': '1.2.8-test',
            'download_url': 'http://insecure.example.test/authlib-injector.jar',
            'checksums': <String, dynamic>{
              'sha256': List<String>.filled(64, 'a').join(),
            },
          });
        }),
        cacheDirectory: cacheDirectory,
        metadataUrl: _yggMetadataUrl,
      );

      await expectLater(
        provisioner.ensureJar(),
        _throwsLauncher('invalid_response', messageContains: 'HTTPS'),
      );
      expect(requests.length, 1);
      expect(requests.single.url.toString(), _yggMetadataUrl);
      expect(await File(provisioner.jarPath).exists(), isFalse);
    });

    test('refuses downloads larger than the configured size limit', () async {
      final cacheDirectory = await _tempDirectory();
      final jarBytes = utf8.encode('1234567890');
      final sha256Hex = sha256.convert(jarBytes).toString();
      final requests = <http.Request>[];
      final provisioner = AuthlibInjectorProvisioner(
        client: MockClient((request) async {
          requests.add(request);
          final url = request.url.toString();
          if (url == _yggMetadataUrl) {
            return _jsonResponse(<String, dynamic>{
              'version': '1.2.8-test',
              'download_url': _yggJarUrl,
              'checksums': <String, dynamic>{'sha256': sha256Hex},
            });
          }
          if (url == _yggJarUrl) {
            return http.Response.bytes(jarBytes, 200);
          }
          fail('Unexpected authlib request: $url');
        }),
        cacheDirectory: cacheDirectory,
        metadataUrl: _yggMetadataUrl,
        maxJarBytes: 4,
      );

      await expectLater(
        provisioner.ensureJar(),
        _throwsLauncher('authlib_download_too_large'),
      );
      expect(requests.length, 2);
      expect(await File(provisioner.jarPath).exists(), isFalse);
    });
  });
}
