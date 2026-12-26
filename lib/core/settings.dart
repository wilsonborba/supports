import 'package:meta/meta.dart';

/// Immutable runtime configuration for the Supports web portal (`supports.asodya.com`).
@immutable
class SupportsConfig {
  const SupportsConfig({
    this.developmentMode = _envDevelopmentMode,
    this.apiBaseUrl = _envApiBaseUrl,
    this.authBaseUrl = _envAuthBaseUrl,
    this.supportsBaseUrl = _envSupportsBaseUrl,
    this.reportsBaseUrl = _envReportsBaseUrl,
    this.profileBaseUrl = _envProfileBaseUrl,
    this.adminBaseUrl = _envAdminBaseUrl,
    this.asodyaBaseUrl = _envAsodyaBaseUrl,
    this.appSlug = 'supports',
    this.appDisplayName = 'Supports',
    this.csrfCookieName = 'csrf',
    this.csrfHeaderName = 'X-CSRF-Token',
    this.syncPath = '/sync',
    this.authLoginPath = '/login',
    this.authSignupPath = '/signup',
    this.appContextQueryParam = 'app_context',
    this.authExchangeTokenQueryParam = 'auth_exchange_token',
    this.authAppContextCodecKey = _envAuthAppContextCodecKey,
    this.versionJsonPath = 'version.json',
    this.fallbackVersion = _envAppVersion,
    this.fallbackBuildNumber = _envBuildNumber,
    this.fallbackDeployedAtIso = _envDeployedAt,
    this.reportsProjectSlug = _envReportsProjectSlug,
    this.reportsTicketReportSlug = _envReportsTicketReportSlug,
    this.requestTimeout = const Duration(seconds: 20),
  });

  static const bool _envDevelopmentMode = bool.fromEnvironment(
    'DEVELOPMENT_MODE',
    defaultValue: false,
  );

