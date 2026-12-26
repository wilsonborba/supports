import 'dart:typed_data';

import 'package:meta/meta.dart';

import '../../core/settings.dart';
import '../models/support_attachment.dart';
import '../models/support_enums.dart';
import '../models/support_message.dart';
import '../models/support_ticket.dart';
import '../repositories/support_repository.dart';

/// Immutable payload for a file awaiting upload to `/apps/support/v1/attachments`.
@immutable
class PendingAttachmentUpload {
  PendingAttachmentUpload({
    required this.fileName,
    required Uint8List bytes,
    this.contentType = 'application/octet-stream',
  }) : bytes = Uint8List.fromList(bytes);

  final String fileName;
  final Uint8List bytes;
  final String contentType;
}

/// Domain service coordinating ticket lifecycle rules, reply submission,
/// owner status transitions, admin metadata updates, and attachment handling.
class SupportTicketService {
  SupportTicketService({required SupportRepository repository})
      : _repository = repository;

  final SupportRepository _repository;

  /// Lists tickets matching [filter].
  Future<List<SupportTicket>> loadTickets({
    SupportTicketFilter filter = const SupportTicketFilter(),
  }) {
    return _repository.listTickets(filter: filter);
  }

  /// Loads a ticket with its complete thread and optionally marks messages read.
  Future<SupportTicket> loadTicketDetail(
    String ticketId, {
    bool markAsRead = false,
  }) async {
    SupportTicket detail = await _repository.getTicketDetail(ticketId);
    if (markAsRead && detail.unreadMessageCount > 0) {
      final int marked = await _repository.markTicketRead(ticketId);
      if (marked > 0) {
        detail = detail.copyWith(
          messages: detail.messages
              .map((SupportMessage msg) => msg.copyWith(read: true))
              .toList(growable: false),
        );
      }
    }
    return detail;
  }

  /// Creates a support ticket, uploading [attachment] first when provided.
  Future<SupportTicket> createTicket(
    CreateSupportTicketInput input, {
    PendingAttachmentUpload? attachment,
  }) async {
    String? attachmentRef = input.attachmentReference;
    if (attachment != null) {
      final SupportAttachment uploaded = await uploadAttachment(attachment);
      attachmentRef = uploaded.reference;
    }

    final CreateSupportTicketInput resolvedInput = CreateSupportTicketInput(
      sourceApp: input.sourceApp,
      body: input.body,
      subject: input.subject,
      attachmentReference: attachmentRef,
      category: input.category,
      priority: input.priority,
    );
    return _repository.createTicket(resolvedInput);
  }

  /// Appends a reply message to [ticketId], uploading [attachment] first when provided.
  Future<SupportMessage> replyToTicket({
    required String ticketId,
    required String body,
    PendingAttachmentUpload? attachment,
    String? attachmentReference,
  }) async {
    String? resolvedRef = attachmentReference;
    if (attachment != null) {
      final SupportAttachment uploaded = await uploadAttachment(attachment);
      resolvedRef = uploaded.reference;
    }
    return _repository.postReply(
      ticketId,
      body: body,
      attachmentReference: resolvedRef,
    );
  }

  /// Updates the status of [ticket] while enforcing owner transition rules:
  /// owners may only transition to `closed` or `open` (reopen); administrators
  /// may transition to any valid [SupportTicketStatus].
  Future<SupportTicket> transitionTicketStatus({
    required SupportTicket ticket,
    required SupportTicketStatus targetStatus,
    required bool isAdmin,
  }) async {
    if (!isAdmin && !targetStatus.isOwnerAllowedTarget) {
      throw StateError(
        'Ticket owners may only set status to closed or open.',
      );
    }
    final SupportTicket updatedIndex = await _repository.updateTicketStatus(
      ticket.id,
      targetStatus,
    );
    return ticket.mergeIndexMetadata(updatedIndex);
  }

  /// Updates ticket metadata (category, priority, assigned admin). Admin only.
  Future<SupportTicket> updateTicketMetadata({
    required SupportTicket ticket,
    required UpdateSupportTicketMetadataInput input,
    required bool isAdmin,
  }) async {
    if (!isAdmin) {
      throw StateError(
        'Administrator access is required to update ticket metadata.',
      );
    }
    final SupportTicket updatedIndex = await _repository.updateTicketMetadata(
      ticket.id,
      input,
    );
    return ticket.mergeIndexMetadata(updatedIndex);
  }

  /// Appends an administrator-only internal note to [ticketId].
  Future<SupportInternalNote> addInternalNote({
    required String ticketId,
    required String body,
    required bool isAdmin,
  }) {
    if (!isAdmin) {
      throw StateError(
        'Administrator access is required to add internal notes.',
      );
    }
    return _repository.addInternalNote(ticketId, body: body);
  }

  /// Marks every message on [ticketId] as read and returns the updated count.
  Future<int> markTicketRead(String ticketId) =>
      _repository.markTicketRead(ticketId);

  /// Marks a single message on [ticketId] as read.
  Future<void> markMessageRead(String ticketId, String messageId) =>
      _repository.markMessageRead(ticketId, messageId);

  /// Validates and uploads one attachment file (max 15 MiB).
  Future<SupportAttachment> uploadAttachment(PendingAttachmentUpload upload) {
    if (upload.bytes.isEmpty) {
      throw ArgumentError('Attachment file must not be empty.');
    }
    if (upload.bytes.length > SupportsConfig.maxAttachmentBytes) {
      throw ArgumentError(
        'Attachment exceeds the maximum allowed size of 15 MiB.',
      );
    }
    return _repository.uploadAttachment(
      fileName: upload.fileName,
      bytes: upload.bytes,
      contentType: upload.contentType,
    );
  }

  /// Downloads an owner-authorized or admin-authorized attachment stream.
  Future<SupportAttachmentDownload> downloadAttachment(String attachmentRef) =>
      _repository.downloadAttachment(attachmentRef);
}
