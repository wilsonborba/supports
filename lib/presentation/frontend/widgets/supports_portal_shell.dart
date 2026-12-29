import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/i18n/supports_strings.dart';
import '../../../core/settings.dart';
import '../../../dal/local/browser_file_adapter.dart';
import '../../../dal/local/browser_storage_adapter.dart';
import '../../../domain/controllers/auth_session_controller.dart';
import '../../../domain/controllers/support_tickets_controller.dart';
import '../../../domain/models/support_enums.dart';
import '../../../domain/models/support_ticket.dart';
import '../../../domain/models/user_profile.dart';
import '../handlers/observable_listenable.dart';
import '../handlers/support_portal_handler.dart';
import 'create_ticket/support_create_ticket_view.dart';
import 'overview/support_overview_view.dart';
import 'tickets/support_tickets_view.dart';

/// Authenticated Supports portal built on [AsodyaWorkspaceShell] following
/// `AS3.DASHBOARD.v2` (proportional sidebar + end-drawer, grouped Tickets and
/// Insights sections, integrated top-bar search, primary New Ticket action,
/// SLA status card, versioned `/user/avatar/v1/{uuid}?v=<ref>` avatar, and
/// Rule 29 version stamp).
class SupportsPortalShell extends StatefulWidget {
  const SupportsPortalShell({
    super.key,
    required this.authController,
    required this.ticketsController,
    required this.fileAdapter,
    required this.languageCode,
    required this.onSelectLanguage,
    required this.onOpenExternal,
    required this.onToggleTheme,
    this.browserStorage,
    this.avatarImageProviderBuilder,
  });

