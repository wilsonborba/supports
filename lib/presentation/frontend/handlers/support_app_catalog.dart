import 'package:asodya_ui/asodya_ui.dart';
import 'package:meta/meta.dart';

import '../../../domain/models/support_prefill.dart';

/// Presentation descriptor for an Asodya application selectable as `source_app`.
@immutable
class SupportAppOption {
  const SupportAppOption({
    required this.slug,
    required this.displayName,
    this.appId,
  });

  final String slug;
  final String displayName;
  final AsodyaAppId? appId;
}

/// Presentation-layer catalog mapping `source_app` slugs to canonical
/// `AsodyaAppId` logos and clean display names (never prefixed with `Asodya`).
abstract final class SupportAppCatalog {
  /// Ordered list of known Asodya applications and portals.
  static const List<SupportAppOption> knownApps = <SupportAppOption>[
    SupportAppOption(
      slug: 'tasks',
      displayName: 'Tasks',
      appId: AsodyaAppId.tasks,
    ),
    SupportAppOption(
      slug: 'annotations',
      displayName: 'Annotations',
      appId: AsodyaAppId.annotations,
    ),
    SupportAppOption(
      slug: 'certifications',
      displayName: 'Certifications',
      appId: AsodyaAppId.certifications,
    ),
    SupportAppOption(
      slug: 'cortex',
      displayName: 'Cortex',
      appId: AsodyaAppId.cortex,
    ),
    SupportAppOption(
      slug: 'reports',
      displayName: 'Reports',
      appId: AsodyaAppId.reports,
    ),
    SupportAppOption(
      slug: 'parallax',
      displayName: 'Parallax',
      appId: AsodyaAppId.parallax,
    ),
    SupportAppOption(
      slug: 'oryzelo',
      displayName: 'Oryzelo',
      appId: AsodyaAppId.oryzelo,
    ),
    SupportAppOption(
      slug: 'domain',
      displayName: 'Asodya',
      appId: AsodyaAppId.asodya,
    ),
    SupportAppOption(
      slug: 'profile',
      displayName: 'Profile',
      appId: AsodyaAppId.profile,
    ),
    SupportAppOption(
      slug: 'supports',
      displayName: 'Support',
      appId: AsodyaAppId.supports,
    ),
    SupportAppOption(
      slug: 'admin',
      displayName: 'Admin',
      appId: AsodyaAppId.admin,
    ),
    SupportAppOption(
      slug: 'auth_apps',
      displayName: 'Authentication',
      appId: AsodyaAppId.asodya,
    ),
    SupportAppOption(
      slug: 'autodroid',
      displayName: 'AutoDroid',
      appId: AsodyaAppId.asodya,
    ),
  ];

  /// Resolves [AsodyaAppId] for a `source_app` [slug], or `null` for custom slugs.
  static AsodyaAppId? resolveAppId(String? slug) {
    if (slug == null) {
      return null;
    }
    final String normalized = slug.trim().toLowerCase();
    if (normalized.isEmpty) {
      return null;
    }
    if (normalized == 'domain' || normalized == 'asodya-domain') {
      return AsodyaAppId.asodya;
    }
    if (normalized == 'oryzaelo' || normalized == 'oryza-elo') {
      return AsodyaAppId.oryzelo;
    }
    if (normalized == 'support') {
      return AsodyaAppId.supports;
    }
    return AsodyaAppId.fromSlug(normalized);
  }

  /// Resolves a clean user-facing display label for [slug].
  static String displayNameForSlug(String? slug) {
    if (slug == null || slug.trim().isEmpty) {
      return 'Asodya';
    }
    return SupportPrefill.displayNameForSlug(slug);
  }

  /// Builds a deduplicated list of options containing all [knownApps] plus any
  /// additional slugs present in [extraSlugs].
  static List<SupportAppOption> optionsIncluding(Iterable<String> extraSlugs) {
    final Map<String, SupportAppOption> bySlug = <String, SupportAppOption>{
      for (final SupportAppOption option in knownApps) option.slug: option,
    };
    for (final String raw in extraSlugs) {
      final String slug = raw.trim().toLowerCase();
      if (slug.isEmpty || bySlug.containsKey(slug)) {
        continue;
      }
      bySlug[slug] = SupportAppOption(
        slug: slug,
        displayName: displayNameForSlug(slug),
        appId: resolveAppId(slug),
      );
    }
    return bySlug.values.toList(growable: false);
  }
}
