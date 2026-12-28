import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

class ConfirmModalActions extends StatelessWidget {
  const ConfirmModalActions({
    required this.confirmLabel,
    required this.cancelLabel,
    required this.isLoading,
    required this.loadingLabel,
    required this.onConfirm,
    required this.onCancel,
    this.isDestructive = true,
    super.key,
  });

  final String confirmLabel;
  final String cancelLabel;
  final bool isDestructive;
  final bool isLoading;
  final String loadingLabel;
  final VoidCallback? onConfirm;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final accent = isDestructive ? AppColors.error : AppColors.orange;
    final foreground = isDestructive ? AppColors.white : AppColors.navyDeep;
    final cancelColor = isLoading
        ? AppColors.muted.withValues(alpha: 0.55)
        : AppColors.navy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 50,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: foreground,
              disabledBackgroundColor: accent.withValues(alpha: 0.78),
              disabledForegroundColor: foreground,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(25),
              ),
            ),
            onPressed: isLoading ? null : onConfirm,
            child: isLoading
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: foreground,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        loadingLabel,
                        style: AppTextStyles.secondaryButton.copyWith(
                          color: foreground,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  )
                : Text(
                    confirmLabel,
                    style: AppTextStyles.secondaryButton.copyWith(
                      color: foreground,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 50,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: cancelColor,
              disabledForegroundColor: cancelColor,
              side: BorderSide(
                color: isLoading
                    ? AppColors.border.withValues(alpha: 0.6)
                    : AppColors.border,
                width: 1.5,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(25),
              ),
            ),
            onPressed: isLoading ? null : onCancel,
            child: Text(
              cancelLabel,
              style: AppTextStyles.secondaryButton.copyWith(color: cancelColor),
            ),
          ),
        ),
      ],
    );
  }
}
