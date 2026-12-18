import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

class TicketEmptyState extends StatelessWidget {
  const TicketEmptyState({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    constraints: const BoxConstraints(minHeight: 220),
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: AppColors.surface,
      border: Border.all(color: AppColors.inputBorder),
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [
        BoxShadow(
          color: AppColors.shadow,
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: const BoxDecoration(
            color: Color(0xFFF1EEF9),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.confirmation_num_outlined,
            color: Color(0xFF8B5CF6),
            size: 32,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'No tickets yet',
          textAlign: TextAlign.center,
          style: AppTextStyles.inputText.copyWith(
            color: AppColors.navy,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Need help? Tap + New Ticket.',
          textAlign: TextAlign.center,
          style: AppTextStyles.caption.copyWith(fontSize: 13.5),
        ),
      ],
    ),
  );
}
