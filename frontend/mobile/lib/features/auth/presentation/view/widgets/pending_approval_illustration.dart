import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class PendingApprovalIllustration extends StatelessWidget {
  const PendingApprovalIllustration({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 144,
    height: 144,
    decoration: const BoxDecoration(
      color: Color(0xFFFFE9D5),
      shape: BoxShape.circle,
    ),
    child: Center(
      child: Container(
        width: 112,
        height: 112,
        decoration: const BoxDecoration(
          color: Color(0xFFFFD3A9),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.orange,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.orange.withValues(alpha: .3),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.hourglass_empty_rounded,
              color: AppColors.white,
              size: 38,
            ),
          ),
        ),
      ),
    ),
  );
}
