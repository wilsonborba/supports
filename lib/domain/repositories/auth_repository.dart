import 'dart:convert';

import '../../core/logs.dart';
import '../../dal/local/browser_storage_adapter.dart';
import '../../dal/remote/auth_session_client.dart';
import '../models/support_prefill.dart';
import '../models/user_profile.dart';

/// Repository contract for Supports authentication, profile identity, and
/// browser prefill persistence across SSO redirects.
abstract class AuthRepository {
  Future<UserProfile?> fetchProfile();

  Future<bool> exchangeAuthToken(String authExchangeToken);

  Future<void> signOut();

  Uri buildSignInUri({Uri? returnOrigin, bool signUp = false});

  Uri buildAvatarUri(String userUuidId);

  String? readCsrfToken();

  SupportPrefill? loadSavedPrefill();

  void savePrefill(SupportPrefill prefill);

  void clearSavedPrefill();

  Uri currentUri();

  void redirectTo(Uri target, {bool replace = true});

  void replaceBrowserPath(String pathAndQuery);
}

/// Default [AuthRepository] backed by [AuthSessionClient] and [BrowserStorageAdapter].
class RemoteAuthRepository implements AuthRepository {
  RemoteAuthRepository({
    required AuthSessionClient client,
    required BrowserStorageAdapter browserStorage,
  }) : _client = client,
       _browserStorage = browserStorage;

  static const String _prefillStorageKey = 'supports_pending_prefill_v1';

  final AuthSessionClient _client;
  final BrowserStorageAdapter _browserStorage;

  @override
  Future<UserProfile?> fetchProfile() => _client.fetchProfile();

  @override
  Future<bool> exchangeAuthToken(String authExchangeToken) =>
      _client.exchangeAuthToken(authExchangeToken);

  @override
  Future<void> signOut() => _client.signOut();

  @override
  Uri buildSignInUri({Uri? returnOrigin, bool signUp = false}) =>
      _client.buildSignInUri(returnOrigin: returnOrigin, signUp: signUp);

  @override
  Uri buildAvatarUri(String userUuidId) => _client.buildAvatarUri(userUuidId);

  @override
  String? readCsrfToken() => _client.currentCsrfToken();

  @override
  SupportPrefill? loadSavedPrefill() {
    final String? raw = _browserStorage.readSessionValue(_prefillStorageKey);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is Map) {
        final SupportPrefill parsed = SupportPrefill.fromJson(
          Map<String, dynamic>.from(decoded),
        );
        return parsed.hasPrefill ? parsed : null;
      }
    } catch (error) {
      logDebug('auth_repository', 'Failed to decode saved prefill: $error');
    }
    return null;
  }

  @override
  void savePrefill(SupportPrefill prefill) {
    if (!prefill.hasPrefill) {
      clearSavedPrefill();
      return;
    }
    _browserStorage.writeSessionValue(
      _prefillStorageKey,
      jsonEncode(prefill.toJson()),
    );
  }

  @override
  void clearSavedPrefill() {
    _browserStorage.removeSessionValue(_prefillStorageKey);
  }

  @override
  Uri currentUri() => _browserStorage.currentUri();

  @override
  void redirectTo(Uri target, {bool replace = true}) =>
      _browserStorage.redirectTo(target, replace: replace);

  @override
  void replaceBrowserPath(String pathAndQuery) =>
      _browserStorage.replaceBrowserPath(pathAndQuery);
}
