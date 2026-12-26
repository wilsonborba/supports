import 'package:reports_view/reports_view.dart';

import '../../../domain/models/support_metrics_summary.dart';

/// Presentation-layer adapter converting pure-Dart [SupportMetricsSummary] into
/// `reports_view` [DatasetPage] models and [ReportsLinkBuilder] deep links.
abstract final class SupportReportsAdapter {
  /// Builds a `reports_view` [DatasetPage] suitable for [KpiTiles].
  static DatasetPage toKpiDatasetPage(SupportMetricsSummary summary) {
    final double? avgResponseHours = summary.averageResponseDuration == null
        ? null
        : summary.averageResponseDuration!.inMinutes / 60.0;
    return DatasetPage(
      descriptor: const DatasetDescriptor(
        datasetId: 'support_personal_kpi',
        title: 'Personal Support Summary',
        description:
            'Open, resolved, and response time metrics for your tickets.',
        equation: null,
        dataTier: 'real',
        visibility: 'private',
        fields: <FieldInfo>[
          FieldInfo(
            name: 'open_tickets',
            label: 'Open',
            type: 'integer',
            role: 'measure',
          ),
          FieldInfo(
            name: 'resolved_tickets',
            label: 'Resolved',
            type: 'integer',
            role: 'measure',
          ),
          FieldInfo(
            name: 'total_tickets',
            label: 'Total',
            type: 'integer',
            role: 'measure',
          ),
          FieldInfo(
            name: 'avg_response_hours',
            label: 'Avg Response',
            type: 'float',
            role: 'measure',
            unit: 'h',
            decimals: 1,
          ),
        ],
        filters: <FilterInfo>[],
      ),
      rows: <Map<String, dynamic>>[
        <String, dynamic>{
          'open_tickets': summary.openTickets,
          'resolved_tickets': summary.resolvedTickets,
          'total_tickets': summary.totalTickets,
          'avg_response_hours': avgResponseHours,
        },
      ],
      offset: 0,
      limit: 1,
      totalRows: 1,
    );
  }

  /// Builds a `reports_view` [DatasetPage] grouped by ticket lifecycle status.
  static DatasetPage toStatusBreakdownDatasetPage(
    SupportMetricsSummary summary,
  ) {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
      <String, dynamic>{'status': 'Open', 'ticket_count': summary.openTickets},
      <String, dynamic>{
        'status': 'Pending',
        'ticket_count': summary.pendingTickets,
      },
      <String, dynamic>{
        'status': 'Resolved',
        'ticket_count': summary.resolvedTickets,
      },
      <String, dynamic>{
        'status': 'Closed',
        'ticket_count': summary.closedTickets,
      },
    ];
    return DatasetPage(
      descriptor: const DatasetDescriptor(
        datasetId: 'support_status_breakdown',
        title: 'Tickets by Status',
        description: 'Distribution of your support tickets by lifecycle status.',
        equation: null,
        dataTier: 'real',
        visibility: 'private',
        fields: <FieldInfo>[
          FieldInfo(
            name: 'status',
            label: 'Status',
            type: 'string',
            role: 'dimension',
          ),
          FieldInfo(
            name: 'ticket_count',
            label: 'Tickets',
            type: 'integer',
            role: 'measure',
          ),
        ],
        filters: <FilterInfo>[],
      ),
      rows: rows,
      offset: 0,
      limit: rows.length,
      totalRows: rows.length,
    );
  }

  /// Builds a `reports_view` [DatasetPage] grouped by `source_app`.
  static DatasetPage toAppBreakdownDatasetPage(SupportMetricsSummary summary) {
    final List<MapEntry<String, int>> entries = summary.ticketsByApp.entries
        .toList()
      ..sort((MapEntry<String, int> a, MapEntry<String, int> b) {
        final int byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.compareTo(b.key);
      });
    final List<Map<String, dynamic>> rows = entries
        .map(
          (MapEntry<String, int> entry) => <String, dynamic>{
            'source_app': entry.key,
            'ticket_count': entry.value,
          },
        )
        .toList();
    return DatasetPage(
      descriptor: const DatasetDescriptor(
        datasetId: 'support_app_breakdown',
        title: 'Tickets by Application',
        description: 'Distribution of your support tickets across Asodya apps.',
        equation: null,
        dataTier: 'real',
        visibility: 'private',
        fields: <FieldInfo>[
          FieldInfo(
            name: 'source_app',
            label: 'Application',
            type: 'string',
            role: 'dimension',
          ),
          FieldInfo(
            name: 'ticket_count',
            label: 'Tickets',
            type: 'integer',
            role: 'measure',
          ),
        ],
        filters: <FilterInfo>[],
      ),
      rows: rows,
      offset: 0,
      limit: rows.length,
      totalRows: rows.length,
    );
  }

  /// Builds a Reports deep-link URI using `reports_view` [ReportsLinkBuilder].
  static Uri buildReportUri({
    required Uri portalBaseUri,
    required String project,
    required String report,
    String? lang,
  }) {
    return ReportsLinkBuilder(portalBaseUri).reportUri(
      project: project,
      report: report,
      lang: lang,
    );
  }
}
