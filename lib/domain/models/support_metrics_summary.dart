import 'package:flutter/foundation.dart';
import 'package:reports_view/reports_view.dart';

import 'support_enums.dart';

/// Indicates whether personal ticket metrics were loaded from the Reports
/// service or derived directly from the caller's ticket collection.
enum SupportMetricsSource {
  liveReports,
  derivedFromTickets,
}

/// Immutable personal support statistics summary for the authenticated user,
/// with deep links to `https://reports.asodya.com` and `reports_view` dataset
/// adapters for dashboard charts.
@immutable
class SupportMetricsSummary {
  SupportMetricsSummary({
    required this.totalTickets,
    required this.openTickets,
    required this.pendingTickets,
    required this.resolvedTickets,
    required this.closedTickets,
    required this.unreadMessages,
    required this.reportsPortalUri,
    required this.reportsDetailUri,
    required this.computedAt,
    required this.source,
    this.averageResponseDuration,
    this.averageResolutionDuration,
    Map<String, int> ticketsByApp = const <String, int>{},
    Map<SupportCategory, int> ticketsByCategory = const <SupportCategory, int>{},
    Map<SupportPriority, int> ticketsByPriority = const <SupportPriority, int>{},
  }) : ticketsByApp = Map<String, int>.unmodifiable(ticketsByApp),
       ticketsByCategory = Map<SupportCategory, int>.unmodifiable(ticketsByCategory),
       ticketsByPriority = Map<SupportPriority, int>.unmodifiable(ticketsByPriority);

  final int totalTickets;
  final int openTickets;
  final int pendingTickets;
  final int resolvedTickets;
  final int closedTickets;
  final int unreadMessages;
  final Duration? averageResponseDuration;
  final Duration? averageResolutionDuration;
  final Map<String, int> ticketsByApp;
  final Map<SupportCategory, int> ticketsByCategory;
  final Map<SupportPriority, int> ticketsByPriority;
  final Uri reportsPortalUri;
  final Uri reportsDetailUri;
  final DateTime computedAt;
  final SupportMetricsSource source;

  int get activeTickets => openTickets + pendingTickets;

  int get completedTickets => resolvedTickets + closedTickets;

  /// Human-readable average response duration (e.g. `1h 25m`, `18m`, or `N/A`).
  String get formattedAverageResponse => formatDurationShort(averageResponseDuration);

  /// Human-readable average resolution duration.
  String get formattedAverageResolution =>
      formatDurationShort(averageResolutionDuration);

  /// Builds a `reports_view` [DatasetPage] suitable for [KpiTiles].
  DatasetPage toKpiDatasetPage() {
    final double? avgResponseHours = averageResponseDuration == null
        ? null
        : averageResponseDuration!.inMinutes / 60.0;
    return DatasetPage(
      descriptor: const DatasetDescriptor(
        datasetId: 'support_personal_kpi',
        title: 'Personal Support Summary',
        description: 'Open, resolved, and response time metrics for your tickets.',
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
          'open_tickets': openTickets,
          'resolved_tickets': resolvedTickets,
          'total_tickets': totalTickets,
          'avg_response_hours': avgResponseHours,
        },
      ],
      offset: 0,
      limit: 1,
      totalRows: 1,
    );
  }

  /// Builds a `reports_view` [DatasetPage] grouped by ticket status.
  DatasetPage toStatusBreakdownDatasetPage() {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
      <String, dynamic>{'status': 'Open', 'ticket_count': openTickets},
      <String, dynamic>{'status': 'Pending', 'ticket_count': pendingTickets},
      <String, dynamic>{'status': 'Resolved', 'ticket_count': resolvedTickets},
      <String, dynamic>{'status': 'Closed', 'ticket_count': closedTickets},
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
  DatasetPage toAppBreakdownDatasetPage() {
    final List<MapEntry<String, int>> entries = ticketsByApp.entries.toList()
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

  static String formatDurationShort(Duration? duration) {
    if (duration == null) {
      return 'N/A';
    }
    if (duration.inMinutes < 1) {
      return '<1m';
    }
    if (duration.inHours < 1) {
      return '${duration.inMinutes}m';
    }
    if (duration.inDays < 1) {
      final int hours = duration.inHours;
      final int minutes = duration.inMinutes.remainder(60);
      return minutes == 0 ? '${hours}h' : '${hours}h ${minutes}m';
    }
    final int days = duration.inDays;
    final int hours = duration.inHours.remainder(24);
    return hours == 0 ? '${days}d' : '${days}d ${hours}h';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is SupportMetricsSummary &&
        other.totalTickets == totalTickets &&
        other.openTickets == openTickets &&
        other.pendingTickets == pendingTickets &&
        other.resolvedTickets == resolvedTickets &&
        other.closedTickets == closedTickets &&
        other.unreadMessages == unreadMessages &&
        other.averageResponseDuration == averageResponseDuration &&
        other.averageResolutionDuration == averageResolutionDuration &&
        mapEquals(other.ticketsByApp, ticketsByApp) &&
        mapEquals(other.ticketsByCategory, ticketsByCategory) &&
        mapEquals(other.ticketsByPriority, ticketsByPriority) &&
        other.reportsPortalUri == reportsPortalUri &&
        other.reportsDetailUri == reportsDetailUri &&
        other.computedAt.isAtSameMomentAs(computedAt) &&
        other.source == source;
  }

  @override
  int get hashCode => Object.hash(
    totalTickets,
    openTickets,
    pendingTickets,
    resolvedTickets,
    closedTickets,
    unreadMessages,
    averageResponseDuration,
    averageResolutionDuration,
    reportsPortalUri,
    reportsDetailUri,
    computedAt.toUtc(),
    source,
  );
}
