import 'package:flutter/foundation.dart';

import '../../../core/settings.dart';
import '../../../dal/local/browser_file_adapter.dart';
import '../../../dal/local/browser_storage_adapter.dart';
import '../../../domain/controllers/auth_session_controller.dart';
import '../../../domain/controllers/support_tickets_controller.dart';
import '../../../domain/models/support_attachment.dart';
import '../../../domain/models/support_enums.dart';
import '../../../domain/models/support_message.dart';
import '../../../domain/models/support_ticket.dart';
import '../../../domain/services/support_ticket_service.dart';
import 'support_app_catalog.dart';

/// Top-level workspace destinations inside the authenticated Supports portal.
enum SupportPortalDestination {
  overview('overview', 'Overview'),
  tickets('tickets', 'Tickets'),
  newTicket('new_ticket', 'New Ticket');

  const SupportPortalDestination(this.id, this.label);

  final String id;
  final String label;

  static SupportPortalDestination fromId(String id) {
    for (final SupportPortalDestination dest in values) {
      if (dest.id == id) {
        return dest;
      }
    }
    return SupportPortalDestination.overview;
  }
}

/// Outcome of picking a file for attachment upload.
@immutable
class AttachmentPickOutcome {
  const AttachmentPickOutcome._({
    this.upload,
    this.errorMessage,
    this.canceled = false,
  });

  const AttachmentPickOutcome.selected(PendingAttachmentUpload upload)
    : this._(upload: upload);

  const AttachmentPickOutcome.invalid(String errorMessage)
    : this._(errorMessage: errorMessage);

  const AttachmentPickOutcome.canceled() : this._(canceled: true);

  final PendingAttachmentUpload? upload;
  final String? errorMessage;
  final bool canceled;
}

/// Presentation-layer interaction coordinator for the Supports portal.
///
/// Organizes navigation, client-side inbox filters (status, category, source
/// app, search query), mobile thread drill-down, attachment upload picking,
/// and authenticated attachment download/preview caching without putting
/// business logic inside visual widgets.
class SupportPortalHandler extends ChangeNotifier {
  static const String destinationStorageKey = 'supports.last_destination';
  static const String statusFilterStorageKey = 'supports.last_status_filter';
  static const String ticketIdStorageKey = 'supports.last_ticket_id';

  SupportPortalHandler({
    required this.authController,
    required this.ticketsController,
    required this.fileAdapter,
    this.storage,
  }) : _destination = _resolveInitialDestination(authController, storage),
       _statusFilter = _resolveInitialStatusFilter(authController, storage),
       _pendingRestoreTicketId = _resolveInitialTicketId(
         authController,
         storage,
       ) {
    if (_pendingRestoreTicketId != null) {
      ticketsController.addListener(_onTicketsChangedForRestore);
      _maybeRestoreTicket();
    }
  }

  static SupportPortalDestination _resolveInitialDestination(
    AuthSessionController authController,
    BrowserStorageAdapter? storage,
  ) {
    if (authController.prefill.hasPrefill) {
      return SupportPortalDestination.newTicket;
    }
    final String? saved = storage?.readLocalValue(destinationStorageKey)?.trim();
    if (saved != null && saved.isNotEmpty) {
      return SupportPortalDestination.fromId(saved);
    }
    return SupportPortalDestination.overview;
  }

  static SupportTicketStatus? _resolveInitialStatusFilter(
    AuthSessionController authController,
    BrowserStorageAdapter? storage,
  ) {
    if (authController.prefill.hasPrefill) {
      return null;
    }
    return SupportTicketStatus.tryParse(
      storage?.readLocalValue(statusFilterStorageKey),
    );
  }

  static String? _resolveInitialTicketId(
    AuthSessionController authController,
    BrowserStorageAdapter? storage,
  ) {
    if (authController.prefill.hasPrefill) {
      return null;
    }
    final String? saved = storage?.readLocalValue(ticketIdStorageKey)?.trim();
    if (saved == null || saved.isEmpty) {
      return null;
    }
    return saved;
  }

