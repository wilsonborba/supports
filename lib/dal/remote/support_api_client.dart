import 'dart:typed_data';

import '../../core/settings.dart';
import '../../core/utils/api_envelope.dart';
import '../../domain/models/support_attachment.dart';
import '../../domain/models/support_enums.dart';
import '../../domain/models/support_message.dart';
import '../../domain/models/support_ticket.dart';
import 'gateway_http_client.dart';

/// Gateway REST client covering every `/apps/support/v1/*` route in `api_for_apps`.
class SupportApiClient {
  SupportApiClient({required GatewayHttpClient gatewayClient})
      : _gateway = gatewayClient;

  final GatewayHttpClient _gateway;

  SupportsConfig get config => _gateway.config;

  /// `GET /apps/support/v1/tickets`
  Future<List<SupportTicket>> listTickets({
    SupportTicketFilter filter = const SupportTicketFilter(),
  }) async {
    _validateFilter(filter);
    final ApiEnvelope<List<SupportTicket>> envelope =
        await _gateway.getJson<List<SupportTicket>>(
      '/apps/support/v1/tickets',
      queryParameters: filter.toQueryParameters(),
      dataParser: (dynamic rawData) {
        if (rawData is! List) {
          return const <SupportTicket>[];
        }
        return rawData
            .whereType<Map<dynamic, dynamic>>()
            .map(
              (Map<dynamic, dynamic> row) =>
                  SupportTicket.fromJson(Map<String, dynamic>.from(row)),
            )
            .toList(growable: false);
      },
    );
    return envelope.data;
  }

  /// `POST /apps/support/v1/tickets`
  Future<SupportTicket> createTicket(CreateSupportTicketInput input) async {
    _validateCreateInput(input);
    final ApiEnvelope<SupportTicket> envelope =
        await _gateway.postJson<SupportTicket>(
      '/apps/support/v1/tickets',
      includeCsrf: true,
      body: input.toJson(),
      dataParser: _parseTicketMap,
    );
    return envelope.data;
  }

  /// `GET /apps/support/v1/tickets/{ticket_id}`
  Future<SupportTicket> getTicketDetail(String ticketId) async {
    final String id = _requireNonEmptySegment(ticketId, 'ticketId');
    final ApiEnvelope<SupportTicket> envelope =
        await _gateway.getJson<SupportTicket>(
      '/apps/support/v1/tickets/${Uri.encodeComponent(id)}',
      dataParser: _parseTicketMap,
    );
    return envelope.data;
  }

  /// `POST /apps/support/v1/tickets/{ticket_id}/messages`
  Future<SupportMessage> postReply(
    String ticketId, {
    required String body,
    String? attachmentReference,
  }) async {
    final String id = _requireNonEmptySegment(ticketId, 'ticketId');
    final String normalizedBody = _validateMessageBody(body);
    final String? normalizedAttachment = _validateOptionalAttachmentRef(
      attachmentReference,
    );
    final ApiEnvelope<SupportMessage> envelope =
        await _gateway.postJson<SupportMessage>(
      '/apps/support/v1/tickets/${Uri.encodeComponent(id)}/messages',
      includeCsrf: true,
      body: <String, dynamic>{
        'body': normalizedBody,
        'attachment_reference': normalizedAttachment,
      },
      dataParser: (dynamic rawData) {
        if (rawData is! Map) {
          throw const ApiException(
            statusCode: 502,
            code: 'invalid_message_payload',
            text: 'Reply response did not contain a message object.',
          );
        }
        return SupportMessage.fromJson(Map<String, dynamic>.from(rawData));
      },
    );
    return envelope.data;
  }

  /// `PATCH /apps/support/v1/tickets/{ticket_id}/read`
  Future<int> markTicketRead(String ticketId) async {
    final String id = _requireNonEmptySegment(ticketId, 'ticketId');
    final ApiEnvelope<int> envelope = await _gateway.patchJson<int>(
      '/apps/support/v1/tickets/${Uri.encodeComponent(id)}/read',
      includeCsrf: true,
      dataParser: (dynamic rawData) {
        if (rawData is Map) {
          return (rawData['messages_marked_read'] as num?)?.toInt() ?? 0;
        }
        return 0;
      },
    );
    return envelope.data;
  }

