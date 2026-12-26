import '../../dal/remote/support_metrics_client.dart';
import '../models/support_metrics_summary.dart';
import '../models/support_ticket.dart';

/// Repository contract for personal support ticket metrics and Reports portal links.
abstract class SupportMetricsRepository {
  Future<SupportMetricsSummary?> tryFetchRemoteSummary({String? lang});

  SupportMetricsSummary computeFromTickets(
    List<SupportTicket> tickets, {
    String? lang,
  });

  Uri buildReportsPortalUri();

  Uri buildSupportReportUri({String? lang});
}

/// Default [SupportMetricsRepository] backed by [SupportMetricsClient].
class RemoteSupportMetricsRepository implements SupportMetricsRepository {
  RemoteSupportMetricsRepository({required SupportMetricsClient client})
      : _client = client;

  final SupportMetricsClient _client;

  @override
  Future<SupportMetricsSummary?> tryFetchRemoteSummary({String? lang}) =>
      _client.tryFetchRemoteSummary(lang: lang);

  @override
  SupportMetricsSummary computeFromTickets(
    List<SupportTicket> tickets, {
    String? lang,
  }) => _client.computeFromTickets(tickets, lang: lang);

  @override
  Uri buildReportsPortalUri() => _client.buildReportsPortalUri();

  @override
  Uri buildSupportReportUri({String? lang}) =>
      _client.buildSupportReportUri(lang: lang);
}
