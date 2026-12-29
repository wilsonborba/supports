import 'dart:convert';
import 'dart:ui' as ui;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:reports_view/reports_view.dart';
import 'package:supports/app.dart';
import 'package:supports/core/settings.dart';
import 'package:supports/dal/local/browser_file_adapter.dart';
import 'package:supports/dal/local/browser_storage_adapter.dart';
import 'package:supports/domain/models/support_enums.dart';
import 'package:supports/presentation/frontend/handlers/support_app_catalog.dart';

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

/// Valid 1x1 transparent PNG bytes for testing inline image attachment preview.
final Uint8List _samplePngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

http.StreamedResponse _jsonStreamResponse(
  Object body,
  int statusCode, {
  Map<String, String> headers = const <String, String>{},
}) {
  return http.StreamedResponse(
    Stream<List<int>>.value(utf8.encode(jsonEncode(body))),
    statusCode,
    headers: <String, String>{'content-type': 'application/json', ...headers},
  );
}

Map<String, dynamic> _versionPayload() => <String, dynamic>{
  'app_name': 'supports',
  'version': '0.1.0',
  'build_number': '1',
  'package_name': 'supports',
  'deployed_at': '2026-12-27T04:00:00+07:00',
};

Map<String, dynamic> _memberProfilePayload() => <String, dynamic>{
  'message': <String, dynamic>{
    'code': 'profile_retrieved',
    'text': 'User profile retrieved successfully.',
  },
  'data': <String, dynamic>{
    'user_uuid_id': 'u-42',
    'email': 'ada@asodya.com',
    'first_name': 'Ada',
    'last_name': 'Lovelace',
    'access_level': 0,
    'is_active': true,
    'theme_mode': 'dark',
    'minimal_3d_mode': false,
  },
};

