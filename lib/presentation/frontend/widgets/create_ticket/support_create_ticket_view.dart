import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/settings.dart';
import '../../../../domain/controllers/auth_session_controller.dart';
import '../../../../domain/controllers/support_tickets_controller.dart';
import '../../../../domain/models/support_enums.dart';
import '../../../../domain/models/support_prefill.dart';
import '../../../../domain/models/support_ticket.dart';
import '../../../../domain/services/support_ticket_service.dart';
import '../../components/support_attachment_chip.dart';
import '../../components/support_feedback_banner.dart';
import '../../handlers/support_app_catalog.dart';
import '../../handlers/support_portal_handler.dart';

/// Bounded ticket creation form (`maxWidth: 560px`, `AS3.RULE.01`) supporting
/// `?app=<slug>` prefill preserved across SSO redirect, file upload up to
/// 15 MiB (`POST /apps/support/v1/attachments`), and open-margin transparent
/// 3D companion (`AsodyaFloatingAvatar`) on wide desktop viewports.
class SupportCreateTicketView extends StatefulWidget {
  const SupportCreateTicketView({
    super.key,
    required this.authController,
    required this.ticketsController,
    required this.handler,
    required this.onOpenExternal,
  });

  final AuthSessionController authController;
  final SupportTicketsController ticketsController;
  final SupportPortalHandler handler;
  final Future<void> Function(Uri uri) onOpenExternal;

  @override
  State<SupportCreateTicketView> createState() =>
      _SupportCreateTicketViewState();
}

class _SupportCreateTicketViewState extends State<SupportCreateTicketView> {
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();

