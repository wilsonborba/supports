import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../domain/services/support_ticket_service.dart';
import 'support_badge_helpers.dart';

/// Displays a selected file awaiting upload via `POST /apps/support/v1/attachments`.
class PendingAttachmentPill extends StatelessWidget {
  const PendingAttachmentPill({
    super.key,
    required this.upload,
    required this.onRemove,
    this.enabled = true,
  });

  final PendingAttachmentUpload upload;
  final VoidCallback onRemove;
  final bool enabled;

  bool get _isImage => upload.contentType.toLowerCase().startsWith('image/');

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AsodyaSpacing.md,
        vertical: AsodyaSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: ext.colors.surfaceL2,
        borderRadius: AsodyaRadius.controlBorder,
        border: Border.all(color: ext.colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AsodyaIcon(
            _isImage ? AsodyaIcons.image : AsodyaIcons.attach,
            size: 16,
            color: ext.colors.brandPurple,
          ),
          const SizedBox(width: AsodyaSpacing.sm),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AsodyaTruncatedText(
                  upload.fileName,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: ext.colors.inkPrimary,
                  ),
                ),
                Text(
                  '${formatByteSize(upload.bytes.length)} | ${upload.contentType}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: ext.colors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AsodyaSpacing.xs),
          IconButton(
            onPressed: enabled ? onRemove : null,
            tooltip: 'Remove attachment',
            visualDensity: VisualDensity.compact,
            icon: AsodyaIcon(
              AsodyaIcons.close,
              size: 14,
              color: ext.colors.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive attachment bar rendered on a message with authenticated Preview
/// and Download actions targeting `GET /apps/support/v1/attachments/{ref}`.
class MessageAttachmentCard extends StatelessWidget {
  const MessageAttachmentCard({
    super.key,
    required this.attachmentRef,
    required this.isLoading,
    required this.onPreview,
    required this.onDownload,
    this.fileName,
    this.errorMessage,
  });

  final String attachmentRef;
  final bool isLoading;
  final VoidCallback onPreview;
  final VoidCallback onDownload;
  final String? fileName;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final String displayLabel =
        (fileName != null && fileName!.trim().isNotEmpty)
            ? fileName!.trim()
            : attachmentRef;
    final bool hasError =
        errorMessage != null && errorMessage!.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AsodyaSpacing.md,
        vertical: AsodyaSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: ext.colors.surfaceL2,
        borderRadius: AsodyaRadius.controlBorder,
        border: Border.all(
          color: hasError
              ? ext.colors.semantic.danger.border
              : ext.colors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            spacing: AsodyaSpacing.sm,
            runSpacing: AsodyaSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AsodyaIcon(
                    AsodyaIcons.attach,
                    size: 15,
                    color: ext.colors.brandCyan,
                  ),
                  const SizedBox(width: AsodyaSpacing.xs),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 240),
                    child: AsodyaTruncatedText(
                      displayLabel,
                      style: AsodyaTypography.monoStyle(
                        fontSize: 12,
                        color: ext.colors.inkPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AsodyaButton(
                    label: hasError ? 'Retry Preview' : 'Preview',
                    size: AsodyaButtonSize.small,
                    variant: AsodyaButtonVariant.secondary,
                    loading: isLoading,
                    leading: const AsodyaIcon(AsodyaIcons.eye, size: 14),
                    onPressed: isLoading ? null : onPreview,
                  ),
                  const SizedBox(width: AsodyaSpacing.xs),
                  AsodyaButton(
                    label: 'Download',
                    size: AsodyaButtonSize.small,
                    variant: AsodyaButtonVariant.ghost,
                    leading: const AsodyaIcon(AsodyaIcons.download, size: 14),
                    onPressed: isLoading ? null : onDownload,
                  ),
                ],
              ),
            ],
          ),
          if (hasError) ...<Widget>[
            const SizedBox(height: AsodyaSpacing.xs),
            Row(
              key: ValueKey<String>('attachment_error_$attachmentRef'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  Icons.error_outline,
                  size: 14,
                  color: ext.colors.semantic.danger.restInk,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    errorMessage!.trim(),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: ext.colors.semantic.danger.restInk,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
