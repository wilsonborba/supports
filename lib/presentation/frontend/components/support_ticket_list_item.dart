import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/i18n/supports_strings.dart';
import '../../../domain/models/support_ticket.dart';
import '../handlers/support_app_catalog.dart';
import 'support_badge_helpers.dart';

/// Cardless support ticket list row built on [AsodyaHairlineRow] following
/// `AS3.LAWS.v1`: `1px` hairline separators on the L0 canvas and a sharp `3px`
/// left accent stripe shown strictly when [selected] is `true`.
class SupportTicketListItem extends StatelessWidget {
  const SupportTicketListItem({
    super.key,
    required this.ticket,
    required this.selected,
    required this.onTap,
    this.showBottomDivider = true,
    this.strings,
  });

  final SupportTicket ticket;
  final bool selected;
  final VoidCallback onTap;
  final bool showBottomDivider;
  final SupportsStrings? strings;

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final SupportsStrings s =
        strings ?? SupportsStrings.of(SupportsLanguage.en);
    final AsodyaAppId? appId = SupportAppCatalog.resolveAppId(ticket.sourceApp);
    final String appName = SupportAppCatalog.displayNameForSlug(
      ticket.sourceApp,
    );
    final String title =
        ticket.subject ?? 'Support Ticket #${shortTicketId(ticket.id)}';
    final int unread = ticket.unreadStaffMessageCount;
    final String statusText = s.statusLabel(ticket.status.apiValue);
    final String? timestamp = (ticket.updatedAt ?? ticket.createdAt) != null
        ? formatTicketTimestampIct(ticket.updatedAt ?? ticket.createdAt)
        : null;

    return Semantics(
      label: '$title, $statusText, $appName',
      child: AsodyaHairlineRow(
        selected: selected,
        selectedAccentColor: ext.colors.brandPurple,
        showBottomDivider: showBottomDivider,
        title: title,
        subtitle: timestamp != null
            ? '$appName | #${shortTicketId(ticket.id)} | $timestamp'
            : '$appName | #${shortTicketId(ticket.id)}',
        onTap: onTap,
        statusBadge: AsodyaBadge(
          label: statusText,
          tone: toneForTicketStatus(ticket.status),
          showDot: true,
        ),
        trailing: unread > 0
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
            leading: appId != null
                ? AsodyaLogo(appId, size: 12)
                : AsodyaIcon(
                    AsodyaIcons.apps,
                    size: 12,
                    color: ext.colors.inkMuted,
                  ),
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
        ],
      ),
    );
  }
}
