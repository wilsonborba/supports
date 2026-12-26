import 'package:meta/meta.dart';

import '../../core/settings.dart';
import '../../core/utils/collection_equals.dart';
import 'support_enums.dart';
import 'support_message.dart';

/// Immutable support ticket aggregate matching `api_for_apps`
/// `SupportTicketIndexModel` and `SupportTicketDocumentModel`.
@immutable
class SupportTicket {
  SupportTicket({
    required this.id,
    required this.userUuidId,
    required this.sourceApp,
    required this.status,
    this.category = SupportCategory.general,
    this.priority = SupportPriority.normal,
    this.assignedAdminId,
    this.resolvedAt,
    this.createdAt,
    this.updatedAt,
    this.subject,
    List<SupportMessage> messages = const <SupportMessage>[],
    List<SupportInternalNote> internalNotes = const <SupportInternalNote>[],
    Map<String, dynamic> extra = const <String, dynamic>{},
    this.messagesAvailable = true,
  }) : messages = List<SupportMessage>.unmodifiable(messages),
       internalNotes = List<SupportInternalNote>.unmodifiable(internalNotes),
       extra = Map<String, dynamic>.unmodifiable(extra);

  final String id;
  final String userUuidId;
  final String sourceApp;
  final SupportTicketStatus status;
  final SupportCategory category;
  final SupportPriority priority;
  final String? assignedAdminId;
  final DateTime? resolvedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? subject;
  final List<SupportMessage> messages;
  final List<SupportInternalNote> internalNotes;
  final Map<String, dynamic> extra;
  final bool messagesAvailable;

  int get unreadMessageCount =>
      messages.where((SupportMessage message) => !message.read).length;

  int get unreadStaffMessageCount => messages
      .where((SupportMessage m) => m.sender.isStaff && !m.read)
      .length;

  /// True when a regular ticket owner may transition to [target].
  bool canOwnerTransitionTo(SupportTicketStatus target) {
    return target.isOwnerAllowedTarget && target != status;
  }

  /// First response duration between opening message and first admin reply.
  Duration? get firstResponseDuration {
    if (messages.isEmpty) {
      return null;
    }
    final DateTime start = createdAt ?? messages.first.timestamp;
    for (final SupportMessage message in messages) {
      if (message.sender.isStaff && !message.timestamp.isBefore(start)) {
        return message.timestamp.difference(start);
      }
    }
    return null;
  }

  /// Resolution duration between ticket creation and `resolved_at`.
  Duration? get resolutionDuration {
    if (createdAt == null || resolvedAt == null) {
      return null;
    }
    if (resolvedAt!.isBefore(createdAt!)) {
      return null;
    }
    return resolvedAt!.difference(createdAt!);
  }

