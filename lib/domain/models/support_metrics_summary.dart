import 'package:meta/meta.dart';

import '../../core/utils/collection_equals.dart';
import 'support_enums.dart';

/// Indicates whether personal ticket metrics were loaded from the Reports
/// service or derived directly from the caller's ticket collection.
enum SupportMetricsSource {
  liveReports,
  derivedFromTickets,
}

/// Immutable personal support statistics summary for the authenticated user,
/// with deep links to `https://reports.asodya.com`.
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
       ticketsByCategory =
           Map<SupportCategory, int>.unmodifiable(ticketsByCategory),
       ticketsByPriority =
           Map<SupportPriority, int>.unmodifiable(ticketsByPriority);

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

  /// Human-readable average response duration (for example `1h 25m`, `18m`, or `N/A`).
  String get formattedAverageResponse =>
      formatDurationShort(averageResponseDuration);

  /// Human-readable average resolution duration.
  String get formattedAverageResolution =>
      formatDurationShort(averageResolutionDuration);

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
        mapsEqual(other.ticketsByApp, ticketsByApp) &&
        mapsEqual(other.ticketsByCategory, ticketsByCategory) &&
        mapsEqual(other.ticketsByPriority, ticketsByPriority) &&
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
