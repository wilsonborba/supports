import 'dart:convert';
import 'dart:ui' as ui;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supports/app.dart';
import 'package:supports/dal/local/browser_storage_adapter.dart';

class _FailingAvatarImageProvider
    extends ImageProvider<_FailingAvatarImageProvider> {
  const _FailingAvatarImageProvider(this.uri);

  final Uri uri;

  @override
  Future<_FailingAvatarImageProvider> obtainKey(
    ImageConfiguration configuration,
  ) => SynchronousFuture<_FailingAvatarImageProvider>(this);

  @override
  ImageStreamCompleter loadImage(
    _FailingAvatarImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: Future<ui.Codec>.error(Exception('Avatar 404')),
      scale: 1.0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _FailingAvatarImageProvider && other.uri == uri;

  @override
  int get hashCode => uri.hashCode;
}

void main() {
  group('SupportsApp Auth-First bootstrap', () {
    testWidgets('redirects unauthenticated visit directly to auth.asodya.com and preserves ?app= prefill', (
      WidgetTester tester,
    ) async {
      final MockClient mockHttp = MockClient((http.Request request) async {
        if (request.url.path.endsWith('version.json')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'app_name': 'supports',
              'version': '0.1.0',
              'build_number': '1',
              'package_name': 'supports',
              'deployed_at': '2026-12-27T04:00:00+07:00',
            }),
            200,
          );
        }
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

      final InMemoryBrowserStorageAdapter storage = InMemoryBrowserStorageAdapter(
        initialUri: Uri.parse('https://supports.asodya.com/?app=tasks'),
      );
      final SupportsDependencies deps = SupportsDependencies.create(
        httpClient: mockHttp,
        browserStorage: storage,
        autoRedirectWhenUnauthenticated: true,
      );

      await tester.pumpWidget(SupportsApp(dependencies: deps));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(storage.lastRedirectTarget, isNotNull);
      expect(storage.lastRedirectTarget!.origin, 'https://auth.asodya.com');
      expect(storage.lastRedirectTarget!.path, '/login');
      expect(find.text('Supports'), findsOneWidget);
      expect(find.text('Prefilled app: Tasks'), findsOneWidget);
      expect(find.text('Continue to Sign In'), findsOneWidget);
      expect(
        find.text('v0.1.0 \u00B7 2026-12-27 04:00:00 ICT'),
        findsOneWidget,
      );

      deps.dispose();
    });

    testWidgets('renders authenticated Supports bootstrap shell with AsodyaTheme, metrics, and Reports link', (
      WidgetTester tester,
    ) async {
      final List<Uri> openedUrls = <Uri>[];
      final MockClient mockHttp = MockClient((http.Request request) async {
        if (request.url.path.endsWith('version.json')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'app_name': 'supports',
              'version': '0.1.0',
              'build_number': '1',
              'package_name': 'supports',
              'deployed_at': '2026-12-27T04:00:00+07:00',
            }),
            200,
          );
        }
        if (request.url.path == '/user/profile/v1/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': <String, dynamic>{
                'code': 'profile_retrieved',
                'text': 'User profile retrieved successfully.',
              },
              'data': <String, dynamic>{
                'user_uuid_id': 'u-7',
                'email': 'member@asodya.com',
                'first_name': 'Grace',
                'last_name': 'Hopper',
                'access_level': 0,
                'is_active': true,
                'theme_mode': 'dark',
                'minimal_3d_mode': false,
              },
            }),
            200,
          );
        }
        if (request.url.path == '/apps/support/v1/tickets') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': 'Support tickets retrieved successfully.',
              'data': <dynamic>[
                <String, dynamic>{
                  'id': 't-10',
                  'user_uuid_id': 'u-7',
                  'source_app': 'tasks',
                  'status': 'open',
                  'category': 'bug',
                  'priority': 'normal',
                },
                <String, dynamic>{
                  'id': 't-11',
                  'user_uuid_id': 'u-7',
                  'source_app': 'tasks',
                  'status': 'resolved',
                  'category': 'general',
                  'priority': 'low',
                },
              ],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final InMemoryBrowserStorageAdapter storage = InMemoryBrowserStorageAdapter(
        initialUri: Uri.parse('https://supports.asodya.com/?app=tasks'),
        initialCookies: <String, String>{'csrf': 'csrf-live'},
      );
      final SupportsDependencies deps = SupportsDependencies.create(
        httpClient: mockHttp,
        browserStorage: storage,
      );

      await tester.pumpWidget(
        SupportsApp(
          dependencies: deps,
          openExternalUrl: (Uri uri) async {
            openedUrls.add(uri);
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AsodyaLogo), findsOneWidget);
      expect(find.text('Supports'), findsOneWidget);
      expect(find.text('Grace Hopper'), findsOneWidget);
      expect(find.text('Prefilled source app: Tasks'), findsOneWidget);
      expect(find.text('Loaded 2 support tickets.'), findsOneWidget);
      expect(
        find.text('v0.1.0 \u00B7 2026-12-27 04:00:00 ICT'),
        findsOneWidget,
      );

      await tester.tap(find.text('Open in Reports'));
      await tester.pump();

      expect(openedUrls, <Uri>[Uri.parse('https://reports.asodya.com')]);

      final MaterialApp appWidget = tester.widget<MaterialApp>(
        find.byType(MaterialApp),
      );
      expect(appWidget.themeMode, ThemeMode.dark);

      deps.dispose();
    });

    testWidgets('falls back cleanly to user initials when avatar image load fails', (
      WidgetTester tester,
    ) async {
      final MockClient mockHttp = MockClient((http.Request request) async {
        if (request.url.path.endsWith('version.json')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'app_name': 'supports',
              'version': '0.1.0',
              'build_number': '1',
              'package_name': 'supports',
              'deployed_at': '2026-12-27T04:00:00+07:00',
            }),
            200,
          );
        }
        if (request.url.path == '/user/profile/v1/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': <String, dynamic>{
                'code': 'profile_retrieved',
                'text': 'User profile retrieved successfully.',
              },
              'data': <String, dynamic>{
                'user_uuid_id': 'u-7',
                'email': 'member@asodya.com',
                'first_name': 'Grace',
                'last_name': 'Hopper',
                'avatar_reference': 'av-missing',
                'avatar_url': '/user/avatar/v1/u-7',
                'access_level': 0,
                'is_active': true,
                'theme_mode': 'light',
                'minimal_3d_mode': false,
              },
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': 'Support tickets retrieved successfully.',
            'data': <dynamic>[],
          }),
          200,
        );
      });

      final SupportsDependencies deps = SupportsDependencies.create(
        httpClient: mockHttp,
        browserStorage: InMemoryBrowserStorageAdapter(),
      );

      await tester.pumpWidget(
        SupportsApp(
          dependencies: deps,
          avatarImageProviderBuilder: (Uri uri) =>
              _FailingAvatarImageProvider(uri),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('GH'), findsOneWidget);
      expect(find.text('Grace Hopper'), findsOneWidget);

      deps.dispose();
    });
  });
}