  final AuthSessionController authController;
  final SupportTicketsController ticketsController;
  final BrowserFileAdapter fileAdapter;
  final BrowserStorageAdapter? storage;

  SupportPortalDestination _destination;
  SupportTicketStatus? _statusFilter;
  SupportCategory? _categoryFilter;
  String? _sourceAppFilter;
  String _searchQuery = '';
  bool _showingMobileThread = false;
  String? _pendingRestoreTicketId;
  String? _localErrorMessage;
  String? _localStatusMessage;

  void _onTicketsChangedForRestore() {
    _maybeRestoreTicket();
  }

  void _maybeRestoreTicket() {
    final String? ticketId = _pendingRestoreTicketId;
    if (ticketId == null) {
      return;
    }
    if (ticketsController.isLoadingList) {
      return;
    }
    if (ticketsController.tickets.isEmpty) {
      return;
    }
    _pendingRestoreTicketId = null;
    ticketsController.removeListener(_onTicketsChangedForRestore);
    if (_destination != SupportPortalDestination.tickets) {
      return;
    }
    final bool exists = ticketsController.tickets.any(
      (SupportTicket t) => t.id == ticketId,
    );
    if (exists) {
      openTicket(ticketId);
    } else {
      storage?.removeLocalValue(ticketIdStorageKey);
    }
  }

  void _persistNavigation({bool clearTicket = false}) {
    final BrowserStorageAdapter? s = storage;
    if (s == null) {
      return;
    }
    s.writeLocalValue(destinationStorageKey, _destination.id);
    if (_statusFilter != null) {
      s.writeLocalValue(statusFilterStorageKey, _statusFilter!.apiValue);
    } else {
      s.removeLocalValue(statusFilterStorageKey);
    }
    if (clearTicket) {
      s.removeLocalValue(ticketIdStorageKey);
    }
  }

  /// Clears saved portal destination, status filter, and selected ticket on sign-out.
  void clearPersistedNavigation() {
    _pendingRestoreTicketId = null;
    ticketsController.removeListener(_onTicketsChangedForRestore);
    storage?.removeLocalValue(destinationStorageKey);
    storage?.removeLocalValue(statusFilterStorageKey);
    storage?.removeLocalValue(ticketIdStorageKey);
  }

  @override
  void dispose() {
    ticketsController.removeListener(_onTicketsChangedForRestore);
    super.dispose();
  }

  final Map<String, SupportAttachmentDownload> _attachmentCache =
      <String, SupportAttachmentDownload>{};
  final Set<String> _loadingAttachments = <String>{};
  final Map<String, String> _attachmentErrors = <String, String>{};

  SupportPortalDestination get destination => _destination;
  SupportTicketStatus? get statusFilter => _statusFilter;
  SupportCategory? get categoryFilter => _categoryFilter;
  String? get sourceAppFilter => _sourceAppFilter;
  String get searchQuery => _searchQuery;
  bool get showingMobileThread => _showingMobileThread;
  String? get localErrorMessage => _localErrorMessage;
  String? get localStatusMessage => _localStatusMessage;

  bool get hasActiveFilters =>
      _statusFilter != null ||
      _categoryFilter != null ||
      (_sourceAppFilter != null && _sourceAppFilter!.isNotEmpty) ||
      _searchQuery.trim().isNotEmpty;

