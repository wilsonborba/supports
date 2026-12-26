import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';
import 'package:reports_view/reports_view.dart';

import '../../../domain/models/support_metrics_summary.dart';
import 'support_app_catalog.dart';

/// Presentation-layer adapter converting pure-Dart [SupportMetricsSummary] into
/// `reports_view` [DatasetPage] models, [ReportPalette], and [ReportsLinkBuilder]
/// deep links.
abstract final class SupportReportsAdapter {
  /// Builds an Asodya v3 [ReportPalette] derived strictly from [tokens] with
  /// zero Orange in categorical brand series (`AS3.LOGO.LOCKED`).
  static ReportPalette buildReportPalette(AsodyaColorTokens tokens) {
    final bool isDark = tokens.brightness == Brightness.dark;
    return ReportPalette(
      canvas: tokens.canvas,
      surface: tokens.surfaceL1,
      surfaceAlt: tokens.surfaceL2,
      border: tokens.border,
      textPrimary: tokens.inkPrimary,
      textMuted: tokens.inkMuted,
      accent: tokens.brandPurple,
      onAccent: tokens.onBrandPurple,
      highlight: tokens.brandCyan,
      positive: tokens.semantic.success.accent,
      warning: tokens.semantic.warning.accent,
      negative: tokens.semantic.danger.accent,
      info: tokens.semantic.info.accent,
      caution: tokens.semantic.caution.accent,
      series: isDark
          ? <Color>[
              tokens.brandPurple,
              tokens.brandCyan,
              tokens.brandGreen,
              const Color(0xFF60A5FA),
              const Color(0xFFA78BFA),
              const Color(0xFF34D399),
              const Color(0xFF38BDF8),
              const Color(0xFF94A3B8),
            ]
          : <Color>[
              tokens.brandPurple,
              tokens.brandCyan,
              tokens.brandGreen,
              const Color(0xFF2563EB),
              const Color(0xFF6D28D9),
              const Color(0xFF0F766E),
              const Color(0xFF0369A1),
              const Color(0xFF64748B),
            ],
      other: tokens.inkMuted,
    );
  }

  /// Builds the full [ThemeData] for Supports combining [AsodyaTheme],
  /// [AsodyaCyber3dTheme], and [ReportPalette].
  static ThemeData buildTheme({
    required Brightness brightness,
    bool minimal3dMode = false,
  }) {
    final ThemeData base = brightness == Brightness.dark
        ? AsodyaTheme.dark(minimal3dMode: minimal3dMode)
        : AsodyaTheme.light(minimal3dMode: minimal3dMode);
    final AsodyaColorTokens tokens = brightness == Brightness.dark
        ? AsodyaColors.darkTokens
        : AsodyaColors.lightTokens;
    final List<ThemeExtension<dynamic>> mergedExtensions =
        base.extensions.values.toList()
          ..add(AsodyaCyber3dTheme(minimal3dMode: minimal3dMode))
          ..add(buildReportPalette(tokens));
    return base.copyWith(extensions: mergedExtensions);
  }

  /// Builds a `reports_view` [DatasetPage] suitable for [KpiTiles].
  static DatasetPage toKpiDatasetPage(SupportMetricsSummary summary) {
    final double? avgResponseHours = summary.averageResponseDuration == null
        ? null
        : summary.averageResponseDuration!.inMinutes / 60.0;
    return DatasetPage(
      descriptor: DatasetDescriptor(
        datasetId: 'support_personal_kpi',
        title: 'Personal Support Summary',
        description:
            'Open, resolved, and response time metrics for your tickets.',
        equation: null,
        dataTier: 'real',
        visibility: 'private',
        fields: const <FieldInfo>[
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
        filters: const <FilterInfo>[],
        meta: _metaFor(summary),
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
      descriptor: DatasetDescriptor(
        datasetId: 'support_status_breakdown',
        title: 'Tickets by Status',
        description: 'Distribution of your support tickets by lifecycle status.',
        equation: null,
        dataTier: 'real',
        visibility: 'private',
        fields: const <FieldInfo>[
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
        filters: const <FilterInfo>[],
        meta: _metaFor(summary),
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
            'source_app': SupportAppCatalog.displayNameForSlug(entry.key),
            'ticket_count': entry.value,
          },
        )
        .toList();
    return DatasetPage(
      descriptor: DatasetDescriptor(
        datasetId: 'support_app_breakdown',
        title: 'Tickets by Application',
        description: 'Distribution of your support tickets across Asodya apps.',
        equation: null,
        dataTier: 'real',
        visibility: 'private',
        fields: const <FieldInfo>[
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
        filters: const <FilterInfo>[],
        meta: _metaFor(summary),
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

  static DatasetMeta _metaFor(SupportMetricsSummary summary) {
    return DatasetMeta(
      source: summary.source == SupportMetricsSource.liveReports
          ? 'Reports'
          : 'Supports',
      timezone: 'ICT',
      tier: 'real',
    );
  }
}
