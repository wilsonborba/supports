import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/settings.dart';
import '../../../domain/controllers/auth_session_controller.dart';
import '../../../domain/controllers/support_tickets_controller.dart';
import '../../../domain/models/support_metrics_summary.dart';
import '../../../domain/models/support_prefill.dart';
import '../../../domain/models/user_profile.dart';
import '../handlers/observable_listenable.dart';

/// Auth-First bootstrap screen for `supports.asodya.com`.
///
/// There is no public marketing landing page. Unauthenticated visits redirect
/// directly to `auth.asodya.com` while preserving `?app=<slug>` prefill state.
/// Authenticated visits render the canonical Asodya v3 shell stub wired to
/// core, DAL, and domain controllers for Issue #2 portal views.
class AuthBootstrapScreen extends StatefulWidget {
  const AuthBootstrapScreen({
    super.key,
    required this.authController,
    required this.ticketsController,
    this.openExternalUrl,
    this.avatarImageProviderBuilder,
  });

  final AuthSessionController authController;
  final SupportTicketsController ticketsController;
  final Future<void> Function(Uri uri)? openExternalUrl;
  final ImageProvider<Object> Function(Uri uri)? avatarImageProviderBuilder;

  @override
  State<AuthBootstrapScreen> createState() => _AuthBootstrapScreenState();
}

class _AuthBootstrapScreenState extends State<AuthBootstrapScreen> {
  bool _loadedInitialTickets = false;

  @override
  void initState() {
    super.initState();
    widget.authController.addListener(_onAuthChanged);
    _maybeLoadTickets();
  }

