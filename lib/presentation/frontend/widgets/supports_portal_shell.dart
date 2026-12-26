import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/settings.dart';
import '../../../dal/local/browser_file_adapter.dart';
import '../../../domain/controllers/auth_session_controller.dart';
import '../../../domain/controllers/support_tickets_controller.dart';
import '../../../domain/models/user_profile.dart';
import '../handlers/observable_listenable.dart';
import '../handlers/support_portal_handler.dart';
import 'create_ticket/support_create_ticket_view.dart';
import 'overview/support_overview_view.dart';
import 'tickets/support_tickets_view.dart';

/// Authenticated Supports portal built on [AsodyaWorkspaceShell].
///
/// Renders desktop collapsible sidebar, tablet rail + drawer, mobile nav,
/// top-bar [AsodyaUserAvatar] strictly targeting `/user/avatar/v1/{user_uuid_id}`,
/// sidebar links to Profile (`https://profile.asodya.com`) and Admin
/// (`https://admin.asodya.com`, strictly when `accessLevel == 1`), and the
/// single-line Rule 29 version stamp.
class SupportsPortalShell extends StatefulWidget {
  const SupportsPortalShell({
    super.key,
    required this.authController,
    required this.ticketsController,
    required this.fileAdapter,
    required this.onOpenExternal,
    required this.onToggleTheme,
    this.avatarImageProviderBuilder,
  });

  final AuthSessionController authController;
  final SupportTicketsController ticketsController;
  final BrowserFileAdapter fileAdapter;
  final Future<void> Function(Uri uri) onOpenExternal;
  final VoidCallback onToggleTheme;
  final ImageProvider<Object> Function(Uri uri)? avatarImageProviderBuilder;

  @override
  State<SupportsPortalShell> createState() => _SupportsPortalShellState();
}

class _SupportsPortalShellState extends State<SupportsPortalShell> {
  late SupportPortalHandler _handler;
  late ObservableListenable _authListenable;
  late ObservableListenable _ticketsListenable;
  late Listenable _mergedListenable;

  @override
  void initState() {
    super.initState();
    _initCoordinators();
  }

  void _initCoordinators() {
    _handler = SupportPortalHandler(
      authController: widget.authController,
      ticketsController: widget.ticketsController,
      fileAdapter: widget.fileAdapter,
    );
    _authListenable = ObservableListenable(widget.authController);
    _ticketsListenable = ObservableListenable(widget.ticketsController);
    _mergedListenable = Listenable.merge(<Listenable>[
      _authListenable,
      _ticketsListenable,
      _handler,
    ]);
  }

  @override
  void didUpdateWidget(covariant SupportsPortalShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authController != widget.authController ||
        oldWidget.ticketsController != widget.ticketsController ||
        oldWidget.fileAdapter != widget.fileAdapter) {
      _handler.dispose();
      _initCoordinators();
    }
  }

  @override
  void dispose() {
    _handler.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _mergedListenable,
      builder: (BuildContext context, Widget? _) {
        final AuthSessionController auth = widget.authController;
        final UserProfile profile = auth.profile!;
        final SupportsConfig config = auth.config;
        final Uri resolvedAvatarUri =
            auth.avatarUri ?? config.avatarUri(profile.userUuidId);
        final ImageProvider<Object>? avatarProviderOverride =
            widget.avatarImageProviderBuilder?.call(resolvedAvatarUri);

        final int activeCount = _handler.activeTicketCount;
        final List<AsodyaWorkspaceNavItem> navItems = <AsodyaWorkspaceNavItem>[
          const AsodyaWorkspaceNavItem(
            id: 'overview',
            label: 'Overview',
            icon: AsodyaIcons.dashboard,
            showInMobileBottomBar: true,
          ),
          AsodyaWorkspaceNavItem(
            id: 'tickets',
            label: 'Tickets',
            icon: AsodyaIcons.inbox,
            badgeLabel: activeCount > 0 ? '$activeCount' : null,
            showInMobileBottomBar: true,
          ),
          const AsodyaWorkspaceNavItem(
            id: 'new_ticket',
            label: 'New Ticket',
            icon: AsodyaIcons.addCircle,
            showInMobileBottomBar: true,
          ),
        ];

        final AsodyaUserProfile shellUser = AsodyaUserProfile(
          userUuidId: profile.userUuidId,
          displayName: profile.displayName,
          email: profile.email,
          accessLevel: profile.accessLevel,
          avatarUrlOverride: auth.avatarUri?.toString(),
        );

        return AsodyaWorkspaceShell(
          app: AsodyaAppId.supports,
          title: 'Supports',
          items: navItems,
          activeItemId: _handler.destination.id,
          version: auth.versionInfo.version,
          deployedAt: auth.versionInfo.deployedAt,
          user: shellUser,
          accessLevel: profile.accessLevel,
          apiBaseUrl: config.apiBaseUrl,
          avatarImageProviderOverride: avatarProviderOverride,
          showEcosystemShortcuts: true,
          showThemeToggle: true,
          topBarActions: <Widget>[
            if (_handler.destination != SupportPortalDestination.newTicket)
              AsodyaButton(
                key: const ValueKey<String>('topbar_new_ticket_button'),
                label: 'New Ticket',
                variant: AsodyaButtonVariant.primary,
                size: AsodyaButtonSize.small,
                leading: const AsodyaIcon(AsodyaIcons.add, size: 14),
                onPressed: _handler.openNewTicket,
              ),
          ],
          onSelectItem: (AsodyaWorkspaceNavItem item) {
            _handler.selectDestination(SupportPortalDestination.fromId(item.id));
          },
          onLogoTap: () {
            _handler.selectDestination(SupportPortalDestination.overview);
          },
          onProfileTap: () => widget.onOpenExternal(config.profilePortalUri),
          onSupportTap: () {
            _handler.selectDestination(SupportPortalDestination.tickets);
          },
          onAdminTap: () => widget.onOpenExternal(config.adminPortalUri),
          onOpenUri: (Uri uri) {
            widget.onOpenExternal(uri);
          },
          onToggleTheme: widget.onToggleTheme,
          onSignOut: () => auth.signOut(),
          body: _buildDestinationBody(),
        );
      },
    );
  }

  Widget _buildDestinationBody() {
    switch (_handler.destination) {
      case SupportPortalDestination.overview:
        return SupportOverviewView(
          authController: widget.authController,
          ticketsController: widget.ticketsController,
          handler: _handler,
          onOpenExternal: widget.onOpenExternal,
        );
      case SupportPortalDestination.tickets:
        return SupportTicketsView(
          authController: widget.authController,
          ticketsController: widget.ticketsController,
          handler: _handler,
          onOpenExternal: widget.onOpenExternal,
        );
      case SupportPortalDestination.newTicket:
        return SupportCreateTicketView(
          authController: widget.authController,
          ticketsController: widget.ticketsController,
          handler: _handler,
          onOpenExternal: widget.onOpenExternal,
        );
    }
  }
}
