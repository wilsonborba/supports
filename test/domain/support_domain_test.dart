import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:reports_view/reports_view.dart';
import 'package:supports/dal/local/browser_storage_adapter.dart';
import 'package:supports/dal/remote/auth_session_client.dart';
import 'package:supports/dal/remote/gateway_http_client.dart';
import 'package:supports/dal/remote/support_api_client.dart';
import 'package:supports/dal/remote/support_metrics_client.dart';
import 'package:supports/domain/controllers/support_tickets_controller.dart';
import 'package:supports/domain/models/support_enums.dart';
import 'package:supports/domain/models/support_message.dart';
import 'package:supports/domain/models/support_metrics_summary.dart';
import 'package:supports/domain/models/support_ticket.dart';
import 'package:supports/domain/models/user_profile.dart';
import 'package:supports/domain/repositories/auth_repository.dart';
import 'package:supports/domain/repositories/support_metrics_repository.dart';
import 'package:supports/domain/repositories/support_repository.dart';
import 'package:supports/domain/services/auth_session_service.dart';
import 'package:supports/domain/services/support_metrics_service.dart';
import 'package:supports/domain/services/support_ticket_service.dart';
import 'package:supports/presentation/frontend/handlers/support_reports_adapter.dart';
import 'package:supports/presentation/frontend/handlers/theme_mode_mapper.dart';