  final AuthSessionController authController;
  final SupportTicketsController ticketsController;
  final BrowserFileAdapter fileAdapter;
  final BrowserStorageAdapter? browserStorage;
  final String languageCode;
  final ValueChanged<String> onSelectLanguage;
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
  final TextEditingController _topBarSearchController = TextEditingController();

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
      storage: widget.browserStorage,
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
    _topBarSearchController.dispose();
    _handler.dispose();
    super.dispose();
  }

  String _activeNavId() {
    if (_handler.destination == SupportPortalDestination.tickets) {
      if (_handler.statusFilter == SupportTicketStatus.open) {
        return 'tickets_open';
      }
      if (_handler.statusFilter == SupportTicketStatus.resolved) {
        return 'tickets_resolved';
      }
      return 'tickets';
    }
    return _handler.destination.id;
  }

  void _handleNavSelection(String itemId) {
    if (itemId == 'tickets') {
      _handler.openTicketsFiltered(null);
      return;
    }
    if (itemId == 'tickets_open') {
      _handler.openTicketsFiltered(SupportTicketStatus.open);
      return;
    }
    if (itemId == 'tickets_resolved') {
      _handler.openTicketsFiltered(SupportTicketStatus.resolved);
      return;
    }
    _handler.selectDestination(SupportPortalDestination.fromId(itemId));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _mergedListenable,
      builder: (BuildContext context, Widget? _) {
        final AuthSessionController auth = widget.authController;
        final SupportsStrings strings =
            SupportsStrings.ofCode(widget.languageCode);
        final UserProfile profile = auth.profile!;
        final SupportsConfig config = auth.config;
        final Uri resolvedAvatarUri =
            auth.avatarUri ?? config.avatarUri(profile.userUuidId);
        final ImageProvider<Object>? avatarProviderOverride =
            widget.avatarImageProviderBuilder?.call(resolvedAvatarUri);

        if (_topBarSearchController.text != _handler.searchQuery) {
          _topBarSearchController.value = TextEditingValue(
            text: _handler.searchQuery,
            selection: TextSelection.collapsed(
              offset: _handler.searchQuery.length,
            ),
          );
        }

        final List<SupportTicket> allTickets = widget.ticketsController.tickets;
        final int totalCount = allTickets.length;
        final int openCount =
            allTickets
                .where(
                  (SupportTicket t) => t.status == SupportTicketStatus.open,
                )
                .length;
        final int resolvedCount =
            allTickets
                .where(
                  (SupportTicket t) => t.status == SupportTicketStatus.resolved,
                )
                .length;
        final int activeCount = _handler.activeTicketCount;

        final List<AsodyaSidebarSection> sidebarSections =
            <AsodyaSidebarSection>[
              AsodyaSidebarSection(
                id: 'tickets',
                title: strings.sectionTickets,
                items: <AsodyaWorkspaceNavItem>[
                  AsodyaWorkspaceNavItem(
                    id: 'tickets',
                    label: strings.navAllTickets,
                    icon: AsodyaIcons.inbox,
                    badgeLabel: totalCount > 0 ? '$totalCount' : null,
                    showInMobileBottomBar: true,
                  ),
                  AsodyaWorkspaceNavItem(
                    id: 'tickets_open',
                    label: strings.navOpen,
                    icon: AsodyaIcons.chat,
                    badgeLabel: openCount > 0 ? '$openCount' : null,
                    showInMobileBottomBar: false,
                  ),
                  AsodyaWorkspaceNavItem(
                    id: 'tickets_resolved',
                    label: strings.navResolved,
                    icon: AsodyaIcons.checkCircle,
                    badgeLabel: resolvedCount > 0 ? '$resolvedCount' : null,
                    showInMobileBottomBar: false,
                  ),
                ],
              ),
              AsodyaSidebarSection(
                id: 'insights',
                title: strings.sectionInsights,
                items: <AsodyaWorkspaceNavItem>[
                  AsodyaWorkspaceNavItem(
                    id: 'overview',
                    label: strings.navReportsMetrics,
                    icon: AsodyaIcons.dashboard,
                    showInMobileBottomBar: true,
                  ),
                ],
              ),
              AsodyaSidebarSection(
                id: 'actions',
                title: strings.sectionWorkspace,
                items: <AsodyaWorkspaceNavItem>[
                  AsodyaWorkspaceNavItem(
                    id: 'new_ticket',
                    label: strings.navNewTicket,
                    icon: AsodyaIcons.addCircle,
                    showInMobileBottomBar: true,
                  ),
                ],
              ),
            ];

        final String? avatarOverride = auth.avatarUri?.toString();
        final AsodyaUserProfile shellUser = AsodyaUserProfile(
          userUuidId: profile.userUuidId,
          displayName: profile.displayName,
          email: profile.email,
          accessLevel: profile.accessLevel,
          avatarUrlOverride: avatarOverride,
        );

        final AsodyaSidebarStatusCard statusCard = AsodyaSidebarStatusCard(
          title: strings.statusCardTitle,
          subtitle: activeCount > 0
              ? strings.activeTicketsSubtitle(activeCount)
              : strings.allUpToDateSubtitle,
          tone:
              widget.ticketsController.errorMessage != null
                  ? AsodyaSemanticTone.warning
                  : (activeCount > 0
                      ? AsodyaSemanticTone.info
                      : AsodyaSemanticTone.success),
          onTap: () => widget.ticketsController.loadTickets(),
        );

        return AsodyaWorkspaceShell(
          app: AsodyaAppId.supports,
          title: 'Supports',
          proportionalSidebar: true,
          useEndDrawer: true,
          sidebarSections: sidebarSections,
          sidebarStatusCard: statusCard,
          activeItemId: _activeNavId(),
          version: auth.versionInfo.version,
          deployedAt: auth.versionInfo.deployedAt,
          user: shellUser,
          accessLevel: profile.accessLevel,
          apiBaseUrl: config.apiBaseUrl,
          avatarUrlOverride: avatarOverride,
          avatarImageProviderOverride: avatarProviderOverride,
          showEcosystemShortcuts: true,
          showThemeToggle: true,
          activeLanguageCode: widget.languageCode,
          languageOptions: AsodyaLanguageOption.defaults,
          onSelectLanguage: widget.onSelectLanguage,
          searchController: _topBarSearchController,
          searchHint: strings.topBarSearchHint,
          searchShortcutBadge: 'Ctrl + K',
          onSearchChanged: (String query) {
            _handler.setSearchQuery(query);
            if (query.trim().isNotEmpty &&
                _handler.destination != SupportPortalDestination.tickets) {
              _handler.selectDestination(SupportPortalDestination.tickets);
            }
          },
          onSearchSubmitted: (String query) {
            _handler.setSearchQuery(query);
            _handler.selectDestination(SupportPortalDestination.tickets);
          },
          onSearchClear: () => _handler.setSearchQuery(''),
          primaryAction:
              _handler.destination != SupportPortalDestination.newTicket
                  ? AsodyaButton(
                      key: const ValueKey<String>('topbar_new_ticket_button'),
                      label: strings.navNewTicket,
                      variant: AsodyaButtonVariant.primary,
                      size: AsodyaButtonSize.small,
                      leading: const AsodyaIcon(AsodyaIcons.add, size: 14),
                      onPressed: _handler.openNewTicket,
                    )
                  : null,
          onSelectItem: (AsodyaWorkspaceNavItem item) {
            _handleNavSelection(item.id);
          },
          onLogoTap: () {
            _handler.selectDestination(SupportPortalDestination.overview);
          },
          onProfileTap: () => widget.onOpenExternal(config.profilePortalUri),
          onSupportTap: () {
            _handler.openTicketsFiltered(null);
          },
          onAdminTap: () => widget.onOpenExternal(config.adminPortalUri),
          onOpenUri: (Uri uri) {
            widget.onOpenExternal(uri);
          },
          onToggleTheme: widget.onToggleTheme,
          onSignOut: () {
            _handler.clearPersistedNavigation();
            auth.signOut();
          },
          body: _buildDestinationBody(strings),
        );
      },
    );
  }

  Widget _buildDestinationBody(SupportsStrings strings) {
    switch (_handler.destination) {
      case SupportPortalDestination.overview:
        return SupportOverviewView(
          authController: widget.authController,
          ticketsController: widget.ticketsController,
          handler: _handler,
          onOpenExternal: widget.onOpenExternal,
          strings: strings,
        );
      case SupportPortalDestination.tickets:
        return SupportTicketsView(
          authController: widget.authController,
          ticketsController: widget.ticketsController,
          handler: _handler,
          onOpenExternal: widget.onOpenExternal,
          strings: strings,
        );
      case SupportPortalDestination.newTicket:
        return SupportCreateTicketView(
          authController: widget.authController,
          ticketsController: widget.ticketsController,
          handler: _handler,
          onOpenExternal: widget.onOpenExternal,
          strings: strings,
        );
    }
  }
}
