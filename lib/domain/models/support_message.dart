import 'package:flutter/foundation.dart';

import 'support_enums.dart';

/// Immutable support thread message matching `SupportMessageModel` in `openapi.json`.
@immutable
class SupportMessage {
  const SupportMessage({
    required this.id,
    required this.sender,
    required this.body,
    required this.timestamp,
    this.attachmentReference,
    this.read = false,
  });

  final String id;
  final SupportMessageSender sender;
  final String body;
  final DateTime timestamp;
  final String? attachmentReference;
  final bool read;

  bool get hasAttachment =>
      attachmentReference != null && attachmentReference!.trim().isNotEmpty;

  SupportMessage copyWith({
    String? id,
    SupportMessageSender? sender,
    String? body,
    DateTime? timestamp,
    String? attachmentReference,
    bool clearAttachmentReference = false,
    bool? read,
  }) {
    return SupportMessage(
      id: id ?? this.id,
      sender: sender ?? this.sender,
      body: body ?? this.body,
      timestamp: timestamp ?? this.timestamp,
      attachmentReference: clearAttachmentReference
          ? null
          : (attachmentReference ?? this.attachmentReference),
      read: read ?? this.read,
    );
  }

  factory SupportMessage.fromJson(Map<String, dynamic> json) {
    final String? rawAttachment = json['attachment_reference'] as String?;
    final String trimmedAttachment = (rawAttachment ?? '').trim();
    final String rawTimestamp = (json['timestamp'] as String? ?? '').trim();
    final DateTime parsedTimestamp =
        DateTime.tryParse(rawTimestamp)?.toUtc() ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

    return SupportMessage(
      id: (json['id'] as String? ?? '').trim(),
      sender: SupportMessageSender.parse(json['sender'] as String?),
      body: (json['body'] as String? ?? ''),
      attachmentReference: trimmedAttachment.isEmpty ? null : trimmedAttachment,
      timestamp: parsedTimestamp,
      read: json['read'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'sender': sender.apiValue,
    'body': body,
    'attachment_reference': attachmentReference,
    'timestamp': timestamp.toUtc().toIso8601String(),
    'read': read,
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is SupportMessage &&
        other.id == id &&
        other.sender == sender &&
        other.body == body &&
        other.attachmentReference == attachmentReference &&
        other.timestamp.isAtSameMomentAs(timestamp) &&
        other.read == read;
  }

  @override
  int get hashCode => Object.hash(
    id,
    sender,
    body,
    attachmentReference,
    timestamp.toUtc(),
    read,
  );
}

/// Immutable admin-only internal staff note matching `SupportInternalNoteModel`.
@immutable
class SupportInternalNote {
  const SupportInternalNote({
    required this.id,
    required this.authorUserUuidId,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String authorUserUuidId;
  final String body;
  final DateTime createdAt;

  factory SupportInternalNote.fromJson(Map<String, dynamic> json) {
    final String rawCreated = (json['created_at'] as String? ?? '').trim();
    final DateTime parsedCreated =
        DateTime.tryParse(rawCreated)?.toUtc() ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

    return SupportInternalNote(
      id: (json['id'] as String? ?? '').trim(),
      authorUserUuidId: (json['author_user_uuid_id'] as String? ?? '').trim(),
      body: json['body'] as String? ?? '',
      createdAt: parsedCreated,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'author_user_uuid_id': authorUserUuidId,
    'body': body,
    'created_at': createdAt.toUtc().toIso8601String(),
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is SupportInternalNote &&
        other.id == id &&
        other.authorUserUuidId == authorUserUuidId &&
        other.body == body &&
        other.createdAt.isAtSameMomentAs(createdAt);
  }

  @override
  int get hashCode =>
      Object.hash(id, authorUserUuidId, body, createdAt.toUtc());
}
