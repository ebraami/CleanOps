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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 50,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor:
                  isDestructive ? AppColors.error : AppColors.orange,
              foregroundColor: AppColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(25),
              ),
            ),
            onPressed: isLoading ? null : onConfirm,
            child: isLoading
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        loadingLabel,
                        style: AppTextStyles.secondaryButton.copyWith(
                          color: AppColors.white,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  )
                : Text(
                    confirmLabel,
                    style: AppTextStyles.secondaryButton.copyWith(
                      color: AppColors.white,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 50,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.navy,
              side: const BorderSide(color: AppColors.border, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(25),
              ),
            ),
            onPressed: isLoading ? null : onCancel,
            child: Text(cancelLabel, style: AppTextStyles.secondaryButton),
          ),
        ),
      ],
    );
  }
}
