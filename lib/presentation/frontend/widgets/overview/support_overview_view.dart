import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';
import 'package:reports_view/reports_view.dart';

import '../../../../core/i18n/supports_strings.dart';
import '../../../../core/settings.dart';
import '../../../../core/utils/version_formatter.dart';
import '../../../../domain/controllers/auth_session_controller.dart';
import '../../../../domain/controllers/support_tickets_controller.dart';
import '../../../../domain/models/support_enums.dart';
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
    this.strings,
  });

  final AuthSessionController authController;
  final SupportTicketsController ticketsController;
  final SupportPortalHandler handler;
  final Future<void> Function(Uri uri) onOpenExternal;
  final SupportsStrings? strings;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final SupportsStrings s =
        strings ?? SupportsStrings.of(SupportsLanguage.en);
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
    final double viewportWidth = MediaQuery.sizeOf(context).width;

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
                padding: EdgeInsets.all(
                  AsodyaSpacing.isMobile(viewportWidth)
                      ? AsodyaSpacing.md
                      : AsodyaSpacing.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    AsodyaWorkspaceHeader(
                      title: s.overviewTitle,
                      subtitle: s.overviewSubtitle,
                      countLabel: s.totalCountLabel(tickets.length),
                      countTone: AsodyaBadgeTone.info,
                      bottomSpacing: 0,
                      actions: <Widget>[
                        AsodyaButton(
                          key: const ValueKey<String>(
                            'overview_new_ticket_button',
                          ),
                          label: s.navNewTicket,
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
                          label: s.openInReports,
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
                    if (ticketsController.isLoadingList) ...<Widget>[
                      const SizedBox(height: AsodyaSpacing.md),
                      const LinearProgressIndicator(),
                    ],
                    if (errorMessage != null) ...<Widget>[
                      const SizedBox(height: AsodyaSpacing.md),
                      SupportFeedbackBanner(
                        message: errorMessage,
                        isError: true,
                        dismissTooltip: s.dismissMessage,
                        onDismiss: () {
                          handler.clearLocalFeedback();
                          ticketsController.clearMessages();
                        },
                      ),
                    ] else if (statusMessage != null) ...<Widget>[
                      const SizedBox(height: AsodyaSpacing.md),
                      SupportFeedbackBanner(
                        message: statusMessage,
                        dismissTooltip: s.dismissMessage,
                        onDismiss: () {
                          handler.clearLocalFeedback();
                          ticketsController.clearMessages();
                        },
                      ),
                    ],
                    const SizedBox(height: AsodyaSpacing.lg),

                    // Personal KPI Summary Cards via AsodyaMetricStrip (`AS3.LAWS.v1` stripeless).
                    LayoutBuilder(
                      builder: (
                        BuildContext context,
                        BoxConstraints constraints,
                      ) {
                        final bool showIcon = constraints.maxWidth >= 920;
                        return AsodyaMetricStrip(
                          compactBreakpoint: 920.0,
                          tiles: <AsodyaMetricTile>[
                            AsodyaMetricTile(
                              key: const ValueKey<String>('kpi_card_open'),
                              label: s.kpiOpen,
                              value: '${summary?.openTickets ?? 0}',
                              hint: s.kpiOpenHint,
                              icon: showIcon ? AsodyaIcons.inbox : null,
                              maxWidth: null,
                              onTap: () => handler.openTicketsFiltered(
                                SupportTicketStatus.open,
                              ),
                            ),
                            AsodyaMetricTile(
                              key: const ValueKey<String>('kpi_card_pending'),
                              label: s.kpiWaiting,
                              value: '${summary?.pendingTickets ?? 0}',
                              hint: s.kpiWaitingHint,
                              icon: showIcon ? AsodyaIcons.clock : null,
                              maxWidth: null,
                              onTap: () => handler.openTicketsFiltered(
                                SupportTicketStatus.pending,
                              ),
                            ),
                            AsodyaMetricTile(
                              key: const ValueKey<String>('kpi_card_resolved'),
                              label: s.kpiResolved,
                              value: '${summary?.resolvedTickets ?? 0}',
                              hint: s.kpiResolvedHint,
                              icon: showIcon ? AsodyaIcons.checkCircle : null,
                              maxWidth: null,
                              onTap: () => handler.openTicketsFiltered(
                                SupportTicketStatus.resolved,
                              ),
                            ),
                            AsodyaMetricTile(
                              key: const ValueKey<String>(
                                'kpi_card_avg_response',
                              ),
                              label: s.kpiAvgResponse,
                              value:
                                  summary?.formattedAverageResponse ?? 'N/A',
                              hint: s.kpiAvgResponseHint,
                              icon: showIcon ? AsodyaIcons.speed : null,
                              maxWidth: null,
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
                        strings: s,
                      ),
                      const SizedBox(height: AsodyaSpacing.xl),
                    ],

                    // Recent tickets section (flush `AsodyaHairlineRow` list).
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        spacing: AsodyaSpacing.sm,
                        runSpacing: AsodyaSpacing.xs,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            s.recentTicketsTitle,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          AsodyaButton(
                            label: s.viewAllTickets,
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
                          title: s.noTicketsTitle,
                          body: s.noTicketsBody,
                          primaryActionLabel: s.createTicket,
                          onPrimaryAction: handler.openNewTicket,
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: AsodyaSpacing.cardWideMaxWidth,
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(color: ext.colors.border),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              for (int i = 0; i < recentTickets.length; i++)
                                SupportTicketListItem(
                                  key: ValueKey<String>(
                                    'recent_ticket_${recentTickets[i].id}',
                                  ),
                                  ticket: recentTickets[i],
                                  selected:
                                      ticketsController.selectedTicket?.id ==
                                      recentTickets[i].id,
                                  strings: s,
                                  onTap: () =>
                                      handler.openTicket(recentTickets[i].id),
                                ),
                            ],
                          ),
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

class _ReportsAnalyticsSection extends StatelessWidget {
  const _ReportsAnalyticsSection({
    required this.summary,
    required this.reportsPortalUri,
    required this.reportsDetailUri,
    required this.onOpenExternal,
    required this.strings,
  });

  final SupportMetricsSummary summary;
  final Uri reportsPortalUri;
  final Uri reportsDetailUri;
  final Future<void> Function(Uri uri) onOpenExternal;
  final SupportsStrings strings;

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
                  strings.analyticsTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  strings.analyticsSubtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: ext.colors.inkMuted,
                  ),
                ),
              ],
            ),
            AsodyaButton(
              label: strings.exploreDetailedReport,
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
                title: strings.ticketsByStatus,
                subtitle: strings.ticketsByStatusSubtitle,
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
                title: strings.ticketsByApplication,
                subtitle: strings.ticketsByApplicationSubtitle,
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
                    title: strings.personalSupportSummary,
                    subtitle: strings.livePrivateRollup,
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
