import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

class TicketDeleteDialog extends StatelessWidget {
  const TicketDeleteDialog({super.key});

  static Future<bool?> show(BuildContext context) => showDialog<bool>(
    context: context,
    barrierColor: AppColors.modalOverlay,
    builder: (_) => const TicketDeleteDialog(),
  );

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: AppColors.surface,
    elevation: 16,
    insetPadding: const EdgeInsets.symmetric(horizontal: 32),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 326,
        maxHeight: MediaQuery.sizeOf(context).height * .8,
      ),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: AppColors.errorFill,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.delete_outline,
                  color: AppColors.error,
                  size: 28,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Delete this ticket?',
                textAlign: TextAlign.center,
                style: AppTextStyles.modalTitle,
              ),
              const SizedBox(height: 10),
              Text(
                'Your ticket will be cancelled. You can only delete a ticket while it is still OPEN.',
                textAlign: TextAlign.center,
                style: AppTextStyles.modalBody,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: AppColors.white,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    'Delete Ticket',
                    style: AppTextStyles.secondaryButton.copyWith(
                      color: AppColors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.navy,
                    side: const BorderSide(color: AppColors.border, width: 1.5),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    'Keep Ticket',
                    style: AppTextStyles.secondaryButton,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
