import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/approval_progress_step.dart';
import 'package:flutter/material.dart';

class ApprovalProgressCard extends StatelessWidget {
  const ApprovalProgressCard({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(20),
      boxShadow: const [
        BoxShadow(
          color: Color(0x14213858),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'What happens next',
          style: TextStyle(
            color: AppColors.navy,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        SizedBox(height: 12),
        ApprovalProgressStep(label: 'Application received', completed: true),
        SizedBox(height: 9),
        ApprovalProgressStep(label: 'Under review by CleanOps'),
        SizedBox(height: 9),
        ApprovalProgressStep(label: 'Approved: you can log in'),
      ],
    ),
  );
}
