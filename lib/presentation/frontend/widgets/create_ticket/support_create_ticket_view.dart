import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/i18n/supports_strings.dart';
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

/// Open-canvas ticket creation form (`AsodyaCanvasSection`, `maxWidth: 640px`,
/// `AS3.LAWS.v1` Archetype C) supporting `?app=<slug>` prefill preserved across
/// SSO redirect, file upload up to 15 MiB (`POST /apps/support/v1/attachments`),
/// and open-margin transparent 3D companion (`AsodyaFloatingAvatar`) on desktop.
class SupportCreateTicketView extends StatefulWidget {
  const SupportCreateTicketView({
    super.key,
    required this.authController,
    required this.ticketsController,
    required this.handler,
    required this.onOpenExternal,
    this.strings,
  });

  final AuthSessionController authController;
  final SupportTicketsController ticketsController;
  final SupportPortalHandler handler;
  final Future<void> Function(Uri uri) onOpenExternal;
  final SupportsStrings? strings;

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

  SupportsStrings get _strings =>
      widget.strings ?? SupportsStrings.of(SupportsLanguage.en);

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
    final SupportsStrings s = _strings;

    if (body.isEmpty) {
      setState(() {
        _validationError = s.descriptionRequiredError;
      });
      return;
    }
    if (body.length > SupportsConfig.maxMessageBodyLength) {
      setState(() {
        _validationError = s.messageMaxLengthError(
          SupportsConfig.maxMessageBodyLength,
        );
      });
      return;
    }
    if (subject.length > SupportsConfig.maxSubjectLength) {
      setState(() {
        _validationError = s.subjectMaxLengthError(
          SupportsConfig.maxSubjectLength,
        );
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
    final SupportsStrings s = _strings;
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

                    final Widget formSection = AsodyaCanvasSection(
                      title: s.createTicketTitle,
                      lead: s.createTicketSubtitle,
                      showTopDivider: false,
                      maxWidth: AsodyaSpacing.formMaxWidth,
                      padding: EdgeInsets.zero,
                      headerBottomSpacing: AsodyaSpacing.lg,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          if (prefill.hasPrefill &&
                              prefill.sourceApp != null) ...<Widget>[
                            AsodyaBadge(
                              key: const ValueKey<String>(
                                'create_ticket_prefill_badge',
                              ),
                              label: s.prefilledSourceApp(
                                prefill.sourceAppDisplayName ??
                                    prefill.sourceApp!,
                              ),
                              tone: AsodyaBadgeTone.info,
                              showDot: true,
                            ),
                            const SizedBox(height: AsodyaSpacing.md),
                          ],
                          if (effectiveError != null) ...<Widget>[
                            SupportFeedbackBanner(
                              message: effectiveError,
                              isError: true,
                              dismissTooltip: s.dismissMessage,
                              onDismiss: () {
                                setState(() => _validationError = null);
                                widget.ticketsController.clearMessages();
                              },
                            ),
                            const SizedBox(height: AsodyaSpacing.md),
                          ],

                          // Source app selector.
                          DropdownButtonFormField<String>(
                            key: const ValueKey<String>(
                              'create_ticket_app_dropdown',
                            ),
                            initialValue: _sourceApp,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: s.applicationLabel,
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
                                    decoration: InputDecoration(
                                      labelText: s.categoryLabel,
                                    ),
                                    items: <DropdownMenuItem<SupportCategory>>[
                                      for (final SupportCategory category
                                          in SupportCategory.values)
                                        DropdownMenuItem<SupportCategory>(
                                          value: category,
                                          child: Text(
                                            s.categoryName(category.apiValue),
                                          ),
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
                                    decoration: InputDecoration(
                                      labelText: s.priorityLabel,
                                    ),
                                    items: <DropdownMenuItem<SupportPriority>>[
                                      for (final SupportPriority priority
                                          in SupportPriority.values)
                                        DropdownMenuItem<SupportPriority>(
                                          value: priority,
                                          child: Text(
                                            s.priorityName(priority.apiValue),
                                          ),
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
                            decoration: InputDecoration(
                              labelText: s.subjectLabel,
                              hintText: s.subjectHint,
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
                            decoration: InputDecoration(
                              labelText: s.descriptionLabel,
                              hintText: s.descriptionHint,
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
                                label: s.attachFile,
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
                                s.attachmentSizeHint,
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
                                    ? s.uploadingAttachment
                                    : s.submitTicket,
                                variant: AsodyaButtonVariant.primary,
                                loading: isSubmitting,
                                leading: const AsodyaIcon(
                                  AsodyaIcons.send,
                                  size: 15,
                                ),
                                onPressed: isSubmitting ? null : _handleSubmit,
                              ),
                              AsodyaButton(
                                label: s.viewTickets,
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
                      return Center(child: formSection);
                    }

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Expanded(
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: formSection,
                          ),
                        ),
                        const SizedBox(width: AsodyaSpacing.xxl),
                        SizedBox(
                          width: 280,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              if (!minimal3d) ...<Widget>[
                                const Center(
                                  child: AsodyaFloatingAvatar.forState(
                                    state: AsodyaVisualState.emptyTickets,
                                    height: 210,
                                  ),
                                ),
                                const SizedBox(height: AsodyaSpacing.lg),
                              ],
                              Container(
                                padding: const EdgeInsets.only(
                                  top: AsodyaSpacing.md,
                                ),
                                decoration: BoxDecoration(
                                  border: Border(
                                    top: BorderSide(color: ext.colors.border),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      s.helpfulDetailsTitle,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                    const SizedBox(height: AsodyaSpacing.xs),
                                    Text(
                                      s.helpfulDetailsBody,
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
