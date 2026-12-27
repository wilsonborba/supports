import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../dal/local/browser_file_adapter.dart';
import '../../../domain/controllers/auth_session_controller.dart';
import '../../../domain/controllers/support_tickets_controller.dart';
import '../../../domain/models/support_prefill.dart';
import '../handlers/observable_listenable.dart';
import 'supports_portal_shell.dart';

/// Auth-First gate for `supports.asodya.com`.
///
/// There is zero public marketing landing page. Unauthenticated visits redirect
/// immediately to `auth.asodya.com` while preserving `?app=<slug>` prefill
/// state, and render clean [AsodyaCard] + [AsodyaEmptyState] loading/auth/error
/// feedback. Authenticated sessions mount [SupportsPortalShell].
class AuthBootstrapScreen extends StatefulWidget {
  const AuthBootstrapScreen({
    super.key,
    required this.authController,
    required this.ticketsController,
    required this.fileAdapter,
    required this.onToggleTheme,
    this.openExternalUrl,
    this.avatarImageProviderBuilder,
  });

  final AuthSessionController authController;
  final SupportTicketsController ticketsController;
  final BrowserFileAdapter fileAdapter;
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
            onOpenExternal: _launchExternal,
            onToggleTheme: widget.onToggleTheme,
            avatarImageProviderBuilder: widget.avatarImageProviderBuilder,
          );
        }

        return Scaffold(
          body: SafeArea(
            child: Column(
              children: <Widget>[
                Expanded(child: _buildGateState(context, auth)),
                AsodyaFooter(
                  app: AsodyaAppId.supports,
                  version: auth.versionInfo.version,
                  deployedAt: auth.versionInfo.deployedAt,
                  showSupport: false,
                  onOpenUri: _launchExternal,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildGateState(BuildContext context, AuthSessionController auth) {
    switch (auth.status) {
      case AuthSessionStatus.checking:
        return const _AuthGateCard(
          visualState: AsodyaVisualState.loading,
          badgeLabel: 'Verifying Session',
          badgeTone: AsodyaBadgeTone.info,
          headline: 'Checking your Asodya session',
          description:
              'Verifying single sign-on credentials before opening your tickets.',
          accentEdge: AsodyaAccentEdge.top,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: AsodyaSpacing.xs),
            child: LinearProgressIndicator(),
          ),
        );
      case AuthSessionStatus.redirecting:
      case AuthSessionStatus.unauthenticated:
        return _AuthGateCard(
          visualState: AsodyaVisualState.security,
          badgeLabel: auth.status == AuthSessionStatus.redirecting
              ? 'Redirecting'
              : 'Sign In Required',
          badgeTone: AsodyaBadgeTone.info,
          headline: 'Sign in to open Supports',
          description:
              'Continue with your Asodya account to view tickets, attachments, and personal support metrics.',
          accentEdge: AsodyaAccentEdge.left,
          prefill: auth.prefill,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (auth.status == AuthSessionStatus.redirecting)
                const Padding(
                  padding: EdgeInsets.only(bottom: AsodyaSpacing.md),
                  child: LinearProgressIndicator(),
                ),
              Center(
                child: AsodyaButton(
                  key: const ValueKey<String>('auth_gate_sign_in_button'),
                  label: 'Continue to Sign In',
                  variant: AsodyaButtonVariant.primary,
                  leading: const AsodyaIcon(AsodyaIcons.login, size: 15),
                  onPressed: () => auth.redirectToSignIn(),
                ),
              ),
            ],
          ),
        );
      case AuthSessionStatus.error:
        return _AuthGateCard(
          visualState: AsodyaVisualState.error,
          badgeLabel: 'Session Error',
          badgeTone: AsodyaBadgeTone.danger,
          headline: 'Unable to verify session',
          description:
              auth.errorMessage ?? 'Unable to verify your Asodya session.',
          accentEdge: AsodyaAccentEdge.left,
          isError: true,
          child: Wrap(
            spacing: AsodyaSpacing.sm,
            runSpacing: AsodyaSpacing.sm,
            alignment: WrapAlignment.center,
            children: <Widget>[
              AsodyaButton(
                key: const ValueKey<String>('auth_gate_retry_button'),
                label: 'Retry Session Check',
                variant: AsodyaButtonVariant.primary,
                leading: const AsodyaIcon(AsodyaIcons.refresh, size: 15),
                onPressed: () => auth.bootstrap(),
              ),
              AsodyaButton(
                label: 'Continue to Sign In',
                variant: AsodyaButtonVariant.secondary,
                leading: const AsodyaIcon(AsodyaIcons.login, size: 15),
                onPressed: () => auth.redirectToSignIn(),
              ),
            ],
          ),
        );
      case AuthSessionStatus.authenticated:
        return const SizedBox.shrink();
    }
  }
}

class _AuthGateCard extends StatelessWidget {
  const _AuthGateCard({
    required this.visualState,
    required this.badgeLabel,
    required this.badgeTone,
    required this.headline,
    required this.description,
    required this.accentEdge,
    required this.child,
    this.prefill = SupportPrefill.empty,
    this.isError = false,
  });

  final AsodyaVisualState visualState;
  final String badgeLabel;
  final AsodyaBadgeTone badgeTone;
  final String headline;
  final String description;
  final AsodyaAccentEdge accentEdge;
  final Widget child;
  final SupportPrefill prefill;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final Color accentColor = isError
        ? ext.colors.semantic.danger.accent
        : ext.colors.brandPurple;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AsodyaSpacing.lg),
        child: AsodyaCard(
          accentEdge: accentEdge,
          accentColor: accentColor,
          maxWidth: AsodyaSpacing.cardDefaultMaxWidth,
          padding: const EdgeInsets.all(AsodyaSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Wrap(
                spacing: AsodyaSpacing.sm,
                runSpacing: AsodyaSpacing.xs,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const AsodyaLogo(AsodyaAppId.supports, size: 32),
                      const SizedBox(width: AsodyaSpacing.sm),
                      Text(
                        'Supports',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ],
                  ),
                  AsodyaBadge(
                    label: badgeLabel,
                    tone: badgeTone,
                    showDot: true,
                  ),
                ],
              ),
              const SizedBox(height: AsodyaSpacing.md),
              AsodyaEmptyState(
                state: visualState,
                size: AsodyaStateSize.compact,
                iconSize: 72,
                padding: const EdgeInsets.symmetric(
                  horizontal: AsodyaSpacing.sm,
                  vertical: AsodyaSpacing.sm,
                ),
                title: headline,
                body: description,
              ),
              if (prefill.hasPrefill && prefill.sourceApp != null) ...<Widget>[
                const SizedBox(height: AsodyaSpacing.sm),
                Center(
                  child: AsodyaBadge(
                    label: 'Prefilled app: ${prefill.sourceAppDisplayName}',
                    tone: AsodyaBadgeTone.info,
                  ),
                ),
              ],
              const SizedBox(height: AsodyaSpacing.lg),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