  /// `PATCH /apps/support/v1/tickets/{ticket_id}/messages/{message_id}/read`
  Future<void> markMessageRead(String ticketId, String messageId) async {
    final String encodedTicket = Uri.encodeComponent(
      _requireNonEmptySegment(ticketId, 'ticketId'),
    );
    final String encodedMessage = Uri.encodeComponent(
      _requireNonEmptySegment(messageId, 'messageId'),
    );
    await _gateway.patchJson<void>(
      '/apps/support/v1/tickets/$encodedTicket/messages/$encodedMessage/read',
      includeCsrf: true,
      dataParser: (_) {},
    );
  }

  /// `PATCH /apps/support/v1/tickets/{ticket_id}/status`
  ///
  /// Returns the updated ticket metadata parsed from the Rule 28 Option 2
  /// `SupportTicketEnvelope`.
  Future<SupportTicket> updateTicketStatus(
    String ticketId,
    SupportTicketStatus status,
  ) async {
    final String id = _requireNonEmptySegment(ticketId, 'ticketId');
    final ApiEnvelope<SupportTicket> envelope =
        await _gateway.patchJson<SupportTicket>(
      '/apps/support/v1/tickets/${Uri.encodeComponent(id)}/status',
      includeCsrf: true,
      body: <String, dynamic>{'status': status.apiValue},
      dataParser: _parseTicketMap,
    );
    return envelope.data;
  }

  /// `PATCH /apps/support/v1/tickets/{ticket_id}` (Administrator only)
  Future<SupportTicket> updateTicketMetadata(
    String ticketId,
    UpdateSupportTicketMetadataInput input,
  ) async {
    final String id = _requireNonEmptySegment(ticketId, 'ticketId');
    if (input.isEmpty) {
      throw ArgumentError(
        'Provide at least one metadata field to update: category, priority, or assignedAdminId.',
      );
    }
    final ApiEnvelope<SupportTicket> envelope =
        await _gateway.patchJson<SupportTicket>(
      '/apps/support/v1/tickets/${Uri.encodeComponent(id)}',
      includeCsrf: true,
      body: input.toJson(),
      dataParser: _parseTicketMap,
    );
    return envelope.data;
  }

  /// `POST /apps/support/v1/tickets/{ticket_id}/internal-notes` (Administrator only)
  Future<SupportInternalNote> addInternalNote(
    String ticketId, {
    required String body,
  }) async {
    final String id = _requireNonEmptySegment(ticketId, 'ticketId');
    final String normalizedBody = _validateMessageBody(body);
    final ApiEnvelope<SupportInternalNote> envelope =
        await _gateway.postJson<SupportInternalNote>(
      '/apps/support/v1/tickets/${Uri.encodeComponent(id)}/internal-notes',
      includeCsrf: true,
      body: <String, dynamic>{'body': normalizedBody},
      dataParser: (dynamic rawData) {
        if (rawData is! Map) {
          throw const ApiException(
            statusCode: 502,
            code: 'invalid_internal_note_payload',
            text: 'Internal note response did not contain a note object.',
          );
        }
        return SupportInternalNote.fromJson(Map<String, dynamic>.from(rawData));
      },
    );
    return envelope.data;
  }

  /// `POST /apps/support/v1/attachments`
  ///
  /// Uploads a multipart file (`file` field, maximum 15 MiB) and returns a
  /// [SupportAttachment] with its `attachment_reference` and authenticated
  /// download URI.
  Future<SupportAttachment> uploadAttachment({
    required String fileName,
    required Uint8List bytes,
    String contentType = 'application/octet-stream',
  }) async {
    final String safeName =
        fileName.trim().isEmpty ? 'attachment' : fileName.trim();
    if (bytes.isEmpty) {
      throw ArgumentError('Attachment file must not be empty.');
    }
    if (bytes.length > SupportsConfig.maxAttachmentBytes) {
      throw ArgumentError(
        'Attachment exceeds the maximum allowed size of 15 MiB.',
      );
    }

    final ApiEnvelope<String> envelope = await _gateway.postMultipartFile<String>(
      '/apps/support/v1/attachments',
      fieldName: 'file',
      fileName: safeName,
      bytes: bytes,
      contentType: contentType,
      includeCsrf: true,
      dataParser: (dynamic rawData) {
        if (rawData is Map && rawData['attachment_reference'] is String) {
          final String ref = (rawData['attachment_reference'] as String).trim();
          if (ref.isNotEmpty) {
            return ref;
          }
        }
        throw const ApiException(
          statusCode: 502,
          code: 'invalid_attachment_response',
          text: 'Upload response did not include attachment_reference.',
        );
      },
    );

    final String reference = envelope.data;
    return SupportAttachment(
      reference: reference,
      fileName: safeName,
      contentType: contentType,
      sizeBytes: bytes.length,
      downloadUri: config.attachmentDownloadUri(reference),
    );
  }

