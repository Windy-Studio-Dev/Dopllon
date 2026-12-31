// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'dart:convert';
import 'dart:io';

import 'package:dopllon/src/models/models.dart';
import 'package:dopllon/src/services/auth/microsoft_loopback_auth.dart';
import 'package:dopllon/src/services/auth/token_vault.dart';
import 'package:dopllon/src/services/auth/microsoft_auth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Loopback tests run against a real local HTTP listener on 127.0.0.1.
void main() {
  group('MicrosoftLoopbackAuth', () {
    test(
      'authorize builds an OAuth authorize URL with PKCE and receives a code',
      () async {
        Uri? opened;
        final auth = MicrosoftLoopbackAuth(
          authorizeUrl: 'https://example.invalid/oauth/authorize',
          openBrowser: (uri) async {
            opened = uri;
            // Simulate the user completing sign-in in the browser: hit the
            // loopback callback with the same state that was sent to authorize.
            final client = HttpClient();
            final request = await client.getUrl(
              Uri.parse('${uri.queryParameters['redirect_uri']}'),
            );
            final state = uri.queryParameters['state']!;
            final response = await request.close();
            await response.drain<void>();
            client.close();
            // The real state is in the URL; send it back.
            final callback = Uri.parse(uri.queryParameters['redirect_uri']!)
                .replace(
                  queryParameters: {'code': 'auth-code-123', 'state': state},
                );
            final client2 = HttpClient();
            final second = await client2.getUrl(callback);
            final r2 = await second.close();
            await r2.drain<void>();
            client2.close();
          },
        );
        final result = await auth.authorize(clientId: 'client-123');
        expect(opened, isNotNull);
        expect(opened!.host, 'example.invalid');
        expect(opened!.queryParameters['response_type'], 'code');
        expect(opened!.queryParameters['client_id'], 'client-123');
        expect(opened!.queryParameters['code_challenge_method'], 'S256');
        expect(opened!.queryParameters['state'], isNotEmpty);
        expect(opened!.queryParameters['code_challenge'], isNotEmpty);
        expect(opened!.queryParameters['scope'], contains('XboxLive.signin'));
        expect(result.code, 'auth-code-123');
        expect(result.redirectUri, startsWith('http://localhost:'));
        // The built-in public client is registered for the root callback
        // path; `/auth/callback` makes Microsoft answer invalid_request.
        expect(Uri.parse(result.redirectUri).path, '/');
        expect(result.codeVerifier, isNotEmpty);
      },
    );

    test(
      'rejects callback with a mismatched state and keeps waiting',
      () async {
        var openedCalls = 0;
        late Uri openedUri;
        final auth = MicrosoftLoopbackAuth(
          authorizeUrl: 'https://example.invalid/oauth/authorize',
          openBrowser: (uri) async {
            openedCalls++;
            openedUri = uri;
          },
        );
        final future = auth.authorize(
          clientId: 'client-123',
          timeoutOverride: const Duration(seconds: 5),
        );
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(openedCalls, 1);
        final redirect = Uri.parse(openedUri.queryParameters['redirect_uri']!);
        // Wrong state: callback returns 400 and the flow is not completed.
        final client = HttpClient();
        final wrong = redirect.replace(
          queryParameters: {'code': 'x', 'state': 'evil'},
        );
        final resp = await (await client.getUrl(wrong)).close();
        expect(resp.statusCode, 400);
        await resp.drain<void>();
        // A subsequent correct callback completes the flow.
        final correct = redirect.replace(
          queryParameters: {
            'code': 'real-code',
            'state': openedUri.queryParameters['state']!,
          },
        );
        final r2 = await (await client.getUrl(correct)).close();
        expect(r2.statusCode, 200);
        await r2.drain<void>();
        client.close();
        final result = await future;
        expect(result.code, 'real-code');
      },
    );

    test('surfaces an access_denied error from the callback', () async {
      final auth = MicrosoftLoopbackAuth(
        authorizeUrl: 'https://example.invalid/oauth/authorize',
        openBrowser: (uri) async {
          final redirect = Uri.parse(uri.queryParameters['redirect_uri']!)
              .replace(
                queryParameters: {
                  'error': 'access_denied',
                  'error_description': 'The user declined consent.',
                  'state': uri.queryParameters['state']!,
                },
              );
          final client = HttpClient();
          final resp = await (await client.getUrl(redirect)).close();
          expect(resp.statusCode, 200);
          await resp.drain<void>();
          client.close();
        },
      );
      await expectLater(
        auth.authorize(
          clientId: 'client-123',
          timeoutOverride: const Duration(seconds: 5),
        ),
        throwsA(isA<LoopbackAuthRejected>()),
      );
    });

    test('times out when the browser never reaches the callback', () async {
      final auth = MicrosoftLoopbackAuth(
        authorizeUrl: 'https://example.invalid/oauth/authorize',
        openBrowser: (_) async {},
      );
      await expectLater(
        auth.authorize(
          clientId: 'client-123',
          timeoutOverride: const Duration(milliseconds: 300),
        ),
        throwsA(isA<LoopbackAuthTimeout>()),
      );
    });
  });

  group('MicrosoftAuthService.loginWithAuthorizationCode', () {
    const clientId = '00000000-0000-0000-0000-000000000123';
    late MemoryTokenVault vault;

    setUp(() => vault = MemoryTokenVault());

    test(
      'exchanges the authorization code and saves tokens only in vault',
      () async {
        final recorded = <String>[];
        final httpClient = MockClient((request) async {
          recorded.add('${request.url.path}?${request.body}');
          if (request.url.path.endsWith('/oauth2/v2.0/token')) {
            final body = Uri.splitQueryString(request.body);
            expect(body['grant_type'], 'authorization_code');
            expect(body['code'], 'auth-code-xyz');
            expect(body['redirect_uri'], 'http://127.0.0.1:55555/');
            expect(body['code_verifier'], 'verifier-abc');
            return http.Response(
              jsonEncode({
                'access_token': 'ms-access',
                'refresh_token': 'ms-refresh',
                'expires_in': 3600,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.host == 'user.auth.xboxlive.com') {
            return http.Response(
              jsonEncode({
                'Token': 'xbl-token',
                'DisplayClaims': {
                  'xui': [
                    {'uhs': 'uhs-1'},
                  ],
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.host == 'xsts.auth.xboxlive.com') {
            return http.Response(
              jsonEncode({
                'Token': 'xsts-token',
                'DisplayClaims': {
                  'xui': [
                    {'uhs': '123456'},
                  ],
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path.endsWith('/authentication/login_with_xbox')) {
            return http.Response(
              jsonEncode({'access_token': 'mc-access', 'expires_in': 3600}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path.endsWith('/minecraft/profile')) {
            return http.Response(
              jsonEncode({
                'id': '0123456789abcdef0123456789abcdef',
                'name': 'Steve',
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('not found', 404);
        });
        final service = MicrosoftAuthService(client: httpClient, vault: vault);
        final statuses = <String>[];
        final account = await service.loginWithAuthorizationCode(
          clientId: clientId,
          code: 'auth-code-xyz',
          redirectUri: 'http://127.0.0.1:55555/',
          codeVerifier: 'verifier-abc',
          onStatus: statuses.add,
        );
        expect(account.name, 'Steve');
        expect(account.kind, AccountKind.microsoft);
        expect(account.id, 'microsoft:0123456789abcdef0123456789abcdef');
        // Tokens stored in vault, not in account JSON.
        expect(account.toJson().toString(), isNot(contains('mc-access')));
        expect(account.toJson().toString(), isNot(contains('ms-refresh')));
        final stored = vault.values[MicrosoftAuthService.vaultKeyFor(account)];
        expect(stored, isNotNull);
        expect(stored, contains('mc-access'));
        expect(stored, contains('ms-refresh'));
        // Credentials for launch use the cached Minecraft token.
        final creds = await service.credentialsForLaunch(
          account,
          clientId: clientId,
        );
        expect(creds.accessToken, 'mc-access');
        expect(creds.xuid, '123456');
        expect(statuses, isNotEmpty);
      },
    );

    test('maps invalid_grant to auth_expired', () async {
      final httpClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'error': 'invalid_grant',
            'error_description': 'bad code',
          }),
          400,
          headers: {'content-type': 'application/json'},
        );
      });
      final service = MicrosoftAuthService(client: httpClient, vault: vault);
      await expectLater(
        service.loginWithAuthorizationCode(
          clientId: clientId,
          code: 'expired',
          redirectUri: 'http://127.0.0.1:1/',
        ),
        throwsA(
          isA<LauncherException>().having(
            (e) => e.code,
            'code',
            'auth_expired',
          ),
        ),
      );
      expect(vault.values, isEmpty);
    });
  });
}