  late String _sourceApp;
  late SupportCategory _category;
  late SupportPriority _priority;
  PendingAttachmentUpload? _pendingAttachment;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _applyPrefill(widget.authController.prefill);
  }

  void _applyPrefill(SupportPrefill prefill) {
    _sourceApp = prefill.sourceApp ?? 'domain';
    _category = prefill.category ?? SupportCategory.general;
    _priority = prefill.priority ?? SupportPriority.normal;
    if (prefill.subject != null && prefill.subject!.isNotEmpty) {
      _subjectController.text = prefill.subject!;
    }
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _handlePickAttachment() async {
    setState(() {
      _validationError = null;
    });
    final AttachmentPickOutcome outcome = await widget.handler.pickAttachment();
    if (!mounted || outcome.canceled) {
      return;
    }
    if (outcome.errorMessage != null) {
      setState(() {
        _validationError = outcome.errorMessage;
      });
      return;
    }
    setState(() {
      _pendingAttachment = outcome.upload;
    });
  }

  Future<void> _handleSubmit() async {
    final String body = _bodyController.text.trim();
    final String subject = _subjectController.text.trim();

    if (body.isEmpty) {
      setState(() {
        _validationError = 'Describe the issue before submitting your ticket.';
      });
      return;
    }
    if (body.length > SupportsConfig.maxMessageBodyLength) {
      setState(() {
        _validationError =
            'Message must not exceed ${SupportsConfig.maxMessageBodyLength} characters.';
      });
      return;
    }
    if (subject.length > SupportsConfig.maxSubjectLength) {
      setState(() {
        _validationError =
            'Subject must not exceed ${SupportsConfig.maxSubjectLength} characters.';
      });
      return;
    }

    setState(() {
      _validationError = null;
    });

    final SupportTicket? created = await widget.ticketsController.createTicket(
      CreateSupportTicketInput(
        sourceApp: _sourceApp,
        subject: subject.isEmpty ? null : subject,
        body: body,
        category: _category,
        priority: _priority,
      ),
      attachment: _pendingAttachment,
    );

    if (!mounted) {
      return;
    }
    if (created != null) {
      _subjectController.clear();
      _bodyController.clear();
      setState(() {
        _pendingAttachment = null;
      });
      widget.handler.showCreatedTicket(created);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final SupportPrefill prefill = widget.authController.prefill;
    final bool isSubmitting = widget.ticketsController.isSubmitting;
    final bool minimal3d = AsodyaTheme.isMinimal3dMode(context);
    final List<SupportAppOption> appOptions = SupportAppCatalog.optionsIncluding(
      <String>[_sourceApp, if (prefill.sourceApp != null) prefill.sourceApp!],
    );
    final String? effectiveError =
        _validationError ?? widget.ticketsController.errorMessage;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AsodyaSpacing.contentMaxWidth,
              ),
              child: Padding(
                padding: const EdgeInsets.all(AsodyaSpacing.lg),
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final bool showSideCompanion =
                        AsodyaSpacing.isDesktop(constraints.maxWidth);

                    final Widget formCard = AsodyaCard(
                      maxWidth: AsodyaSpacing.formMaxWidth,
                      accentEdge: AsodyaAccentEdge.top,
                      accentColor: ext.colors.brandPurple,
                      padding: const EdgeInsets.all(AsodyaSpacing.xl),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Create Support Ticket',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: AsodyaSpacing.xs),
                          Text(
                            'Share details about the app and issue so support staff can respond faster.',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: ext.colors.inkMuted),
                          ),
                          if (prefill.hasPrefill &&
                              prefill.sourceApp != null) ...<Widget>[
                            const SizedBox(height: AsodyaSpacing.md),
                            AsodyaBadge(
                              key: const ValueKey<String>(
                                'create_ticket_prefill_badge',
                              ),
                              label:
                                  'Prefilled source app: ${prefill.sourceAppDisplayName}',
                              tone: AsodyaBadgeTone.info,
                              showDot: true,
                            ),
                          ],
                          if (effectiveError != null) ...<Widget>[
                            const SizedBox(height: AsodyaSpacing.md),
                            SupportFeedbackBanner(
                              message: effectiveError,
                              isError: true,
                              onDismiss: () {
                                setState(() => _validationError = null);
                                widget.ticketsController.clearMessages();
                              },
                            ),
                          ],
                          const SizedBox(height: AsodyaSpacing.lg),

                          // Source app selector.
                          DropdownButtonFormField<String>(
                            key: const ValueKey<String>(
                              'create_ticket_app_dropdown',
                            ),
                            initialValue: _sourceApp,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Application',
                            ),
                            items: <DropdownMenuItem<String>>[
                              for (final SupportAppOption option in appOptions)
                                DropdownMenuItem<String>(
                                  value: option.slug,
                                  child: Row(
                                    children: <Widget>[
                                      if (option.appId != null)
                                        AsodyaLogo(option.appId!, size: 18)
                                      else
                                        AsodyaIcon(
                                          AsodyaIcons.apps,
                                          size: 16,
                                          color: ext.colors.inkMuted,
                                        ),
                                      const SizedBox(width: AsodyaSpacing.sm),
                                      Expanded(
                                        child: Text(
                                          option.displayName,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                            onChanged: isSubmitting
                                ? null
                                : (String? value) {
                                    if (value != null) {
                                      setState(() => _sourceApp = value);
                                    }
                                  },
                          ),
                          const SizedBox(height: AsodyaSpacing.md),

                          // Category & Priority pair.
                          LayoutBuilder(
                            builder: (
                              BuildContext context,
                              BoxConstraints formBox,
                            ) {
                              final bool sideBySide = formBox.maxWidth >= 420;
                              final Widget categoryField =
                                  DropdownButtonFormField<SupportCategory>(
                                    key: const ValueKey<String>(
                                      'create_ticket_category_dropdown',
                                    ),
                                    initialValue: _category,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Category',
                                    ),
                                    items: <DropdownMenuItem<SupportCategory>>[
                                      for (final SupportCategory category
                                          in SupportCategory.values)
                                        DropdownMenuItem<SupportCategory>(
                                          value: category,
                                          child: Text(category.label),
                                        ),
                                    ],
                                    onChanged: isSubmitting
                                        ? null
                                        : (SupportCategory? value) {
                                            if (value != null) {
                                              setState(() => _category = value);
                                            }
                                          },
                                  );

                              final Widget priorityField =
                                  DropdownButtonFormField<SupportPriority>(
                                    key: const ValueKey<String>(
                                      'create_ticket_priority_dropdown',
                                    ),
                                    initialValue: _priority,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Priority',
                                    ),
                                    items: <DropdownMenuItem<SupportPriority>>[
                                      for (final SupportPriority priority
                                          in SupportPriority.values)
                                        DropdownMenuItem<SupportPriority>(
                                          value: priority,
                                          child: Text(priority.label),
                                        ),
                                    ],
                                    onChanged: isSubmitting
                                        ? null
                                        : (SupportPriority? value) {
                                            if (value != null) {
                                              setState(() => _priority = value);
                                            }
                                          },
                                  );

                              if (sideBySide) {
                                return Row(
                                  children: <Widget>[
                                    Expanded(child: categoryField),
                                    const SizedBox(width: AsodyaSpacing.md),
                                    Expanded(child: priorityField),
                                  ],
                                );
                              }
                              return Column(
                                children: <Widget>[
                                  categoryField,
                                  const SizedBox(height: AsodyaSpacing.md),
                                  priorityField,
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: AsodyaSpacing.md),

                          // Subject.
                          TextField(
                            key: const ValueKey<String>(
                              'create_ticket_subject_field',
                            ),
                            controller: _subjectController,
                            enabled: !isSubmitting,
                            maxLength: SupportsConfig.maxSubjectLength,
                            decoration: const InputDecoration(
                              labelText: 'Subject (optional)',
                              hintText: 'Short summary of your request',
                            ),
                          ),
                          const SizedBox(height: AsodyaSpacing.md),

                          // Description / Body.
                          TextField(
                            key: const ValueKey<String>(
                              'create_ticket_body_field',
                            ),
                            controller: _bodyController,
                            enabled: !isSubmitting,
                            minLines: 4,
                            maxLines: 8,
                            maxLength: SupportsConfig.maxMessageBodyLength,
                            decoration: const InputDecoration(
                              labelText: 'Description',
                              hintText:
                                  'Explain what happened, steps to reproduce, or what you need help with.',
                              alignLabelWithHint: true,
                            ),
                          ),
                          const SizedBox(height: AsodyaSpacing.md),

                          // Attachment picker.
                          Wrap(
                            spacing: AsodyaSpacing.sm,
                            runSpacing: AsodyaSpacing.xs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              AsodyaButton(
                                key: const ValueKey<String>(
                                  'create_ticket_attach_button',
                                ),
                                label: 'Attach File',
                                variant: AsodyaButtonVariant.secondary,
                                size: AsodyaButtonSize.small,
                                leading: const AsodyaIcon(
                                  AsodyaIcons.attach,
                                  size: 14,
                                ),
                                onPressed:
                                    isSubmitting ? null : _handlePickAttachment,
                              ),
                              Text(
                                'Optional image or file, max 15 MiB.',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: ext.colors.inkMuted),
                              ),
                            ],
                          ),
                          if (_pendingAttachment != null) ...<Widget>[
                            const SizedBox(height: AsodyaSpacing.sm),
                            PendingAttachmentPill(
                              upload: _pendingAttachment!,
                              enabled: !isSubmitting,
                              onRemove: () =>
                                  setState(() => _pendingAttachment = null),
                            ),
                          ],
                          const SizedBox(height: AsodyaSpacing.lg),

                          // Submit actions.
                          Wrap(
                            spacing: AsodyaSpacing.sm,
                            runSpacing: AsodyaSpacing.sm,
                            children: <Widget>[
                              AsodyaButton(
                                key: const ValueKey<String>(
                                  'create_ticket_submit_button',
                                ),
                                label: widget
                                        .ticketsController
                                        .isUploadingAttachment
                                    ? 'Uploading Attachment...'
                                    : 'Submit Ticket',
                                variant: AsodyaButtonVariant.primary,
                                loading: isSubmitting,
                                leading: const AsodyaIcon(
                                  AsodyaIcons.send,
                                  size: 15,
                                ),
                                onPressed: isSubmitting ? null : _handleSubmit,
                              ),
                              AsodyaButton(
                                label: 'View Tickets',
                                variant: AsodyaButtonVariant.ghost,
                                onPressed: isSubmitting
                                    ? null
                                    : () => widget.handler.selectDestination(
                                        SupportPortalDestination.tickets,
                                      ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );

                    if (!showSideCompanion) {
                      return Center(child: formCard);
                    }

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        formCard,
                        const SizedBox(width: AsodyaSpacing.xxl),
                        SizedBox(
                          width: 280,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: <Widget>[
                              if (!minimal3d) ...<Widget>[
                                const AsodyaFloatingAvatar.forState(
                                  state: AsodyaVisualState.emptyTickets,
                                  height: 210,
                                ),
                                const SizedBox(height: AsodyaSpacing.lg),
                              ],
                              AsodyaCard(
                                maxWidth: 280,
                                accentEdge: AsodyaAccentEdge.left,
                                accentColor: ext.colors.brandCyan,
                                padding: AsodyaSpacing.cardPaddingCompact,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      'Helpful details',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                    const SizedBox(height: AsodyaSpacing.xs),
                                    Text(
                                      'Include the page or action you ran, expected result, and screenshots up to 15 MiB.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: ext.colors.inkMuted,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: AsodyaSpacing.xl),
          AsodyaFooter(
            app: AsodyaAppId.supports,
            version: widget.authController.versionInfo.version,
            deployedAt: widget.authController.versionInfo.deployedAt,
            showSupport: false,
            onOpenUri: widget.onOpenExternal,
          ),
        ],
      ),
    );
  }
}
