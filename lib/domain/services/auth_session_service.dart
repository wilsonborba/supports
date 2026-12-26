import 'package:flutter/foundation.dart';

import '../../core/logs.dart';
import '../../core/settings.dart';
import '../../core/utils/support_prefill_parser.dart';
import '../models/support_prefill.dart';
import '../models/user_profile.dart';
import '../repositories/auth_repository.dart';

/// Outcome of the Auth-First session bootstrap sequence.
@immutable
class AuthBootstrapResult {
  const AuthBootstrapResult._({
    required this.isAuthenticated,
    required this.prefill,
    this.profile,
    this.signInUri,
    this.exchangedToken = false,
  });

  const AuthBootstrapResult.authenticated({
    required UserProfile profile,
    required SupportPrefill prefill,
    bool exchangedToken = false,
  }) : this._(
         isAuthenticated: true,
         profile: profile,
         prefill: prefill,
         exchangedToken: exchangedToken,
       );

  const AuthBootstrapResult.unauthenticated({
    required Uri signInUri,
    required SupportPrefill prefill,
  }) : this._(
         isAuthenticated: false,
         signInUri: signInUri,
         prefill: prefill,
       );

  final bool isAuthenticated;
  final UserProfile? profile;
  final SupportPrefill prefill;
  final Uri? signInUri;
  final bool exchangedToken;
}

/// Domain service orchestrating wildcard `.asodya.com` SSO, `/sync` token
/// exchange, `?app=<slug>` prefill preservation, and CSRF-safe sign-out.
class AuthSessionService {
  AuthSessionService({
    required AuthRepository repository,
    SupportsConfig config = defaultSupportsConfig,
  }) : _repository = repository,
       _config = config;

  final AuthRepository _repository;
  final SupportsConfig _config;

  /// Bootstraps an authenticated session without any public landing page.
  ///
  /// 1. Extracts `?app=<slug>` prefill from [initialUri] (falling back to any
  ///    prefill persisted in browser `sessionStorage` prior to SSO redirect).
  /// 2. If [initialUri] is the `/sync` callback with `auth_exchange_token`,
  ///    redeems the one-time token via `POST /apps/api/v1/exchange` (`app: supports`)
  ///    and scrubs the token from browser history.
  /// 3. Probes `GET /user/profile/v1/` using wildcard `.asodya.com` cookies.
  /// 4. When unauthenticated, persists any active prefill and returns the
  ///    `auth.asodya.com` sign-in URI for immediate redirect.
  Future<AuthBootstrapResult> bootstrapSession({Uri? initialUri}) async {
    final Uri uri = initialUri ?? _repository.currentUri();
    final SupportPrefill urlPrefill = SupportPrefillParser.parseUri(uri);
    final SupportPrefill? savedPrefill = _repository.loadSavedPrefill();
    final SupportPrefill resolvedPrefill =
        urlPrefill.hasPrefill ? urlPrefill : (savedPrefill ?? SupportPrefill.empty);

    bool exchanged = false;
    final String? exchangeToken = _extractExchangeToken(uri);
    if (_isSyncCallback(uri) && exchangeToken != null) {
      logInfo('auth_service', 'Exchanging central auth token for supports.');
      exchanged = await _repository.exchangeAuthToken(exchangeToken);
      _cleanBrowserUrlAfterSync(resolvedPrefill);
    }

    final UserProfile? profile = await _repository.fetchProfile();
    if (profile != null) {
      _repository.clearSavedPrefill();
      if (_isSyncCallback(uri) && !exchanged) {
        _cleanBrowserUrlAfterSync(resolvedPrefill);
      }
      return AuthBootstrapResult.authenticated(
        profile: profile,
        prefill: resolvedPrefill,
        exchangedToken: exchanged,
      );
    }

    if (resolvedPrefill.hasPrefill) {
      _repository.savePrefill(resolvedPrefill);
    }
    final Uri signInUri = _repository.buildSignInUri(
      returnOrigin: _originFromUri(uri),
    );
    return AuthBootstrapResult.unauthenticated(
      signInUri: signInUri,
      prefill: resolvedPrefill,
    );
  }

  /// Persists [prefill] (if non-empty) and redirects the browser to `auth.asodya.com`.
  Uri redirectToSignIn({
    Uri? currentUri,
    SupportPrefill? prefill,
    bool signUp = false,
  }) {
    final Uri uri = currentUri ?? _repository.currentUri();
    final SupportPrefill effectivePrefill =
        prefill ?? SupportPrefillParser.parseUri(uri);
    if (effectivePrefill.hasPrefill) {
      _repository.savePrefill(effectivePrefill);
    }
    final Uri target = _repository.buildSignInUri(
      returnOrigin: _originFromUri(uri),
      signUp: signUp,
    );
    _repository.redirectTo(target, replace: true);
    return target;
  }

  /// Signs out the current session and returns the fresh sign-in URI.
  Future<Uri> signOut({Uri? currentUri}) async {
    await _repository.signOut();
    _repository.clearSavedPrefill();
    final Uri uri = currentUri ?? _repository.currentUri();
    return _repository.buildSignInUri(returnOrigin: _originFromUri(uri));
  }

  /// Resolves the shared avatar image URI for [profile] strictly under
  /// `/user/avatar/v1/{user_uuid_id}`.
  Uri? resolveAvatarUri(UserProfile profile) =>
      profile.resolvedAvatarUri(_config);

  bool _isSyncCallback(Uri uri) {
    final String normalizedPath = uri.path.endsWith('/') && uri.path.length > 1
        ? uri.path.substring(0, uri.path.length - 1)
        : uri.path;
    return normalizedPath == _config.syncPath;
  }

  String? _extractExchangeToken(Uri uri) {
    final String? token =
        uri.queryParameters[_config.authExchangeTokenQueryParam]?.trim();
    if (token != null && token.isNotEmpty) {
      return token;
    }
    return null;
  }

  void _cleanBrowserUrlAfterSync(SupportPrefill prefill) {
    final Map<String, String> params = prefill.toQueryParameters();
    if (params.isEmpty) {
      _repository.replaceBrowserPath('/');
      return;
    }
    final Uri cleanUri = Uri(path: '/', queryParameters: params);
    _repository.replaceBrowserPath(cleanUri.toString());
  }

  Uri? _originFromUri(Uri uri) {
    if (uri.hasScheme &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty) {
      return Uri(
        scheme: uri.scheme,
        host: uri.host,
        port: uri.hasPort ? uri.port : null,
      );
    }
    return null;
  }
}
