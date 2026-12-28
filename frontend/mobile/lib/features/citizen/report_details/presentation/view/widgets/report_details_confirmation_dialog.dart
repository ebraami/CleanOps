import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

class ReportDetailsConfirmationDialog extends StatelessWidget {
  const ReportDetailsConfirmationDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.isDestructive,
    required this.isLoading,
    required this.loadingLabel,
    required this.onConfirm,
    required this.onCancel,
    this.supportingText,
    this.errorMessage,
    super.key,
  });

  final String title;
  final String message;
  final String? supportingText;
  final String confirmLabel;
  final String cancelLabel;
  final bool isDestructive;
  final bool isLoading;
  final String loadingLabel;
  final String? errorMessage;
  final VoidCallback? onConfirm;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final accent = isDestructive ? AppColors.error : AppColors.orange;
    final foreground = isDestructive ? AppColors.white : AppColors.navyDeep;
    final cancelColor = isLoading
        ? AppColors.muted.withValues(alpha: 0.55)
        : AppColors.navy;
    return PopScope(
      canPop: !isLoading,
      child: Dialog(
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
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isDestructive ? Icons.delete_outline : Icons.refresh,
                    color: isDestructive ? AppColors.error : AppColors.orangeText,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.modalTitle,
                ),
                const SizedBox(height: 10),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.modalBody,
                ),
                if (supportingText != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    supportingText!,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption,
                  ),
                ],
                if (errorMessage != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorMessage!,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.helperError,
                  ),
                ],
                const SizedBox(height: 26),
                SizedBox(
                  height: 50,
                  width: double.infinity,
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
                              SizedBox.square(
                                dimension: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: foreground,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                loadingLabel,
                                style: TextStyle(
                                  color: foreground,
                                  fontWeight: FontWeight.w600,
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
                  width: double.infinity,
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
                      style: AppTextStyles.secondaryButton.copyWith(
                        color: cancelColor,
                      ),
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
}
