import '../../core/logs.dart';
import '../../core/utils/api_envelope.dart';
import '../../core/utils/observable_controller.dart';
import '../models/support_attachment.dart';
import '../models/support_enums.dart';
import '../models/support_message.dart';
import '../models/support_metrics_summary.dart';
import '../models/support_ticket.dart';
import '../services/support_metrics_service.dart';
import '../services/support_ticket_service.dart';

/// Framework-independent reactive controller managing support tickets, thread
/// detail, attachments, status transitions, and personal ticket metrics.
class SupportTicketsController extends SupportsObservable {
  SupportTicketsController({
    required SupportTicketService ticketService,
    required SupportMetricsService metricsService,
  }) : _ticketService = ticketService,
       _metricsService = metricsService;

  final SupportTicketService _ticketService;
  final SupportMetricsService _metricsService;

  List<SupportTicket> _tickets = const <SupportTicket>[];
  SupportTicket? _selectedTicket;
  SupportTicketFilter _filter = const SupportTicketFilter();
  SupportMetricsSummary? _metrics;
  bool _isLoadingList = false;
  bool _isLoadingDetail = false;
  bool _isSubmitting = false;
  bool _isUploadingAttachment = false;
  String? _errorMessage;
  String? _statusMessage;

  List<SupportTicket> get tickets => _tickets;
  SupportTicket? get selectedTicket => _selectedTicket;
  SupportTicketFilter get filter => _filter;
  SupportMetricsSummary? get metrics => _metrics;
  bool get isLoadingList => _isLoadingList;
  bool get isLoadingDetail => _isLoadingDetail;
  bool get isSubmitting => _isSubmitting;
  bool get isUploadingAttachment => _isUploadingAttachment;
  String? get errorMessage => _errorMessage;
  String? get statusMessage => _statusMessage;