  static const String _envApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: _envDevelopmentMode
        ? 'http://127.0.0.1:8101'
        : 'https://api.asodya.com',
  );

  static const String _envAuthBaseUrl = String.fromEnvironment(
    'AUTH_BASE_URL',
    defaultValue: _envDevelopmentMode
        ? 'http://127.0.0.1:8100'
        : 'https://auth.asodya.com',
  );

  static const String _envSupportsBaseUrl = String.fromEnvironment(
    'SUPPORTS_BASE_URL',
    defaultValue: 'https://supports.asodya.com',
  );

  static const String _envReportsBaseUrl = String.fromEnvironment(
    'REPORTS_BASE_URL',
    defaultValue: 'https://reports.asodya.com',
  );

  static const String _envProfileBaseUrl = String.fromEnvironment(
    'PROFILE_BASE_URL',
    defaultValue: 'https://profile.asodya.com',
  );

  static const String _envAdminBaseUrl = String.fromEnvironment(
    'ADMIN_BASE_URL',
    defaultValue: 'https://admin.asodya.com',
  );

  static const String _envAsodyaBaseUrl = String.fromEnvironment(
    'ASODYA_BASE_URL',
    defaultValue: 'https://asodya.com',
  );

  /// Public protocol obfuscation key shared across Asodya web apps to encode
  /// non-sensitive app metadata sent to `auth.asodya.com`.
  static const String _envAuthAppContextCodecKey = String.fromEnvironment(
    'AUTH_APP_CONTEXT_KEY',
    defaultValue: 'mEt5jdm9aTbUYnjhQM_tY_CTQL-JvXe0u9VdKEM2KmY=',
  );

  static const String _envAppVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '1.0.0',
  );

  static const String _envBuildNumber = String.fromEnvironment(
    'APP_BUILD_NUMBER',
    defaultValue: '1',
  );

  static const String _envDeployedAt = String.fromEnvironment(
    'DEPLOYED_AT',
    defaultValue: '2026-12-27T04:00:00+07:00',
  );

  static const String _envReportsProjectSlug = String.fromEnvironment(
    'REPORTS_PROJECT_SLUG',
    defaultValue: 'support',
  );

  static const String _envReportsTicketReportSlug = String.fromEnvironment(
    'REPORTS_TICKET_REPORT_SLUG',
    defaultValue: 'support-overview',
  );

  /// Backend upload and validation constraints mirrored from `api_for_apps`.
  static const int maxAttachmentBytes = 15 * 1024 * 1024;
  static const int maxMessageBodyLength = 8000;
  static const int maxSubjectLength = 200;
  static const int maxAttachmentRefLength = 2000;
  static const int maxSourceAppLength = 64;
  static const int minSourceAppLength = 2;
  static const int maxListLimit = 100;
  static const int defaultListLimit = 50;
  static const int maxListOffset = 10000;

  final bool developmentMode;
  final String apiBaseUrl;
  final String authBaseUrl;
  final String supportsBaseUrl;
  final String reportsBaseUrl;
  final String profileBaseUrl;
  final String adminBaseUrl;
  final String asodyaBaseUrl;
  final String appSlug;
  final String appDisplayName;
  final String csrfCookieName;
  final String csrfHeaderName;
  final String syncPath;
  final String authLoginPath;
  final String authSignupPath;
  final String appContextQueryParam;
  final String authExchangeTokenQueryParam;
  final String authAppContextCodecKey;
  final String versionJsonPath;
  final String fallbackVersion;
  final String fallbackBuildNumber;
  final String fallbackDeployedAtIso;
  final String reportsProjectSlug;
  final String reportsTicketReportSlug;
  final Duration requestTimeout;

  /// Builds a gateway URI under [apiBaseUrl].
  Uri apiUri(String path, [Map<String, String>? queryParameters]) {
    final String base = apiBaseUrl.endsWith('/')
        ? apiBaseUrl.substring(0, apiBaseUrl.length - 1)
        : apiBaseUrl;
    final String normalizedPath = path.startsWith('/') ? path : '/$path';
    final Uri uri = Uri.parse('$base$normalizedPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return uri;
    }
    return uri.replace(queryParameters: queryParameters);
  }

  /// Builds the shared user avatar URI strictly under `/user/avatar/v1/{user_uuid_id}`.
  Uri avatarUri(String userUuidId) {
    final String trimmed = userUuidId.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(
        userUuidId,
        'userUuidId',
        'User UUID must not be empty.',
      );
    }
    return apiUri('/user/avatar/v1/${Uri.encodeComponent(trimmed)}');
  }

  /// Builds the authenticated attachment download URI under `/apps/support/v1/attachments/{ref}`.
  Uri attachmentDownloadUri(String attachmentRef) {
    final String trimmed = attachmentRef.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(
        attachmentRef,
        'attachmentRef',
        'Attachment reference must not be empty.',
      );
    }
    return apiUri('/apps/support/v1/attachments/${Uri.encodeComponent(trimmed)}');
  }

  Uri get reportsPortalUri => Uri.parse(reportsBaseUrl);
  Uri get profilePortalUri => Uri.parse(profileBaseUrl);
  Uri get adminPortalUri => Uri.parse(adminBaseUrl);
  Uri get supportsPortalUri => Uri.parse(supportsBaseUrl);
  Uri get asodyaHomeUri => Uri.parse(asodyaBaseUrl);
  Uri get asodyaAboutUri => _portalUri(asodyaBaseUrl, '/about');
  Uri get asodyaPrivacyUri => _portalUri(asodyaBaseUrl, '/privacy-policy');
  Uri get asodyaTermsUri => _portalUri(asodyaBaseUrl, '/terms-of-service');
  Uri get asodyaConsentUri => _portalUri(asodyaBaseUrl, '/consent');

  static Uri _portalUri(String baseUrl, String path) {
    final String trimmed = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return Uri.parse('$trimmed$path');
  }
}

/// Default application configuration instance.
const SupportsConfig defaultSupportsConfig = SupportsConfig();
