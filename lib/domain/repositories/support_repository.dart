import 'dart:typed_data';

import '../../dal/remote/support_api_client.dart';
import '../models/support_attachment.dart';
import '../models/support_enums.dart';
import '../models/support_message.dart';
import '../models/support_ticket.dart';

/// Repository contract for `/apps/support/v1/*` ticket and attachment operations.
abstract class SupportRepository {
  Future<List<SupportTicket>> listTickets({
    SupportTicketFilter filter = const SupportTicketFilter(),
  });

  Future<SupportTicket> createTicket(CreateSupportTicketInput input);

  Future<SupportTicket> getTicketDetail(String ticketId);

  Future<SupportMessage> postReply(
    String ticketId, {
    required String body,
    String? attachmentReference,
  });

  Future<int> markTicketRead(String ticketId);

  Future<void> markMessageRead(String ticketId, String messageId);

  Future<SupportTicket> updateTicketStatus(
    String ticketId,
    SupportTicketStatus status,
  );

  Future<SupportTicket> updateTicketMetadata(
    String ticketId,
    UpdateSupportTicketMetadataInput input,
  );

  Future<SupportInternalNote> addInternalNote(
    String ticketId, {
    required String body,
  });

  Future<SupportAttachment> uploadAttachment({
    required String fileName,
    required Uint8List bytes,
    String contentType = 'application/octet-stream',
  });

  Future<SupportAttachmentDownload> downloadAttachment(String attachmentRef);
}

/// Default [SupportRepository] backed by [SupportApiClient].
class RemoteSupportRepository implements SupportRepository {
  RemoteSupportRepository({required SupportApiClient client}) : _client = client;

  final SupportApiClient _client;

  @override
  Future<List<SupportTicket>> listTickets({
    SupportTicketFilter filter = const SupportTicketFilter(),
  }) => _client.listTickets(filter: filter);

  @override
  Future<SupportTicket> createTicket(CreateSupportTicketInput input) =>
      _client.createTicket(input);

  @override
  Future<SupportTicket> getTicketDetail(String ticketId) =>
      _client.getTicketDetail(ticketId);

  @override
  Future<SupportMessage> postReply(
    String ticketId, {
    required String body,
    String? attachmentReference,
  }) => _client.postReply(
    ticketId,
    body: body,
    attachmentReference: attachmentReference,
  );

  @override
  Future<int> markTicketRead(String ticketId) =>
      _client.markTicketRead(ticketId);

  @override
  Future<void> markMessageRead(String ticketId, String messageId) =>
      _client.markMessageRead(ticketId, messageId);

  @override
  Future<SupportTicket> updateTicketStatus(
    String ticketId,
    SupportTicketStatus status,
  ) => _client.updateTicketStatus(ticketId, status);

  @override
  Future<SupportTicket> updateTicketMetadata(
    String ticketId,
    UpdateSupportTicketMetadataInput input,
  ) => _client.updateTicketMetadata(ticketId, input);

  @override
  Future<SupportInternalNote> addInternalNote(
    String ticketId, {
    required String body,
  }) => _client.addInternalNote(ticketId, body: body);

  @override
  Future<SupportAttachment> uploadAttachment({
    required String fileName,
    required Uint8List bytes,
    String contentType = 'application/octet-stream',
  }) => _client.uploadAttachment(
    fileName: fileName,
    bytes: bytes,
    contentType: contentType,
  );

  @override
  Future<SupportAttachmentDownload> downloadAttachment(String attachmentRef) =>
      _client.downloadAttachment(attachmentRef);
}
