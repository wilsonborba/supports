import 'dart:math' as math;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../domain/controllers/auth_session_controller.dart';
import '../../../../domain/controllers/support_tickets_controller.dart';
import '../../../../domain/models/support_enums.dart';
import '../../../../domain/models/support_ticket.dart';
import '../../components/support_badge_helpers.dart';
import '../../components/support_feedback_banner.dart';
import '../../components/support_ticket_list_item.dart';
import '../../handlers/support_app_catalog.dart';
import '../../handlers/support_portal_handler.dart';
import 'support_ticket_thread_panel.dart';

/// Ticket Inbox and active Thread split-pane workspace (`AS3.RULE.01`).
///
/// Desktop (`>= 1024px`): Balanced side-by-side split pane with bounded list
/// column (`360px` to `390px`) and active thread detail pane.
/// Tablet and Mobile (`< 1024px`): Clean single-column inbox drilling into a
/// dedicated thread view with a clear Back button.
class SupportTicketsView extends StatefulWidget {
  const SupportTicketsView({
    super.key,
    required this.authController,
    required this.ticketsController,
    required this.handler,
    required this.onOpenExternal,
  });

  final AuthSessionController authController;
  final SupportTicketsController ticketsController;
  final SupportPortalHandler handler;
  final Future<void> Function(Uri uri) onOpenExternal;

  @override
  State<SupportTicketsView> createState() => _SupportTicketsViewState();
}

