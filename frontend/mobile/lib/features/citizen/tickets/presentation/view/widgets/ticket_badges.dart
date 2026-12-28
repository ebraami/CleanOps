import 'package:clean_ops/features/citizen/tickets/data/models/citizen_ticket.dart';
import 'package:clean_ops/shared/domain/models/ticket_enums.dart';
import 'package:clean_ops/shared/presentation/widgets/tickets/ticket_badges.dart';
import 'package:flutter/material.dart';

class TicketStatusBadge extends StatelessWidget {
  const TicketStatusBadge({required this.status, super.key});

  final CitizenTicketStatus status;

  @override
  Widget build(BuildContext context) => SharedTicketStatusBadge(
    status: TicketStatus.fromWireValue(status.label),
  );
}

class TicketTypeBadge extends StatelessWidget {
  const TicketTypeBadge({required this.type, super.key});

  final CitizenTicketType type;

  @override
  Widget build(BuildContext context) => SharedTicketTypeBadge(
    type: TicketType.fromWireValue(type.label),
  );
}
