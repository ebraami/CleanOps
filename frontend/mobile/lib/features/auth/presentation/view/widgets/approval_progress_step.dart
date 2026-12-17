import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class ApprovalProgressStep extends StatelessWidget {
  const ApprovalProgressStep({
    required this.label,
    this.completed = false,
    super.key,
  });

  final String label;
  final bool completed;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        completed ? Icons.check_circle : Icons.circle,
        color: completed ? AppColors.green : const Color(0xFFE6E9EE),
        size: 16,
      ),
      const SizedBox(width: 9),
      Expanded(
        child: Text(
          label,
          style: TextStyle(
            color: completed ? AppColors.navy : AppColors.authMuted,
            fontSize: 11,
            fontWeight: completed ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    ],
  );
}