void main() {
  group('UserThemePreference and presentation mapping', () {
    test('maps pure Dart UserThemePreference to Flutter ThemeMode in presentation', () {
      expect(
        mapUserThemePreference(UserThemePreference.dark),
        ThemeMode.dark,
      );
      expect(
        mapUserThemePreference(UserThemePreference.light),
        ThemeMode.light,
      );
      expect(
        mapUserThemePreference(UserThemePreference.system),
        ThemeMode.system,
      );
      expect(mapUserThemePreference(null), ThemeMode.system);
    });
  });

  group('AuthSessionService SSO and prefill preservation', () {
    test('persists ?app= prefill on unauthenticated visit and restores it after /sync exchange', () async {
      bool hasSession = false;
      final MockClient mockHttp = MockClient((http.Request request) async {
        if (request.url.path == '/apps/api/v1/exchange') {
          hasSession = true;
          return http.Response(
            jsonEncode(<String, dynamic>{'message': 'Success', 'data': null}),
            200,
          );
        }
        if (request.url.path == '/user/profile/v1/') {
          if (!hasSession) {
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
          }
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': <String, dynamic>{
                'code': 'profile_retrieved',
                'text': 'User profile retrieved successfully.',
              },
              'data': <String, dynamic>{
                'user_uuid_id': 'u-99',
                'email': 'wilson@asodya.com',
                'first_name': 'Wilson',
                'access_level': 0,
                'is_active': true,
                'theme_mode': 'dark',
                'minimal_3d_mode': false,
              },
            }),
            200,
          );
        }
        return http.Response('Not Found', 404);
      });

      final InMemoryBrowserStorageAdapter storage = InMemoryBrowserStorageAdapter(
        initialUri: Uri.parse(
          'https://supports.asodya.com/?app=annotations&category=bug',
        ),
      );
      final GatewayHttpClient gateway = GatewayHttpClient(
        httpClient: mockHttp,
        browserStorage: storage,
      );
      final AuthSessionService service = AuthSessionService(
        repository: RemoteAuthRepository(
          client: AuthSessionClient(gatewayClient: gateway),
          browserStorage: storage,
        ),
      );

      final AuthBootstrapResult first = await service.bootstrapSession();
      expect(first.isAuthenticated, isFalse);
      expect(first.prefill.sourceApp, 'annotations');
      expect(first.prefill.category, SupportCategory.bug);
      expect(first.signInUri?.host, 'auth.asodya.com');

      final AuthBootstrapResult second = await service.bootstrapSession(
        initialUri: Uri.parse(
          'https://supports.asodya.com/sync?auth_exchange_token=tok-123',
        ),
      );
      expect(second.isAuthenticated, isTrue);
      expect(second.exchangedToken, isTrue);
      expect(second.profile?.userUuidId, 'u-99');
      expect(second.profile?.themePreference, UserThemePreference.dark);
      expect(second.prefill.sourceApp, 'annotations');
      expect(second.prefill.category, SupportCategory.bug);
      expect(storage.lastReplacedPath, '/?app=annotations&category=bug');
    });
  });

  group('SupportTicketService and SupportTicketsController', () {
    test('enforces owner status transition rules and handles two-step attachment creation', () async {
      final MockClient mockHttp = MockClient.streaming(
        (http.BaseRequest request, http.ByteStream stream) async {
          await stream.toBytes();
          if (request.method == 'POST' &&
              request.url.path == '/apps/support/v1/attachments') {
            return http.StreamedResponse(
              Stream<List<int>>.value(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'message': 'Attachment uploaded successfully.',
                    'data': <String, dynamic>{
                      'attachment_reference': 'att-upload-1',
                    },
                  }),
                ),
              ),
              201,
            );
          }
          if (request.method == 'POST' &&
              request.url.path == '/apps/support/v1/tickets') {
            return http.StreamedResponse(
              Stream<List<int>>.value(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'message': 'Support ticket created successfully.',
                    'data': <String, dynamic>{
                      'id': 't-created',
                      'user_uuid_id': 'u-1',
                      'source_app': 'tasks',
                      'status': 'open',
                      'category': 'bug',
                      'priority': 'high',
                      'subject': 'Attachment test',
                      'created_at': '2026-12-27T01:00:00Z',
                      'updated_at': '2026-12-27T01:00:00Z',
                      'messages': <dynamic>[
                        <String, dynamic>{
                          'id': 'm-1',
                          'sender': 'user',
                          'body': 'Details attached.',
                          'attachment_reference': 'att-upload-1',
                          'timestamp': '2026-12-27T01:00:00Z',
                          'read': false,
                        },
                      ],
                    },
                  }),
                ),
              ),
              201,
            );
          }
          if (request.method == 'PATCH' &&
              request.url.path == '/apps/support/v1/tickets/t-created/status') {
            return http.StreamedResponse(
              Stream<List<int>>.value(
                utf8.encode(
                  jsonEncode(<String, dynamic>{
                    'message': <String, dynamic>{
                      'code': 'support_ticket_status_updated',
                      'text': 'Support ticket status updated successfully.',
                    },
                    'data': <String, dynamic>{
                      'id': 't-created',
                      'user_uuid_id': 'u-1',
                      'source_app': 'tasks',
                      'status': 'closed',
                      'category': 'bug',
                      'priority': 'high',
                      'updated_at': '2026-12-27T02:00:00Z',
                    },
                  }),
                ),
              ),
              200,
            );
          }
          return http.StreamedResponse(
            Stream<List<int>>.value(utf8.encode('{}')),
            404,
          );
        },
      );

      final GatewayHttpClient gateway = GatewayHttpClient(
        httpClient: mockHttp,
        browserStorage: InMemoryBrowserStorageAdapter(
          initialCookies: <String, String>{'csrf': 'csrf-1'},
        ),
      );
      final SupportTicketService ticketService = SupportTicketService(
        repository: RemoteSupportRepository(
          client: SupportApiClient(gatewayClient: gateway),
        ),
      );
      final SupportMetricsService metricsService = SupportMetricsService(
        repository: RemoteSupportMetricsRepository(
          client: SupportMetricsClient(gatewayClient: gateway),
        ),
      );
      final SupportTicketsController controller = SupportTicketsController(
        ticketService: ticketService,
        metricsService: metricsService,
      );

      final SupportTicket? created = await controller.createTicket(
        const CreateSupportTicketInput(
          sourceApp: 'tasks',
          subject: 'Attachment test',
          body: 'Details attached.',
          category: SupportCategory.bug,
          priority: SupportPriority.high,
        ),
        attachment: PendingAttachmentUpload(
          fileName: 'log.txt',
          bytes: Uint8List.fromList(utf8.encode('sample-log')),
          contentType: 'text/plain',
        ),
      );

      expect(created, isNotNull);
      expect(created!.messages.first.attachmentReference, 'att-upload-1');

      final SupportTicket? forbidden = await controller.transitionTicketStatus(
        ticket: created,
        targetStatus: SupportTicketStatus.resolved,
        isAdmin: false,
      );
      expect(forbidden, isNull);
      expect(
        controller.errorMessage,
        contains('only set status to closed or open'),
      );

      final SupportTicket? closed = await controller.transitionTicketStatus(
        ticket: created,
        targetStatus: SupportTicketStatus.closed,
        isAdmin: false,
      );
      expect(closed, isNotNull);
      expect(closed!.status, SupportTicketStatus.closed);
      expect(closed.messages, hasLength(1));
      expect(controller.metrics?.closedTickets, 1);
    });
  });

  group('SupportMetricsClient, SupportMetricsService, and SupportReportsAdapter', () {
    test('computes open, resolved, average response, and presentation reports_view datasets', () async {
      final GatewayHttpClient gateway = GatewayHttpClient(
        httpClient: MockClient((_) async => http.Response('Not Found', 404)),
        browserStorage: InMemoryBrowserStorageAdapter(),
      );
      final SupportMetricsClient metricsClient = SupportMetricsClient(
        gatewayClient: gateway,
        clock: () => DateTime.utc(2026, 12, 27, 4, 0, 0),
      );
      final SupportMetricsService service = SupportMetricsService(
        repository: RemoteSupportMetricsRepository(client: metricsClient),
      );

      final List<SupportTicket> tickets = <SupportTicket>[
        SupportTicket(
          id: 't-1',
          userUuidId: 'u-1',
          sourceApp: 'tasks',
          status: SupportTicketStatus.open,
          category: SupportCategory.bug,
          priority: SupportPriority.high,
          createdAt: DateTime.utc(2026, 12, 26, 10, 0),
          messages: <SupportMessage>[
            SupportMessage(
              id: 'm-1',
              sender: SupportMessageSender.user,
              body: 'Issue',
              timestamp: DateTime.utc(2026, 12, 26, 10, 0),
              read: true,
            ),
            SupportMessage(
              id: 'm-2',
              sender: SupportMessageSender.admin,
              body: 'Investigating',
              timestamp: DateTime.utc(2026, 12, 26, 11, 0),
              read: false,
            ),
          ],
        ),
        SupportTicket(
          id: 't-2',
          userUuidId: 'u-1',
          sourceApp: 'annotations',
          status: SupportTicketStatus.resolved,
          category: SupportCategory.feature,
          priority: SupportPriority.normal,
          createdAt: DateTime.utc(2026, 12, 25, 10, 0),
          resolvedAt: DateTime.utc(2026, 12, 25, 14, 0),
          messages: <SupportMessage>[
            SupportMessage(
              id: 'm-3',
              sender: SupportMessageSender.user,
              body: 'Idea',
              timestamp: DateTime.utc(2026, 12, 25, 10, 0),
              read: true,
            ),
            SupportMessage(
              id: 'm-4',
              sender: SupportMessageSender.admin,
              body: 'Completed',
              timestamp: DateTime.utc(2026, 12, 25, 12, 0),
              read: true,
            ),
          ],
        ),
      ];

      final SupportMetricsSummary summary = await service.loadSummary(
        tickets: tickets,
        preferRemote: true,
        lang: 'en',
      );

      expect(summary.source, SupportMetricsSource.derivedFromTickets);
      expect(summary.totalTickets, 2);
      expect(summary.openTickets, 1);
      expect(summary.resolvedTickets, 1);
      expect(summary.unreadMessages, 1);
      expect(summary.averageResponseDuration, const Duration(minutes: 90));
      expect(summary.formattedAverageResponse, '1h 30m');
      expect(summary.averageResolutionDuration, const Duration(hours: 4));
      expect(summary.reportsPortalUri.toString(), 'https://reports.asodya.com');
      expect(
        summary.reportsDetailUri.toString(),
        'https://reports.asodya.com/projects/support/reports/support-overview?lang=en',
      );
      expect(
        SupportReportsAdapter.buildReportUri(
          portalBaseUri: summary.reportsPortalUri,
          project: 'support',
          report: 'support-overview',
          lang: 'en',
        ),
        summary.reportsDetailUri,
      );

      final DatasetPage kpiPage = SupportReportsAdapter.toKpiDatasetPage(summary);
      expect(kpiPage.rows.first['open_tickets'], 1);
      expect(kpiPage.rows.first['resolved_tickets'], 1);
      expect(kpiPage.rows.first['avg_response_hours'], closeTo(1.5, 0.01));

      final DatasetPage statusPage =
          SupportReportsAdapter.toStatusBreakdownDatasetPage(summary);
      expect(statusPage.rows, hasLength(4));

      final DatasetPage appPage =
          SupportReportsAdapter.toAppBreakdownDatasetPage(summary);
      expect(appPage.rows, hasLength(2));
    });
  });
}
