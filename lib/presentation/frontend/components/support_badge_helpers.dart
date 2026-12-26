import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../domain/models/support_enums.dart';

const Duration _ictOffset = Duration(hours: 7);

/// Semantic badge tone for a [SupportTicketStatus].
AsodyaBadgeTone toneForTicketStatus(SupportTicketStatus status) {
  switch (status) {
    case SupportTicketStatus.open:
      return AsodyaBadgeTone.info;
    case SupportTicketStatus.pending:
      return AsodyaBadgeTone.warning;
    case SupportTicketStatus.resolved:
      return AsodyaBadgeTone.success;
    case SupportTicketStatus.closed:
      return AsodyaBadgeTone.neutral;
  }
}

/// Accent stripe color for a [SupportTicketStatus] (strictly non-orange except
/// semantic warning status for pending tickets).
Color accentColorForTicketStatus(
  SupportTicketStatus status,
  AsodyaColorTokens tokens,
) {
  switch (status) {
    case SupportTicketStatus.open:
      return tokens.brandCyan;
    case SupportTicketStatus.pending:
      return tokens.semantic.warning.accent;
    case SupportTicketStatus.resolved:
      return tokens.brandGreen;
    case SupportTicketStatus.closed:
      return tokens.border;
  }
}

/// Semantic badge tone for a [SupportCategory].
AsodyaBadgeTone toneForCategory(SupportCategory category) {
  switch (category) {
    case SupportCategory.bug:
      return AsodyaBadgeTone.danger;
    case SupportCategory.account:
      return AsodyaBadgeTone.info;
    case SupportCategory.feature:
      return AsodyaBadgeTone.success;
    case SupportCategory.general:
      return AsodyaBadgeTone.neutral;
  }
}

/// Adobe Spectrum 2 workflow icon for a [SupportCategory].
AsodyaIconData iconForCategory(SupportCategory category) {
  switch (category) {
    case SupportCategory.bug:
      return AsodyaIcons.bug;
    case SupportCategory.account:
      return AsodyaIcons.user;
    case SupportCategory.feature:
      return AsodyaIcons.spark;
    case SupportCategory.general:
      return AsodyaIcons.chat;
  }
}

/// Semantic badge tone for a [SupportPriority].
AsodyaBadgeTone toneForPriority(SupportPriority priority) {
  switch (priority) {
    case SupportPriority.low:
      return AsodyaBadgeTone.neutral;
    case SupportPriority.normal:
      return AsodyaBadgeTone.info;
    case SupportPriority.high:
      return AsodyaBadgeTone.warning;
    case SupportPriority.urgent:
      return AsodyaBadgeTone.danger;
  }
}

/// Formats a UTC or local [DateTime] into concise ICT date-time display
/// (`YYYY-MM-DD HH:mm ICT`).
String formatTicketTimestampIct(DateTime? timestamp) {
  if (timestamp == null) {
    return 'Unknown time';
  }
  final DateTime ict = timestamp.toUtc().add(_ictOffset);
  final String y = ict.year.toString().padLeft(4, '0');
  final String mo = ict.month.toString().padLeft(2, '0');
  final String d = ict.day.toString().padLeft(2, '0');
  final String h = ict.hour.toString().padLeft(2, '0');
  final String mi = ict.minute.toString().padLeft(2, '0');
  return '$y-$mo-$d $h:$mi ICT';
}

/// Formats a byte count into a concise human-readable file size string.
String formatByteSize(int bytes) {
  if (bytes < 1024) {
    return '$bytes B';
  }
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
}

/// Returns a short display ID for compact headers and cards.
String shortTicketId(String id) {
  final String trimmed = id.trim();
  if (trimmed.length <= 12) {
    return trimmed;
  }
  return trimmed.substring(0, 12);
}
