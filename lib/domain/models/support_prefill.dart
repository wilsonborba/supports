import 'package:asodya_ui/domain/models/asodya_app_id.dart';
import 'package:meta/meta.dart';

import 'support_enums.dart';

/// Immutable ticket creation prefill parsed from query parameters such as
/// `https://supports.asodya.com/?app=tasks` and preserved across SSO redirects.
@immutable
class SupportPrefill {
  const SupportPrefill({
    this.sourceApp,
    this.subject,
    this.category,
    this.priority,
  });

  static const SupportPrefill empty = SupportPrefill();

  final String? sourceApp;
  final String? subject;
  final SupportCategory? category;
  final SupportPriority? priority;

  bool get hasPrefill =>
      (sourceApp != null && sourceApp!.isNotEmpty) ||
      (subject != null && subject!.isNotEmpty) ||
      category != null ||
      priority != null;

  /// Resolves the canonical [AsodyaAppId] when [sourceApp] matches a known
  /// Asodya application or portal slug.
  AsodyaAppId? get knownAppId {
    final String? slug = sourceApp;
    if (slug == null || slug.isEmpty) {
      return null;
    }
    if (slug == 'domain' || slug == 'asodya-domain') {
      return AsodyaAppId.asodya;
    }
    if (slug == 'oryzaelo') {
      return AsodyaAppId.oryzelo;
    }
    return AsodyaAppId.fromSlug(slug);
  }

  /// Human-readable display label for [sourceApp].
  String? get sourceAppDisplayName {
    final AsodyaAppId? known = knownAppId;
    if (known != null) {
      return known.displayName;
    }
    return sourceApp;
  }

  SupportPrefill copyWith({
    String? sourceApp,
    bool clearSourceApp = false,
    String? subject,
    bool clearSubject = false,
    SupportCategory? category,
    bool clearCategory = false,
    SupportPriority? priority,
    bool clearPriority = false,
  }) {
    return SupportPrefill(
      sourceApp: clearSourceApp ? null : (sourceApp ?? this.sourceApp),
      subject: clearSubject ? null : (subject ?? this.subject),
      category: clearCategory ? null : (category ?? this.category),
      priority: clearPriority ? null : (priority ?? this.priority),
    );
  }

  Map<String, String> toQueryParameters() {
    return <String, String>{
      if (sourceApp != null && sourceApp!.isNotEmpty) 'app': sourceApp!,
      if (subject != null && subject!.isNotEmpty) 'subject': subject!,
      if (category != null) 'category': category!.apiValue,
      if (priority != null) 'priority': priority!.apiValue,
    };
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'source_app': sourceApp,
    'subject': subject,
    'category': category?.apiValue,
    'priority': priority?.apiValue,
  };

  factory SupportPrefill.fromJson(Map<String, dynamic> json) {
    final String? rawSource = json['source_app'] as String?;
    final String? rawSubject = json['subject'] as String?;
    return SupportPrefill(
      sourceApp: rawSource != null && rawSource.trim().isNotEmpty
          ? rawSource.trim().toLowerCase()
          : null,
      subject: rawSubject != null && rawSubject.trim().isNotEmpty
          ? rawSubject.trim()
          : null,
      category: SupportCategory.tryParse(json['category'] as String?),
      priority: SupportPriority.tryParse(json['priority'] as String?),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is SupportPrefill &&
        other.sourceApp == sourceApp &&
        other.subject == subject &&
        other.category == category &&
        other.priority == priority;
  }

  @override
  int get hashCode => Object.hash(sourceApp, subject, category, priority);
}
