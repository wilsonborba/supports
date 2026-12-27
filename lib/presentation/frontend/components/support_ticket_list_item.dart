import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../domain/models/support_ticket.dart';
import '../handlers/support_app_catalog.dart';
import 'support_badge_helpers.dart';

/// Annotations-pattern support ticket card built with [AsodyaWorkspaceCard]
/// featuring hover highlight, sharp `0px` left accent stripe (`AS3.RULE.02`),
/// status & app badges, priority/category tags, and ICT timestamp.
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
    final String title =
        ticket.subject ?? 'Support Ticket #${shortTicketId(ticket.id)}';
    final int unread = ticket.unreadStaffMessageCount;
    final Color stripeColor = selected
        ? ext.colors.brandPurple
        : accentColorForTicketStatus(ticket.status, ext.colors);
    final String? timestamp =
        (ticket.updatedAt ?? ticket.createdAt) != null
            ? formatTicketTimestampIct(ticket.updatedAt ?? ticket.createdAt)
            : null;

    return Semantics(
      label: '$title, ${ticket.status.label}, $appName',
      child: AsodyaWorkspaceCard(
        maxWidth: null,
        selected: selected,
        title: title,
        subtitle: timestamp != null
            ? '$appName | #${shortTicketId(ticket.id)} | $timestamp'
            : '$appName | #${shortTicketId(ticket.id)}',
        accentEdge: AsodyaAccentEdge.left,
        accentColor: stripeColor,
        onTap: onTap,
        statusBadge: AsodyaBadge(
          label: ticket.status.label,
          tone: toneForTicketStatus(ticket.status),
          showDot: true,
        ),
        trailing:
            unread > 0
                ? AsodyaBadge(
                    label: '$unread new',
                    tone: AsodyaBadgeTone.info,
                    showDot: true,
                  )
                : null,
        metadata: <Widget>[
          AsodyaBadge(
            label: appName,
            tone: AsodyaBadgeTone.neutral,
            leading:
                appId != null
                    ? AsodyaLogo(appId, size: 12)
                    : AsodyaIcon(
                        AsodyaIcons.apps,
                        size: 12,
                        color: ext.colors.inkMuted,
                      ),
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
    );
  }
}
