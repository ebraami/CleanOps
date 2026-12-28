import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/citizen/tickets/data/models/citizen_ticket.dart';
import 'package:clean_ops/shared/domain/models/ticket_enums.dart';
import 'package:clean_ops/shared/presentation/widgets/tickets/ticket_card.dart';
import 'package:flutter/material.dart';

class CitizenTicketCard extends StatelessWidget {
  const CitizenTicketCard({
    required this.ticket,
    required this.createdLabel,
    this.linkedReportTitle,
    this.onEdit,
    this.onDelete,
    this.onConfirmResolution,
    this.onReopenResolution,
    super.key,
  });

  final CitizenTicket ticket;
  final String createdLabel;
  final String? linkedReportTitle;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onConfirmResolution;
  final VoidCallback? onReopenResolution;

  @override
  Widget build(BuildContext context) {
    Widget? footer;
    if (ticket.canConfirmResolution) {
      footer = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: onConfirmResolution,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.orange,
                foregroundColor: AppColors.navyDeep,
                shape: const StadiumBorder(),
              ),
              child: Text(
                'Confirm Resolution',
                style: AppTextStyles.secondaryButton.copyWith(
                  fontSize: 14,
                  color: AppColors.navyDeep,
                ),
              ),
            ),
          ),
          if (onReopenResolution != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 44,
              child: OutlinedButton(
                onPressed: onReopenResolution,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.navy,
                  side: const BorderSide(color: AppColors.border, width: 1.5),
                  shape: const StadiumBorder(),
                ),
                child: const Text(
                  'Not Resolved / Reopen',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ],
      );
    } else if (ticket.canEdit) {
      footer = Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: onEdit,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.orangeText,
              minimumSize: const Size(48, 38),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: const Text('Edit'),
          ),
          TextButton(
            onPressed: onDelete,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.error,
              minimumSize: const Size(48, 38),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: const Text('Delete'),
          ),
        ],
      );
    }

    return SharedTicketCard(
      type: TicketType.fromWireValue(ticket.ticketType.label),
      status: TicketStatus.fromWireValue(ticket.status.label),
      subject: ticket.subject,
      description: ticket.description,
      linkedReportTitle: ticket.reportId == null
          ? null
          : (linkedReportTitle ?? 'Linked waste report'),
      resolutionNote: ticket.resolutionNote,
      timestampLabel: createdLabel,
      footer: footer,
    );
  }
}
