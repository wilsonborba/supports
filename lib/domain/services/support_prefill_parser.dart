import '../../core/settings.dart';
import '../models/support_enums.dart';
import '../models/support_prefill.dart';

/// Parses and sanitizes `?app=<slug>` and optional ticket prefill parameters
/// from incoming Supports portal URLs.
abstract final class SupportPrefillParser {
  static final RegExp _validSlugPattern = RegExp(r'^[a-z0-9][a-z0-9_-]{1,63}$');
  static final RegExp _controlCharsPattern = RegExp(r'[\x00-\x1F\x7F]');

  /// Canonical aliases mapped to registered `api_for_apps` catalog slugs.
  static const Map<String, String> _slugAliases = <String, String>{
    'asodya': 'domain',
    'asodya-domain': 'domain',
    'oryza-elo': 'oryzelo',
    'oryzaelo': 'oryzelo',
    'support': 'supports',
    'auth': 'auth_apps',
  };

  /// Parses [uri] query parameters (or fragment query fallback) into a
  /// validated [SupportPrefill].
  static SupportPrefill parseUri(Uri uri) {
    final Map<String, String> params = _extractParameters(uri);
    final String? rawApp = params['app'] ?? params['source_app'];
    final String? sourceApp = normalizeAppSlug(rawApp);
    final String? subject = normalizeSubject(params['subject']);
    final SupportCategory? category =
        SupportCategory.tryParse(params['category']);
    final SupportPriority? priority =
        SupportPriority.tryParse(params['priority']);

    return SupportPrefill(
      sourceApp: sourceApp,
      subject: subject,
      category: category,
      priority: priority,
    );
  }

  /// Validates and normalizes an application slug for `source_app`.
  ///
  /// Returns `null` when [raw] is empty or violates the gateway 2..64 character
  /// alphanumeric, underscore, or hyphen rule.
  static String? normalizeAppSlug(String? raw) {
    if (raw == null) {
      return null;
    }
    final String cleaned = raw.trim().toLowerCase();
    if (cleaned.length < SupportsConfig.minSourceAppLength ||
        cleaned.length > SupportsConfig.maxSourceAppLength) {
      return null;
    }
    final String canonical = _slugAliases[cleaned] ?? cleaned;
    if (!_validSlugPattern.hasMatch(canonical)) {
      return null;
    }
    return canonical;
  }

  /// Sanitizes an optional prefilled ticket subject to match backend limits.
  static String? normalizeSubject(String? raw) {
    if (raw == null) {
      return null;
    }
    final String cleaned = raw.replaceAll(_controlCharsPattern, ' ').trim();
    if (cleaned.isEmpty) {
      return null;
    }
    if (cleaned.length <= SupportsConfig.maxSubjectLength) {
      return cleaned;
    }
    return cleaned.substring(0, SupportsConfig.maxSubjectLength).trim();
  }

  static Map<String, String> _extractParameters(Uri uri) {
    if (uri.queryParameters.isNotEmpty) {
      return uri.queryParameters;
    }
    final String fragment = uri.fragment;
    final int queryIndex = fragment.indexOf('?');
    if (queryIndex >= 0 && queryIndex < fragment.length - 1) {
      return Uri.splitQueryString(fragment.substring(queryIndex + 1));
    }
    return const <String, String>{};
  }
}
