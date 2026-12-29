import 'dart:convert';

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/i18n/supports_strings.dart';
import '../../../../core/settings.dart';
import '../../../../domain/controllers/auth_session_controller.dart';
import '../../../../domain/controllers/support_tickets_controller.dart';
import '../../../../domain/models/support_attachment.dart';
import '../../../../domain/models/support_enums.dart';
import '../../../../domain/models/support_message.dart';
import '../../../../domain/models/support_ticket.dart';
import '../../../../domain/services/support_ticket_service.dart';
import '../../components/support_attachment_chip.dart';
import '../../components/support_badge_helpers.dart';
import '../../components/support_feedback_banner.dart';
import '../../handlers/support_app_catalog.dart';
import '../../handlers/support_portal_handler.dart';

/// Full support ticket conversation view displaying ticket metadata, owner
/// status transitions (`open`/`closed`), message timeline with read receipts,
/// authenticated attachment preview/download, and reply composer.
///
/// Strictly omits `internal_notes` (administrator-only data on `admin.asodya.com`).
class SupportTicketThreadPanel extends StatefulWidget {
  const SupportTicketThreadPanel({
    super.key,
    required this.ticket,
    required this.authController,
    required this.ticketsController,
    required this.handler,
    this.strings,
    this.showBackButton = false,
    this.onBack,
  });

  final SupportTicket ticket;
  final AuthSessionController authController;
  final SupportTicketsController ticketsController;
  final SupportPortalHandler handler;
  final SupportsStrings? strings;
  final bool showBackButton;
  final VoidCallback? onBack;

  @override
  State<SupportTicketThreadPanel> createState() =>
      _SupportTicketThreadPanelState();
}

class _SupportTicketThreadPanelState extends State<SupportTicketThreadPanel> {
  final TextEditingController _replyController = TextEditingController();
  PendingAttachmentUpload? _pendingAttachment;
  String? _composerError;

