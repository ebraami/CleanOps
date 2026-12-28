import 'package:clean_ops/core/widgets/confirm_modal.dart';
import 'package:flutter/material.dart';

class TicketDeleteDialog extends StatelessWidget {
  const TicketDeleteDialog({super.key});

  static Future<bool?> show(BuildContext context) => ConfirmModal.show(
    context,
    title: 'Delete this ticket?',
    message:
        'Your ticket will be cancelled. You can only delete a ticket while it is still OPEN.',
    confirmLabel: 'Delete Ticket',
    cancelLabel: 'Keep Ticket',
    isDestructive: true,
  );

  @override
  Widget build(BuildContext context) => ConfirmModal(
    title: 'Delete this ticket?',
    message:
        'Your ticket will be cancelled. You can only delete a ticket while it is still OPEN.',
    confirmLabel: 'Delete Ticket',
    cancelLabel: 'Keep Ticket',
    isDestructive: true,
    onConfirm: () => Navigator.of(context).pop(true),
  );
}
