import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class ErrorBannerText extends StatelessWidget {
  const ErrorBannerText({
    required this.title,
    required this.message,
    required this.titleColor,
    super.key,
  });

  final String title;
  final String message;
  final Color titleColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: titleColor,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          message,
          style: const TextStyle(
            color: AppColors.navy,
            fontSize: 12.5,
            height: 1.35,
          ),
        ),
      ],
    );
  }
}
