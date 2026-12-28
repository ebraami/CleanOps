import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/utils/format_utils.dart';
import 'package:clean_ops/features/company/data/models/company_ticket.dart';
import 'package:clean_ops/shared/domain/models/ticket_enums.dart';
import 'package:clean_ops/shared/presentation/widgets/tickets/ticket_card.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'company_linked_report_card.dart';

class CompanyTicketCard extends StatelessWidget {
  const CompanyTicketCard({
    super.key,
    required this.ticket,
    required this.onResolve,
  });

  final CompanyTicket ticket;
  final VoidCallback onResolve;

  @override
  Widget build(BuildContext context) {
    final canonicalStatus = TicketStatus.fromWireValue(ticket.status.value);
    final timestampLabel = switch (canonicalStatus) {
      TicketStatus.resolved || TicketStatus.closed => formatRelativeTime(
        ticket.resolvedAt ?? ticket.createdAt,
        prefix: canonicalStatus == TicketStatus.closed ? 'Closed' : 'Resolved',
      ),
      TicketStatus.escalated => formatRelativeTime(
        ticket.escalatedAt ?? ticket.createdAt,
        prefix: 'Escalated',
      ),
      _ => formatRelativeTime(ticket.createdAt, prefix: 'Created'),
    };

    return SharedTicketCard(
      type: TicketType.fromWireValue(ticket.type.value),
      status: canonicalStatus,
      subject: ticket.subject,
      description: ticket.description,
      linkedReportWidget: ticket.reportId != null
          ? CompanyLinkedReportCard(ticket: ticket)
          : null,
      resolutionNote: ticket.resolutionNote,
      timestampLabel: timestampLabel,
      footer: ticket.canResolve
          ? SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton(
                onPressed: onResolve,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.orange,
                  foregroundColor: AppColors.navyDeep,
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  'Resolve Ticket',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navyDeep,
                  ),
                ),
              ),
            )
          : null,
    );
  }
}
