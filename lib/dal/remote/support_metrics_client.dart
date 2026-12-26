import '../../core/logs.dart';
import '../../core/settings.dart';
import '../../core/utils/api_envelope.dart';
import '../../domain/models/support_enums.dart';
import '../../domain/models/support_metrics_summary.dart';
import '../../domain/models/support_ticket.dart';
import 'gateway_http_client.dart';

/// Client for personal support ticket statistics linked to `https://reports.asodya.com`.
///
/// Supports fetching optional aggregated metrics from the Reports gateway
/// (`/apps/reports/v1/projects/{project}/reports/{report}`) and deriving exact
/// private ticket metrics locally from the authenticated user's tickets.
class SupportMetricsClient {
  SupportMetricsClient({
    required GatewayHttpClient gatewayClient,
    DateTime Function()? clock,
  }) : _gateway = gatewayClient,
       _clock = clock ?? _utcNow;

  final GatewayHttpClient _gateway;
  final DateTime Function() _clock;

  static DateTime _utcNow() => DateTime.now().toUtc();

  SupportsConfig get config => _gateway.config;

  /// Builds the canonical `https://reports.asodya.com` root URI.
  Uri buildReportsPortalUri() => config.reportsPortalUri;

  /// Builds the deep-linked support analytics report URI matching
  /// `ReportsLinkBuilder.reportUri` without importing UI barrels into DAL.
  Uri buildSupportReportUri({String? lang}) {
    final Uri baseUri = config.reportsPortalUri;
    final List<String> segments = <String>[
      ...baseUri.pathSegments.where((String s) => s.isNotEmpty),
      'projects',
      config.reportsProjectSlug,
      'reports',
      config.reportsTicketReportSlug,
    ];
    final String trimmedLang = (lang ?? '').trim();
    return baseUri.replace(
      pathSegments: segments,
      queryParameters: trimmedLang.isEmpty
          ? null
          : <String, String>{'lang': trimmedLang},
    );
  }

  /// Attempts to fetch a personal metrics summary from the Reports service via
  /// the gateway. Returns `null` when the remote support report dataset is not
  /// yet provisioned or returns a non-200 status, allowing safe fallback.
  Future<SupportMetricsSummary?> tryFetchRemoteSummary({
    String? lang,
  }) async {
    final String project = Uri.encodeComponent(config.reportsProjectSlug);
    final String report = Uri.encodeComponent(config.reportsTicketReportSlug);
    try {
      final ApiEnvelope<Map<String, dynamic>?> envelope =
          await _gateway.getJson<Map<String, dynamic>?>(
        '/apps/reports/v1/projects/$project/reports/$report',
        queryParameters: lang != null && lang.trim().isNotEmpty
            ? <String, String>{'lang': lang.trim()}
            : null,
        dataParser: (dynamic rawData) {
          if (rawData is Map) {
            return Map<String, dynamic>.from(rawData);
          }
          return null;
        },
      );
      final Map<String, dynamic>? payload = envelope.data;
      if (payload == null) {
        return null;
      }
      return _parseRemotePayload(payload, lang: lang);
    } on ApiException catch (error) {
      logDebug(
        'support_metrics',
        'Remote support report unavailable (${error.statusCode} ${error.code}); falling back to ticket summary.',
      );
      return null;
    } catch (error) {
      logDebug(
        'support_metrics',
        'Remote support report lookup failed ($error); falling back to ticket summary.',
      );
      return null;
    }
  }

