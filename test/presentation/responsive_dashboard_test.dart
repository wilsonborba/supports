import 'dart:convert';
import 'dart:io';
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
import 'package:supports/domain/models/support_enums.dart';

class _StubAvatarProvider extends ImageProvider<_StubAvatarProvider> {
  const _StubAvatarProvider(this.uri);

  final Uri uri;

  @override
  Future<_StubAvatarProvider> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_StubAvatarProvider>(this);

  @override
  ImageStreamCompleter loadImage(
    _StubAvatarProvider key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: Future<ui.Codec>.error(Exception('Stub offline avatar')),
      scale: 1.0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _StubAvatarProvider && other.uri == uri;

  @override
  int get hashCode => uri.hashCode;
}

MockClient _supportsDashboardClient({
  required String themeMode,
  int ticketCount = 12,
  String avatarUrl = '/user/avatar/v1/u-42?v=rev-202',
}) {
  return MockClient((http.Request request) async {
    if (request.url.path.endsWith('version.json')) {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'app_name': 'supports',
          'version': '1.0.0',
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
            'text': 'ok',
          },
          'data': <String, dynamic>{
            'user_uuid_id': 'u-42',
            'email': 'ada@asodya.com',
            'first_name': 'Ada',
            'last_name': 'Lovelace',
            'avatar_reference': 'rev-202',
            'avatar_url': avatarUrl,
            'access_level': 0,
            'is_active': true,
            'theme_mode': themeMode,
            'minimal_3d_mode': false,
          },
        }),
        200,
      );
    }
    if (request.url.path == '/apps/support/v1/tickets') {
      final List<Map<String, dynamic>> tickets = <Map<String, dynamic>>[
        for (int i = 0; i < ticketCount; i++)
          <String, dynamic>{
            'id': 't-${100 + i}',
            'user_uuid_id': 'u-42',
            'source_app': i.isEven ? 'tasks' : 'annotations',
            'status': i % 3 == 0
                ? 'open'
                : (i % 3 == 1 ? 'pending' : 'resolved'),
            'category': 'bug',
            'priority': i == 0 ? 'high' : 'normal',
            'subject': 'Ticket item #$i sync check',
            'created_at': '2026-12-26T10:00:00Z',
            'updated_at': '2026-12-26T11:30:00Z',
          },
      ];
      return http.Response(
        jsonEncode(<String, dynamic>{'message': 'ok', 'data': tickets}),
        200,
      );
    }
    if (request.url.path.startsWith('/apps/support/v1/tickets/')) {
      final String id = request.url.path.split('/').last;
      return http.Response(
        jsonEncode(<String, dynamic>{
          'message': 'ok',
          'data': <String, dynamic>{
            'id': id,
            'user_uuid_id': 'u-42',
            'source_app': 'tasks',
            'status': 'open',
            'category': 'bug',
            'priority': 'normal',
            'subject': 'Ticket detail $id',
            'messages': <dynamic>[
              <String, dynamic>{
                'id': 'm-1',
                'sender': 'user',
                'body': 'Thread details loaded.',
                'timestamp': '2026-12-26T10:00:00Z',
                'read': true,
              },
            ],
          },
        }),
        200,
      );
    }
    return http.Response('{}', 404);
  });
}

