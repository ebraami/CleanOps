import 'package:clean_ops/features/company/data/models/company_ticket.dart';
import 'package:clean_ops/shared/domain/models/ticket_enums.dart';
import 'package:clean_ops/shared/presentation/widgets/tickets/ticket_badges.dart';
import 'package:flutter/material.dart';

class CompanyTicketBadges extends StatelessWidget {
  const CompanyTicketBadges({super.key, required this.ticket});

  final CompanyTicket ticket;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 6,
    children: [
      SharedTicketTypeBadge(type: TicketType.fromWireValue(ticket.type.value)),
      SharedTicketStatusBadge(
        status: TicketStatus.fromWireValue(ticket.status.value),
      ),
    ],
  );
}