class _SupportTicketsViewState extends State<SupportTicketsView> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.handler.searchQuery);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _syncSearchController() {
    if (_searchController.text != widget.handler.searchQuery) {
      _searchController.value = TextEditingValue(
        text: widget.handler.searchQuery,
        selection: TextSelection.collapsed(
          offset: widget.handler.searchQuery.length,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    _syncSearchController();
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final List<SupportTicket> allTickets = widget.ticketsController.tickets;
    final List<SupportTicket> filteredTickets = widget.handler.filteredTickets;
    final SupportTicket? selectedTicket =
        widget.ticketsController.selectedTicket;
    final String? errorMessage =
        widget.handler.localErrorMessage ??
        widget.ticketsController.errorMessage;
    final String? statusMessage =
        widget.handler.localStatusMessage ??
        widget.ticketsController.statusMessage;

    final List<SupportAppOption> appOptions = SupportAppCatalog.optionsIncluding(
      allTickets.map((SupportTicket t) => t.sourceApp),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final double height = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : MediaQuery.sizeOf(context).height;
        final bool isDesktop = AsodyaSpacing.isDesktop(width);
        final bool showMobileThread =
            !isDesktop &&
            widget.handler.showingMobileThread &&
            selectedTicket != null;

        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AsodyaSpacing.contentMaxWidth,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AsodyaSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        if (!showMobileThread) ...<Widget>[
                          // Inbox header.
                          Wrap(
                            spacing: AsodyaSpacing.md,
                            runSpacing: AsodyaSpacing.sm,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              Wrap(
                                spacing: AsodyaSpacing.sm,
                                runSpacing: AsodyaSpacing.xs,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: <Widget>[
                                  Text(
                                    'Support Tickets',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.headlineSmall,
                                  ),
                                  AsodyaBadge(
                                    label:
                                        '${filteredTickets.length} of ${allTickets.length}',
                                    tone: AsodyaBadgeTone.neutral,
                                  ),
                                ],
                              ),
                              Wrap(
                                spacing: AsodyaSpacing.sm,
                                runSpacing: AsodyaSpacing.xs,
                                children: <Widget>[
                                  AsodyaButton(
                                    label: 'Refresh',
                                    variant: AsodyaButtonVariant.secondary,
                                    size: AsodyaButtonSize.small,
                                    leading: const AsodyaIcon(
                                      AsodyaIcons.refresh,
                                      size: 14,
                                    ),
                                    onPressed:
                                        widget.ticketsController.isLoadingList
                                            ? null
                                            : () => widget.ticketsController
                                                .loadTickets(),
                                  ),
                                  AsodyaButton(
                                    label: 'New Ticket',
                                    variant: AsodyaButtonVariant.primary,
                                    size: AsodyaButtonSize.small,
                                    leading: const AsodyaIcon(
                                      AsodyaIcons.add,
                                      size: 14,
                                    ),
                                    onPressed: widget.handler.openNewTicket,
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: AsodyaSpacing.md),

                          // Filter toolbar.
                          _TicketFilterBar(
                            searchController: _searchController,
                            handler: widget.handler,
                            appOptions: appOptions,
                          ),
                        ],

                        if (widget.ticketsController.isLoadingList) ...<Widget>[
                          const SizedBox(height: AsodyaSpacing.md),
                          const LinearProgressIndicator(),
                        ],
                        if (errorMessage != null) ...<Widget>[
                          const SizedBox(height: AsodyaSpacing.md),
                          SupportFeedbackBanner(
                            message: errorMessage,
                            isError: true,
                            onDismiss: () {
                              widget.handler.clearLocalFeedback();
                              widget.ticketsController.clearMessages();
                            },
                          ),
                        ] else if (statusMessage != null) ...<Widget>[
                          const SizedBox(height: AsodyaSpacing.md),
                          SupportFeedbackBanner(
                            message: statusMessage,
                            onDismiss: () {
                              widget.handler.clearLocalFeedback();
                              widget.ticketsController.clearMessages();
                            },
                          ),
                        ],
                        const SizedBox(height: AsodyaSpacing.md),

                        // Main workspace area.
                        if (showMobileThread)
                          SupportTicketThreadPanel(
                            ticket: selectedTicket,
                            authController: widget.authController,
                            ticketsController: widget.ticketsController,
                            handler: widget.handler,
                            showBackButton: true,
                            onBack: widget.handler.closeMobileThread,
                          )
                        else if (isDesktop)
                          _DesktopSplitWorkspace(
                            minHeight: math.max(480.0, height - 270.0),
                            allTickets: allTickets,
                            filteredTickets: filteredTickets,
                            selectedTicket: selectedTicket,
                            authController: widget.authController,
                            ticketsController: widget.ticketsController,
                            handler: widget.handler,
                            borderColor: ext.colors.border,
                          )
                        else
                          _CompactTicketList(
                            allTickets: allTickets,
                            filteredTickets: filteredTickets,
                            selectedTicket: selectedTicket,
                            handler: widget.handler,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AsodyaSpacing.xl),
              AsodyaFooter(
                app: AsodyaAppId.supports,
                version: widget.authController.versionInfo.version,
                deployedAt: widget.authController.versionInfo.deployedAt,
                showSupport: false,
                onOpenUri: widget.onOpenExternal,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TicketFilterBar extends StatelessWidget {
  const _TicketFilterBar({
    required this.searchController,
    required this.handler,
    required this.appOptions,
  });

  final TextEditingController searchController;
  final SupportPortalHandler handler;
  final List<SupportAppOption> appOptions;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    return AsodyaCard(
      maxWidth: null,
      padding: AsodyaSpacing.cardPaddingCompact,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: AsodyaSpacing.sm,
            runSpacing: AsodyaSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              // Search box.
              SizedBox(
                width: 240,
                child: TextField(
                  key: const ValueKey<String>('ticket_search_field'),
                  controller: searchController,
                  onChanged: handler.setSearchQuery,
                  decoration: InputDecoration(
                    hintText: 'Search subject, ID, or text...',
                    prefixIcon: Padding(
                      padding: const EdgeInsets.all(10),
                      child: AsodyaIcon(
                        AsodyaIcons.search,
                        size: 16,
                        color: ext.colors.inkMuted,
                      ),
                    ),
                    suffixIcon: handler.searchQuery.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            onPressed: () => handler.setSearchQuery(''),
                            icon: AsodyaIcon(
                              AsodyaIcons.close,
                              size: 14,
                              color: ext.colors.inkMuted,
                            ),
                          )
                        : null,
                  ),
                ),
              ),

              // Category filter.
              SizedBox(
                width: 190,
                child: DropdownButtonFormField<SupportCategory?>(
                  key: const ValueKey<String>('ticket_category_filter'),
                  initialValue: handler.categoryFilter,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: <DropdownMenuItem<SupportCategory?>>[
                    const DropdownMenuItem<SupportCategory?>(
                      value: null,
                      child: Text('All Categories'),
                    ),
                    for (final SupportCategory category
                        in SupportCategory.values)
                      DropdownMenuItem<SupportCategory?>(
                        value: category,
                        child: Text(category.label),
                      ),
                  ],
                  onChanged: handler.setCategoryFilter,
                ),
              ),

              // Source app filter.
              SizedBox(
                width: 190,
                child: DropdownButtonFormField<String?>(
                  key: const ValueKey<String>('ticket_app_filter'),
                  initialValue: handler.sourceAppFilter,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Application'),
                  items: <DropdownMenuItem<String?>>[
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All Applications'),
                    ),
                    for (final SupportAppOption option in appOptions)
                      DropdownMenuItem<String?>(
                        value: option.slug,
                        child: Text(option.displayName),
                      ),
                  ],
                  onChanged: handler.setSourceAppFilter,
                ),
              ),

              if (handler.hasActiveFilters)
                AsodyaButton(
                  key: const ValueKey<String>('ticket_clear_filters_button'),
                  label: 'Clear Filters',
                  variant: AsodyaButtonVariant.ghost,
                  size: AsodyaButtonSize.small,
                  leading: const AsodyaIcon(AsodyaIcons.close, size: 13),
                  onPressed: handler.clearFilters,
                ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.sm),
          // Status filter chips.
          Wrap(
            spacing: AsodyaSpacing.xs,
            runSpacing: AsodyaSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                'Status:',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: ext.colors.inkMuted,
                ),
              ),
              AsodyaBadge(
                key: const ValueKey<String>('status_chip_all'),
                label: 'All',
                tone: handler.statusFilter == null
                    ? AsodyaBadgeTone.info
                    : AsodyaBadgeTone.neutral,
                accentEdge: handler.statusFilter == null
                    ? AsodyaAccentEdge.bottom
                    : null,
                onTap: () => handler.setStatusFilter(null),
              ),
              for (final SupportTicketStatus status
                  in SupportTicketStatus.values)
                AsodyaBadge(
                  key: ValueKey<String>('status_chip_${status.apiValue}'),
                  label: status.label,
                  tone: handler.statusFilter == status
                      ? toneForTicketStatus(status)
                      : AsodyaBadgeTone.neutral,
                  accentEdge: handler.statusFilter == status
                      ? AsodyaAccentEdge.bottom
                      : null,
                  showDot: handler.statusFilter == status,
                  onTap: () => handler.setStatusFilter(
                    handler.statusFilter == status ? null : status,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DesktopSplitWorkspace extends StatelessWidget {
  const _DesktopSplitWorkspace({
    required this.minHeight,
    required this.allTickets,
    required this.filteredTickets,
    required this.selectedTicket,
    required this.authController,
    required this.ticketsController,
    required this.handler,
    required this.borderColor,
  });

  final double minHeight;
  final List<SupportTicket> allTickets;
  final List<SupportTicket> filteredTickets;
  final SupportTicket? selectedTicket;
  final AuthSessionController authController;
  final SupportTicketsController ticketsController;
  final SupportPortalHandler handler;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Bounded left list column (AS3.RULE.01).
          SizedBox(
            width: 368,
            child: _CompactTicketList(
              allTickets: allTickets,
              filteredTickets: filteredTickets,
              selectedTicket: selectedTicket,
              handler: handler,
              compactEmptyState: true,
            ),
          ),
          const SizedBox(width: AsodyaSpacing.lg),
          // Active ticket conversation pane.
          Expanded(
            child: selectedTicket != null
                ? SupportTicketThreadPanel(
                    ticket: selectedTicket!,
                    authController: authController,
                    ticketsController: ticketsController,
                    handler: handler,
                  )
                : AsodyaCard(
                    maxWidth: null,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AsodyaSpacing.xl,
                      vertical: AsodyaSpacing.xxl,
                    ),
                    child: allTickets.isEmpty
                        ? AsodyaEmptyState(
                            state: AsodyaVisualState.emptyTickets,
                            title: 'Your support inbox is empty',
                            body:
                                'Submit a ticket when you encounter a bug, account question, or feature idea.',
                            primaryActionLabel: 'Create Ticket',
                            onPrimaryAction: handler.openNewTicket,
                          )
                        : const AsodyaEmptyState(
                            state: AsodyaVisualState.documents,
                            title: 'Select a ticket to view the thread',
                            body:
                                'Pick a conversation from the inbox on the left to inspect messages, attachments, and status.',
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _CompactTicketList extends StatelessWidget {
  const _CompactTicketList({
    required this.allTickets,
    required this.filteredTickets,
    required this.selectedTicket,
    required this.handler,
    this.compactEmptyState = false,
  });

  final List<SupportTicket> allTickets;
  final List<SupportTicket> filteredTickets;
  final SupportTicket? selectedTicket;
  final SupportPortalHandler handler;
  final bool compactEmptyState;

  @override
  Widget build(BuildContext context) {
    if (filteredTickets.isEmpty) {
      final bool isFilteredEmpty = allTickets.isNotEmpty;
      return AsodyaCard(
        maxWidth: null,
        child: AsodyaEmptyState(
          state: isFilteredEmpty
              ? AsodyaVisualState.emptySearch
              : AsodyaVisualState.emptyTickets,
          size: compactEmptyState
              ? AsodyaStateSize.compact
              : AsodyaStateSize.auto,
          title: isFilteredEmpty
              ? 'No matching tickets'
              : 'No support tickets yet',
          body: isFilteredEmpty
              ? 'Adjust your status, category, application, or search filters.'
              : 'Create your first support ticket to get started.',
          primaryActionLabel: isFilteredEmpty ? 'Clear Filters' : 'New Ticket',
          onPrimaryAction:
              isFilteredEmpty ? handler.clearFilters : handler.openNewTicket,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < filteredTickets.length; i++) ...<Widget>[
          SupportTicketListItem(
            key: ValueKey<String>('inbox_ticket_${filteredTickets[i].id}'),
            ticket: filteredTickets[i],
            selected: selectedTicket?.id == filteredTickets[i].id,
            onTap: () => handler.openTicket(filteredTickets[i].id),
          ),
          if (i < filteredTickets.length - 1)
            const SizedBox(height: AsodyaSpacing.sm),
        ],
      ],
    );
  }
}
