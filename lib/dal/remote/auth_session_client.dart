import 'dart:convert';

import 'package:encrypt/encrypt.dart' as encrypt;

import '../../core/logs.dart';
import '../../core/settings.dart';
import '../../core/utils/api_envelope.dart';
import '../../domain/models/user_profile.dart';
import 'gateway_http_client.dart';

/// Gateway client for wildcard `.asodya.com` SSO (`supports` app slug),
/// unified user profile retrieval (`GET /user/profile/v1/`), shared avatar URLs
/// (`/user/avatar/v1/{user_uuid_id}`), and CSRF-protected logout.
class AuthSessionClient {
  AuthSessionClient({
    required GatewayHttpClient gatewayClient,
    DateTime Function()? clock,
  }) : _gateway = gatewayClient,
       _clock = clock ?? _utcNow;

  final GatewayHttpClient _gateway;
  final DateTime Function() _clock;

  static DateTime _utcNow() => DateTime.now().toUtc();

  SupportsConfig get config => _gateway.config;

  /// Probes the active wildcard `.asodya.com` session via `GET /user/profile/v1/`.
  ///
  /// Returns `null` when no active session exists (HTTP 401 or 403).
  /// On HTTP 200, `api_for_apps` also synchronizes the readable `csrf` cookie.
  Future<UserProfile?> fetchProfile() async {
    try {
      final ApiEnvelope<UserProfile> envelope = await _gateway.getJson<UserProfile>(
        '/user/profile/v1/',
        dataParser: (dynamic rawData) {
          if (rawData is! Map) {
            throw const ApiException(
              statusCode: 502,
              code: 'invalid_profile_payload',
              text: 'Profile response did not include a user object.',
            );
          }
          return UserProfile.fromJson(Map<String, dynamic>.from(rawData));
        },
      );
      return envelope.data;
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        logDebug('auth_session', 'No authenticated session (${error.statusCode}).');
        return null;
      }
      rethrow;
    }
  }

  /// Redeems a one-time `auth_exchange_token` returned from `auth.asodya.com`
  /// via `POST /apps/api/v1/exchange` with app slug `supports`.
  Future<bool> exchangeAuthToken(String authExchangeToken) async {
    final String trimmed = authExchangeToken.trim();
    if (trimmed.isEmpty) {
      return false;
    }
    try {
      final ApiEnvelope<dynamic> envelope = await _gateway.postJson<dynamic>(
        '/apps/api/v1/exchange',
        includeCsrf: false,
        body: <String, dynamic>{
          config.authExchangeTokenQueryParam: trimmed,
          'app': config.appSlug,
        },
        dataParser: (dynamic rawData) => rawData,
      );
      return envelope.isSuccess;
    } on ApiException catch (error) {
      logWarning(
        'auth_session',
        'Auth exchange failed (${error.statusCode} ${error.code}).',
      );
      return false;
    }
  }

  /// Signs out the current session via `POST /user/sync/v1/log-out` with
  /// `X-CSRF-Token` header propagation and clears client-visible CSRF cookies.
  Future<void> signOut() async {
    try {
      await _gateway.postJson<dynamic>(
        '/user/sync/v1/log-out',
        includeCsrf: true,
        dataParser: (dynamic rawData) => rawData,
      );
    } on ApiException catch (error) {
      if (error.statusCode != 401 && error.statusCode != 403) {
        logWarning(
          'auth_session',
          'Gateway logout returned ${error.statusCode} (${error.code}).',
        );
      }
    } finally {
      _gateway.browserStorage.clearCookies(<String>[config.csrfCookieName]);
    }
  }

  /// Builds the `auth.asodya.com` sign-in or sign-up URI carrying an encrypted
  /// `app_context` identifying `Supports` (`supports` app slug, Asodya v3 colors,
  /// zero orange brand accent).
  Uri buildSignInUri({
    Uri? returnOrigin,
    bool signUp = false,
  }) {
    final Uri resolvedOrigin = _normalizeReturnOrigin(returnOrigin);
    final String originString = resolvedOrigin.toString();
    final Map<String, dynamic> appContext = <String, dynamic>{
      'name': config.appDisplayName,
      'description':
          'Authenticated support ticket portal for Asodya applications.',
      'logo_image_url': '$originString/icons/Icon-192.png',
      'url_app': originString,
      'two_fa_auth': false,
      'primary_color': '#8C52FF',
      'secondary_color': '#0EA5E9',
      'tertiary_color': '#0B0C10',
      'quartary_color': null,
      'created_at': _clock().toUtc().toIso8601String(),
    };

    final String encryptedContext = _encryptAppContext(appContext);
    final Uri authBase = Uri.parse(config.authBaseUrl);
    return authBase.replace(
      path: signUp ? config.authSignupPath : config.authLoginPath,
      queryParameters: <String, String>{
        config.appContextQueryParam: encryptedContext,
      },
    );
  }

  /// Builds the shared user avatar URI strictly under `/user/avatar/v1/{user_uuid_id}`.
  Uri buildAvatarUri(String userUuidId) => config.avatarUri(userUuidId);

  /// Returns the currently readable CSRF token cookie, if present.
  String? currentCsrfToken() => _gateway.readCsrfToken();

  Uri _normalizeReturnOrigin(Uri? origin) {
    if (origin != null &&
        origin.hasScheme &&
        (origin.scheme == 'http' || origin.scheme == 'https') &&
        origin.host.isNotEmpty) {
      return Uri(
        scheme: origin.scheme,
        host: origin.host,
        port: origin.hasPort ? origin.port : null,
      );
    }
    return config.supportsPortalUri;
  }

  String _encryptAppContext(Map<String, dynamic> payload) {
    final encrypt.Key key = encrypt.Key.fromBase64(config.authAppContextCodecKey);
    final encrypt.Fernet fernet = encrypt.Fernet(key);
    final encrypt.Encrypter encrypter = encrypt.Encrypter(fernet);
    return encrypter.encrypt(jsonEncode(payload)).base64;
  }
}
