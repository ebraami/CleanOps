import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/widgets/primary_button_loading_content.dart';
import 'package:flutter/material.dart';

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.loadingLabel,
    this.loadingIndicator,
    this.height = 58,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final String? loadingLabel;
  final Widget? loadingIndicator;
  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !isLoading;
    final borderRadius = BorderRadius.circular(height / 2);

    return Opacity(
      opacity: !enabled && !isLoading ? 0.45 : 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: enabled || isLoading
              ? const [
                  BoxShadow(
                    color: AppColors.orangeGlow,
                    blurRadius: 7,
                    offset: Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height, minWidth: double.infinity),
          child: OutlinedButton(
            onPressed: isLoading ? null : onPressed,
            style: OutlinedButton.styleFrom(
              backgroundColor: AppColors.surface,
              foregroundColor: AppColors.navyDeep,
              disabledForegroundColor: AppColors.navyDeep,
              side: const BorderSide(color: AppColors.orange, width: 2),
              shape: RoundedRectangleBorder(borderRadius: borderRadius),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            child: isLoading
                ? PrimaryButtonLoadingContent(
                    label: loadingLabel,
                    indicator: loadingIndicator,
                  )
                : Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.primaryButton,
                  ),
          ),
        ),
      ),
    );
  }
}