  /// Derives a complete personal [SupportMetricsSummary] from [tickets].
  SupportMetricsSummary computeFromTickets(
    List<SupportTicket> tickets, {
    String? lang,
  }) {
    int openCount = 0;
    int pendingCount = 0;
    int resolvedCount = 0;
    int closedCount = 0;
    int unreadCount = 0;

    final Map<String, int> byApp = <String, int>{};
    final Map<SupportCategory, int> byCategory = <SupportCategory, int>{};
    final Map<SupportPriority, int> byPriority = <SupportPriority, int>{};

    int responseSumSeconds = 0;
    int responseSamples = 0;
    int resolutionSumSeconds = 0;
    int resolutionSamples = 0;

    for (final SupportTicket ticket in tickets) {
      switch (ticket.status) {
        case SupportTicketStatus.open:
          openCount += 1;
        case SupportTicketStatus.pending:
          pendingCount += 1;
        case SupportTicketStatus.resolved:
          resolvedCount += 1;
        case SupportTicketStatus.closed:
          closedCount += 1;
      }

      unreadCount += ticket.unreadMessageCount;

      if (ticket.sourceApp.isNotEmpty) {
        byApp[ticket.sourceApp] = (byApp[ticket.sourceApp] ?? 0) + 1;
      }
      byCategory[ticket.category] = (byCategory[ticket.category] ?? 0) + 1;
      byPriority[ticket.priority] = (byPriority[ticket.priority] ?? 0) + 1;

      final Duration? response = ticket.firstResponseDuration;
      if (response != null) {
        responseSumSeconds += response.inSeconds;
        responseSamples += 1;
      }

      final Duration? resolution = ticket.resolutionDuration;
      if (resolution != null) {
        resolutionSumSeconds += resolution.inSeconds;
        resolutionSamples += 1;
      }
    }

    final Duration? avgResponse = responseSamples == 0
        ? null
        : Duration(seconds: (responseSumSeconds / responseSamples).round());
    final Duration? avgResolution = resolutionSamples == 0
        ? null
        : Duration(seconds: (resolutionSumSeconds / resolutionSamples).round());

    return SupportMetricsSummary(
      totalTickets: tickets.length,
      openTickets: openCount,
      pendingTickets: pendingCount,
      resolvedTickets: resolvedCount,
      closedTickets: closedCount,
      unreadMessages: unreadCount,
      averageResponseDuration: avgResponse,
      averageResolutionDuration: avgResolution,
      ticketsByApp: byApp,
      ticketsByCategory: byCategory,
      ticketsByPriority: byPriority,
      reportsPortalUri: buildReportsPortalUri(),
      reportsDetailUri: buildSupportReportUri(lang: lang),
      computedAt: _clock().toUtc(),
      source: SupportMetricsSource.derivedFromTickets,
    );
  }

  SupportMetricsSummary? _parseRemotePayload(
    Map<String, dynamic> payload, {
    String? lang,
  }) {
    final dynamic summaryNode = payload['summary'] ?? payload['metrics'];
    if (summaryNode is! Map) {
      return null;
    }
    final Map<String, dynamic> summary = Map<String, dynamic>.from(summaryNode);
    final int? total = _readInt(summary['total_tickets']);
    final int? open = _readInt(summary['open_tickets']);
    final int? resolved = _readInt(summary['resolved_tickets']);
    if (total == null && open == null && resolved == null) {
      return null;
    }

    final int pending = _readInt(summary['pending_tickets']) ?? 0;
    final int closed = _readInt(summary['closed_tickets']) ?? 0;
    final int unread = _readInt(summary['unread_messages']) ?? 0;
    final int safeOpen = open ?? 0;
    final int safeResolved = resolved ?? 0;
    final int safeTotal = total ?? (safeOpen + pending + safeResolved + closed);

    final int? avgResponseSeconds = _readInt(summary['avg_response_seconds']);
    final int? avgResolutionSeconds =
        _readInt(summary['avg_resolution_seconds']);

    return SupportMetricsSummary(
      totalTickets: safeTotal,
      openTickets: safeOpen,
      pendingTickets: pending,
      resolvedTickets: resolved ?? 0,
      closedTickets: closed,
      unreadMessages: unread,
      averageResponseDuration: avgResponseSeconds == null
          ? null
          : Duration(seconds: avgResponseSeconds),
      averageResolutionDuration: avgResolutionSeconds == null
          ? null
          : Duration(seconds: avgResolutionSeconds),
      reportsPortalUri: buildReportsPortalUri(),
      reportsDetailUri: buildSupportReportUri(lang: lang),
      computedAt: _clock().toUtc(),
      source: SupportMetricsSource.liveReports,
    );
  }

  int? _readInt(dynamic value) {
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value.trim());
    }
    return null;
  }
}