  /// Loads tickets for [filter] (or current filter) and refreshes personal metrics.
  Future<void> loadTickets({
    SupportTicketFilter? filter,
    bool preferRemoteMetrics = false,
  }) async {
    if (filter != null) {
      _filter = filter;
    }
    _isLoadingList = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final List<SupportTicket> loaded = await _ticketService.loadTickets(
        filter: _filter,
      );
      _tickets = List<SupportTicket>.unmodifiable(loaded);
      _metrics = await _metricsService.loadSummary(
        tickets: _tickets,
        preferRemote: preferRemoteMetrics,
      );
    } on ApiException catch (error) {
      _errorMessage = error.text;
      logWarning('tickets_controller', 'loadTickets API error: ${error.code}');
    } catch (error) {
      _errorMessage = 'Failed to load support tickets.';
      logError('tickets_controller', 'loadTickets failed', error);
    } finally {
      _isLoadingList = false;
      notifyListeners();
    }
  }

  /// Loads complete thread details for [ticketId] and updates the active selection.
  Future<SupportTicket?> selectTicket(
    String ticketId, {
    bool markAsRead = true,
  }) async {
    _isLoadingDetail = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final SupportTicket detail = await _ticketService.loadTicketDetail(
        ticketId,
        markAsRead: markAsRead,
      );
      _selectedTicket = detail;
      _replaceTicketInList(detail);
      _metrics = _metricsService.summarizeTickets(_tickets);
      return detail;
    } on ApiException catch (error) {
      _errorMessage = error.text;
      return null;
    } catch (error) {
      _errorMessage = 'Failed to load ticket details.';
      logError('tickets_controller', 'selectTicket failed', error);
      return null;
    } finally {
      _isLoadingDetail = false;
      notifyListeners();
    }
  }

  /// Creates a new ticket (uploading [attachment] first if supplied) and selects it.
  Future<SupportTicket?> createTicket(
    CreateSupportTicketInput input, {
    PendingAttachmentUpload? attachment,
  }) async {
    _isSubmitting = true;
    _isUploadingAttachment = attachment != null;
    _errorMessage = null;
    _statusMessage = null;
    notifyListeners();

    try {
      final SupportTicket created = await _ticketService.createTicket(
        input,
        attachment: attachment,
      );
      _tickets = List<SupportTicket>.unmodifiable(<SupportTicket>[
        created,
        ..._tickets.where((SupportTicket t) => t.id != created.id),
      ]);
      _selectedTicket = created;
      _metrics = _metricsService.summarizeTickets(_tickets);
      _statusMessage = 'Support ticket created.';
      return created;
    } on ApiException catch (error) {
      _errorMessage = error.text;
      return null;
    } on ArgumentError catch (error) {
      _errorMessage = error.message?.toString() ?? 'Invalid ticket input.';
      return null;
    } catch (error) {
      _errorMessage = 'Failed to create support ticket.';
      logError('tickets_controller', 'createTicket failed', error);
      return null;
    } finally {
      _isSubmitting = false;
      _isUploadingAttachment = false;
      notifyListeners();
    }
  }

  /// Appends a reply to [ticketId].
  Future<SupportMessage?> replyToTicket({
    required String ticketId,
    required String body,
    PendingAttachmentUpload? attachment,
    String? attachmentReference,
  }) async {
    _isSubmitting = true;
    _isUploadingAttachment = attachment != null;
    _errorMessage = null;
    _statusMessage = null;
    notifyListeners();

    try {
      final SupportMessage message = await _ticketService.replyToTicket(
        ticketId: ticketId,
        body: body,
        attachment: attachment,
        attachmentReference: attachmentReference,
      );
      if (_selectedTicket != null && _selectedTicket!.id == ticketId) {
        final SupportTicket updated = _selectedTicket!.copyWith(
          messages: <SupportMessage>[..._selectedTicket!.messages, message],
          updatedAt: message.timestamp,
        );
        _selectedTicket = updated;
        _replaceTicketInList(updated);
        _metrics = _metricsService.summarizeTickets(_tickets);
      }
      _statusMessage = 'Reply posted.';
      return message;
    } on ApiException catch (error) {
      _errorMessage = error.text;
      return null;
    } on ArgumentError catch (error) {
      _errorMessage = error.message?.toString() ?? 'Invalid reply input.';
      return null;
    } catch (error) {
      _errorMessage = 'Failed to post reply.';
      logError('tickets_controller', 'replyToTicket failed', error);
      return null;
    } finally {
      _isSubmitting = false;
      _isUploadingAttachment = false;
      notifyListeners();
    }
  }

  /// Transitions [ticket] to [targetStatus], respecting owner/admin permissions.
  Future<SupportTicket?> transitionTicketStatus({
    required SupportTicket ticket,
    required SupportTicketStatus targetStatus,
    required bool isAdmin,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    _statusMessage = null;
    notifyListeners();

    try {
      final SupportTicket updated = await _ticketService.transitionTicketStatus(
        ticket: ticket,
        targetStatus: targetStatus,
        isAdmin: isAdmin,
      );
      if (_selectedTicket?.id == updated.id) {
        _selectedTicket = updated;
      }
      _replaceTicketInList(updated);
      _metrics = _metricsService.summarizeTickets(_tickets);
      _statusMessage = 'Ticket status updated to ${targetStatus.label}.';
      return updated;
    } on StateError catch (error) {
      _errorMessage = error.message;
      return null;
    } on ApiException catch (error) {
      _errorMessage = error.text;
      return null;
    } catch (error) {
      _errorMessage = 'Failed to update ticket status.';
      logError('tickets_controller', 'transitionTicketStatus failed', error);
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Downloads an authenticated support attachment through the gateway.
  Future<SupportAttachmentDownload?> downloadAttachment(
    String attachmentRef,
  ) async {
    _errorMessage = null;
    try {
      return await _ticketService.downloadAttachment(attachmentRef);
    } on ApiException catch (error) {
      _errorMessage = error.text;
      notifyListeners();
      return null;
    } on ArgumentError catch (error) {
      _errorMessage =
          error.message?.toString() ?? 'Invalid attachment reference.';
      notifyListeners();
      return null;
    } catch (error) {
      _errorMessage = 'Failed to download attachment.';
      logError('tickets_controller', 'downloadAttachment failed', error);
      notifyListeners();
      return null;
    }
  }

  /// Recomputes metrics from current tickets or fetches from Reports service.
  Future<void> refreshMetrics({bool preferRemote = false}) async {
    _metrics = await _metricsService.loadSummary(
      tickets: _tickets,
      preferRemote: preferRemote,
    );
    notifyListeners();
  }

  void clearMessages() {
    _errorMessage = null;
    _statusMessage = null;
    notifyListeners();
  }

  void _replaceTicketInList(SupportTicket updated) {
    final int index =
        _tickets.indexWhere((SupportTicket t) => t.id == updated.id);
    if (index < 0) {
      _tickets = List<SupportTicket>.unmodifiable(<SupportTicket>[
        updated,
        ..._tickets,
      ]);
      return;
    }
    final List<SupportTicket> next = List<SupportTicket>.of(_tickets);
    next[index] = updated;
    _tickets = List<SupportTicket>.unmodifiable(next);
  }
}