void main() {
  test('viewport-fit=cover and source hygiene checks', () {
    final String indexHtml = File('web/index.html').readAsStringSync();
    expect(
      indexHtml.contains('width=device-width, initial-scale=1.0, viewport-fit=cover'),
      isTrue,
    );

    for (final FileSystemEntity entity in Directory('lib').listSync(
      recursive: true,
    )) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      final String content = entity.readAsStringSync();
      expect(
        content.contains('\u2014') || content.contains('\u2013'),
        isFalse,
        reason: '${entity.path} must not contain em/en dashes',
      );
      expect(
        RegExp(r'0xFF(FF9100|D95B00|F97316|EA580C)', caseSensitive: false)
            .hasMatch(content),
        isFalse,
        reason: '${entity.path} must not contain Orange brand hexes',
      );
    }
  });

  testWidgets(
    'renders AS3.DASHBOARD.v2 workspace components, versioned avatar_url, grouped sidebar, topbar search, and multi-page pagination',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final SupportsDependencies deps = SupportsDependencies.create(
        httpClient: _supportsDashboardClient(themeMode: 'dark', ticketCount: 12),
        browserStorage: InMemoryBrowserStorageAdapter(
          initialUri: Uri.parse('https://supports.asodya.com/'),
        ),
        browserFileAdapter: InMemoryBrowserFileAdapter(),
      );
      addTearDown(deps.dispose);

      await tester.pumpWidget(
        SupportsApp(
          dependencies: deps,
          avatarImageProviderBuilder: (Uri uri) => _StubAvatarProvider(uri),
        ),
      );
      await tester.pumpAndSettle();

      final AsodyaUserAvatar avatar = tester.widget<AsodyaUserAvatar>(
        find.byType(AsodyaUserAvatar),
      );
      expect(
        avatar.resolvedAvatarUri.toString(),
        'https://api.asodya.com/user/avatar/v1/u-42?v=rev-202',
      );

      expect(find.text('TICKETS'), findsOneWidget);
      expect(find.text('INSIGHTS'), findsOneWidget);
      expect(find.text('WORKSPACE'), findsOneWidget);
      expect(
        find.byKey(AsodyaWorkspaceShell.sidebarStatusCardKey),
        findsOneWidget,
      );
      expect(find.byKey(AsodyaWorkspaceShell.topBarSearchKey), findsOneWidget);
      expect(find.byKey(AsodyaWorkspaceShell.primaryActionKey), findsOneWidget);
      expect(find.byType(AsodyaMetricStrip), findsOneWidget);

      // Searching in top-bar switches cleanly to Tickets and filters results.
      await tester.enterText(
        find.byKey(AsodyaWorkspaceShell.topBarSearchKey),
        'Ticket item #11',
      );
      await tester.pumpAndSettle();
      expect(find.text('Support Tickets'), findsOneWidget);
      expect(find.byType(AsodyaHairlineRow), findsOneWidget);

      // Clear search and test 12-ticket multi-page pagination (page 1 -> page 2).
      await tester.enterText(
        find.byKey(AsodyaWorkspaceShell.topBarSearchKey),
        '',
      );
      await tester.pumpAndSettle();
      expect(find.byType(AsodyaFilterBar<SupportTicketStatus?>), findsOneWidget);
      expect(find.byType(AsodyaPaginationBar), findsOneWidget);
      expect(find.text('Showing 1-10 of 12 tickets'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(AsodyaPaginationBar.pageButtonKey(2)),
      );
      await tester.tap(find.byKey(AsodyaPaginationBar.pageButtonKey(2)));
      await tester.pumpAndSettle();
      expect(find.text('Showing 11-12 of 12 tickets'), findsOneWidget);
    },
  );

  testWidgets(
    'renders zero overflow across 320px, 390px, 768px, 1280px, and 1440px in Light and Dark themes',
    (WidgetTester tester) async {
      final List<Size> viewports = <Size>[
        const Size(320, 640),
        const Size(390, 844),
        const Size(768, 1024),
        const Size(1280, 800),
        const Size(1440, 900),
      ];

      for (final String themeMode in <String>['dark', 'light']) {
        for (final Size viewport in viewports) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;

          final SupportsDependencies deps = SupportsDependencies.create(
            httpClient: _supportsDashboardClient(themeMode: themeMode),
            browserStorage: InMemoryBrowserStorageAdapter(
              initialUri: Uri.parse('https://supports.asodya.com/'),
            ),
            browserFileAdapter: InMemoryBrowserFileAdapter(),
          );

          await tester.pumpWidget(
            SupportsApp(
              dependencies: deps,
              avatarImageProviderBuilder: (Uri uri) => _StubAvatarProvider(uri),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason:
                'Overview overflow at ${viewport.width}x${viewport.height} ($themeMode)',
          );

          if (viewport.width < 1024) {
            final ScaffoldState scaffoldState = tester.firstState<ScaffoldState>(
              find.byType(Scaffold),
            );
            expect(scaffoldState.hasEndDrawer, isTrue);
            expect(find.byKey(AsodyaWorkspaceShell.tabletRailKey), findsNothing);
            expect(
              tester.getSize(find.byKey(AsodyaWorkspaceShell.topBarKey)).height,
              AsodyaSpacing.mobileHeaderHeight,
            );
            if (viewport.width >= 600) {
              await tester.tap(
                find.byKey(AsodyaWorkspaceShell.mobileDrawerButtonKey),
              );
              await tester.pumpAndSettle();
              expect(
                tester.getSize(find.byKey(AsodyaWorkspaceShell.mobileDrawerKey)).width,
                AsodyaSpacing.tabletDrawerWidth,
              );
              await tester.tap(
                find.descendant(
                  of: find.byKey(AsodyaWorkspaceShell.mobileDrawerKey),
                  matching: find.text('All Tickets'),
                ),
              );
            } else {
              await tester.tap(
                find.byKey(AsodyaWorkspaceShell.bottomNavItemKey('tickets')),
              );
            }
          } else {
            await tester.tap(
              find.byKey(AsodyaWorkspaceShell.navItemKey('tickets')),
            );
          }
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason:
                'Tickets overflow at ${viewport.width}x${viewport.height} ($themeMode)',
          );

          if (viewport.width < 1024 && viewport.width >= 600) {
            await tester.tap(
              find.byKey(AsodyaWorkspaceShell.mobileDrawerButtonKey),
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.descendant(
                of: find.byKey(AsodyaWorkspaceShell.mobileDrawerKey),
                matching: find.text('New Ticket'),
              ),
            );
          } else {
            final Key newTicketKey = viewport.width < 600
                ? AsodyaWorkspaceShell.bottomNavItemKey('new_ticket')
                : AsodyaWorkspaceShell.navItemKey('new_ticket');
            await tester.tap(find.byKey(newTicketKey));
          }
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason:
                'New Ticket overflow at ${viewport.width}x${viewport.height} ($themeMode)',
          );

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
          deps.dispose();
        }
      }

      tester.view.reset();
    },
  );

  testWidgets(
    'AS3.LAWS.v1 stripe restraint & hairline compliance across Overview, Tickets, Thread, Create Ticket, and Auth Gate',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final SupportsDependencies deps = SupportsDependencies.create(
        httpClient: _supportsDashboardClient(themeMode: 'dark', ticketCount: 3),
        browserStorage: InMemoryBrowserStorageAdapter(
          initialUri: Uri.parse('https://supports.asodya.com/'),
        ),
        browserFileAdapter: InMemoryBrowserFileAdapter(),
      );
      addTearDown(deps.dispose);

      await tester.pumpWidget(
        SupportsApp(
          dependencies: deps,
          avatarImageProviderBuilder: (Uri uri) => _StubAvatarProvider(uri),
        ),
      );
      await tester.pumpAndSettle();

      // Overview: zero decorative stripes on KPI metric tiles or unselected hairline rows.
      expect(find.byKey(AsodyaMetricTile.accentStripeKey), findsNothing);
      expect(find.byKey(AsodyaCard.accentStripeKey), findsNothing);
      expect(find.byKey(AsodyaHairlineRow.accentStripeKey), findsNothing);

      // Tickets inbox + selected thread: left accent stripe appears strictly on the active ticket row.
      await tester.tap(find.byKey(AsodyaWorkspaceShell.navItemKey('tickets')));
      await tester.pumpAndSettle();
      expect(find.byKey(AsodyaHairlineRow.accentStripeKey), findsNothing);

      await tester.tap(
        find.byKey(const ValueKey<String>('inbox_ticket_t-100')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(AsodyaHairlineRow.accentStripeKey), findsOneWidget);
      expect(find.byKey(AsodyaCard.accentStripeKey), findsNothing);

      // Create ticket: open-canvas AsodyaCanvasSection, zero decorative stripes.
      await tester.tap(find.byKey(AsodyaWorkspaceShell.navItemKey('new_ticket')));
      await tester.pumpAndSettle();
      expect(find.byType(AsodyaCanvasSection), findsOneWidget);
      expect(find.byKey(AsodyaCard.accentStripeKey), findsNothing);
    },
  );

  for (final Size viewport in const <Size>[
    Size(320, 640),
    Size(390, 844),
    Size(768, 1024),
    Size(1440, 900),
  ]) {
    testWidgets(
      'AsodyaPortalAuthGate renders without overflow or auto-redirect at ${viewport.width.toInt()}x${viewport.height.toInt()}',
      (WidgetTester tester) async {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final InMemoryBrowserStorageAdapter storage =
            InMemoryBrowserStorageAdapter(
              initialUri: Uri.parse('https://supports.asodya.com/'),
            );
        final SupportsDependencies deps = SupportsDependencies.create(
          httpClient: MockClient((http.Request request) async {
            if (request.url.path.endsWith('version.json')) {
              return http.Response('{}', 404);
            }
            return http.Response(
              jsonEncode(<String, dynamic>{
                'message': <String, dynamic>{
                  'code': 'authentication_required',
                  'text': 'Authentication required.',
                },
                'data': null,
              }),
              401,
            );
          }),
          browserStorage: storage,
          browserFileAdapter: InMemoryBrowserFileAdapter(),
        );
        addTearDown(deps.dispose);

        await tester.pumpWidget(SupportsApp(dependencies: deps));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(AsodyaPortalAuthGate), findsOneWidget);
        expect(storage.lastRedirectTarget, isNull);
        if (viewport.width >= 1024) {
          expect(
            tester.getSize(find.byKey(AsodyaPortalAuthGate.topBarKey)).height,
            AsodyaSpacing.publicDesktopTopBarHeight,
          );
          expect(find.byType(AsodyaLanguageSelector), findsOneWidget);
          expect(find.byType(AsodyaThemeToggle), findsOneWidget);
          expect(
            find.byKey(AsodyaPortalAuthGate.mobileMenuButtonKey),
            findsNothing,
          );
        } else {
          expect(
            tester.getSize(find.byKey(AsodyaPortalAuthGate.topBarKey)).height,
            AsodyaSpacing.mobileHeaderHeight,
          );
          expect(
            find.byKey(AsodyaPortalAuthGate.mobileMenuButtonKey),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(AsodyaPortalAuthGate.mobileMenuButtonKey),
          );
          await tester.pumpAndSettle();
          expect(
            tester.getSize(find.byKey(AsodyaPortalAuthGate.mobileDrawerKey)).width,
            viewport.width >= 600
                ? AsodyaSpacing.tabletDrawerWidth
                : AsodyaSpacing.mobileDrawerWidth,
          );
          await tester.tap(
            find.byKey(AsodyaPortalAuthGate.mobileDrawerCloseKey),
          );
          await tester.pumpAndSettle();
        }
      },
    );
  }
}