  /// Filters the loaded tickets by status, category, source app, and search query.
  List<SupportTicket> get filteredTickets {
    final String query = _searchQuery.trim().toLowerCase();
    final List<SupportTicket> filtered = ticketsController.tickets
        .where((SupportTicket ticket) {
          if (_statusFilter != null && ticket.status != _statusFilter) {
            return false;
          }
          if (_categoryFilter != null && ticket.category != _categoryFilter) {
            return false;
          }
          if (_sourceAppFilter != null &&
              _sourceAppFilter!.isNotEmpty &&
              ticket.sourceApp != _sourceAppFilter) {
            return false;
          }
          if (query.isNotEmpty) {
            final String appLabel = SupportAppCatalog.displayNameForSlug(
              ticket.sourceApp,
            ).toLowerCase();
            final bool matchesHeader =
                ticket.id.toLowerCase().contains(query) ||
                (ticket.subject?.toLowerCase().contains(query) ?? false) ||
                ticket.sourceApp.toLowerCase().contains(query) ||
                appLabel.contains(query) ||
                ticket.category.label.toLowerCase().contains(query) ||
                ticket.status.label.toLowerCase().contains(query);
            final bool matchesMessages = ticket.messages.any(
              (SupportMessage m) => m.body.toLowerCase().contains(query),
            );
            if (!matchesHeader && !matchesMessages) {
              return false;
            }
          }
          return true;
        })
        .toList(growable: false);

    return filtered;
  }

  /// Active status filter count for sidebar badge (`open + pending`).
  int get activeTicketCount =>
      ticketsController.tickets.where((SupportTicket t) => t.status.isActive).length;

  void selectDestination(SupportPortalDestination destination) {
    if (_destination == destination) {
      return;
    }
    _destination = destination;
    if (destination != SupportPortalDestination.tickets) {
      _showingMobileThread = false;
    }
    _persistNavigation(clearTicket: destination != SupportPortalDestination.tickets);
    notifyListeners();
  }

  /// Opens the Tickets workspace with an explicit optional [status] filter.
  void openTicketsFiltered(SupportTicketStatus? status) {
    _destination = SupportPortalDestination.tickets;
    _statusFilter = status;
    _showingMobileThread = false;
    _persistNavigation(clearTicket: true);
    notifyListeners();
  }

  void setStatusFilter(SupportTicketStatus? status) {
    if (_statusFilter == status) {
      return;
    }
    _statusFilter = status;
    _persistNavigation();
    notifyListeners();
  }

  void setCategoryFilter(SupportCategory? category) {
    if (_categoryFilter == category) {
      return;
    }
    _categoryFilter = category;
    notifyListeners();
  }

