import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supports/core/settings.dart';
import 'package:supports/core/utils/api_envelope.dart';
import 'package:supports/dal/local/browser_storage_adapter.dart';
import 'package:supports/dal/remote/gateway_http_client.dart';
import 'package:supports/dal/remote/support_api_client.dart';
import 'package:supports/domain/models/support_attachment.dart';
import 'package:supports/domain/models/support_enums.dart';
import 'package:supports/domain/models/support_message.dart';
import 'package:supports/domain/models/support_ticket.dart';

void main() {
  group('SupportApiClient', () {
    late InMemoryBrowserStorageAdapter storage;

    setUp(() {
      storage = InMemoryBrowserStorageAdapter(
        initialCookies: <String, String>{'csrf': 'csrf-abc-123'},
      );
    });

    test('lists tickets with source_app, status, limit, and offset filters', () async {
      final MockClient mockHttp = MockClient((http.Request request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/apps/support/v1/tickets');
        expect(request.url.queryParameters, <String, String>{
          'source_app': 'tasks',
          'status': 'open',
          'limit': '25',
          'offset': '10',
        });
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': 'Support tickets retrieved successfully.',
            'data': <dynamic>[
              <String, dynamic>{
                'id': 'ticket-1',
                'user_id': 'u-1',
                'user_uuid_id': 'u-1',
                'source_app': 'tasks',
                'status': 'open',
                'category': 'bug',
                'priority': 'high',
                'assigned_admin_id': null,
                'resolved_at': null,
                'created_at': '2026-12-26T10:00:00Z',
                'updated_at': '2026-12-26T11:00:00Z',
              },
            ],
          }),
          200,
        );
      });

      final SupportApiClient client = SupportApiClient(
        gatewayClient: GatewayHttpClient(
          httpClient: mockHttp,
          browserStorage: storage,
        ),
      );

      final List<SupportTicket> tickets = await client.listTickets(
        filter: const SupportTicketFilter(
          sourceApp: 'Tasks',
          status: SupportTicketStatus.open,
          limit: 25,
          offset: 10,
        ),
      );

      expect(tickets, hasLength(1));
      expect(tickets.first.id, 'ticket-1');
      expect(tickets.first.userUuidId, 'u-1');
      expect(tickets.first.category, SupportCategory.bug);
      expect(tickets.first.priority, SupportPriority.high);
    });

    test('creates ticket with CSRF header and full metadata payload', () async {
      late Map<String, dynamic> sentJson;
      final MockClient mockHttp = MockClient((http.Request request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/apps/support/v1/tickets');
        expect(request.headers['X-CSRF-Token'], 'csrf-abc-123');
        sentJson = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': 'Support ticket created successfully.',
            'data': <String, dynamic>{
              'id': 'ticket-2',
              'user_id': 'u-1',
              'user_uuid_id': 'u-1',
              'source_app': 'tasks',
              'status': 'open',
              'category': 'bug',
              'priority': 'urgent',
              'subject': 'Board filter error',
              'created_at': '2026-12-27T01:00:00Z',
              'updated_at': '2026-12-27T01:00:00Z',
              'messages': <dynamic>[
                <String, dynamic>{
                  'id': 'm-1',
                  'sender': 'user',
                  'body': 'Filter fails on mobile.',
                  'attachment_reference': 'att-101',
                  'timestamp': '2026-12-27T01:00:00Z',
                  'read': false,
                },
              ],
            },
          }),
          201,
        );
      });

      final SupportApiClient client = SupportApiClient(
        gatewayClient: GatewayHttpClient(
          httpClient: mockHttp,
          browserStorage: storage,
        ),
      );

      final SupportTicket created = await client.createTicket(
        const CreateSupportTicketInput(
          sourceApp: 'tasks',
          subject: 'Board filter error',
          body: 'Filter fails on mobile.',
          attachmentReference: 'att-101',
          category: SupportCategory.bug,
          priority: SupportPriority.urgent,
        ),
      );

      expect(sentJson['source_app'], 'tasks');
      expect(sentJson['category'], 'bug');
      expect(sentJson['priority'], 'urgent');
      expect(sentJson['attachment_reference'], 'att-101');
      expect(created.id, 'ticket-2');
      expect(created.subject, 'Board filter error');
      expect(created.messages, hasLength(1));
      expect(created.messages.first.attachmentReference, 'att-101');
    });

    test('fetches ticket detail, posts reply, and marks ticket and message read', () async {
      final List<String> seenRequests = <String>[];
      final MockClient mockHttp = MockClient((http.Request request) async {
        seenRequests.add('${request.method} ${request.url.path}');
        if (request.method == 'GET' &&
            request.url.path == '/apps/support/v1/tickets/ticket-3') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': 'Support ticket retrieved successfully.',
              'data': <String, dynamic>{
                'id': 'ticket-3',
                'user_uuid_id': 'u-1',
                'source_app': 'annotations',
                'status': 'pending',
                'category': 'account',
                'priority': 'normal',
                'subject': 'Sync issue',
                'messages_available': true,
                'messages': <dynamic>[
                  <String, dynamic>{
                    'id': 'm-1',
                    'sender': 'user',
                    'body': 'Initial question',
                    'timestamp': '2026-12-27T01:00:00Z',
                    'read': true,
                  },
                  <String, dynamic>{
                    'id': 'm-2',
                    'sender': 'admin',
                    'body': 'Please share a screenshot.',
                    'timestamp': '2026-12-27T01:30:00Z',
                    'read': false,
                  },
                ],
                'internal_notes': <dynamic>[
                  <String, dynamic>{
                    'id': 'n-1',
                    'author_user_uuid_id': 'admin-1',
                    'body': 'Checked logs.',
                    'created_at': '2026-12-27T01:25:00Z',
                  },
                ],
              },
            }),
            200,
          );
        }
        if (request.method == 'POST' &&
            request.url.path == '/apps/support/v1/tickets/ticket-3/messages') {
          expect(request.headers['X-CSRF-Token'], 'csrf-abc-123');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': 'Message posted successfully.',
              'data': <String, dynamic>{
                'id': 'm-3',
                'sender': 'user',
                'body': 'Attached screenshot.',
                'attachment_reference': 'att-202',
                'timestamp': '2026-12-27T01:45:00Z',
                'read': false,
              },
            }),
            201,
          );
        }
        if (request.method == 'PATCH' &&
            request.url.path == '/apps/support/v1/tickets/ticket-3/read') {
          expect(request.headers['X-CSRF-Token'], 'csrf-abc-123');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': 'Support ticket marked as read.',
              'data': <String, dynamic>{'messages_marked_read': 2},
            }),
            200,
          );
        }
        if (request.method == 'PATCH' &&
            request.url.path == '/apps/support/v1/tickets/ticket-3/messages/m-2/read') {
          expect(request.headers['X-CSRF-Token'], 'csrf-abc-123');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': 'Message marked as read.',
              'data': null,
            }),
            200,
          );
        }
        return http.Response('Unexpected', 500);
      });

      final SupportApiClient client = SupportApiClient(
        gatewayClient: GatewayHttpClient(
          httpClient: mockHttp,
          browserStorage: storage,
        ),
      );

      final SupportTicket detail = await client.getTicketDetail('ticket-3');
      expect(detail.messages, hasLength(2));
      expect(detail.internalNotes, hasLength(1));
      expect(detail.unreadStaffMessageCount, 1);

      final SupportMessage reply = await client.postReply(
        'ticket-3',
        body: 'Attached screenshot.',
        attachmentReference: 'att-202',
      );
      expect(reply.id, 'm-3');
      expect(reply.attachmentReference, 'att-202');

      final int marked = await client.markTicketRead('ticket-3');
      expect(marked, 2);

      await client.markMessageRead('ticket-3', 'm-2');
      expect(seenRequests, hasLength(4));
    });

    test('updates ticket status, admin metadata, and internal notes using Rule 28 Option 2 envelopes', () async {
      final MockClient mockHttp = MockClient((http.Request request) async {
        expect(request.headers['X-CSRF-Token'], 'csrf-abc-123');
        if (request.method == 'PATCH' &&
            request.url.path == '/apps/support/v1/tickets/t-9/status') {
          final Map<String, dynamic> body =
              jsonDecode(request.body) as Map<String, dynamic>;
          expect(body, <String, dynamic>{'status': 'closed'});
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': <String, dynamic>{
                'code': 'support_ticket_status_updated',
                'text': 'Support ticket status updated successfully.',
              },
              'data': <String, dynamic>{
                'id': 't-9',
                'user_uuid_id': 'u-1',
                'source_app': 'tasks',
                'status': 'closed',
                'category': 'general',
                'priority': 'normal',
                'updated_at': '2026-12-27T02:00:00Z',
              },
            }),
            200,
          );
        }
        if (request.method == 'PATCH' &&
            request.url.path == '/apps/support/v1/tickets/t-9') {
          final Map<String, dynamic> body =
              jsonDecode(request.body) as Map<String, dynamic>;
          expect(body.containsKey('assigned_admin_id'), isTrue);
          expect(body['assigned_admin_id'], isNull);
          expect(body['priority'], 'urgent');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': <String, dynamic>{
                'code': 'support_ticket_updated',
                'text': 'Support ticket metadata updated successfully.',
              },
              'data': <String, dynamic>{
                'id': 't-9',
                'user_uuid_id': 'u-1',
                'source_app': 'tasks',
                'status': 'closed',
                'category': 'bug',
                'priority': 'urgent',
                'assigned_admin_id': null,
              },
            }),
            200,
          );
        }
        if (request.method == 'POST' &&
            request.url.path == '/apps/support/v1/tickets/t-9/internal-notes') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': <String, dynamic>{
                'code': 'internal_note_created',
                'text': 'Internal note added successfully.',
              },
              'data': <String, dynamic>{
                'id': 'note-1',
                'author_user_uuid_id': 'admin-1',
                'body': 'Escalated.',
                'created_at': '2026-12-27T02:05:00Z',
              },
            }),
            201,
          );
        }
        return http.Response('Unexpected', 500);
      });

      final SupportApiClient client = SupportApiClient(
        gatewayClient: GatewayHttpClient(
          httpClient: mockHttp,
          browserStorage: storage,
        ),
      );

      final SupportTicket closed = await client.updateTicketStatus(
        't-9',
        SupportTicketStatus.closed,
      );
      expect(closed.status, SupportTicketStatus.closed);

      final SupportTicket updatedMeta = await client.updateTicketMetadata(
        't-9',
        const UpdateSupportTicketMetadataInput(
          category: SupportCategory.bug,
          priority: SupportPriority.urgent,
          clearAssignedAdmin: true,
        ),
      );
      expect(updatedMeta.priority, SupportPriority.urgent);
      expect(updatedMeta.assignedAdminId, isNull);

      final SupportInternalNote note = await client.addInternalNote(
        't-9',
        body: 'Escalated.',
      );
      expect(note.id, 'note-1');
      expect(note.authorUserUuidId, 'admin-1');
    });

    test('uploads multipart attachment and streams authenticated download', () async {
      final MockClient mockHttp = MockClient.streaming(
        (http.BaseRequest request, http.ByteStream bodyStream) async {
          if (request.method == 'POST' &&
              request.url.path == '/apps/support/v1/attachments') {
            expect(request.headers['X-CSRF-Token'], 'csrf-abc-123');
            final List<int> bodyBytes = await bodyStream.toBytes();
            final String multipartBody = utf8.decode(
              bodyBytes,
              allowMalformed: true,
            );
            expect(multipartBody, contains('name="file"'));
            expect(multipartBody, contains('filename="trace.txt"'));
            expect(multipartBody, contains('hello-support'));
            final List<int> responseBytes = utf8.encode(
              jsonEncode(<String, dynamic>{
                'message': 'Attachment uploaded successfully.',
                'data': <String, dynamic>{
                  'attachment_reference': 'att-ref-555',
                },
              }),
            );
            return http.StreamedResponse(
              Stream<List<int>>.value(responseBytes),
              201,
              headers: const <String, String>{'content-type': 'application/json'},
            );
          }
          if (request.method == 'GET' &&
              request.url.path == '/apps/support/v1/attachments/att-ref-555') {
            final List<int> payload = utf8.encode('hello-support');
            return http.StreamedResponse(
              Stream<List<int>>.value(payload),
              200,
              headers: const <String, String>{
                'content-type': 'text/plain; charset=utf-8',
                'content-disposition': 'attachment; filename="trace.txt"',
                'content-length': '13',
                'etag': '"etag-555"',
                'x-content-type-options': 'nosniff',
              },
            );
          }
          return http.StreamedResponse(
            Stream<List<int>>.value(
              utf8.encode(
                jsonEncode(<String, dynamic>{
                  'message': <String, dynamic>{
                    'code': 'support_attachment_forbidden',
                    'text': 'You do not have permission to access this attachment.',
                  },
                  'data': null,
                }),
              ),
            ),
            403,
          );
        },
      );

      final SupportApiClient client = SupportApiClient(
        gatewayClient: GatewayHttpClient(
          httpClient: mockHttp,
          browserStorage: storage,
        ),
      );

      final SupportAttachment uploaded = await client.uploadAttachment(
        fileName: 'trace.txt',
        bytes: Uint8List.fromList(utf8.encode('hello-support')),
        contentType: 'text/plain',
      );
      expect(uploaded.reference, 'att-ref-555');
      expect(
        uploaded.downloadUri.toString(),
        'https://api.asodya.com/apps/support/v1/attachments/att-ref-555',
      );

      final SupportAttachmentDownload download =
          await client.downloadAttachment('att-ref-555');
      expect(download.fileName, 'trace.txt');
      expect(download.contentType, 'text/plain; charset=utf-8');
      expect(download.etag, '"etag-555"');
      expect(utf8.decode(download.bytes), 'hello-support');

      await expectLater(
        client.downloadAttachment('other-user-ref'),
        throwsA(
          isA<ApiException>()
              .having((ApiException e) => e.statusCode, 'statusCode', 403)
              .having(
                (ApiException e) => e.code,
                'code',
                'support_attachment_forbidden',
              ),
        ),
      );
    });

    test('validates attachment size limit and reference safety locally', () async {
      final SupportApiClient client = SupportApiClient(
        gatewayClient: GatewayHttpClient(
          httpClient: MockClient((_) async => http.Response('', 200)),
          browserStorage: storage,
        ),
      );

      expect(
        () => client.uploadAttachment(
          fileName: 'empty.bin',
          bytes: Uint8List(0),
        ),
        throwsArgumentError,
      );
      expect(
        () => client.uploadAttachment(
          fileName: 'huge.bin',
          bytes: Uint8List(SupportsConfig.maxAttachmentBytes + 1),
        ),
        throwsArgumentError,
      );
      expect(
        () => client.downloadAttachment('../secret'),
        throwsArgumentError,
      );
      expect(
        SupportApiClient.extractFilenameFromContentDisposition(
          "attachment; filename*=UTF-8''report%20final.pdf",
          fallback: 'fallback',
        ),
        'report final.pdf',
      );
    });
  });
}