  @override
  void didUpdateWidget(covariant AuthBootstrapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authController != widget.authController) {
      oldWidget.authController.removeListener(_onAuthChanged);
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
      listenable: Listenable.merge(<Listenable>[
        ObservableListenable(widget.authController),
        ObservableListenable(widget.ticketsController),
      ]),
      builder: (BuildContext context, Widget? _) {
        final AuthSessionController auth = widget.authController;
        final SupportsConfig config = auth.config;

        return Scaffold(
          body: SafeArea(
            child: Column(
              children: <Widget>[
                if (auth.isAuthenticated && auth.profile != null)
                  _PortalHeaderBar(
                    profile: auth.profile!,
                    avatarUri: auth.avatarUri,
                    avatarImageProviderBuilder:
                        widget.avatarImageProviderBuilder,
                    onOpenProfile: () =>
                        _launchExternal(config.profilePortalUri),
                    onSignOut: () => auth.signOut(),
                  ),
                Expanded(
                  child: _buildBody(context, auth),
                ),
                _PortalFooterBar(
                  auth: auth,
                  onOpenExternal: _launchExternal,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, AuthSessionController auth) {
    switch (auth.status) {
      case AuthSessionStatus.checking:
        return _CenteredStatusShell(
          title: 'Supports',
          subtitle: 'Checking your Asodya session.',
          accentEdge: AsodyaAccentEdge.top,
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: AsodyaSpacing.md),
            child: LinearProgressIndicator(),
          ),
        );
      case AuthSessionStatus.redirecting:
      case AuthSessionStatus.unauthenticated:
        return _CenteredStatusShell(
          title: 'Supports',
          subtitle: 'Sign in with your Asodya account to open your tickets.',
          accentEdge: AsodyaAccentEdge.left,
          prefill: auth.prefill,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (auth.status == AuthSessionStatus.redirecting)
                const Padding(
                  padding: EdgeInsets.only(bottom: AsodyaSpacing.md),
                  child: LinearProgressIndicator(),
                ),
              AsodyaButton(
                label: 'Continue to Sign In',
                variant: AsodyaButtonVariant.primary,
                onPressed: () => auth.redirectToSignIn(),
              ),
            ],
          ),
        );
      case AuthSessionStatus.error:
        return _CenteredStatusShell(
          title: 'Supports',
          subtitle:
              auth.errorMessage ?? 'Unable to verify your Asodya session.',
          accentEdge: AsodyaAccentEdge.left,
          isError: true,
          child: AsodyaButton(
            label: 'Retry Session Check',
            variant: AsodyaButtonVariant.primary,
            onPressed: () => auth.bootstrap(),
          ),
        );
      case AuthSessionStatus.authenticated:
        return _AuthenticatedWorkspaceStub(
          profile: auth.profile!,
          prefill: auth.prefill,
          ticketsController: widget.ticketsController,
          config: auth.config,
          onOpenExternal: _launchExternal,
        );
    }
  }
}

class _CenteredStatusShell extends StatelessWidget {
  const _CenteredStatusShell({
    required this.title,
    required this.subtitle,
    required this.child,
    required this.accentEdge,
    this.prefill = SupportPrefill.empty,
    this.isError = false,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final AsodyaAccentEdge accentEdge;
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const AsodyaLogo(AsodyaAppId.supports, size: 36),
                  const SizedBox(width: AsodyaSpacing.sm),
                  Expanded(
                    child: AsodyaTruncatedText(
                      title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(width: AsodyaSpacing.sm),
                  AsodyaBadge(
                    label: isError ? 'Session Error' : 'Auth Required',
                    tone: isError
                        ? AsodyaBadgeTone.danger
                        : AsodyaBadgeTone.info,
                  ),
                ],
              ),
              const SizedBox(height: AsodyaSpacing.md),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: ext.colors.inkMuted,
                ),
              ),
              if (prefill.hasPrefill && prefill.sourceApp != null) ...<Widget>[
                const SizedBox(height: AsodyaSpacing.md),
                AsodyaBadge(
                  label: 'Prefilled app: ${prefill.sourceAppDisplayName}',
                  tone: AsodyaBadgeTone.neutral,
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

class _PortalHeaderBar extends StatelessWidget {
  const _PortalHeaderBar({
    required this.profile,
    required this.avatarUri,
    required this.onOpenProfile,
    required this.onSignOut,
    this.avatarImageProviderBuilder,
  });

  final UserProfile profile;
  final Uri? avatarUri;
  final VoidCallback onOpenProfile;
  final VoidCallback onSignOut;
  final ImageProvider<Object> Function(Uri uri)? avatarImageProviderBuilder;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);

    return Container(
      decoration: BoxDecoration(
        color: ext.colors.surfaceL1,
        border: Border(
          bottom: BorderSide(color: ext.colors.border),
        ),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AsodyaSpacing.lg,
        vertical: AsodyaSpacing.sm,
      ),
      child: Row(
        children: <Widget>[
          const AsodyaLogo(AsodyaAppId.supports, size: 30),
          const SizedBox(width: AsodyaSpacing.sm),
          Text(
            'Supports',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const Spacer(),
          _AvatarIdentityChip(
            profile: profile,
            avatarUri: avatarUri,
            avatarImageProviderBuilder: avatarImageProviderBuilder,
            onTap: onOpenProfile,
          ),
          const SizedBox(width: AsodyaSpacing.sm),
          AsodyaButton(
            label: 'Sign Out',
            variant: AsodyaButtonVariant.ghost,
            size: AsodyaButtonSize.small,
            onPressed: onSignOut,
          ),
        ],
      ),
    );
  }
}

class _AvatarIdentityChip extends StatefulWidget {
  const _AvatarIdentityChip({
    required this.profile,
    required this.avatarUri,
    required this.onTap,
    this.avatarImageProviderBuilder,
  });

  final UserProfile profile;
  final Uri? avatarUri;
  final VoidCallback onTap;
  final ImageProvider<Object> Function(Uri uri)? avatarImageProviderBuilder;

  @override
  State<_AvatarIdentityChip> createState() => _AvatarIdentityChipState();
}

class _AvatarIdentityChipState extends State<_AvatarIdentityChip> {
  bool _avatarLoadFailed = false;

  @override
  void didUpdateWidget(covariant _AvatarIdentityChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.avatarUri != widget.avatarUri) {
      _avatarLoadFailed = false;
    }
  }

  void _handleAvatarLoadError(Object error, StackTrace? stackTrace) {
    if (!mounted || _avatarLoadFailed) {
      return;
    }
    setState(() {
      _avatarLoadFailed = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final Uri? uri = widget.avatarUri;
    final bool showImage = uri != null && !_avatarLoadFailed;
    final ImageProvider<Object>? imageProvider = showImage
        ? (widget.avatarImageProviderBuilder?.call(uri) ??
            NetworkImage(uri.toString()))
        : null;

    return InkWell(
      onTap: widget.onTap,
      borderRadius: AsodyaRadius.controlBorder,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AsodyaSpacing.xs,
          vertical: AsodyaSpacing.xxs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircleAvatar(
              radius: 14,
              backgroundColor: ext.colors.brandPurple.withValues(alpha: 0.2),
              foregroundColor: ext.colors.inkPrimary,
              backgroundImage: imageProvider,
              onBackgroundImageError:
                  imageProvider == null ? null : _handleAvatarLoadError,
              child: showImage
                  ? null
                  : Text(
                      widget.profile.initials,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
            ),
            const SizedBox(width: AsodyaSpacing.xs),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: AsodyaTruncatedText(
                widget.profile.displayName,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthenticatedWorkspaceStub extends StatelessWidget {
  const _AuthenticatedWorkspaceStub({
    required this.profile,
    required this.prefill,
    required this.ticketsController,
    required this.config,
    required this.onOpenExternal,
  });

  final UserProfile profile;
  final SupportPrefill prefill;
  final SupportTicketsController ticketsController;
  final SupportsConfig config;
  final Future<void> Function(Uri uri) onOpenExternal;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final SupportMetricsSummary? metrics = ticketsController.metrics;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AsodyaSpacing.lg),
      child: Center(
        child: Wrap(
          spacing: AsodyaSpacing.lg,
          runSpacing: AsodyaSpacing.lg,
          children: <Widget>[
            AsodyaCard(
              accentEdge: AsodyaAccentEdge.left,
              accentColor: ext.colors.brandPurple,
              maxWidth: AsodyaSpacing.cardDefaultMaxWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: AsodyaTruncatedText(
                          'Authenticated Support Workspace',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      const SizedBox(width: AsodyaSpacing.sm),
                      AsodyaBadge(
                        label: profile.isAdmin ? 'Admin' : 'Member',
                        tone: profile.isAdmin
                            ? AsodyaBadgeTone.info
                            : AsodyaBadgeTone.success,
                      ),
                    ],
                  ),
                  const SizedBox(height: AsodyaSpacing.sm),
                  Text(
                    'Signed in as ${profile.email}.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: ext.colors.inkMuted,
                    ),
                  ),
                  if (prefill.hasPrefill &&
                      prefill.sourceApp != null) ...<Widget>[
                    const SizedBox(height: AsodyaSpacing.md),
                    AsodyaBadge(
                      label:
                          'Prefilled source app: ${prefill.sourceAppDisplayName}',
                      tone: AsodyaBadgeTone.info,
                    ),
                  ],
                  const SizedBox(height: AsodyaSpacing.md),
                  if (ticketsController.isLoadingList)
                    const LinearProgressIndicator()
                  else if (ticketsController.errorMessage != null)
                    Text(
                      ticketsController.errorMessage!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: ext.colors.semantic.danger.restInk,
                      ),
                    )
                  else
                    Text(
                      'Loaded ${ticketsController.tickets.length} support tickets.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  const SizedBox(height: AsodyaSpacing.md),
                  Wrap(
                    spacing: AsodyaSpacing.sm,
                    runSpacing: AsodyaSpacing.sm,
                    children: <Widget>[
                      AsodyaButton(
                        label: 'Refresh Tickets',
                        variant: AsodyaButtonVariant.secondary,
                        size: AsodyaButtonSize.small,
                        onPressed: () => ticketsController.loadTickets(),
                      ),
                      AsodyaButton(
                        label: 'Manage Profile',
                        variant: AsodyaButtonVariant.ghost,
                        size: AsodyaButtonSize.small,
                        onPressed: () =>
                            onOpenExternal(config.profilePortalUri),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            AsodyaCard(
              accentEdge: AsodyaAccentEdge.top,
              accentColor: ext.colors.brandCyan,
              maxWidth: AsodyaSpacing.cardDefaultMaxWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Personal Ticket Statistics',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AsodyaSpacing.md),
                  Wrap(
                    spacing: AsodyaSpacing.md,
                    runSpacing: AsodyaSpacing.sm,
                    children: <Widget>[
                      _MetricReadout(
                        label: 'Open',
                        value: '${metrics?.openTickets ?? 0}',
                      ),
                      _MetricReadout(
                        label: 'Resolved',
                        value: '${metrics?.resolvedTickets ?? 0}',
                      ),
                      _MetricReadout(
                        label: 'Avg Response',
                        value: metrics?.formattedAverageResponse ?? 'N/A',
                      ),
                    ],
                  ),
                  const SizedBox(height: AsodyaSpacing.md),
                  AsodyaButton(
                    label: 'Open in Reports',
                    variant: AsodyaButtonVariant.secondary,
                    size: AsodyaButtonSize.small,
                    onPressed: () => onOpenExternal(
                      metrics?.reportsPortalUri ?? config.reportsPortalUri,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricReadout extends StatelessWidget {
  const _MetricReadout({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: ext.colors.inkMuted,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ],
    );
  }
}

class _PortalFooterBar extends StatelessWidget {
  const _PortalFooterBar({
    required this.auth,
    required this.onOpenExternal,
  });

  final AuthSessionController auth;
  final Future<void> Function(Uri uri) onOpenExternal;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final SupportsConfig config = auth.config;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: ext.colors.surfaceL1,
        border: Border(top: BorderSide(color: ext.colors.border)),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AsodyaSpacing.lg,
        vertical: AsodyaSpacing.sm,
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AsodyaSpacing.md,
        runSpacing: AsodyaSpacing.xs,
        children: <Widget>[
          Wrap(
            spacing: AsodyaSpacing.md,
            children: <Widget>[
              _FooterLink(
                label: 'Privacy',
                onTap: () => onOpenExternal(config.asodyaPrivacyUri),
              ),
              _FooterLink(
                label: 'Terms',
                onTap: () => onOpenExternal(config.asodyaTermsUri),
              ),
              _FooterLink(
                label: 'Consent',
                onTap: () => onOpenExternal(config.asodyaConsentUri),
              ),
            ],
          ),
          AsodyaVersionLabel(
            version: auth.versionInfo.version,
            deployedAt: auth.versionInfo.deployedAt,
          ),
        ],
      ),
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    return InkWell(
      onTap: onTap,
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: ext.colors.inkMuted,
        ),
      ),
    );
  }
}
