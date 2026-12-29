import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/i18n/supports_strings.dart';
import '../../../dal/local/browser_file_adapter.dart';
import '../../../dal/local/browser_storage_adapter.dart';
import '../../../domain/controllers/auth_session_controller.dart';
import '../../../domain/controllers/support_tickets_controller.dart';
import '../handlers/observable_listenable.dart';
import 'supports_portal_shell.dart';

/// Auth-First gate for `supports.asodya.com` (`AS3.AUTH.GATE.01`).
///
/// Unauthenticated visitors wait calmly on [AsodyaPortalAuthGate] until they
/// tap Sign In (never auto-redirecting on initial load), with separate
/// [AsodyaLanguageSelector] (`EN`/`PT`/`TH`) and [AsodyaThemeToggle],
/// transparent RGBA `.webp` scene art, and preserved `?app=<slug>` prefill
/// notice. Authenticated sessions mount [SupportsPortalShell].
class AuthBootstrapScreen extends StatefulWidget {
  const AuthBootstrapScreen({
    super.key,
    required this.authController,
    required this.ticketsController,
    required this.fileAdapter,
    required this.languageCode,
    required this.onSelectLanguage,
    required this.onToggleTheme,
    this.browserStorage,
    this.openExternalUrl,
    this.avatarImageProviderBuilder,
  });

  static const Key gateSceneKey = ValueKey<String>('supports_gate_scene');
  static const String lightSceneAsset =
      'lib/presentation/frontend/assets/scenes/c1_08_support_robot_light.webp';
  static const String darkSceneAsset =
      'lib/presentation/frontend/assets/scenes/c1_08_support_robot_dark.webp';

  final AuthSessionController authController;
  final SupportTicketsController ticketsController;
  final BrowserFileAdapter fileAdapter;
  final BrowserStorageAdapter? browserStorage;
  final String languageCode;
  final ValueChanged<String> onSelectLanguage;
  final VoidCallback onToggleTheme;
  final Future<void> Function(Uri uri)? openExternalUrl;
  final ImageProvider<Object> Function(Uri uri)? avatarImageProviderBuilder;

  @override
  State<AuthBootstrapScreen> createState() => _AuthBootstrapScreenState();
}

class _AuthBootstrapScreenState extends State<AuthBootstrapScreen> {
  late ObservableListenable _authListenable;
  bool _loadedInitialTickets = false;

  @override
  void initState() {
    super.initState();
    _authListenable = ObservableListenable(widget.authController);
    widget.authController.addListener(_onAuthChanged);
    _maybeLoadTickets();
  }

  @override
  void didUpdateWidget(covariant AuthBootstrapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authController != widget.authController) {
      oldWidget.authController.removeListener(_onAuthChanged);
      _authListenable = ObservableListenable(widget.authController);
      widget.authController.addListener(_onAuthChanged);
      _loadedInitialTickets = false;
      _maybeLoadTickets();
    }
  }

  @override
  void dispose() {
    widget.authController.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    _maybeLoadTickets();
  }

  void _maybeLoadTickets() {
    if (widget.authController.isAuthenticated && !_loadedInitialTickets) {
      _loadedInitialTickets = true;
      widget.ticketsController.loadTickets();
    } else if (!widget.authController.isAuthenticated) {
      _loadedInitialTickets = false;
    }
  }

  Future<void> _launchExternal(Uri uri) async {
    if (widget.openExternalUrl != null) {
      await widget.openExternalUrl!(uri);
      return;
    }
    await launchUrl(uri, webOnlyWindowName: '_blank');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _authListenable,
      builder: (BuildContext context, Widget? _) {
        final AuthSessionController auth = widget.authController;

        if (auth.status == AuthSessionStatus.authenticated &&
            auth.profile != null) {
          return SupportsPortalShell(
            authController: auth,
            ticketsController: widget.ticketsController,
            fileAdapter: widget.fileAdapter,
            browserStorage: widget.browserStorage,
            languageCode: widget.languageCode,
            onSelectLanguage: widget.onSelectLanguage,
            onOpenExternal: _launchExternal,
            onToggleTheme: widget.onToggleTheme,
            avatarImageProviderBuilder: widget.avatarImageProviderBuilder,
          );
        }

        final SupportsStrings strings =
            SupportsStrings.ofCode(widget.languageCode);
        final bool isDark = Theme.of(context).brightness == Brightness.dark;
        final bool isChecking = auth.status == AuthSessionStatus.checking ||
            auth.status == AuthSessionStatus.redirecting;
        final bool isError = auth.status == AuthSessionStatus.error;
        final String? contextNotice =
            (auth.prefill.hasPrefill && auth.prefill.sourceApp != null)
                ? strings.prefilledAppNotice(
                    auth.prefill.sourceAppDisplayName ??
                        auth.prefill.sourceApp!,
                  )
                : null;
        final String? errorText = isError
            ? ((auth.errorMessage != null &&
                      auth.errorMessage!.trim().isNotEmpty)
                  ? auth.errorMessage!.trim()
                  : strings.authGateErrorFallback)
            : null;

        return AsodyaPortalAuthGate(
          app: AsodyaAppId.supports,
          headline: strings.authGateHeadline,
          description: strings.authGateDescription,
          version: auth.versionInfo.version,
          deployedAt: auth.versionInfo.deployedAt,
          signInLabel: strings.authGateSignIn,
          checkingLabel: strings.authGateChecking,
          secondaryLabel: isError ? strings.retry : strings.authGateSecondary,
          onSecondaryAction: isError ? () => auth.bootstrap() : null,
          contextNotice: contextNotice,
          errorMessage: errorText,
          isCheckingSession: isChecking,
          onSignIn: () => auth.redirectToSignIn(),
          activeLanguageCode: widget.languageCode,
          languageOptions: AsodyaLanguageOption.defaults,
          onSelectLanguage: widget.onSelectLanguage,
          onToggleTheme: widget.onToggleTheme,
          onOpenUri: _launchExternal,
          visual: Image.asset(
            isDark
                ? AuthBootstrapScreen.darkSceneAsset
                : AuthBootstrapScreen.lightSceneAsset,
            key: AuthBootstrapScreen.gateSceneKey,
            fit: BoxFit.contain,
            semanticLabel: strings.authGateVisualLabel,
          ),
        );
      },
    );
  }
}