  @override
  void didUpdateWidget(covariant SupportTicketThreadPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ticket.id != widget.ticket.id) {
      _replyController.clear();
      _pendingAttachment = null;
      _composerError = null;
    }
  }

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _handlePickAttachment() async {
    setState(() {
      _composerError = null;
    });
    final AttachmentPickOutcome outcome = await widget.handler.pickAttachment();
    if (!mounted || outcome.canceled) {
      return;
    }
    if (outcome.errorMessage != null) {
      setState(() {
        _composerError = outcome.errorMessage;
      });
      return;
    }
    setState(() {
      _pendingAttachment = outcome.upload;
    });
  }

  SupportsStrings get _strings =>
      widget.strings ?? SupportsStrings.of(SupportsLanguage.en);

  Future<void> _handleSendReply() async {
    final String body = _replyController.text.trim();
    if (body.isEmpty) {
      setState(() {
        _composerError = _strings.replyRequiredError;
      });
      return;
    }
    if (body.length > SupportsConfig.maxMessageBodyLength) {
      setState(() {
        _composerError =
            _strings.replyMaxLengthError(SupportsConfig.maxMessageBodyLength);
      });
      return;
    }
    setState(() {
      _composerError = null;
    });
    final SupportMessage? posted = await widget.ticketsController.replyToTicket(
      ticketId: widget.ticket.id,
      body: body,
      attachment: _pendingAttachment,
    );
    if (!mounted) {
      return;
    }
    if (posted != null) {
      _replyController.clear();
      setState(() {
        _pendingAttachment = null;
      });
    }
  }

  Future<void> _handleStatusTransition(SupportTicketStatus target) async {
    final bool isAdmin = widget.authController.profile?.isAdmin ?? false;
    await widget.ticketsController.transitionTicketStatus(
      ticket: widget.ticket,
      targetStatus: target,
      isAdmin: isAdmin,
    );
  }

  Future<void> _handlePreviewAttachment(String attachmentRef) async {
    final SupportAttachmentDownload? download =
        await widget.handler.loadAttachmentForPreview(attachmentRef);
    if (!mounted || download == null) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return _AttachmentPreviewDialog(
          download: download,
          onDownload: () => widget.handler.saveAttachment(attachmentRef),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final SupportsStrings s = _strings;
    final SupportTicket ticket = widget.ticket;
    final AsodyaAppId? appId = SupportAppCatalog.resolveAppId(ticket.sourceApp);
    final String appName = SupportAppCatalog.displayNameForSlug(
      ticket.sourceApp,
    );
    final String heading =
        ticket.subject ?? 'Support Ticket #${shortTicketId(ticket.id)}';
    final bool isClosed = ticket.status == SupportTicketStatus.closed;
    final bool isSubmitting = widget.ticketsController.isSubmitting;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Ticket Header Surface (AS3.LAWS.v1: calm neutral L1 surface, zero colored stripes).
        AsodyaCard(
          maxWidth: null,
          padding: AsodyaSpacing.cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (widget.showBackButton && widget.onBack != null) ...<Widget>[
                AsodyaButton(
                  key: const ValueKey<String>('thread_back_button'),
                  label: s.backToTickets,
                  variant: AsodyaButtonVariant.ghost,
                  size: AsodyaButtonSize.small,
                  leading: const AsodyaIcon(AsodyaIcons.arrowLeft, size: 14),
                  onPressed: widget.onBack,
                ),
                const SizedBox(height: AsodyaSpacing.sm),
              ],
              Wrap(
                spacing: AsodyaSpacing.md,
                runSpacing: AsodyaSpacing.sm,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.start,
                children: <Widget>[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          heading,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: AsodyaSpacing.xs),
                        Wrap(
                          spacing: AsodyaSpacing.sm,
                          runSpacing: AsodyaSpacing.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            Text(
                              '#${ticket.id}',
                              style: AsodyaTypography.monoStyle(
                                fontSize: 12,
                                color: ext.colors.inkMuted,
                              ),
                            ),
                            if (ticket.createdAt != null)
                              Text(
                                s.openedAt(
                                  formatTicketTimestampIct(ticket.createdAt),
                                ),
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: ext.colors.inkMuted),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Wrap(
                    spacing: AsodyaSpacing.sm,
                    runSpacing: AsodyaSpacing.xs,
                    children: <Widget>[
                      AsodyaButton(
                        key: const ValueKey<String>('thread_refresh_button'),
                        label: s.refresh,
                        variant: AsodyaButtonVariant.ghost,
                        size: AsodyaButtonSize.small,
                        leading: const AsodyaIcon(AsodyaIcons.refresh, size: 14),
                        onPressed: widget.ticketsController.isLoadingDetail
                            ? null
                            : () => widget.ticketsController.selectTicket(
                                ticket.id,
                                markAsRead: true,
                              ),
                      ),
                      if (!isClosed)
                        AsodyaButton(
                          key: const ValueKey<String>(
                            'thread_close_ticket_button',
                          ),
                          label: s.closeTicket,
                          variant: AsodyaButtonVariant.secondary,
                          size: AsodyaButtonSize.small,
                          leading: const AsodyaIcon(
                            AsodyaIcons.checkCircle,
                            size: 14,
                          ),
                          onPressed: isSubmitting
                              ? null
                              : () => _handleStatusTransition(
                                  SupportTicketStatus.closed,
                                ),
                        )
                      else
                        AsodyaButton(
                          key: const ValueKey<String>(
                            'thread_reopen_ticket_button',
                          ),
                          label: s.reopenTicket,
                          variant: AsodyaButtonVariant.secondary,
                          size: AsodyaButtonSize.small,
                          leading: const AsodyaIcon(
                            AsodyaIcons.refresh,
                            size: 14,
                          ),
                          onPressed: isSubmitting
                              ? null
                              : () => _handleStatusTransition(
                                  SupportTicketStatus.open,
                                ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AsodyaSpacing.md),
              Wrap(
                spacing: AsodyaSpacing.xs,
                runSpacing: AsodyaSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  AsodyaBadge(
                    key: const ValueKey<String>('thread_status_badge'),
                    label: s.statusLabel(ticket.status.apiValue),
                    tone: toneForTicketStatus(ticket.status),
                    showDot: true,
                  ),
                  AsodyaBadge(
                    label: s.categoryName(ticket.category.apiValue),
                    tone: toneForCategory(ticket.category),
                    leading: AsodyaIcon(
                      iconForCategory(ticket.category),
                      size: 12,
                    ),
                  ),
                  AsodyaBadge(
                    label: s.priorityName(ticket.priority.apiValue),
                    tone: toneForPriority(ticket.priority),
                  ),
                  AsodyaBadge(
                    label: appName,
                    tone: AsodyaBadgeTone.neutral,
                    leading: appId != null
                        ? AsodyaLogo(appId, size: 13)
                        : const AsodyaIcon(AsodyaIcons.apps, size: 12),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AsodyaSpacing.md),

        // Message timeline.
        if (widget.ticketsController.isLoadingDetail && ticket.messages.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AsodyaSpacing.xl),
            child: AsodyaEmptyState(
              state: AsodyaVisualState.loading,
              size: AsodyaStateSize.compact,
              title: s.loadingConversationTitle,
              body: s.loadingConversationBody,
            ),
          )
        else if (!ticket.messagesAvailable)
          SupportFeedbackBanner(
            message: s.historyUnavailable,
            isError: true,
          )
        else if (ticket.messages.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AsodyaSpacing.lg),
            child: AsodyaEmptyState(
              state: AsodyaVisualState.documents,
              size: AsodyaStateSize.compact,
              title: s.noMessagesTitle,
              body: s.noMessagesBody,
            ),
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < ticket.messages.length; i++) ...<Widget>[
                _SupportMessageBubble(
                  key: ValueKey<String>('thread_message_${ticket.messages[i].id}'),
                  message: ticket.messages[i],
                  strings: s,
                  isLoadingAttachment:
                      ticket.messages[i].hasAttachment &&
                      widget.handler.isAttachmentLoading(
                        ticket.messages[i].attachmentReference!,
                      ),
                  attachmentFileName: ticket.messages[i].hasAttachment
                      ? widget.handler
                          .cachedAttachment(
                            ticket.messages[i].attachmentReference!,
                          )
                          ?.fileName
                      : null,
                  attachmentError: ticket.messages[i].hasAttachment
                      ? widget.handler.attachmentError(
                          ticket.messages[i].attachmentReference!,
                        )
                      : null,
                  onPreviewAttachment: ticket.messages[i].hasAttachment
                      ? () => _handlePreviewAttachment(
                          ticket.messages[i].attachmentReference!,
                        )
                      : null,
                  onDownloadAttachment: ticket.messages[i].hasAttachment
                      ? () => widget.handler.saveAttachment(
                          ticket.messages[i].attachmentReference!,
                        )
                      : null,
                ),
                if (i < ticket.messages.length - 1)
                  const SizedBox(height: AsodyaSpacing.sm),
              ],
            ],
          ),

        const SizedBox(height: AsodyaSpacing.md),

        // Reply composer.
        AsodyaCard(
          maxWidth: null,
          padding: AsodyaSpacing.cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                s.replyTitle,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              if (isClosed) ...<Widget>[
                const SizedBox(height: AsodyaSpacing.xs),
                Text(
                  s.closedTicketNotice,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: ext.colors.inkMuted,
                  ),
                ),
              ],
              if (_composerError != null) ...<Widget>[
                const SizedBox(height: AsodyaSpacing.sm),
                SupportFeedbackBanner(
                  message: _composerError!,
                  isError: true,
                  dismissTooltip: s.dismissMessage,
                  onDismiss: () => setState(() => _composerError = null),
                ),
              ],
              const SizedBox(height: AsodyaSpacing.sm),
              TextField(
                key: const ValueKey<String>('ticket_reply_body_field'),
                controller: _replyController,
                enabled: !isSubmitting,
                minLines: 3,
                maxLines: 6,
                maxLength: SupportsConfig.maxMessageBodyLength,
                decoration: InputDecoration(
                  hintText: s.replyHint,
                ),
              ),
              if (_pendingAttachment != null) ...<Widget>[
                const SizedBox(height: AsodyaSpacing.sm),
                PendingAttachmentPill(
                  upload: _pendingAttachment!,
                  enabled: !isSubmitting,
                  onRemove: () => setState(() => _pendingAttachment = null),
                ),
              ],
              const SizedBox(height: AsodyaSpacing.sm),
              Wrap(
                spacing: AsodyaSpacing.sm,
                runSpacing: AsodyaSpacing.sm,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  AsodyaButton(
                    key: const ValueKey<String>('ticket_reply_attach_button'),
                    label: s.attachFile,
                    variant: AsodyaButtonVariant.secondary,
                    size: AsodyaButtonSize.small,
                    leading: const AsodyaIcon(AsodyaIcons.attach, size: 14),
                    onPressed: isSubmitting ? null : _handlePickAttachment,
                  ),
                  AsodyaButton(
                    key: const ValueKey<String>('ticket_reply_send_button'),
                    label: widget.ticketsController.isUploadingAttachment
                        ? s.uploading
                        : s.sendReply,
                    variant: AsodyaButtonVariant.primary,
                    size: AsodyaButtonSize.small,
                    loading: isSubmitting,
                    leading: const AsodyaIcon(AsodyaIcons.send, size: 14),
                    onPressed: isSubmitting ? null : _handleSendReply,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SupportMessageBubble extends StatelessWidget {
  const _SupportMessageBubble({
    super.key,
    required this.message,
    required this.strings,
    required this.isLoadingAttachment,
    this.attachmentFileName,
    this.attachmentError,
    this.onPreviewAttachment,
    this.onDownloadAttachment,
  });

  final SupportMessage message;
  final SupportsStrings strings;
  final bool isLoadingAttachment;
  final String? attachmentFileName;
  final String? attachmentError;
  final VoidCallback? onPreviewAttachment;
  final VoidCallback? onDownloadAttachment;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final bool isStaff = message.sender.isStaff;

    return AsodyaCard(
      maxWidth: 740,
      backgroundColor: isStaff ? ext.colors.surfaceL2 : ext.colors.surfaceL1,
      padding: AsodyaSpacing.cardPaddingCompact,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: AsodyaSpacing.sm,
            runSpacing: AsodyaSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              AsodyaBadge(
                label: strings.senderName(message.sender.apiValue),
                tone: isStaff ? AsodyaBadgeTone.info : AsodyaBadgeTone.neutral,
                leading: AsodyaIcon(
                  isStaff ? AsodyaIcons.support : AsodyaIcons.user,
                  size: 12,
                ),
              ),
              Text(
                formatTicketTimestampIct(message.timestamp),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: ext.colors.inkMuted,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AsodyaIcon(
                    message.read ? AsodyaIcons.checkCircle : AsodyaIcons.clock,
                    size: 12,
                    color: message.read
                        ? ext.colors.semantic.success.accent
                        : ext.colors.inkMuted,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    message.read
                        ? strings.readLabel
                        : (isStaff ? strings.unreadLabel : strings.sentLabel),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: message.read
                          ? ext.colors.semantic.success.restInk
                          : ext.colors.inkMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.sm),
          SelectableText(
            message.body,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: ext.colors.inkPrimary,
              height: 1.5,
            ),
          ),
          if (message.hasAttachment) ...<Widget>[
            const SizedBox(height: AsodyaSpacing.sm),
            MessageAttachmentCard(
              attachmentRef: message.attachmentReference!,
              fileName: attachmentFileName,
              errorMessage: attachmentError,
              isLoading: isLoadingAttachment,
              onPreview: onPreviewAttachment ?? () {},
              onDownload: onDownloadAttachment ?? () {},
            ),
          ],
        ],
      ),
    );
  }
}

class _AttachmentPreviewDialog extends StatelessWidget {
  const _AttachmentPreviewDialog({
    required this.download,
    required this.onDownload,
  });

  final SupportAttachmentDownload download;
  final VoidCallback onDownload;

  bool get _isImage => download.contentType.toLowerCase().startsWith('image/');
  bool get _isText {
    final String lower = download.contentType.toLowerCase();
    return lower.startsWith('text/') ||
        lower.contains('json') ||
        lower.contains('xml');
  }

  String _decodePreviewText() {
    final int limit = download.bytes.length > 16384 ? 16384 : download.bytes.length;
    return utf8.decode(download.bytes.sublist(0, limit), allowMalformed: true);
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: AsodyaSpacing.dialogMaxWidth,
          maxHeight: 560,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AsodyaSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  AsodyaIcon(
                    _isImage ? AsodyaIcons.image : AsodyaIcons.file,
                    size: 18,
                    color: ext.colors.brandPurple,
                  ),
                  const SizedBox(width: AsodyaSpacing.sm),
                  Expanded(
                    child: AsodyaTruncatedText(
                      download.fileName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Close preview',
                    icon: AsodyaIcon(
                      AsodyaIcons.close,
                      size: 16,
                      color: ext.colors.inkMuted,
                    ),
                  ),
                ],
              ),
              Text(
                '${download.contentType} | ${formatByteSize(download.actualByteLength)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: ext.colors.inkMuted,
                ),
              ),
              const SizedBox(height: AsodyaSpacing.md),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.all(AsodyaSpacing.md),
                  decoration: BoxDecoration(
                    color: ext.colors.canvas,
                    borderRadius: AsodyaRadius.cardBorder,
                    border: Border.all(color: ext.colors.border),
                  ),
                  child: _isImage
                      ? Center(
                          child: InteractiveViewer(
                            minScale: 0.5,
                            maxScale: 4.0,
                            child: Image.memory(
                              download.bytes,
                              key: const ValueKey<String>(
                                'attachment_preview_image',
                              ),
                              fit: BoxFit.contain,
                              errorBuilder: (
                                BuildContext context,
                                Object error,
                                StackTrace? stackTrace,
                              ) {
                                return Text(
                                  'Image preview unavailable. Download the file to view it.',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: ext.colors.inkMuted),
                                );
                              },
                            ),
                          ),
                        )
                      : _isText
                          ? SingleChildScrollView(
                              child: SelectableText(
                                _decodePreviewText(),
                                key: const ValueKey<String>(
                                  'attachment_preview_text',
                                ),
                                style: AsodyaTypography.monoStyle(
                                  fontSize: 12,
                                  color: ext.colors.inkPrimary,
                                ),
                              ),
                            )
                          : Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  AsodyaIcon(
                                    AsodyaIcons.file,
                                    size: 36,
                                    color: ext.colors.inkMuted,
                                  ),
                                  const SizedBox(height: AsodyaSpacing.sm),
                                  Text(
                                    'Inline preview is not available for this file format.',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(color: ext.colors.inkMuted),
                                  ),
                                ],
                              ),
                            ),
                ),
              ),
              const SizedBox(height: AsodyaSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  AsodyaButton(
                    label: 'Close',
                    variant: AsodyaButtonVariant.ghost,
                    size: AsodyaButtonSize.small,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: AsodyaSpacing.sm),
                  AsodyaButton(
                    key: const ValueKey<String>(
                      'attachment_preview_download_button',
                    ),
                    label: 'Download',
                    variant: AsodyaButtonVariant.primary,
                    size: AsodyaButtonSize.small,
                    leading: const AsodyaIcon(AsodyaIcons.download, size: 14),
                    onPressed: onDownload,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
