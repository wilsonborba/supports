import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';
import 'package:reports_view/reports_view.dart';

import '../../../../core/settings.dart';
import '../../../../core/utils/version_formatter.dart';
import '../../../../domain/controllers/auth_session_controller.dart';
import '../../../../domain/controllers/support_tickets_controller.dart';
import '../../../../domain/models/support_metrics_summary.dart';
import '../../../../domain/models/support_ticket.dart';
import '../../components/support_feedback_banner.dart';
import '../../components/support_ticket_list_item.dart';
import '../../handlers/support_portal_handler.dart';
import '../../handlers/support_reports_adapter.dart';

/// Authenticated Overview screen displaying personal ticket KPI summary cards,
/// interactive `reports_view` charts built by [SupportReportsAdapter], a
/// click-through link to `https://reports.asodya.com`, and recent tickets.
class SupportOverviewView extends StatelessWidget {
  const SupportOverviewView({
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
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final SupportsConfig config = authController.config;
    final SupportMetricsSummary? summary = ticketsController.metrics;
    final List<SupportTicket> tickets = ticketsController.tickets;
    final List<SupportTicket> recentTickets = tickets.take(5).toList();
    final Uri reportsPortalUri =
        summary?.reportsPortalUri ?? config.reportsPortalUri;
    final Uri reportsDetailUri =
        summary?.reportsDetailUri ?? config.reportsPortalUri;
    final String? errorMessage =
        handler.localErrorMessage ?? ticketsController.errorMessage;
    final String? statusMessage =
        handler.localStatusMessage ?? ticketsController.statusMessage;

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
                    // Header row.
                    Wrap(
                      spacing: AsodyaSpacing.md,
                      runSpacing: AsodyaSpacing.md,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              'Support Overview',
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: AsodyaSpacing.xs),
                            Text(
                              'Track your personal ticket metrics, response times, and active threads.',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: ext.colors.inkMuted),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: AsodyaSpacing.sm,
                          runSpacing: AsodyaSpacing.sm,
                          children: <Widget>[
                            AsodyaButton(
                              key: const ValueKey<String>(
                                'overview_new_ticket_button',
                              ),
                              label: 'New Ticket',
                              variant: AsodyaButtonVariant.primary,
                              size: AsodyaButtonSize.small,
                              leading: const AsodyaIcon(
                                AsodyaIcons.add,
                                size: 15,
                              ),
                              onPressed: handler.openNewTicket,
                            ),
                            AsodyaButton(
                              key: const ValueKey<String>(
                                'overview_open_reports_button',
                              ),
                              label: 'Open in Reports',
                              variant: AsodyaButtonVariant.secondary,
                              size: AsodyaButtonSize.small,
                              leading: const AsodyaIcon(
                                AsodyaIcons.externalLink,
                                size: 15,
                              ),
                              onPressed: () => onOpenExternal(reportsPortalUri),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (ticketsController.isLoadingList) ...<Widget>[
                      const SizedBox(height: AsodyaSpacing.md),
                      const LinearProgressIndicator(),
                    ],
                    if (errorMessage != null) ...<Widget>[
                      const SizedBox(height: AsodyaSpacing.md),
                      SupportFeedbackBanner(
                        message: errorMessage,
                        isError: true,
                        onDismiss: () {
                          handler.clearLocalFeedback();
                          ticketsController.clearMessages();
                        },
                      ),
                    ] else if (statusMessage != null) ...<Widget>[
                      const SizedBox(height: AsodyaSpacing.md),
                      SupportFeedbackBanner(
                        message: statusMessage,
                        onDismiss: () {
                          handler.clearLocalFeedback();
                          ticketsController.clearMessages();
                        },
                      ),
                    ],
                    const SizedBox(height: AsodyaSpacing.lg),

                    // Personal KPI Summary Cards (fixed intrinsic proportions, AS3.RULE.01).
                    LayoutBuilder(
                      builder: (
                        BuildContext context,
                        BoxConstraints constraints,
                      ) {
                        final double maxWidth = constraints.maxWidth;
                        final double cardWidth = maxWidth >= 920
                            ? 220.0
                            : (maxWidth >= 520
                                ? (maxWidth - AsodyaSpacing.md) / 2
                                : maxWidth);
                        return Wrap(
                          spacing: AsodyaSpacing.md,
                          runSpacing: AsodyaSpacing.md,
                          children: <Widget>[
                            _SupportKpiCard(
                              key: const ValueKey<String>('kpi_card_open'),
                              width: cardWidth,
                              label: 'Open',
                              value: '${summary?.openTickets ?? 0}',
                              helper: 'Active requests',
                              icon: AsodyaIcons.inbox,
                              accentColor: ext.colors.brandCyan,
                            ),
                            _SupportKpiCard(
                              key: const ValueKey<String>('kpi_card_pending'),
                              width: cardWidth,
                              label: 'Pending',
                              value: '${summary?.pendingTickets ?? 0}',
                              helper: 'Awaiting follow-up',
                              icon: AsodyaIcons.clock,
                              accentColor: ext.colors.semantic.warning.accent,
                            ),
                            _SupportKpiCard(
                              key: const ValueKey<String>('kpi_card_resolved'),
                              width: cardWidth,
                              label: 'Resolved',
                              value: '${summary?.resolvedTickets ?? 0}',
                              helper: 'Completed issues',
                              icon: AsodyaIcons.checkCircle,
                              accentColor: ext.colors.brandGreen,
                            ),
                            _SupportKpiCard(
                              key: const ValueKey<String>(
                                'kpi_card_avg_response',
                              ),
                              width: cardWidth,
                              label: 'Avg Response',
                              value:
                                  summary?.formattedAverageResponse ?? 'N/A',
                              helper: 'First staff reply',
                              icon: AsodyaIcons.speed,
                              accentColor: ext.colors.brandPurple,
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: AsodyaSpacing.xl),

                    // Interactive reports_view section.
                    if (summary != null) ...<Widget>[
                      _ReportsAnalyticsSection(
                        summary: summary,
                        reportsPortalUri: reportsPortalUri,
                        reportsDetailUri: reportsDetailUri,
                        onOpenExternal: onOpenExternal,
                      ),
                      const SizedBox(height: AsodyaSpacing.xl),
                    ],

                    // Recent tickets section.
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        spacing: AsodyaSpacing.sm,
                        runSpacing: AsodyaSpacing.xs,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            'Recent Tickets',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          AsodyaButton(
                            label: 'View All Tickets',
                            variant: AsodyaButtonVariant.ghost,
                            size: AsodyaButtonSize.small,
                            trailing: const AsodyaIcon(
                              AsodyaIcons.arrowRight,
                              size: 14,
                            ),
                            onPressed: () => handler.selectDestination(
                              SupportPortalDestination.tickets,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AsodyaSpacing.md),
                    if (recentTickets.isEmpty &&
                        !ticketsController.isLoadingList)
                      AsodyaCard(
                        maxWidth: AsodyaSpacing.cardWideMaxWidth,
                        child: AsodyaEmptyState(
                          state: AsodyaVisualState.emptyTickets,
                          title: 'No support tickets yet',
                          body:
                              'Create a support ticket whenever you need help with any Asodya app.',
                          primaryActionLabel: 'Create Ticket',
                          onPrimaryAction: handler.openNewTicket,
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: AsodyaSpacing.cardWideMaxWidth,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            for (int i = 0; i < recentTickets.length; i++) ...<Widget>[
                              SupportTicketListItem(
                                key: ValueKey<String>(
                                  'recent_ticket_${recentTickets[i].id}',
                                ),
                                ticket: recentTickets[i],
                                selected:
                                    ticketsController.selectedTicket?.id ==
                                    recentTickets[i].id,
                                onTap: () =>
                                    handler.openTicket(recentTickets[i].id),
                              ),
                              if (i < recentTickets.length - 1)
                                const SizedBox(height: AsodyaSpacing.sm),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AsodyaSpacing.xl),
          AsodyaFooter(
            app: AsodyaAppId.supports,
            version: authController.versionInfo.version,
            deployedAt: authController.versionInfo.deployedAt,
            showSupport: false,
            onOpenUri: onOpenExternal,
          ),
        ],
      ),
    );
  }
}

class _SupportKpiCard extends StatelessWidget {
  const _SupportKpiCard({
    super.key,
    required this.width,
    required this.label,
    required this.value,
    required this.helper,
    required this.icon,
    required this.accentColor,
  });

  final double width;
  final String label;
  final String value;
  final String helper;
  final AsodyaIconData icon;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    return SizedBox(
      width: width,
      child: AsodyaCard(
        maxWidth: null,
        accentEdge: AsodyaAccentEdge.top,
        accentColor: accentColor,
        padding: AsodyaSpacing.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: ext.colors.inkMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                AsodyaIcon(icon, size: 16, color: accentColor),
              ],
            ),
            const SizedBox(height: AsodyaSpacing.sm),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: ext.colors.inkPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AsodyaSpacing.xs),
            Text(
              helper,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: ext.colors.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportsAnalyticsSection extends StatelessWidget {
  const _ReportsAnalyticsSection({
    required this.summary,
    required this.reportsPortalUri,
    required this.reportsDetailUri,
    required this.onOpenExternal,
  });

  final SupportMetricsSummary summary;
  final Uri reportsPortalUri;
  final Uri reportsDetailUri;
  final Future<void> Function(Uri uri) onOpenExternal;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final DatasetPage kpiPage = SupportReportsAdapter.toKpiDatasetPage(summary);
    final DatasetPage statusPage =
        SupportReportsAdapter.toStatusBreakdownDatasetPage(summary);
    final DatasetPage appPage = SupportReportsAdapter.toAppBreakdownDatasetPage(
      summary,
    );
    final String snapshotLabel = formatSupportIctTimestamp(summary.computedAt);
    final bool hasStatusData = summary.totalTickets > 0;
    final bool hasAppData = appPage.rows.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: AsodyaSpacing.md,
          runSpacing: AsodyaSpacing.xs,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'Personal Support Analytics',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  'Interactive private charts powered by Reports.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: ext.colors.inkMuted,
                  ),
                ),
              ],
            ),
            AsodyaButton(
              label: 'Explore Detailed Report',
              variant: AsodyaButtonVariant.ghost,
              size: AsodyaButtonSize.small,
              trailing: const AsodyaIcon(AsodyaIcons.externalLink, size: 14),
              onPressed: () => onOpenExternal(reportsDetailUri),
            ),
          ],
        ),
        const SizedBox(height: AsodyaSpacing.md),
        // reports_view KpiTiles summary card (bounded width) and breakdown charts.
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool twoColumns = constraints.maxWidth >= 900;
            final bool isCompact = constraints.maxWidth < 480;
            final double cardWidth = twoColumns
                ? ((constraints.maxWidth - AsodyaSpacing.md) / 2).clamp(
                    320.0,
                    580.0,
                  )
                : constraints.maxWidth.clamp(280.0, 760.0);

            final Widget statusChart = SizedBox(
              width: cardWidth,
              child: ChartFrame(
                key: const ValueKey<String>('reports_status_chart_frame'),
                page: statusPage,
                state: hasStatusData
                    ? ChartFrameState.ready
                    : ChartFrameState.empty,
                title: 'Tickets by Status',
                subtitle:
                    'Distribution across open, pending, resolved, and closed.',
                snapshotDate: snapshotLabel,
                showAxisTitles: false,
                enableTableToggle: !isCompact,
                onSeeAll: isCompact
                    ? null
                    : () => onOpenExternal(reportsDetailUri),
                child: DonutChart(
                  page: statusPage,
                  label: statusPage.descriptor.fields[0],
                  value: statusPage.descriptor.fields[1],
                ),
              ),
            );

            final Widget appChart = SizedBox(
              width: cardWidth,
              child: ChartFrame(
                key: const ValueKey<String>('reports_app_chart_frame'),
                page: appPage,
                state: hasAppData
                    ? ChartFrameState.ready
                    : ChartFrameState.empty,
                title: 'Tickets by Application',
                subtitle: 'Ticket volume by originating Asodya app.',
                snapshotDate: snapshotLabel,
                showAxisTitles: false,
                enableTableToggle: !isCompact,
                onSeeAll: isCompact
                    ? null
                    : () => onOpenExternal(reportsPortalUri),
                child: RankingBars(
                  page: appPage,
                  label: appPage.descriptor.fields[0],
                  measure: appPage.descriptor.fields[1],
                ),
              ),
            );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 920),
                  child: ChartFrame(
                    key: const ValueKey<String>('reports_kpi_frame'),
                    page: kpiPage,
                    title: 'Personal Support Summary',
                    subtitle: 'Live private rollup for your account.',
                    snapshotDate: snapshotLabel,
                    showAxisTitles: false,
                    enableTableToggle: false,
                    onSeeAll: isCompact
                        ? null
                        : () => onOpenExternal(reportsPortalUri),
                    child: KpiTiles(page: kpiPage),
                  ),
                ),
                const SizedBox(height: AsodyaSpacing.md),
                Wrap(
                  spacing: AsodyaSpacing.md,
                  runSpacing: AsodyaSpacing.md,
                  children: <Widget>[statusChart, appChart],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
