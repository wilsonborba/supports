import 'dart:convert';

import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supports/core/settings.dart';
import 'package:supports/dal/local/browser_storage_adapter.dart';
import 'package:supports/dal/remote/auth_session_client.dart';
import 'package:supports/dal/remote/gateway_http_client.dart';
import 'package:supports/domain/models/user_profile.dart';

void main() {
  group('AuthSessionClient', () {
    test('fetches unified profile from /user/profile/v1/ and resolves /user/avatar/v1/{uuid}', () async {
      final MockClient mockHttp = MockClient((http.Request request) async {
        expect(request.method, 'GET');
        expect(request.url.toString(), 'https://api.asodya.com/user/profile/v1/');
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': <String, dynamic>{
              'code': 'profile_retrieved',
              'text': 'User profile retrieved successfully.',
            },
            'data': <String, dynamic>{
              'user_uuid_id': 'u-42',
              'email': 'member@asodya.com',
              'username': 'member',
              'first_name': 'Ada',
              'last_name': 'Lovelace',
              'access_level': 0,
              'is_active': true,
              'avatar_reference': 'av-99',
              'avatar_url': '/user/avatar/v1/u-42',
              'theme_mode': 'dark',
              'minimal_3d_mode': true,
              'connected_apps': <dynamic>[
                <String, dynamic>{
                  'app_id': 'tasks',
                  'name': 'Tasks',
                  'is_active': true,
                  'origin': 'https://tasks.asodya.com',
                  'has_activity': true,
                  'session_count': 4,
                },
              ],
            },
          }),
          200,
        );
      });

      final GatewayHttpClient gateway = GatewayHttpClient(
        httpClient: mockHttp,
        browserStorage: InMemoryBrowserStorageAdapter(
          initialCookies: <String, String>{'csrf': 'csrf-token-1'},
        ),
      );
      final AuthSessionClient client = AuthSessionClient(gatewayClient: gateway);

      final UserProfile? profile = await client.fetchProfile();

      expect(profile, isNotNull);
      expect(profile!.userUuidId, 'u-42');
      expect(profile.displayName, 'Ada Lovelace');
      expect(profile.minimal3dMode, isTrue);
      expect(profile.connectedApps, hasLength(1));
      expect(
        profile.resolvedAvatarUri().toString(),
        'https://api.asodya.com/user/avatar/v1/u-42',
      );
      expect(
        client.buildAvatarUri('u-42').toString(),
        'https://api.asodya.com/user/avatar/v1/u-42',
      );
    });

    test('returns null on 401 when no wildcard session exists', () async {
      final MockClient mockHttp = MockClient((http.Request request) async {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': <String, dynamic>{
              'code': 'authentication_required',
              'text': 'Authentication is required.',
            },
            'data': null,
          }),
          401,
        );
      });

      final AuthSessionClient client = AuthSessionClient(
        gatewayClient: GatewayHttpClient(
          httpClient: mockHttp,
          browserStorage: InMemoryBrowserStorageAdapter(),
        ),
      );

      expect(await client.fetchProfile(), isNull);
    });

    test('exchanges auth_exchange_token for supports app slug', () async {
      late Map<String, dynamic> sentBody;
      final MockClient mockHttp = MockClient((http.Request request) async {
        expect(request.method, 'POST');
        expect(request.url.toString(), 'https://api.asodya.com/apps/api/v1/exchange');
        expect(request.headers.containsKey('X-CSRF-Token'), isFalse);
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode(<String, dynamic>{'message': 'Success', 'data': null}),
          200,
        );
      });

      final AuthSessionClient client = AuthSessionClient(
        gatewayClient: GatewayHttpClient(
          httpClient: mockHttp,
          browserStorage: InMemoryBrowserStorageAdapter(),
        ),
      );

      final bool ok = await client.exchangeAuthToken('one-time-token');

      expect(ok, isTrue);
      expect(sentBody['auth_exchange_token'], 'one-time-token');
      expect(sentBody['app'], 'supports');
    });

    test('propagates X-CSRF-Token on logout and clears csrf cookie', () async {
      String? seenCsrf;
      final MockClient mockHttp = MockClient((http.Request request) async {
        expect(request.method, 'POST');
        expect(request.url.toString(), 'https://api.asodya.com/user/sync/v1/log-out');
        seenCsrf = request.headers['X-CSRF-Token'];
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': 'Logged out successfully.',
            'data': null,
          }),
          200,
        );
      });

      final InMemoryBrowserStorageAdapter storage =
          InMemoryBrowserStorageAdapter(
        initialCookies: <String, String>{'csrf': 'csrf-secret-value'},
      );
      final AuthSessionClient client = AuthSessionClient(
        gatewayClient: GatewayHttpClient(
          httpClient: mockHttp,
          browserStorage: storage,
        ),
      );

      await client.signOut();

      expect(seenCsrf, 'csrf-secret-value');
      expect(storage.readCookie('csrf'), isNull);
    });

    test('buildSignInUri encodes Supports context with Asodya v3 colors and zero orange', () {
      const SupportsConfig config = SupportsConfig();
      final AuthSessionClient client = AuthSessionClient(
        gatewayClient: GatewayHttpClient(
          httpClient: MockClient((_) async => http.Response('', 200)),
          browserStorage: InMemoryBrowserStorageAdapter(),
        ),
        clock: () => DateTime.utc(2026, 12, 27, 4, 0, 0),
      );

      final Uri signInUri = client.buildSignInUri(
        returnOrigin: Uri.parse('https://supports.asodya.com/?app=tasks'),
      );

      expect(signInUri.origin, 'https://auth.asodya.com');
      expect(signInUri.path, '/login');
      final String? encrypted = signInUri.queryParameters['app_context'];
      expect(encrypted, isNotNull);

      final encrypt.Key key = encrypt.Key.fromBase64(config.authAppContextCodecKey);
      final String decrypted = encrypt.Encrypter(
        encrypt.Fernet(key),
      ).decrypt64(encrypted!);
      final Map<String, dynamic> context =
          jsonDecode(decrypted) as Map<String, dynamic>;

      expect(context['name'], 'Supports');
      expect(context['url_app'], 'https://supports.asodya.com');
      expect(context['primary_color'], '#8C52FF');
      expect(context['secondary_color'], '#0EA5E9');
      expect(context['tertiary_color'], '#0B0C10');
    });
  });
}