  /// `GET /apps/support/v1/attachments/{attachment_ref}`
  ///
  /// Streams an owner-authorized or admin-authorized support attachment through
  /// the gateway using the session cookie.
  Future<SupportAttachmentDownload> downloadAttachment(
    String attachmentRef,
  ) async {
    final String validated = validateAttachmentReference(attachmentRef);
    final GatewayBinaryResponse response = await _gateway.getBinary(
      '/apps/support/v1/attachments/${Uri.encodeComponent(validated)}',
    );
    final String contentType =
        response.header('content-type') ?? 'application/octet-stream';
    final String fallbackName = _fallbackFileNameWithExtension(
      validated,
      contentType,
    );
    final String fileName = extractFilenameFromContentDisposition(
      response.header('content-disposition'),
      fallback: fallbackName,
    );
    final int? contentLength = int.tryParse(
      response.header('content-length') ?? '',
    );
    final String? etag = response.header('etag');

    return SupportAttachmentDownload(
      reference: validated,
      fileName: fileName,
      contentType: contentType,
      bytes: response.bytes,
      contentLength: contentLength,
      etag: etag,
    );
  }

  /// Appends a safe file extension derived from [contentType] when [reference]
  /// does not already end with an extension (for example, raw 32-hex FSM keys).
  static String _fallbackFileNameWithExtension(
    String reference,
    String contentType,
  ) {
    if (reference.contains('.')) {
      return reference;
    }
    final String mime = contentType.split(';').first.trim().toLowerCase();
    const Map<String, String> extByMime = <String, String>{
      'image/png': '.png',
      'image/jpeg': '.jpg',
      'image/webp': '.webp',
      'image/gif': '.gif',
      'image/bmp': '.bmp',
      'image/avif': '.avif',
      'application/pdf': '.pdf',
      'text/plain': '.txt',
      'text/csv': '.csv',
      'text/markdown': '.md',
      'application/json': '.json',
      'application/zip': '.zip',
      'application/gzip': '.gz',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet': '.xlsx',
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document': '.docx',
      'application/vnd.openxmlformats-officedocument.presentationml.presentation': '.pptx',
      'video/mp4': '.mp4',
      'video/webm': '.webm',
      'audio/mpeg': '.mp3',
      'audio/wav': '.wav',
    };
    final String? ext = extByMime[mime];
    return ext != null ? '$reference$ext' : reference;
  }

  /// Validates an attachment reference using the exact constraints enforced by
  /// `api_for_apps/src/domain/services/support.rs`.
  static String validateAttachmentReference(String rawRef) {
    final String trimmed = rawRef.trim();
    if (trimmed.isEmpty ||
        trimmed.length > SupportsConfig.maxAttachmentRefLength ||
        trimmed.contains('/') ||
        trimmed.contains('\\') ||
        trimmed.contains('..') ||
        trimmed.contains('?') ||
        trimmed.contains('#') ||
        RegExp(r'[\x00-\x20\x7F]').hasMatch(trimmed)) {
      throw ArgumentError.value(
        rawRef,
        'attachmentRef',
        'Attachment reference is invalid.',
      );
    }
    return trimmed;
  }