  SupportTicket copyWith({
    String? id,
    String? userUuidId,
    String? sourceApp,
    SupportTicketStatus? status,
    SupportCategory? category,
    SupportPriority? priority,
    String? assignedAdminId,
    bool clearAssignedAdminId = false,
    DateTime? resolvedAt,
    bool clearResolvedAt = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? subject,
    bool clearSubject = false,
    List<SupportMessage>? messages,
    List<SupportInternalNote>? internalNotes,
    Map<String, dynamic>? extra,
    bool? messagesAvailable,
  }) {
    return SupportTicket(
      id: id ?? this.id,
      userUuidId: userUuidId ?? this.userUuidId,
      sourceApp: sourceApp ?? this.sourceApp,
      status: status ?? this.status,
      category: category ?? this.category,
      priority: priority ?? this.priority,
      assignedAdminId: clearAssignedAdminId
          ? null
          : (assignedAdminId ?? this.assignedAdminId),
      resolvedAt: clearResolvedAt ? null : (resolvedAt ?? this.resolvedAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      subject: clearSubject ? null : (subject ?? this.subject),
      messages: messages ?? this.messages,
      internalNotes: internalNotes ?? this.internalNotes,
      extra: extra ?? this.extra,
      messagesAvailable: messagesAvailable ?? this.messagesAvailable,
    );
  }

  /// Merges updated index metadata (from `PATCH /status` or `PATCH /tickets/{id}`)
  /// while keeping the loaded thread document fields intact.
  SupportTicket mergeIndexMetadata(SupportTicket updatedIndex) {
    return copyWith(
      status: updatedIndex.status,
      category: updatedIndex.category,
      priority: updatedIndex.priority,
      assignedAdminId: updatedIndex.assignedAdminId,
      clearAssignedAdminId: updatedIndex.assignedAdminId == null,
      resolvedAt: updatedIndex.resolvedAt,
      clearResolvedAt: updatedIndex.resolvedAt == null,
      updatedAt: updatedIndex.updatedAt ?? updatedAt,
    );
  }

  factory SupportTicket.fromJson(Map<String, dynamic> json) {
    final List<SupportMessage> parsedMessages = <SupportMessage>[];
    final dynamic rawMessages = json['messages'];
    if (rawMessages is List) {
      for (final dynamic item in rawMessages) {
        if (item is Map) {
          parsedMessages.add(
            SupportMessage.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final List<SupportInternalNote> parsedNotes = <SupportInternalNote>[];
    final dynamic rawNotes = json['internal_notes'];
    if (rawNotes is List) {
      for (final dynamic item in rawNotes) {
        if (item is Map) {
          parsedNotes.add(
            SupportInternalNote.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final dynamic rawExtra = json['extra'];
    final Map<String, dynamic> parsedExtra = rawExtra is Map
        ? Map<String, dynamic>.from(rawExtra)
        : const <String, dynamic>{};

    final String rawUuid =
        (json['user_uuid_id'] as String?) ??
        (json['user_id'] as String?) ??
        '';
    final String? rawSubject = json['subject'] as String?;
    final String? rawAssigned = json['assigned_admin_id'] as String?;

    return SupportTicket(
      id: (json['id'] as String? ?? '').trim(),
      userUuidId: rawUuid.trim(),
      sourceApp: (json['source_app'] as String? ?? '').trim().toLowerCase(),
      status: SupportTicketStatus.parseOrDefault(json['status'] as String?),
      category: SupportCategory.parseOrDefault(json['category'] as String?),
      priority: SupportPriority.parseOrDefault(json['priority'] as String?),
      assignedAdminId: rawAssigned != null && rawAssigned.trim().isNotEmpty
          ? rawAssigned.trim()
          : null,
      resolvedAt: _parseOptionalTimestamp(json['resolved_at']),
      createdAt: _parseOptionalTimestamp(json['created_at']),
      updatedAt: _parseOptionalTimestamp(json['updated_at']),
      subject: rawSubject != null && rawSubject.trim().isNotEmpty
          ? rawSubject.trim()
          : null,
      messages: parsedMessages,
      internalNotes: parsedNotes,
      extra: parsedExtra,
      messagesAvailable: json['messages_available'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'user_uuid_id': userUuidId,
    'source_app': sourceApp,
    'status': status.apiValue,
    'category': category.apiValue,
    'priority': priority.apiValue,
    'assigned_admin_id': assignedAdminId,
    'resolved_at': resolvedAt?.toUtc().toIso8601String(),
    'created_at': createdAt?.toUtc().toIso8601String(),
    'updated_at': updatedAt?.toUtc().toIso8601String(),
    'subject': subject,
    'messages': messages.map((SupportMessage m) => m.toJson()).toList(),
    'internal_notes':
        internalNotes.map((SupportInternalNote n) => n.toJson()).toList(),
    'extra': extra,
    'messages_available': messagesAvailable,
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is SupportTicket &&
        other.id == id &&
        other.userUuidId == userUuidId &&
        other.sourceApp == sourceApp &&
        other.status == status &&
        other.category == category &&
        other.priority == priority &&
        other.assignedAdminId == assignedAdminId &&
        other.resolvedAt == resolvedAt &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt &&
        other.subject == subject &&
        listsEqual(other.messages, messages) &&
        listsEqual(other.internalNotes, internalNotes) &&
        mapsEqual(other.extra, extra) &&
        other.messagesAvailable == messagesAvailable;
  }

  @override
  int get hashCode => Object.hash(
    id,
    userUuidId,
    sourceApp,
    status,
    category,
    priority,
    assignedAdminId,
    resolvedAt,
    createdAt,
    updatedAt,
    subject,
    Object.hashAll(messages),
    Object.hashAll(internalNotes),
    messagesAvailable,
  );
}

/// Immutable request input for `POST /apps/support/v1/tickets`.
@immutable
class CreateSupportTicketInput {
  const CreateSupportTicketInput({
    required this.sourceApp,
    required this.body,
    this.subject,
    this.attachmentReference,
    this.category = SupportCategory.general,
    this.priority = SupportPriority.normal,
  });

  final String sourceApp;
  final String body;
  final String? subject;
  final String? attachmentReference;
  final SupportCategory category;
  final SupportPriority priority;

  Map<String, dynamic> toJson() {
    final String normalizedApp = sourceApp.trim().toLowerCase();
    final String normalizedBody = body.trim();
    final String? normalizedSubject =
        subject != null && subject!.trim().isNotEmpty ? subject!.trim() : null;
    final String? normalizedAttachment =
        attachmentReference != null && attachmentReference!.trim().isNotEmpty
            ? attachmentReference!.trim()
            : null;
    return <String, dynamic>{
      'source_app': normalizedApp,
      'body': normalizedBody,
      'subject': ?normalizedSubject,
      'attachment_reference': ?normalizedAttachment,
      'category': category.apiValue,
      'priority': priority.apiValue,
    };
  }
}

/// Immutable admin metadata patch payload for `PATCH /apps/support/v1/tickets/{ticket_id}`.
@immutable
class UpdateSupportTicketMetadataInput {
  const UpdateSupportTicketMetadataInput({
    this.category,
    this.priority,
    this.assignedAdminId,
    this.clearAssignedAdmin = false,
  });

  final SupportCategory? category;
  final SupportPriority? priority;
  final String? assignedAdminId;
  final bool clearAssignedAdmin;

  bool get isEmpty =>
      category == null &&
      priority == null &&
      !clearAssignedAdmin &&
      assignedAdminId == null;

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> payload = <String, dynamic>{};
    if (category != null) {
      payload['category'] = category!.apiValue;
    }
    if (priority != null) {
      payload['priority'] = priority!.apiValue;
    }
    if (clearAssignedAdmin) {
      payload['assigned_admin_id'] = null;
    } else if (assignedAdminId != null) {
      payload['assigned_admin_id'] = assignedAdminId!.trim();
    }
    return payload;
  }
}

/// Immutable filter and pagination parameters for `GET /apps/support/v1/tickets`.
@immutable
class SupportTicketFilter {
  const SupportTicketFilter({
    this.sourceApp,
    this.status,
    this.limit = SupportsConfig.defaultListLimit,
    this.offset = 0,
  });

  final String? sourceApp;
  final SupportTicketStatus? status;
  final int limit;
  final int offset;

  SupportTicketFilter copyWith({
    String? sourceApp,
    bool clearSourceApp = false,
    SupportTicketStatus? status,
    bool clearStatus = false,
    int? limit,
    int? offset,
  }) {
    return SupportTicketFilter(
      sourceApp: clearSourceApp ? null : (sourceApp ?? this.sourceApp),
      status: clearStatus ? null : (status ?? this.status),
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
    );
  }

  Map<String, String> toQueryParameters() {
    final Map<String, String> params = <String, String>{
      'limit': limit.toString(),
      'offset': offset.toString(),
    };
    final String trimmedApp = (sourceApp ?? '').trim().toLowerCase();
    if (trimmedApp.isNotEmpty) {
      params['source_app'] = trimmedApp;
    }
    if (status != null) {
      params['status'] = status!.apiValue;
    }
    return params;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is SupportTicketFilter &&
        other.sourceApp == sourceApp &&
        other.status == status &&
        other.limit == limit &&
        other.offset == offset;
  }

  @override
  int get hashCode => Object.hash(sourceApp, status, limit, offset);
}

DateTime? _parseOptionalTimestamp(dynamic raw) {
  if (raw is DateTime) {
    return raw.toUtc();
  }
  if (raw is String && raw.trim().isNotEmpty) {
    return DateTime.tryParse(raw.trim())?.toUtc();
  }
  return null;
}
