import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class PasswordResetNoticeBanner extends StatelessWidget {
  const PasswordResetNoticeBanner({
    required this.message,
    this.isWarning = false,
    this.isInfo = false,
    this.isSuccess = false,
    super.key,
  });

  final String message;
  final bool isWarning;
  final bool isInfo;
  final bool isSuccess;

  @override
  Widget build(BuildContext context) {
    final background = isSuccess
        ? AppColors.successFill
        : (isInfo
              ? AppColors.sky
              : (isWarning ? AppColors.amberFill : AppColors.errorFill));
    final border = isSuccess
        ? AppColors.success
        : (isInfo
              ? const Color(0xFF9ACCF2)
              : (isWarning ? AppColors.amberStroke : AppColors.error));
    final foreground = isSuccess
        ? AppColors.successTitle
        : (isInfo
              ? AppColors.navy
              : (isWarning ? AppColors.amberTitle : AppColors.errorTitle));
    final icon = isSuccess
        ? Icons.check_circle_outline_rounded
        : (isInfo
              ? Icons.mark_email_read_outlined
              : (isWarning
                    ? Icons.timer_outlined
                    : Icons.error_outline_rounded));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: foreground),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: foreground,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
