import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

class PrimaryButtonLoadingContent extends StatelessWidget {
  const PrimaryButtonLoadingContent({this.label, this.indicator, super.key});

  final String? label;
  final Widget? indicator;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 20,
          height: 20,
          child:
              indicator ??
              const CircularProgressIndicator(
                strokeWidth: 2.2,
                color: AppColors.orange,
              ),
        ),
        if (label != null) ...[
          const SizedBox(width: 10),
          Text(label!, style: AppTextStyles.primaryButton),
        ],
      ],
    );
  }
}
