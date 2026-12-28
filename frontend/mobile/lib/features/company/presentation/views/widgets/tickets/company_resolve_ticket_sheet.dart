import 'package:clean_ops/features/company/data/models/company_ticket.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_tickets_cubit.dart';
import 'package:clean_ops/shared/presentation/widgets/tickets/ticket_resolve_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class CompanyResolveTicketSheet extends StatelessWidget {
  const CompanyResolveTicketSheet({super.key, required this.ticket});

  final CompanyTicket ticket;

  @override
  Widget build(BuildContext context) => SharedTicketResolveSheet(
    subject: ticket.subject,
    description: ticket.description,
    subtitle: 'Review the ticket details and provide a resolution note.',
    infoText: 'The citizen will see this resolution note.',
    onSubmit: (note) async {
      final cubit = context.read<CompanyTicketsCubit>();
      final ok = await cubit.resolveTicket(
        ticketId: ticket.id,
        resolutionNote: note,
      );
      if (ok) return null;
      return cubit.state.errorMessage ?? 'Could not resolve ticket.';
    },
  );
}
