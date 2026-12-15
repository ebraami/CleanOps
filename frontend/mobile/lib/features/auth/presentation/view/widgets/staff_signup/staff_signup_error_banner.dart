import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class StaffSignupErrorBanner extends StatelessWidget {
  const StaffSignupErrorBanner({
    required this.message,
    this.isWarning = false,
    super.key,
  });

  final String? message;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    if (message == null || message!.isEmpty) {
      return const SizedBox.shrink();
    }

    final background = isWarning ? AppColors.amberFill : AppColors.errorFill;

    final foreground = isWarning ? AppColors.amberTitle : AppColors.errorTitle;

    final border = isWarning ? AppColors.amberStroke : AppColors.error;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isWarning ? Icons.warning_amber_rounded : Icons.error_outline,
            color: foreground,
            size: 21,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message!,
              style: TextStyle(
                color: foreground,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
