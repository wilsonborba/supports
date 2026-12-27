import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

/// Inline feedback banner displaying Rule 28 Option 2 error text or status
/// confirmation with asymmetric `0px` left accent stripe (`AS3.RULE.02`).
class SupportFeedbackBanner extends StatelessWidget {
  const SupportFeedbackBanner({
    super.key,
    required this.message,
    this.isError = false,
    this.onDismiss,
    this.dismissTooltip = 'Dismiss message',
  });

  final String message;
  final bool isError;
  final VoidCallback? onDismiss;
  final String dismissTooltip;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final AsodyaSemanticColorSet tone = isError
        ? ext.colors.semantic.danger
        : ext.colors.semantic.success;

    return AsodyaCard(
      maxWidth: null,
      accentEdge: AsodyaAccentEdge.left,
      accentColor: tone.accent,
      backgroundColor: tone.restFill,
      borderColor: tone.border,
      padding: const EdgeInsets.symmetric(
        horizontal: AsodyaSpacing.md,
        vertical: AsodyaSpacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          AsodyaIcon(
            isError ? AsodyaIcons.error : AsodyaIcons.checkCircle,
            size: 18,
            color: tone.accent,
          ),
          const SizedBox(width: AsodyaSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: tone.restInk,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (onDismiss != null) ...<Widget>[
            const SizedBox(width: AsodyaSpacing.xs),
            IconButton(
              onPressed: onDismiss,
              tooltip: dismissTooltip,
              visualDensity: VisualDensity.compact,
              icon: AsodyaIcon(
                AsodyaIcons.close,
                size: 16,
                color: tone.restInk,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
