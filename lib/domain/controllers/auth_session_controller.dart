import '../../core/logs.dart';
import '../../core/settings.dart';
import '../../core/utils/api_envelope.dart';
import '../../core/utils/observable_controller.dart';
import '../../core/utils/version_formatter.dart';
import '../models/support_prefill.dart';
import '../models/user_profile.dart';
import '../services/auth_session_service.dart';

/// Callback that loads deployment version metadata.
typedef VersionMetadataLoader = Future<AppVersionInfo> Function();

/// Lifecycle states of the Auth-First session bootstrap.
enum AuthSessionStatus {
  checking,
  authenticated,
  unauthenticated,
  redirecting,
  error,
}

/// Framework-independent reactive controller managing wildcard `.asodya.com` SSO,
/// user identity, `?app=<slug>` prefill, and Rule 29 version metadata.
class AuthSessionController extends SupportsObservable {
  AuthSessionController({
    required AuthSessionService authService,
    required VersionMetadataLoader loadVersion,
    SupportsConfig config = defaultSupportsConfig,
    this.autoRedirectWhenUnauthenticated = false,
  }) : _authService = authService,
       _loadVersion = loadVersion,
       _config = config,
       _versionInfo = AppVersionInfo.fallback(config);

  final AuthSessionService _authService;
  final VersionMetadataLoader _loadVersion;
  final SupportsConfig _config;

  /// When true, unauthenticated visits trigger an immediate redirect to
  /// `auth.asodya.com` (Auth-First portal rule, zero landing page).
  final bool autoRedirectWhenUnauthenticated;

  AuthSessionStatus _status = AuthSessionStatus.checking;
  UserProfile? _profile;
  SupportPrefill _prefill = SupportPrefill.empty;
  AppVersionInfo _versionInfo;
  Uri? _signInUri;
  String? _errorMessage;

  AuthSessionStatus get status => _status;
  UserProfile? get profile => _profile;
  SupportPrefill get prefill => _prefill;
  AppVersionInfo get versionInfo => _versionInfo;
  Uri? get signInUri => _signInUri;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated =>
      _status == AuthSessionStatus.authenticated && _profile != null;

  Uri? get avatarUri =>
      _profile == null ? null : _authService.resolveAvatarUri(_profile!);

  SupportsConfig get config => _config;

  /// Runs the Auth-First bootstrap sequence and loads `version.json` in parallel.
  Future<void> bootstrap({Uri? initialUri}) async {
    _status = AuthSessionStatus.checking;
    _errorMessage = null;
    notifyListeners();

    final Future<AppVersionInfo> versionFuture = _loadVersion();

    try {
      final AuthBootstrapResult result = await _authService.bootstrapSession(
        initialUri: initialUri,
      );
      _versionInfo = await versionFuture;
      _prefill = result.prefill;

      if (result.isAuthenticated && result.profile != null) {
        _profile = result.profile;
        _signInUri = null;
        _status = AuthSessionStatus.authenticated;
        notifyListeners();
        return;
      }

      _profile = null;
      _signInUri = result.signInUri;
      if (autoRedirectWhenUnauthenticated) {
        _status = AuthSessionStatus.redirecting;
        notifyListeners();
        _authService.redirectToSignIn(
          currentUri: initialUri,
          prefill: _prefill,
        );
      } else {
        _status = AuthSessionStatus.unauthenticated;
        notifyListeners();
      }
    } on ApiException catch (error) {
      _versionInfo = await versionFuture;
      _errorMessage = error.text;
      _status = AuthSessionStatus.error;
      logError('auth_controller', 'Bootstrap API error (${error.code})', error);
      notifyListeners();
    } catch (error) {
      _versionInfo = await versionFuture;
      _errorMessage = 'Unable to verify your Asodya session. Please try again.';
      _status = AuthSessionStatus.error;
      logError('auth_controller', 'Bootstrap failed', error);
      notifyListeners();
    }
  }

  /// Triggers an explicit redirect to `auth.asodya.com`.
  void redirectToSignIn({Uri? currentUri, bool signUp = false}) {
    _status = AuthSessionStatus.redirecting;
    notifyListeners();
    _signInUri = _authService.redirectToSignIn(
      currentUri: currentUri,
      prefill: _prefill,
      signUp: signUp,
    );
  }

  /// Updates the active ticket creation prefill in memory.
  void updatePrefill(SupportPrefill prefill) {
    if (_prefill == prefill) {
      return;
    }
    _prefill = prefill;
    notifyListeners();
  }

  /// Signs out the active session and transitions to redirecting or unauthenticated.
  Future<void> signOut({Uri? currentUri}) async {
    _errorMessage = null;
    try {
      final Uri target = await _authService.signOut(currentUri: currentUri);
      _profile = null;
      _prefill = SupportPrefill.empty;
      _signInUri = target;
      if (autoRedirectWhenUnauthenticated) {
        _status = AuthSessionStatus.redirecting;
        notifyListeners();
        _authService.redirectToSignIn(currentUri: currentUri);
      } else {
        _status = AuthSessionStatus.unauthenticated;
        notifyListeners();
      }
    } catch (error) {
      _errorMessage = 'Unable to complete sign out. Please try again.';
      logError('auth_controller', 'Sign out failed', error);
      notifyListeners();
    }
  }
}