  /// Extracts a filename from a `Content-Disposition` header (`filename*=` or
  /// `filename=`), falling back safely to [fallback].
  static String extractFilenameFromContentDisposition(
    String? headerValue, {
    required String fallback,
  }) {
    if (headerValue == null || headerValue.trim().isEmpty) {
      return fallback;
    }
    final List<String> parts = headerValue.split(';').skip(1).toList();
    for (final String part in parts) {
      final String trimmed = part.trim();
      final String lower = trimmed.toLowerCase();
      if (lower.startsWith('filename*=')) {
        String value = trimmed.substring('filename*='.length).trim();
        value = _stripQuotes(value);
        final int charsetSplit = value.indexOf("''");
        final String encoded =
            charsetSplit >= 0 ? value.substring(charsetSplit + 2) : value;
        try {
          final String decoded = Uri.decodeComponent(encoded).trim();
          if (decoded.isNotEmpty) {
            return decoded;
          }
        } catch (_) {}
      }
    }
    for (final String part in parts) {
      final String trimmed = part.trim();
      final String lower = trimmed.toLowerCase();
      if (lower.startsWith('filename=')) {
        final String candidate =
            _stripQuotes(trimmed.substring('filename='.length).trim()).trim();
        if (candidate.isNotEmpty) {
          return candidate;
        }
      }
    }
    return fallback;
  }

  static String _stripQuotes(String value) {
    if (value.length >= 2 && value.startsWith('"') && value.endsWith('"')) {
      return value.substring(1, value.length - 1);
    }
    return value;
  }

  static SupportTicket _parseTicketMap(dynamic rawData) {
    if (rawData is! Map) {
      throw const ApiException(
        statusCode: 502,
        code: 'invalid_ticket_payload',
        text: 'Support ticket response did not contain a ticket object.',
      );
    }
    return SupportTicket.fromJson(Map<String, dynamic>.from(rawData));
  }

  static void _validateFilter(SupportTicketFilter filter) {
    if (filter.limit < 1 || filter.limit > SupportsConfig.maxListLimit) {
      throw ArgumentError.value(
        filter.limit,
        'limit',
        'Limit must be between 1 and ${SupportsConfig.maxListLimit}.',
      );
    }
    if (filter.offset < 0 || filter.offset > SupportsConfig.maxListOffset) {
      throw ArgumentError.value(
        filter.offset,
        'offset',
        'Offset must be between 0 and ${SupportsConfig.maxListOffset}.',
      );
    }
    if (filter.sourceApp != null &&
        filter.sourceApp!.trim().length > SupportsConfig.maxSourceAppLength) {
      throw ArgumentError.value(
        filter.sourceApp,
        'sourceApp',
        'Source app filter exceeds ${SupportsConfig.maxSourceAppLength} characters.',
      );
    }
  }

  static void _validateCreateInput(CreateSupportTicketInput input) {
    final String app = input.sourceApp.trim();
    if (app.length < SupportsConfig.minSourceAppLength ||
        app.length > SupportsConfig.maxSourceAppLength) {
      throw ArgumentError.value(
        input.sourceApp,
        'sourceApp',
        'source_app must be between 2 and 64 characters.',
      );
    }
    _validateMessageBody(input.body);
    if (input.subject != null &&
        input.subject!.trim().length > SupportsConfig.maxSubjectLength) {
      throw ArgumentError.value(
        input.subject,
        'subject',
        'Subject must not exceed ${SupportsConfig.maxSubjectLength} characters.',
      );
    }
    _validateOptionalAttachmentRef(input.attachmentReference);
  }

  static String _validateMessageBody(String body) {
    final String trimmed = body.trim();
    if (trimmed.isEmpty || trimmed.length > SupportsConfig.maxMessageBodyLength) {
      throw ArgumentError.value(
        body,
        'body',
        'Message body must be between 1 and ${SupportsConfig.maxMessageBodyLength} characters.',
      );
    }
    return trimmed;
  }

  static String? _validateOptionalAttachmentRef(String? reference) {
    if (reference == null || reference.trim().isEmpty) {
      return null;
    }
    final String trimmed = reference.trim();
    if (trimmed.length > SupportsConfig.maxAttachmentRefLength) {
      throw ArgumentError.value(
        reference,
        'attachmentReference',
        'attachment_reference must not exceed ${SupportsConfig.maxAttachmentRefLength} characters.',
      );
    }
    return trimmed;
  }

  static String _requireNonEmptySegment(String value, String name) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(value, name, '$name must not be empty.');
    }
    return trimmed;
  }
}