  void setSourceAppFilter(String? sourceApp) {
    final String? normalized =
        sourceApp == null || sourceApp.trim().isEmpty
            ? null
            : sourceApp.trim().toLowerCase();
    if (_sourceAppFilter == normalized) {
      return;
    }
    _sourceAppFilter = normalized;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) {
      return;
    }
    _searchQuery = query;
    notifyListeners();
  }

  void clearFilters() {
    if (!hasActiveFilters) {
      return;
    }
    _statusFilter = null;
    _categoryFilter = null;
    _sourceAppFilter = null;
    _searchQuery = '';
    _persistNavigation();
    notifyListeners();
  }

  /// Navigates to the Tickets view and loads full thread details for [ticketId].
  Future<SupportTicket?> openTicket(String ticketId) async {
    _destination = SupportPortalDestination.tickets;
    _showingMobileThread = true;
    _persistNavigation();
    storage?.writeLocalValue(ticketIdStorageKey, ticketId);
    clearLocalFeedback(notify: false);
    notifyListeners();
    return ticketsController.selectTicket(ticketId, markAsRead: true);
  }

  void closeMobileThread() {
    if (!_showingMobileThread) {
      return;
    }
    _showingMobileThread = false;
    storage?.removeLocalValue(ticketIdStorageKey);
    notifyListeners();
  }

  /// Opens the ticket creation view.
  void openNewTicket() {
    _destination = SupportPortalDestination.newTicket;
    _persistNavigation(clearTicket: true);
    clearLocalFeedback(notify: false);
    notifyListeners();
  }

  /// Navigates to the newly created ticket thread.
  void showCreatedTicket(SupportTicket ticket) {
    clearFilters();
    _destination = SupportPortalDestination.tickets;
    _showingMobileThread = true;
    _persistNavigation();
    storage?.writeLocalValue(ticketIdStorageKey, ticket.id);
    _localErrorMessage = null;
    _localStatusMessage = 'Support ticket created.';
    notifyListeners();
  }

  /// Opens the platform file picker and validates the 15 MiB backend limit.
  Future<AttachmentPickOutcome> pickAttachment({String? accept}) async {
    final PickedBrowserFile? picked = await fileAdapter.pickFile(accept: accept);
    if (picked == null) {
      return const AttachmentPickOutcome.canceled();
    }
    if (picked.bytes.isEmpty) {
      return const AttachmentPickOutcome.invalid(
        'Selected file is empty. Choose a non-empty file.',
      );
    }
    if (picked.bytes.length > SupportsConfig.maxAttachmentBytes) {
      return const AttachmentPickOutcome.invalid(
        'Attachment exceeds the maximum allowed size of 15 MiB.',
      );
    }
    return AttachmentPickOutcome.selected(
      PendingAttachmentUpload(
        fileName: picked.fileName,
        bytes: picked.bytes,
        contentType: picked.contentType,
      ),
    );
  }

  bool isAttachmentLoading(String attachmentRef) =>
      _loadingAttachments.contains(attachmentRef);

  SupportAttachmentDownload? cachedAttachment(String attachmentRef) =>
      _attachmentCache[attachmentRef];

  String? attachmentError(String attachmentRef) =>
      _attachmentErrors[attachmentRef];

  void clearAttachmentError(String attachmentRef) {
    if (_attachmentErrors.remove(attachmentRef) != null) {
      notifyListeners();
    }
  }

  /// Downloads (or returns cached) authenticated attachment bytes for preview.
  Future<SupportAttachmentDownload?> loadAttachmentForPreview(
    String attachmentRef,
  ) async {
    final SupportAttachmentDownload? cached = _attachmentCache[attachmentRef];
    if (cached != null) {
      _attachmentErrors.remove(attachmentRef);
      return cached;
    }
    if (_loadingAttachments.contains(attachmentRef)) {
      return null;
    }
    _loadingAttachments.add(attachmentRef);
    _attachmentErrors.remove(attachmentRef);
    _localErrorMessage = null;
    notifyListeners();
    try {
      final SupportAttachmentDownload? downloaded =
          await ticketsController.downloadAttachment(attachmentRef);
      if (downloaded != null) {
        _attachmentCache[attachmentRef] = downloaded;
        _attachmentErrors.remove(attachmentRef);
      } else {
        final String reason =
            ticketsController.errorMessage?.trim().isNotEmpty == true
                ? ticketsController.errorMessage!.trim()
                : 'Attachment could not be loaded.';
        _attachmentErrors[attachmentRef] = reason;
      }
      return downloaded;
    } finally {
      _loadingAttachments.remove(attachmentRef);
      notifyListeners();
    }
  }

  /// Downloads and saves an authenticated attachment file to the user's device.
  Future<bool> saveAttachment(String attachmentRef) async {
    final SupportAttachmentDownload? download =
        await loadAttachmentForPreview(attachmentRef);
    if (download == null) {
      return false;
    }
    await fileAdapter.saveFile(
      fileName: download.fileName,
      bytes: download.bytes,
      contentType: download.contentType,
    );
    _localStatusMessage = 'Downloaded ${download.fileName}.';
    notifyListeners();
    return true;
  }

  void setLocalError(String message) {
    _localErrorMessage = message;
    _localStatusMessage = null;
    notifyListeners();
  }

  void clearLocalFeedback({bool notify = true}) {
    if (_localErrorMessage == null && _localStatusMessage == null) {
      return;
    }
    _localErrorMessage = null;
    _localStatusMessage = null;
    if (notify) {
      notifyListeners();
    }
  }
}
