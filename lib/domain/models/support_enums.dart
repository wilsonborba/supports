/// Supported ticket lifecycle statuses matching `api_for_apps` (`support.rs`).
enum SupportTicketStatus {
  open('open', 'Open'),
  pending('pending', 'Pending'),
  resolved('resolved', 'Resolved'),
  closed('closed', 'Closed');

  const SupportTicketStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  /// Statuses a ticket owner (non-admin) may transition to via
  /// `PATCH /apps/support/v1/tickets/{ticket_id}/status`.
  static const Set<SupportTicketStatus> ownerAllowedTargets = <SupportTicketStatus>{
    SupportTicketStatus.open,
    SupportTicketStatus.closed,
  };

  bool get isActive =>
      this == SupportTicketStatus.open || this == SupportTicketStatus.pending;

  bool get isOwnerAllowedTarget => ownerAllowedTargets.contains(this);

  static SupportTicketStatus? tryParse(String? raw) {
    if (raw == null) {
      return null;
    }
    final String normalized = raw.trim().toLowerCase();
    for (final SupportTicketStatus status in SupportTicketStatus.values) {
      if (status.apiValue == normalized) {
        return status;
      }
    }
    return null;
  }

  static SupportTicketStatus parseOrDefault(
    String? raw, {
    SupportTicketStatus fallback = SupportTicketStatus.open,
  }) {
    return tryParse(raw) ?? fallback;
  }
}

/// Supported ticket categories matching `008_support_ticket_metadata.sql`.
enum SupportCategory {
  bug('bug', 'Bug Report'),
  account('account', 'Account'),
  feature('feature', 'Feature Request'),
  general('general', 'General');

  const SupportCategory(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static SupportCategory? tryParse(String? raw) {
    if (raw == null) {
      return null;
    }
    final String normalized = raw.trim().toLowerCase();
    for (final SupportCategory category in SupportCategory.values) {
      if (category.apiValue == normalized) {
        return category;
      }
    }
    return null;
  }

  static SupportCategory parseOrDefault(
    String? raw, {
    SupportCategory fallback = SupportCategory.general,
  }) {
    return tryParse(raw) ?? fallback;
  }
}

/// Supported ticket priority tiers matching `008_support_ticket_metadata.sql`.
enum SupportPriority {
  low('low', 'Low'),
  normal('normal', 'Normal'),
  high('high', 'High'),
  urgent('urgent', 'Urgent');

  const SupportPriority(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static SupportPriority? tryParse(String? raw) {
    if (raw == null) {
      return null;
    }
    final String normalized = raw.trim().toLowerCase();
    for (final SupportPriority priority in SupportPriority.values) {
      if (priority.apiValue == normalized) {
        return priority;
      }
    }
    return null;
  }

  static SupportPriority parseOrDefault(
    String? raw, {
    SupportPriority fallback = SupportPriority.normal,
  }) {
    return tryParse(raw) ?? fallback;
  }
}

/// Sender role of a support thread message.
enum SupportMessageSender {
  user('user', 'You'),
  admin('admin', 'Support Staff');

  const SupportMessageSender(this.apiValue, this.label);

  final String apiValue;
  final String label;

  bool get isStaff => this == SupportMessageSender.admin;

  static SupportMessageSender parse(String? raw) {
    final String normalized = (raw ?? '').trim().toLowerCase();
    if (normalized == 'admin') {
      return SupportMessageSender.admin;
    }
    return SupportMessageSender.user;
  }
}
