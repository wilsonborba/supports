import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../domain/models/support_ticket.dart';
import '../handlers/support_app_catalog.dart';
import 'support_badge_helpers.dart';

/// Compact support ticket list card with sharp `0px` left accent stripe
/// (`AS3.RULE.02`) indicating active selection or lifecycle status.
class SupportTicketListItem extends StatelessWidget {
  const SupportTicketListItem({
    super.key,
    required this.ticket,
    required this.selected,
    required this.onTap,
  });

  final SupportTicket ticket;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final AsodyaAppId? appId = SupportAppCatalog.resolveAppId(ticket.sourceApp);
    final String appName = SupportAppCatalog.displayNameForSlug(ticket.sourceApp);
    final String title = ticket.subject ?? 'Support Ticket #${shortTicketId(ticket.id)}';
    final int unread = ticket.unreadStaffMessageCount;
    final Color stripeColor = selected
        ? ext.colors.brandPurple
        : accentColorForTicketStatus(ticket.status, ext.colors);

    return AsodyaCard(
      maxWidth: null,
      accentEdge: AsodyaAccentEdge.left,
      accentColor: stripeColor,
      backgroundColor: selected ? ext.colors.surfaceL2 : ext.colors.surfaceL1,
      borderColor: selected ? ext.colors.brandPurple : ext.colors.border,
      padding: AsodyaSpacing.cardPaddingCompact,
      onTap: onTap,
      semanticLabel: '$title, ${ticket.status.label}, $appName',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (appId != null)
                AsodyaLogo(appId, size: 16)
              else
                AsodyaIcon(
                  AsodyaIcons.apps,
                  size: 16,
                  color: ext.colors.inkMuted,
                ),
              const SizedBox(width: AsodyaSpacing.xs),
              Flexible(
                child: AsodyaTruncatedText(
                  appName,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: ext.colors.inkMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AsodyaSpacing.sm),
              Text(
                '#${shortTicketId(ticket.id)}',
                style: AsodyaTypography.monoStyle(
                  fontSize: 11,
                  color: ext.colors.inkMuted,
                ),
              ),
              const Spacer(),
              if (unread > 0)
                AsodyaBadge(
                  label: '$unread new',
                  tone: AsodyaBadgeTone.info,
                  showDot: true,
                ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          AsodyaTruncatedText(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: ext.colors.inkPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AsodyaSpacing.sm),
          Wrap(
            spacing: AsodyaSpacing.xs,
            runSpacing: AsodyaSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              AsodyaBadge(
                label: ticket.status.label,
                tone: toneForTicketStatus(ticket.status),
                showDot: true,
              ),
              AsodyaBadge(
                label: ticket.category.label,
                tone: toneForCategory(ticket.category),
                leading: AsodyaIcon(
                  iconForCategory(ticket.category),
                  size: 12,
                ),
              ),
              AsodyaBadge(
                label: ticket.priority.label,
                tone: toneForPriority(ticket.priority),
              ),
            ],
          ),
          if (ticket.updatedAt != null || ticket.createdAt != null) ...<Widget>[
            const SizedBox(height: AsodyaSpacing.xs),
            Text(
              formatTicketTimestampIct(ticket.updatedAt ?? ticket.createdAt),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: ext.colors.inkMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
