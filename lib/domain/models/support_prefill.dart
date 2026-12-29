import 'package:meta/meta.dart';

import 'support_enums.dart';

/// Pure Dart display name lookup for known Asodya application and portal slugs.
const Map<String, String> _knownAppDisplayNames = <String, String>{
  'asodya': 'Asodya',
  'domain': 'Asodya',
  'asodya-domain': 'Asodya',
  'tasks': 'Tasks',
  'annotations': 'Annotations',
  'certifications': 'Certifications',
  'cortex': 'Cortex',
  'reports': 'Reports',
  'parallax': 'Parallax',
  'oryzelo': 'Oryzelo',
  'oryzaelo': 'Oryzelo',
  'supports': 'Support',
  'support': 'Support',
  'profile': 'Profile',
  'admin': 'Admin',
  'auth_apps': 'Authentication',
  'auth': 'Authentication',
  'autodroid': 'AutoDroid',
};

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

  /// Human-readable display label for [sourceApp].
  String? get sourceAppDisplayName {
    final String? slug = sourceApp?.trim().toLowerCase();
    if (slug == null || slug.isEmpty) {
      return null;
    }
    return _knownAppDisplayNames[slug] ?? sourceApp;
  }

  /// Resolves a canonical display name for any [appSlug].
  static String displayNameForSlug(String appSlug) {
    final String normalized = appSlug.trim().toLowerCase();
    if (normalized.isEmpty) {
      return 'General';
    }
    return _knownAppDisplayNames[normalized] ?? appSlug.trim();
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
