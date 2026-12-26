import '../models/support_metrics_summary.dart';
import '../models/support_ticket.dart';
import '../repositories/support_metrics_repository.dart';

/// Domain service computing personal ticket statistics and deep links to
/// `https://reports.asodya.com`.
class SupportMetricsService {
  SupportMetricsService({required SupportMetricsRepository repository})
      : _repository = repository;

  final SupportMetricsRepository _repository;

  /// Loads personal ticket statistics.
  ///
  /// When [preferRemote] is true, attempts to load aggregated metrics from the
  /// Reports service first and falls back transparently to deriving metrics
  /// from [tickets].
  Future<SupportMetricsSummary> loadSummary({
    required List<SupportTicket> tickets,
    bool preferRemote = false,
    String? lang,
  }) async {
    if (preferRemote) {
      final SupportMetricsSummary? remote =
          await _repository.tryFetchRemoteSummary(lang: lang);
      if (remote != null) {
        return remote;
      }
    }
    return _repository.computeFromTickets(tickets, lang: lang);
  }

  /// Computes a synchronous summary directly from [tickets].
  SupportMetricsSummary summarizeTickets(
    List<SupportTicket> tickets, {
    String? lang,
  }) => _repository.computeFromTickets(tickets, lang: lang);

  /// Returns `https://reports.asodya.com`.
  Uri get reportsPortalUri => _repository.buildReportsPortalUri();

  /// Returns the deep-linked support report URI on `https://reports.asodya.com`.
  Uri supportReportUri({String? lang}) =>
      _repository.buildSupportReportUri(lang: lang);
}