void main() {
  group('Overview KPI cards and reports_view integration', () {
    testWidgets(
      'renders personal KPI cards (open, pending, resolved, avg response), interactive reports_view charts, table toggle, and reports.asodya.com link',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final List<Uri> openedUrls = <Uri>[];
        final MockClient mockHttp = MockClient((http.Request request) async {
          if (request.url.path.endsWith('version.json')) {
            return http.Response(jsonEncode(_versionPayload()), 200);
          }
          if (request.url.path == '/user/profile/v1/') {
            return http.Response(jsonEncode(_memberProfilePayload()), 200);
          }
          if (request.url.path == '/apps/support/v1/tickets') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'message': 'Support tickets retrieved successfully.',
                'data': <dynamic>[
                  <String, dynamic>{
                    'id': 't-open-1',
                    'user_uuid_id': 'u-42',
                    'source_app': 'tasks',
                    'status': 'open',
                    'category': 'bug',
                    'priority': 'high',
                    'subject': 'Kanban sync stalls',
                    'created_at': '2026-12-26T10:00:00Z',
                    'updated_at': '2026-12-26T11:30:00Z',
                    'messages': <dynamic>[
                      <String, dynamic>{
                        'id': 'm-1',
                        'sender': 'user',
                        'body': 'Sync stops after reconnect.',
                        'timestamp': '2026-12-26T10:00:00Z',
                        'read': true,
                      },
                      <String, dynamic>{
                        'id': 'm-2',
                        'sender': 'admin',
                        'body': 'Investigating now.',
                        'timestamp': '2026-12-26T11:30:00Z',
                        'read': false,
                      },
                    ],
                  },
                  <String, dynamic>{
                    'id': 't-pending-2',
                    'user_uuid_id': 'u-42',
                    'source_app': 'annotations',
                    'status': 'pending',
                    'category': 'account',
                    'priority': 'normal',
                    'subject': 'Verify export scope',
                    'created_at': '2026-12-25T10:00:00Z',
                    'updated_at': '2026-12-25T10:30:00Z',
                  },
                  <String, dynamic>{
                    'id': 't-resolved-3',
                    'user_uuid_id': 'u-42',
                    'source_app': 'tasks',
                    'status': 'resolved',
                    'category': 'feature',
                    'priority': 'low',
                    'subject': 'Add keyboard shortcut',
                    'created_at': '2026-12-24T08:00:00Z',
                    'resolved_at': '2026-12-24T12:00:00Z',
                    'updated_at': '2026-12-24T12:00:00Z',
                  },
                ],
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
          ),
          browserFileAdapter: InMemoryBrowserFileAdapter(),
        );

        await tester.pumpWidget(
          SupportsApp(
            dependencies: deps,
            openExternalUrl: (Uri uri) async => openedUrls.add(uri),
            avatarImageProviderBuilder: (Uri uri) => _StubAvatarProvider(uri),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Support Overview'), findsOneWidget);
        expect(find.byKey(const ValueKey<String>('kpi_card_open')), findsOneWidget);
        expect(find.byKey(const ValueKey<String>('kpi_card_pending')), findsOneWidget);
        expect(find.byKey(const ValueKey<String>('kpi_card_resolved')), findsOneWidget);
        expect(find.byKey(const ValueKey<String>('kpi_card_avg_response')), findsOneWidget);
        expect(find.text('1h 30m'), findsOneWidget);

        // reports_view charts rendered cleanly with Asodya palette.
        expect(find.byType(KpiTiles), findsOneWidget);
        expect(find.byType(DonutChart), findsOneWidget);
        expect(find.byType(RankingBars), findsOneWidget);
        expect(find.byType(ChartFrame), findsNWidgets(3));

        // Interactive reports_view table toggle works.
        await tester.ensureVisible(find.text('Show as table').first);
        await tester.tap(find.text('Show as table').first);
        await tester.pumpAndSettle();
        expect(find.byType(DataTableView), findsOneWidget);

        // Open in Reports opens https://reports.asodya.com.
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('overview_open_reports_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('overview_open_reports_button')),
        );
        await tester.pump();
        expect(openedUrls, <Uri>[Uri.parse('https://reports.asodya.com')]);

        deps.dispose();
      },
    );
  });

  group('Create Ticket flow with ?app=<slug> prefill and attachment upload', () {
    testWidgets(
      'opens Create Ticket directly from ?app=tasks query, validates 15 MiB limit, uploads attachment, and opens created thread',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        Map<String, dynamic>? capturedCreateBody;
        bool uploadedAttachment = false;

        final MockClient mockHttp = MockClient.streaming((
          http.BaseRequest request,
          http.ByteStream stream,
        ) async {
          final Uint8List rawBody = await stream.toBytes();
          if (request.url.path.endsWith('version.json')) {
            return _jsonStreamResponse(_versionPayload(), 200);
          }
          if (request.url.path == '/user/profile/v1/') {
            return _jsonStreamResponse(_memberProfilePayload(), 200);
          }
          if (request.method == 'GET' &&
              request.url.path == '/apps/support/v1/tickets') {
            return _jsonStreamResponse(
              <String, dynamic>{'message': 'OK', 'data': <dynamic>[]},
              200,
            );
          }
          if (request.method == 'POST' &&
              request.url.path == '/apps/support/v1/attachments') {
            uploadedAttachment = true;
            return _jsonStreamResponse(
              <String, dynamic>{
                'message': 'Attachment uploaded successfully.',
                'data': <String, dynamic>{
                  'attachment_reference': 'att-screenshot-1',
                },
              },
              201,
            );
          }
          if (request.method == 'POST' &&
              request.url.path == '/apps/support/v1/tickets') {
            capturedCreateBody =
                jsonDecode(utf8.decode(rawBody)) as Map<String, dynamic>;
            return _jsonStreamResponse(
              <String, dynamic>{
                'message': <String, dynamic>{
                  'code': 'support_ticket_created',
                  'text': 'Support ticket created successfully.',
                },
                'data': <String, dynamic>{
                  'id': 't-new-101',
                  'user_uuid_id': 'u-42',
                  'source_app': capturedCreateBody!['source_app'],
                  'status': 'open',
                  'category': capturedCreateBody!['category'],
                  'priority': capturedCreateBody!['priority'],
                  'subject': capturedCreateBody!['subject'],
                  'created_at': '2026-12-27T04:10:00Z',
                  'updated_at': '2026-12-27T04:10:00Z',
                  'messages': <dynamic>[
                    <String, dynamic>{
                      'id': 'm-new-1',
                      'sender': 'user',
                      'body': capturedCreateBody!['body'],
                      'attachment_reference':
                          capturedCreateBody!['attachment_reference'],
                      'timestamp': '2026-12-27T04:10:00Z',
                      'read': false,
                    },
                  ],
                },
              },
              201,
            );
          }
          return _jsonStreamResponse(<String, dynamic>{}, 404);
        });

        final InMemoryBrowserFileAdapter files = InMemoryBrowserFileAdapter(
          nextPickedFile: PickedBrowserFile(
            fileName: 'huge.bin',
            bytes: Uint8List(SupportsConfig.maxAttachmentBytes + 1),
            contentType: 'application/octet-stream',
          ),
        );

        final SupportsDependencies deps = SupportsDependencies.create(
          httpClient: mockHttp,
          browserStorage: InMemoryBrowserStorageAdapter(
            initialUri: Uri.parse(
              'https://supports.asodya.com/?app=tasks&category=bug&priority=high&subject=Sync+delay',
            ),
            initialCookies: <String, String>{'csrf': 'csrf-123'},
          ),
          browserFileAdapter: files,
        );

        await tester.pumpWidget(
          SupportsApp(
            dependencies: deps,
            avatarImageProviderBuilder: (Uri uri) => _StubAvatarProvider(uri),
          ),
        );
        await tester.pumpAndSettle();

        // Opened straight to Create Ticket with prefill applied and open-margin 3D avatar on desktop.
        expect(find.text('Create Support Ticket'), findsOneWidget);
        expect(find.text('Prefilled source app: Tasks'), findsOneWidget);
        expect(find.text('Sync delay'), findsOneWidget);
        expect(find.byType(AsodyaFloatingAvatar), findsOneWidget);

        // Rejects >15 MiB file client-side.
        await tester.tap(
          find.byKey(const ValueKey<String>('create_ticket_attach_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Attachment exceeds the maximum allowed size of 15 MiB.'),
          findsOneWidget,
        );

        // Attach a valid screenshot and submit.
        files.nextPickedFile = PickedBrowserFile(
          fileName: 'screenshot.png',
          bytes: _samplePngBytes,
          contentType: 'image/png',
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('create_ticket_attach_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('screenshot.png'), findsOneWidget);

        await tester.enterText(
          find.byKey(const ValueKey<String>('create_ticket_body_field')),
          'Board items lag by 10 seconds after edit.',
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('create_ticket_submit_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('create_ticket_submit_button')),
        );
        await tester.pumpAndSettle();

        expect(uploadedAttachment, isTrue);
        expect(capturedCreateBody, isNotNull);
        expect(capturedCreateBody!['source_app'], 'tasks');
        expect(capturedCreateBody!['category'], 'bug');
        expect(capturedCreateBody!['priority'], 'high');
        expect(capturedCreateBody!['subject'], 'Sync delay');
        expect(
          capturedCreateBody!['attachment_reference'],
          'att-screenshot-1',
        );

        // Automatically transitioned to the newly created thread in Tickets view.
        expect(find.text('Support Tickets'), findsOneWidget);
        expect(
          find.text('Board items lag by 10 seconds after edit.'),
          findsOneWidget,
        );
        expect(find.text('att-screenshot-1'), findsOneWidget);

        deps.dispose();
      },
    );

    testWidgets(
      'surfaces Rule 28 Option 2 backend validation error cleanly and hides open-margin 3D avatar on mobile',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final MockClient mockHttp = MockClient((http.Request request) async {
          if (request.url.path.endsWith('version.json')) {
            return http.Response(jsonEncode(_versionPayload()), 200);
          }
          if (request.url.path == '/user/profile/v1/') {
            return http.Response(jsonEncode(_memberProfilePayload()), 200);
          }
          if (request.method == 'GET' &&
              request.url.path == '/apps/support/v1/tickets') {
            return http.Response(
              jsonEncode(<String, dynamic>{'message': 'OK', 'data': <dynamic>[]}),
              200,
            );
          }
          if (request.method == 'POST' &&
              request.url.path == '/apps/support/v1/tickets') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'message': <String, dynamic>{
                  'code': 'validation_error',
                  'text': 'Source app is not accepting new tickets.',
                },
                'data': null,
              }),
              422,
            );
          }
          return http.Response('{}', 404);
        });

        final SupportsDependencies deps = SupportsDependencies.create(
          httpClient: mockHttp,
          browserStorage: InMemoryBrowserStorageAdapter(
            initialUri: Uri.parse('https://supports.asodya.com/?app=cortex'),
            initialCookies: <String, String>{'csrf': 'csrf-mobile'},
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

        // Decorative side avatar is hidden on compact mobile (<600px) per C3D5_asodya.
        expect(find.byType(AsodyaFloatingAvatar), findsNothing);
        expect(
          find.byKey(AsodyaWorkspaceShell.mobileBottomBarKey),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const ValueKey<String>('create_ticket_body_field')),
          'Streaming token stopped early.',
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('create_ticket_submit_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('create_ticket_submit_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Source app is not accepting new tickets.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        deps.dispose();
      },
    );
  });

  group('Ticket Inbox filters, Thread, Attachments, Replies, Status, and Internal Notes Guard', () {
    testWidgets(
      'filters inbox, opens thread, never renders internal_notes, previews and downloads attachments, posts reply, and closes/reopens ticket',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        String currentStatus = 'open';
        bool markedRead = false;
        bool repliedWithAttachment = false;
        final List<String> fetchedAttachmentRefs = <String>[];

        final MockClient mockHttp = MockClient.streaming((
          http.BaseRequest request,
          http.ByteStream stream,
        ) async {
          final Uint8List rawBody = await stream.toBytes();
          final String path = request.url.path;

          if (path.endsWith('version.json')) {
            return _jsonStreamResponse(_versionPayload(), 200);
          }
          if (path == '/user/profile/v1/') {
            return _jsonStreamResponse(_memberProfilePayload(), 200);
          }
          if (request.method == 'GET' && path == '/apps/support/v1/tickets') {
            return _jsonStreamResponse(
              <String, dynamic>{
                'message': 'Support tickets retrieved successfully.',
                'data': <dynamic>[
                  <String, dynamic>{
                    'id': 't-100',
                    'user_uuid_id': 'u-42',
                    'source_app': 'tasks',
                    'status': currentStatus,
                    'category': 'bug',
                    'priority': 'high',
                    'subject': 'Board export crashes',
                    'created_at': '2026-12-26T09:00:00Z',
                    'updated_at': '2026-12-26T10:00:00Z',
                  },
                  <String, dynamic>{
                    'id': 't-200',
                    'user_uuid_id': 'u-42',
                    'source_app': 'reports',
                    'status': 'resolved',
                    'category': 'feature',
                    'priority': 'low',
                    'subject': 'Export CSV header',
                    'created_at': '2026-12-25T09:00:00Z',
                    'updated_at': '2026-12-25T10:00:00Z',
                  },
                ],
              },
              200,
            );
          }
          if (request.method == 'GET' &&
              path == '/apps/support/v1/tickets/t-100') {
            return _jsonStreamResponse(
              <String, dynamic>{
                'message': 'Ticket detail retrieved.',
                'data': <String, dynamic>{
                  'id': 't-100',
                  'user_uuid_id': 'u-42',
                  'source_app': 'tasks',
                  'status': currentStatus,
                  'category': 'bug',
                  'priority': 'high',
                  'subject': 'Board export crashes',
                  'created_at': '2026-12-26T09:00:00Z',
                  'updated_at': '2026-12-26T10:00:00Z',
                  'messages': <dynamic>[
                    <String, dynamic>{
                      'id': 'm-1',
                      'sender': 'user',
                      'body': 'CSV download fails with 500.',
                      'attachment_reference': 'att-img-1',
                      'timestamp': '2026-12-26T09:00:00Z',
                      'read': true,
                    },
                    <String, dynamic>{
                      'id': 'm-2',
                      'sender': 'admin',
                      'body': 'We found the bug and staged a fix.',
                      'timestamp': '2026-12-26T10:00:00Z',
                      'read': false,
                    },
                  ],
                  'internal_notes': <dynamic>[
                    <String, dynamic>{
                      'id': 'note-secret',
                      'author_user_uuid_id': 'admin-9',
                      'body': 'CONFIDENTIAL ADMIN ONLY INTERNAL NOTE',
                      'created_at': '2026-12-26T09:30:00Z',
                    },
                  ],
                },
              },
              200,
            );
          }
          if (request.method == 'PATCH' &&
              path == '/apps/support/v1/tickets/t-100/read') {
            markedRead = true;
            return _jsonStreamResponse(
              <String, dynamic>{
                'message': 'Marked read.',
                'data': <String, dynamic>{'messages_marked_read': 1},
              },
              200,
            );
          }
          if (request.method == 'GET' &&
              path == '/apps/support/v1/attachments/att-img-1') {
            fetchedAttachmentRefs.add('att-img-1');
            return http.StreamedResponse(
              Stream<List<int>>.value(_samplePngBytes),
              200,
              headers: <String, String>{
                'content-type': 'image/png',
                'content-disposition': 'attachment; filename="crash_trace.png"',
                'content-length': '${_samplePngBytes.length}',
              },
            );
          }
          if (request.method == 'POST' &&
              path == '/apps/support/v1/attachments') {
            return _jsonStreamResponse(
              <String, dynamic>{
                'message': 'Uploaded.',
                'data': <String, dynamic>{
                  'attachment_reference': 'att-reply-log',
                },
              },
              201,
            );
          }
          if (request.method == 'POST' &&
              path == '/apps/support/v1/tickets/t-100/messages') {
            final Map<String, dynamic> payload =
                jsonDecode(utf8.decode(rawBody)) as Map<String, dynamic>;
            repliedWithAttachment =
                payload['attachment_reference'] == 'att-reply-log';
            return _jsonStreamResponse(
              <String, dynamic>{
                'message': 'Reply posted.',
                'data': <String, dynamic>{
                  'id': 'm-3',
                  'sender': 'user',
                  'body': payload['body'],
                  'attachment_reference': payload['attachment_reference'],
                  'timestamp': '2026-12-27T05:00:00Z',
                  'read': false,
                },
              },
              201,
            );
          }
          if (request.method == 'PATCH' &&
              path == '/apps/support/v1/tickets/t-100/status') {
            final Map<String, dynamic> payload =
                jsonDecode(utf8.decode(rawBody)) as Map<String, dynamic>;
            currentStatus = payload['status'] as String;
            return _jsonStreamResponse(
              <String, dynamic>{
                'message': <String, dynamic>{
                  'code': 'support_ticket_status_updated',
                  'text': 'Support ticket status updated successfully.',
                },
                'data': <String, dynamic>{
                  'id': 't-100',
                  'user_uuid_id': 'u-42',
                  'source_app': 'tasks',
                  'status': currentStatus,
                  'category': 'bug',
                  'priority': 'high',
                  'updated_at': '2026-12-27T05:05:00Z',
                },
              },
              200,
            );
          }
          return _jsonStreamResponse(<String, dynamic>{}, 404);
        });

        final InMemoryBrowserFileAdapter files = InMemoryBrowserFileAdapter(
          nextPickedFile: PickedBrowserFile(
            fileName: 'reply.log',
            bytes: Uint8List.fromList(utf8.encode('stacktrace line 1')),
            contentType: 'text/plain',
          ),
        );

        final SupportsDependencies deps = SupportsDependencies.create(
          httpClient: mockHttp,
          browserStorage: InMemoryBrowserStorageAdapter(
            initialUri: Uri.parse('https://supports.asodya.com/'),
            initialCookies: <String, String>{'csrf': 'csrf-thread'},
          ),
          browserFileAdapter: files,
        );

        await tester.pumpWidget(
          SupportsApp(
            dependencies: deps,
            avatarImageProviderBuilder: (Uri uri) => _StubAvatarProvider(uri),
          ),
        );
        await tester.pumpAndSettle();

        // Navigate to Tickets destination via sidebar.
        await tester.tap(find.byKey(AsodyaWorkspaceShell.navItemKey('tickets')));
        await tester.pumpAndSettle();

        expect(find.text('Board export crashes'), findsOneWidget);
        expect(find.text('Export CSV header'), findsOneWidget);

        // Filter by status = Resolved.
        await tester.tap(
          find.byKey(
            AsodyaFilterBar.optionKey(SupportTicketStatus.resolved),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Board export crashes'), findsNothing);
        expect(find.text('Export CSV header'), findsOneWidget);

        // Filter search with no match -> shows emptySearch AsodyaEmptyState and Clear Filters.
        await tester.enterText(
          find.byKey(const ValueKey<String>('ticket_search_field')),
          'nonexistent-query-xyz',
        );
        await tester.pumpAndSettle();
        expect(find.text('No matching tickets'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('ticket_clear_filters_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Board export crashes'), findsOneWidget);

        // Open ticket t-100 thread.
        await tester.tap(
          find.byKey(const ValueKey<String>('inbox_ticket_t-100')),
        );
        await tester.pumpAndSettle();

        expect(markedRead, isTrue);
        expect(find.text('CSV download fails with 500.'), findsOneWidget);
        expect(
          find.text('We found the bug and staged a fix.'),
          findsOneWidget,
        );
        // STRICT SECURITY CHECK: internal_notes must NEVER render in user portal.
        expect(
          find.textContaining('CONFIDENTIAL ADMIN ONLY INTERNAL NOTE'),
          findsNothing,
        );

        // Preview and download authenticated attachment via GET /apps/support/v1/attachments/att-img-1.
        await tester.tap(find.text('Preview'));
        await tester.pumpAndSettle();
        expect(fetchedAttachmentRefs, <String>['att-img-1']);
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('crash_trace.png'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('attachment_preview_image')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(
            const ValueKey<String>('attachment_preview_download_button'),
          ),
        );
        await tester.pumpAndSettle();
        expect(files.savedFiles, hasLength(1));
        expect(files.savedFiles.first.fileName, 'crash_trace.png');

        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        // Reply with attached file.
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('ticket_reply_attach_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('ticket_reply_attach_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('reply.log'), findsOneWidget);

        await tester.enterText(
          find.byKey(const ValueKey<String>('ticket_reply_body_field')),
          'Thanks, attached the extra log file.',
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('ticket_reply_send_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('ticket_reply_send_button')),
        );
        await tester.pumpAndSettle();

        expect(repliedWithAttachment, isTrue);
        expect(
          find.text('Thanks, attached the extra log file.'),
          findsOneWidget,
        );
        expect(find.text('att-reply-log'), findsOneWidget);

        // Owner transitions: Close Ticket -> closed, then Reopen Ticket -> open.
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('thread_close_ticket_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('thread_close_ticket_button')),
        );
        await tester.pumpAndSettle();
        expect(currentStatus, 'closed');
        expect(
          find.byKey(const ValueKey<String>('thread_reopen_ticket_button')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey<String>('thread_reopen_ticket_button')),
        );
        await tester.pumpAndSettle();
        expect(currentStatus, 'open');
        expect(
          find.byKey(const ValueKey<String>('thread_close_ticket_button')),
          findsOneWidget,
        );

        deps.dispose();
      },
    );

    testWidgets(
      'supports tablet rail/drawer and mobile list-to-thread drill-down cleanly',
      (WidgetTester tester) async {
        final MockClient mockHttp = MockClient((http.Request request) async {
          if (request.url.path.endsWith('version.json')) {
            return http.Response(jsonEncode(_versionPayload()), 200);
          }
          if (request.url.path == '/user/profile/v1/') {
            return http.Response(jsonEncode(_memberProfilePayload()), 200);
          }
          if (request.url.path == '/apps/support/v1/tickets') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'message': 'OK',
                'data': <dynamic>[
                  <String, dynamic>{
                    'id': 't-mob-1',
                    'user_uuid_id': 'u-42',
                    'source_app': 'tasks',
                    'status': 'open',
                    'category': 'general',
                    'priority': 'normal',
                    'subject': 'Mobile test ticket',
                    'created_at': '2026-12-26T09:00:00Z',
                    'updated_at': '2026-12-26T09:00:00Z',
                  },
                ],
              }),
              200,
            );
          }
          if (request.url.path == '/apps/support/v1/tickets/t-mob-1') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'message': 'OK',
                'data': <String, dynamic>{
                  'id': 't-mob-1',
                  'user_uuid_id': 'u-42',
                  'source_app': 'tasks',
                  'status': 'open',
                  'category': 'general',
                  'priority': 'normal',
                  'subject': 'Mobile test ticket',
                  'messages': <dynamic>[
                    <String, dynamic>{
                      'id': 'm-mob-1',
                      'sender': 'user',
                      'body': 'Opened from mobile viewport.',
                      'timestamp': '2026-12-26T09:00:00Z',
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

        // 1. Tablet Option A: 56px 2-element top bar (zero tablet rail) + 300px endDrawer.
        tester.view.physicalSize = const Size(768, 1024);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final SupportsDependencies tabletDeps = SupportsDependencies.create(
          httpClient: mockHttp,
          browserStorage: InMemoryBrowserStorageAdapter(),
          browserFileAdapter: InMemoryBrowserFileAdapter(),
        );

        await tester.pumpWidget(
          SupportsApp(
            dependencies: tabletDeps,
            avatarImageProviderBuilder: (Uri uri) => _StubAvatarProvider(uri),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(AsodyaWorkspaceShell.tabletRailKey), findsNothing);
        expect(
          tester.getSize(find.byKey(AsodyaWorkspaceShell.topBarKey)).height,
          AsodyaSpacing.mobileHeaderHeight,
        );
        await tester.tap(find.byKey(AsodyaWorkspaceShell.mobileDrawerButtonKey));
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byKey(AsodyaWorkspaceShell.mobileDrawerKey)).width,
          AsodyaSpacing.tabletDrawerWidth,
        );
        await tester.tap(find.byKey(AsodyaWorkspaceShell.mobileDrawerCloseKey));
        await tester.pumpAndSettle();
        tabletDeps.dispose();

        // 2. Mobile list -> thread drill-down -> Back to Tickets (390x844).
        tester.view.physicalSize = const Size(390, 844);
        final SupportsDependencies mobileDeps = SupportsDependencies.create(
          httpClient: mockHttp,
          browserStorage: InMemoryBrowserStorageAdapter(),
          browserFileAdapter: InMemoryBrowserFileAdapter(),
        );

        await tester.pumpWidget(
          SupportsApp(
            dependencies: mobileDeps,
            avatarImageProviderBuilder: (Uri uri) => _StubAvatarProvider(uri),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(AsodyaWorkspaceShell.bottomNavItemKey('tickets')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Mobile test ticket'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('inbox_ticket_t-mob-1')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Opened from mobile viewport.'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('thread_back_button')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey<String>('thread_back_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Support Tickets'), findsOneWidget);
        expect(tester.takeException(), isNull);

        mobileDeps.dispose();
      },
    );

    testWidgets(
      'lists all 13 Asodya source_app options, infers filename extension fallback, and renders inline attachment errors with retry',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        // Verify SupportAppCatalog exposes every registered Asodya ecosystem app.
        final Set<String> catalogSlugs = SupportAppCatalog.knownApps
            .map((SupportAppOption o) => o.slug)
            .toSet();
        for (final String slug in const <String>[
          'tasks',
          'annotations',
          'certifications',
          'cortex',
          'reports',
          'parallax',
          'oryzelo',
          'domain',
          'profile',
          'supports',
          'admin',
          'auth_apps',
          'autodroid',
        ]) {
          expect(catalogSlugs, contains(slug));
        }

        int attachmentAttempts = 0;
        final MockClient mockHttp = MockClient.streaming((
          http.BaseRequest request,
          http.ByteStream stream,
        ) async {
          await stream.toBytes();
          final String path = request.url.path;
          if (path.endsWith('version.json')) {
            return _jsonStreamResponse(_versionPayload(), 200);
          }
          if (path == '/user/profile/v1/') {
            return _jsonStreamResponse(_memberProfilePayload(), 200);
          }
          if (request.method == 'GET' && path == '/apps/support/v1/tickets') {
            return _jsonStreamResponse(<String, dynamic>{
              'message': 'OK',
              'data': <dynamic>[
                <String, dynamic>{
                  'id': 't-err-1',
                  'user_uuid_id': 'u-42',
                  'source_app': 'supports',
                  'status': 'open',
                  'category': 'bug',
                  'priority': 'high',
                  'subject': 'Attachment error retry check',
                  'created_at': '2026-12-29T09:00:00Z',
                  'updated_at': '2026-12-29T09:00:00Z',
                },
              ],
            }, 200);
          }
          if (request.method == 'GET' &&
              path == '/apps/support/v1/tickets/t-err-1') {
            return _jsonStreamResponse(<String, dynamic>{
              'message': 'OK',
              'data': <String, dynamic>{
                'id': 't-err-1',
                'user_uuid_id': 'u-42',
                'source_app': 'supports',
                'status': 'open',
                'category': 'bug',
                'priority': 'high',
                'subject': 'Attachment error retry check',
                'messages': <dynamic>[
                  <String, dynamic>{
                    'id': 'm-err-1',
                    'sender': 'user',
                    'body': 'Attached screenshot without content-disposition.',
                    'attachment_reference': 'deadbeef1234567890abcdef12345678',
                    'timestamp': '2026-12-29T09:00:00Z',
                    'read': true,
                  },
                ],
              },
            }, 200);
          }
          if (request.method == 'GET' &&
              path ==
                  '/apps/support/v1/attachments/deadbeef1234567890abcdef12345678') {
            attachmentAttempts += 1;
            if (attachmentAttempts == 1) {
              return _jsonStreamResponse(<String, dynamic>{
                'message': <String, dynamic>{
                  'code': 'attachment_not_found',
                  'text': 'Attachment not found.',
                },
                'data': null,
              }, 404);
            }
            // Retry succeeds WITHOUT Content-Disposition -> infers .png from Content-Type!
            return http.StreamedResponse(
              Stream<List<int>>.value(_samplePngBytes),
              200,
              headers: <String, String>{
                'content-type': 'image/png',
              },
            );
          }
          return _jsonStreamResponse(<String, dynamic>{'message': 'OK', 'data': null}, 200);
        });

        final SupportsDependencies deps = SupportsDependencies.create(
          httpClient: mockHttp,
          browserStorage: InMemoryBrowserStorageAdapter(),
          browserFileAdapter: InMemoryBrowserFileAdapter(),
        );
        await tester.pumpWidget(
          SupportsApp(
            dependencies: deps,
            avatarImageProviderBuilder: (Uri uri) => _StubAvatarProvider(uri),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(AsodyaWorkspaceShell.navItemKey('tickets')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('inbox_ticket_t-err-1')),
        );
        await tester.pumpAndSettle();

        // 1st click: 404 renders inline error directly on the attachment card.
        await tester.tap(find.text('Preview'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(
            const ValueKey<String>(
              'attachment_error_deadbeef1234567890abcdef12345678',
            ),
          ),
          findsOneWidget,
        );
        expect(find.text('Retry Preview'), findsOneWidget);

        // 2nd click: Retry succeeds, clears inline error, and infers .png extension!
        await tester.tap(find.text('Retry Preview'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(
            const ValueKey<String>(
              'attachment_error_deadbeef1234567890abcdef12345678',
            ),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text('deadbeef1234567890abcdef12345678.png'),
          ),
          findsOneWidget,
        );
        deps.dispose();
      },
    );
  });
}
