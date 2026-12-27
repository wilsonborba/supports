import 'dart:convert';
import 'dart:ui' as ui;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supports/app.dart';
import 'package:supports/dal/local/browser_file_adapter.dart';
import 'package:supports/dal/local/browser_storage_adapter.dart';
import 'package:supports/presentation/frontend/widgets/auth_bootstrap_screen.dart';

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

http.Response _versionResponse() => http.Response(
  jsonEncode(<String, dynamic>{
    'app_name': 'supports',
    'version': '0.1.0',
    'build_number': '1',
    'package_name': 'supports',
    'deployed_at': '2026-12-27T04:00:00+07:00',
  }),
  200,
);

http.Response _profileResponse({
  int accessLevel = 0,
  String themeMode = 'dark',
  String? avatarRef,
  String? avatarUrl,
}) => http.Response(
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
      'avatar_reference': avatarRef,
      'avatar_url': avatarUrl,
      'access_level': accessLevel,
      'is_active': true,
      'theme_mode': themeMode,
      'minimal_3d_mode': false,
    },
  }),
  200,
);

void main() {
  group('SupportsApp Auth-First gate and AsodyaWorkspaceShell', () {
    testWidgets(
      'waits calmly on AsodyaPortalAuthGate without auto-redirecting, translates EN/PT/TH, toggles theme, and redirects on explicit Sign In tap',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final MockClient mockHttp = MockClient((http.Request request) async {
          if (request.url.path.endsWith('version.json')) {
            return _versionResponse();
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

        final InMemoryBrowserStorageAdapter storage =
            InMemoryBrowserStorageAdapter(
              initialUri: Uri.parse('https://supports.asodya.com/?app=tasks'),
            );
        final SupportsDependencies deps = SupportsDependencies.create(
          httpClient: mockHttp,
          browserStorage: storage,
          browserFileAdapter: InMemoryBrowserFileAdapter(),
        );

        expect(deps.authController.autoRedirectWhenUnauthenticated, isFalse);

        await tester.pumpWidget(SupportsApp(dependencies: deps));
        await tester.pumpAndSettle();

        expect(storage.lastRedirectTarget, isNull);
        expect(find.byType(AsodyaWorkspaceShell), findsNothing);
        expect(find.byType(AsodyaPortalAuthGate), findsOneWidget);
        expect(find.byKey(AuthBootstrapScreen.gateSceneKey), findsOneWidget);
        expect(find.byType(AsodyaLanguageSelector), findsOneWidget);
        expect(find.byType(AsodyaThemeToggle), findsOneWidget);
        expect(find.byType(AsodyaFooter), findsOneWidget);
        expect(find.text('Support'), findsWidgets);
        expect(find.text('Support, built into Asodya'), findsOneWidget);
        expect(find.text('Prefilled app: Tasks'), findsOneWidget);
        expect(find.text('Sign In'), findsOneWidget);
        expect(
          find.text('v0.1.0 \u00B7 2026-12-27 04:00:00 ICT'),
          findsOneWidget,
        );

        // Switching language via AsodyaLanguageSelector translates auth gate copy and persists choice.
        await tester.tap(find.byKey(AsodyaLanguageSelector.buttonKey));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(AsodyaLanguageSelector.optionKey('pt')));
        await tester.pumpAndSettle();
        expect(find.text('Suporte integrado ao Asodya'), findsOneWidget);
        expect(find.text('Entrar'), findsOneWidget);
        expect(storage.readLocalValue('supports.language_code'), 'pt');

        await tester.tap(find.byKey(AsodyaLanguageSelector.buttonKey));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(AsodyaLanguageSelector.optionKey('th')));
        await tester.pumpAndSettle();
        expect(find.text('เข้าสู่ระบบ'), findsOneWidget);
        expect(storage.readLocalValue('supports.language_code'), 'th');

        // Toggling theme updates MaterialApp.themeMode and persists choice.
        await tester.tap(find.byType(AsodyaThemeToggle));
        await tester.pumpAndSettle();
        final MaterialApp toggledApp = tester.widget<MaterialApp>(
          find.byType(MaterialApp),
        );
        expect(
          toggledApp.themeMode == ThemeMode.dark ||
              toggledApp.themeMode == ThemeMode.light,
          isTrue,
        );
        expect(storage.readLocalValue('supports.theme_mode'), isNotNull);

        // Only tapping Sign In initiates redirect to auth.asodya.com with encrypted app_context.
        await tester.tap(find.byKey(AsodyaPortalAuthGate.signInButtonKey));
        await tester.pump();
        expect(storage.lastRedirectTarget, isNotNull);
        expect(storage.lastRedirectTarget!.origin, 'https://auth.asodya.com');
        expect(storage.lastRedirectTarget!.path, '/login');
        expect(storage.lastRedirectTarget!.queryParameters['app_context'], isNotEmpty);

        deps.dispose();
      },
    );

    testWidgets('shows clean error gate and recovers when Retry is tapped', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      int attempts = 0;
      final MockClient mockHttp = MockClient((http.Request request) async {
        if (request.url.path.endsWith('version.json')) {
          return _versionResponse();
        }
        if (request.url.path == '/user/profile/v1/') {
          attempts += 1;
          if (attempts == 1) {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'message': <String, dynamic>{
                  'code': 'service_unavailable',
                  'text': 'Auth gateway temporarily unavailable.',
                },
                'data': null,
              }),
              503,
            );
          }
          return _profileResponse();
        }
        if (request.url.path == '/apps/support/v1/tickets') {
          return http.Response(
            jsonEncode(<String, dynamic>{'message': 'OK', 'data': <dynamic>[]}),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final SupportsDependencies deps = SupportsDependencies.create(
        httpClient: mockHttp,
        browserStorage: InMemoryBrowserStorageAdapter(),
        browserFileAdapter: InMemoryBrowserFileAdapter(),
      );

      await tester.pumpWidget(
        SupportsApp(
          dependencies: deps,
          avatarImageProviderBuilder: (Uri uri) =>
              _FailingAvatarImageProvider(uri),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AsodyaPortalAuthGate), findsOneWidget);
      expect(find.byKey(AsodyaPortalAuthGate.errorBannerKey), findsOneWidget);
      expect(
        find.text('Auth gateway temporarily unavailable.'),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(AsodyaPortalAuthGate.secondaryButtonKey),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AsodyaWorkspaceShell), findsOneWidget);
      expect(find.text('Support Overview'), findsOneWidget);

      deps.dispose();
    });

    testWidgets(
      'renders AsodyaWorkspaceShell on desktop with exact original logo, Profile link, hidden Admin for accessLevel 0, theme toggle, and Rule 29 stamp',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final List<Uri> openedUrls = <Uri>[];
        final MockClient mockHttp = MockClient((http.Request request) async {
          if (request.url.path.endsWith('version.json')) {
            return _versionResponse();
          }
          if (request.url.path == '/user/profile/v1/') {
            return _profileResponse(
              accessLevel: 0,
              themeMode: 'dark',
              avatarRef: 'av-1',
              avatarUrl: '/user/avatar/v1/u-7',
            );
          }
          if (request.url.path == '/apps/support/v1/tickets') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'message': 'Support tickets retrieved successfully.',
                'data': <dynamic>[],
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        });

        final SupportsDependencies deps = SupportsDependencies.create(
          httpClient: mockHttp,
          browserStorage: InMemoryBrowserStorageAdapter(
            initialUri: Uri.parse('https://supports.asodya.com/'),
            initialCookies: <String, String>{'csrf': 'csrf-live'},
          ),
          browserFileAdapter: InMemoryBrowserFileAdapter(),
        );

        await tester.pumpWidget(
          SupportsApp(
            dependencies: deps,
            openExternalUrl: (Uri uri) async {
              openedUrls.add(uri);
            },
            avatarImageProviderBuilder: (Uri uri) =>
                _FailingAvatarImageProvider(uri),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AsodyaWorkspaceShell), findsOneWidget);
        expect(find.byKey(AsodyaWorkspaceShell.sidebarKey), findsOneWidget);
        expect(find.text('Supports'), findsOneWidget);
        expect(find.textContaining('Asodya Support'), findsNothing);

        // Exact original asodya_logo.png via AsodyaLogo(AsodyaAppId.supports).
        final AsodyaLogo logo = tester.widget<AsodyaLogo>(
          find.byType(AsodyaLogo).first,
        );
        expect(logo.app, AsodyaAppId.supports);
        expect(logo.resolvedAssetPath, AsodyaAppId.mainLogoAsset);

        // Avatar strictly uses /user/avatar/v1/{user_uuid_id} and falls back cleanly to GH.
        final AsodyaUserAvatar avatar = tester.widget<AsodyaUserAvatar>(
          find.byType(AsodyaUserAvatar),
        );
        expect(
          avatar.resolvedAvatarUri.toString(),
          'https://api.asodya.com/user/avatar/v1/u-7',
        );
        expect(
          avatar.resolvedAvatarUri!.path.contains('/apps/profile/'),
          isFalse,
        );
        expect(find.text('GH'), findsOneWidget);

        // AS3.CHROME.MATRIX.01: desktop top bar is minimal 56px; bottom-left sidebar
        // account panel holds Profile/Admin shortcuts, theme toggle, and language selector.
        expect(
          tester.getSize(find.byKey(AsodyaWorkspaceShell.topBarKey)).height,
          AsodyaSpacing.workspaceDesktopTopBarHeight,
        );
        expect(
          find.byKey(AsodyaWorkspaceShell.profileShortcutKey),
          findsNothing,
        );
        expect(
          find.byKey(AsodyaWorkspaceShell.adminShortcutKey),
          findsNothing,
        );

        await tester.tap(
          find.byKey(AsodyaWorkspaceShell.sidebarAccountTriggerKey),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(AsodyaWorkspaceShell.sidebarAccountPanelKey),
          findsOneWidget,
        );
        expect(
          find.byKey(AsodyaWorkspaceShell.profileShortcutKey),
          findsOneWidget,
        );
        expect(
          find.byKey(AsodyaWorkspaceShell.adminShortcutKey),
          findsNothing,
        );

        await tester.tap(find.byKey(AsodyaWorkspaceShell.profileShortcutKey));
        await tester.pump();
        expect(openedUrls, <Uri>[Uri.parse('https://profile.asodya.com')]);

        // Rule 29 version stamp and canonical AsodyaFooter legal links.
        expect(
          find.byKey(AsodyaWorkspaceShell.versionLabelKey),
          findsOneWidget,
        );
        expect(
          find.text('v0.1.0 \u00B7 2026-12-27 04:00:00 ICT'),
          findsAtLeastNWidgets(1),
        );
        expect(find.byType(AsodyaFooter), findsOneWidget);

        await tester.ensureVisible(find.byKey(AsodyaFooter.linkKey('privacy')));
        await tester.tap(find.byKey(AsodyaFooter.linkKey('privacy')));
        await tester.pump();
        expect(
          openedUrls.last,
          Uri.parse('https://asodya.com/privacy-policy'),
        );

        // Collapsible sidebar toggle works without layout errors.
        await tester.tap(find.byKey(AsodyaWorkspaceShell.sidebarToggleKey));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Expand sidebar again; inline account panel remains accessible with theme toggle.
        await tester.tap(find.byKey(AsodyaWorkspaceShell.sidebarToggleKey));
        await tester.pumpAndSettle();
        if (find
            .byKey(AsodyaWorkspaceShell.sidebarAccountPanelKey)
            .evaluate()
            .isEmpty) {
          await tester.tap(
            find.byKey(AsodyaWorkspaceShell.sidebarAccountTriggerKey),
          );
          await tester.pumpAndSettle();
        }

        MaterialApp appWidget = tester.widget<MaterialApp>(
          find.byType(MaterialApp),
        );
        expect(appWidget.themeMode, ThemeMode.dark);
        expect(find.text('Grace Hopper'), findsWidgets);

        await tester.tap(
          find.descendant(
            of: find.byKey(AsodyaWorkspaceShell.sidebarAccountPanelKey),
            matching: find.byType(AsodyaThemeToggle),
          ),
        );
        await tester.pumpAndSettle();

        appWidget = tester.widget<MaterialApp>(find.byType(MaterialApp));
        expect(appWidget.themeMode, ThemeMode.light);

        deps.dispose();
      },
    );

    testWidgets(
      'shows Admin shortcut strictly when accessLevel == 1 and opens https://admin.asodya.com',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final List<Uri> openedUrls = <Uri>[];
        final MockClient mockHttp = MockClient((http.Request request) async {
          if (request.url.path.endsWith('version.json')) {
            return _versionResponse();
          }
          if (request.url.path == '/user/profile/v1/') {
            return _profileResponse(accessLevel: 1, themeMode: 'light');
          }
          return http.Response(
            jsonEncode(<String, dynamic>{'message': 'OK', 'data': <dynamic>[]}),
            200,
          );
        });

        final SupportsDependencies deps = SupportsDependencies.create(
          httpClient: mockHttp,
          browserStorage: InMemoryBrowserStorageAdapter(),
          browserFileAdapter: InMemoryBrowserFileAdapter(),
        );

        await tester.pumpWidget(
          SupportsApp(
            dependencies: deps,
            openExternalUrl: (Uri uri) async {
              openedUrls.add(uri);
            },
            avatarImageProviderBuilder: (Uri uri) =>
                _FailingAvatarImageProvider(uri),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(AsodyaWorkspaceShell.sidebarAccountTriggerKey),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(AsodyaWorkspaceShell.adminShortcutKey),
          findsOneWidget,
        );
        await tester.tap(find.byKey(AsodyaWorkspaceShell.adminShortcutKey));
        await tester.pump();
        expect(openedUrls, <Uri>[Uri.parse('https://admin.asodya.com')]);

        deps.dispose();
      },
    );

    testWidgets(
      'restores persisted theme and language across reload and translates authenticated dashboard via inline sidebar language selector',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final MockClient mockHttp = MockClient((http.Request request) async {
          if (request.url.path.endsWith('version.json')) {
            return _versionResponse();
          }
          if (request.url.path == '/user/profile/v1/') {
            return _profileResponse(themeMode: 'dark');
          }
          return http.Response(
            jsonEncode(<String, dynamic>{'message': 'OK', 'data': <dynamic>[]}),
            200,
          );
        });

        final InMemoryBrowserStorageAdapter storage =
            InMemoryBrowserStorageAdapter(
              initialLocalStorage: <String, String>{
                'supports.theme_mode': 'light',
                'supports.language_code': 'pt',
              },
            );

        final SupportsDependencies deps = SupportsDependencies.create(
          httpClient: mockHttp,
          browserStorage: storage,
          browserFileAdapter: InMemoryBrowserFileAdapter(),
        );

        await tester.pumpWidget(
          SupportsApp(
            dependencies: deps,
            avatarImageProviderBuilder: (Uri uri) =>
                _FailingAvatarImageProvider(uri),
          ),
        );
        await tester.pumpAndSettle();

        final MaterialApp appWidget = tester.widget<MaterialApp>(
          find.byType(MaterialApp),
        );
        expect(appWidget.themeMode, ThemeMode.light);
        expect(find.text('Visao Geral do Suporte'), findsOneWidget);

        await tester.tap(
          find.byKey(AsodyaWorkspaceShell.sidebarAccountTriggerKey),
        );
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(AsodyaWorkspaceShell.sidebarAccountPanelKey),
            matching: find.byType(AsodyaLanguageSelector),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(AsodyaWorkspaceShell.sidebarAccountPanelKey),
            matching: find.byType(AsodyaThemeToggle),
          ),
          findsOneWidget,
        );

        await tester.tap(
          find.descendant(
            of: find.byKey(AsodyaWorkspaceShell.sidebarAccountPanelKey),
            matching: find.text('TH'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('ภาพรวมการช่วยเหลือ'), findsOneWidget);
        expect(storage.readLocalValue('supports.language_code'), 'th');

        deps.dispose();
      },
    );

    testWidgets(
      'preserves initialUri /sync?auth_exchange_token and redeems POST /apps/api/v1/exchange even if browser URI is rewritten to /',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final List<Map<String, dynamic>> exchangeBodies =
            <Map<String, dynamic>>[];
        bool exchanged = false;

        final MockClient mockHttp = MockClient((http.Request request) async {
          if (request.url.path.endsWith('version.json')) {
            return _versionResponse();
          }
          if (request.method == 'POST' &&
              request.url.path == '/apps/api/v1/exchange') {
            exchangeBodies.add(
              jsonDecode(request.body) as Map<String, dynamic>,
            );
            exchanged = true;
            return http.Response(
              jsonEncode(<String, dynamic>{'message': 'OK', 'data': null}),
              200,
            );
          }
          if (request.url.path == '/user/profile/v1/') {
            if (!exchanged) {
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'message': <String, dynamic>{
                    'code': 'authentication_required',
                    'text': 'Auth required.',
                  },
                  'data': null,
                }),
                401,
              );
            }
            return _profileResponse();
          }
          if (request.url.path == '/apps/support/v1/tickets') {
            return http.Response(
              jsonEncode(<String, dynamic>{'message': 'OK', 'data': <dynamic>[]}),
              200,
            );
          }
          return http.Response('{}', 404);
        });

        final InMemoryBrowserStorageAdapter storage =
            InMemoryBrowserStorageAdapter(
              initialUri: Uri.parse('https://supports.asodya.com/'),
              initialCookies: <String, String>{'csrf': 'csrf-sync'},
            );

        final SupportsDependencies deps = SupportsDependencies.create(
          httpClient: mockHttp,
          browserStorage: storage,
          browserFileAdapter: InMemoryBrowserFileAdapter(),
        );

        await tester.pumpWidget(
          SupportsApp(
            dependencies: deps,
            initialUri: Uri.parse(
              'https://supports.asodya.com/sync?auth_exchange_token=tok_sup_123',
            ),
            avatarImageProviderBuilder: (Uri uri) =>
                _FailingAvatarImageProvider(uri),
          ),
        );
        await tester.pumpAndSettle();

        expect(exchangeBodies, <Map<String, dynamic>>[
          <String, dynamic>{
            'auth_exchange_token': 'tok_sup_123',
            'app': 'supports',
          },
        ]);
        expect(find.byType(AsodyaWorkspaceShell), findsOneWidget);
        expect(find.text('Support Overview'), findsOneWidget);

        deps.dispose();
      },
    );
  });
}
