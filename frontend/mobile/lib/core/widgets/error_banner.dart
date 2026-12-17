import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/errors/auth_banner_content.dart';
import 'package:clean_ops/core/errors/auth_notice_type.dart';
import 'package:clean_ops/core/widgets/error_banner_icon.dart';
import 'package:clean_ops/core/widgets/error_banner_text.dart';
import 'package:flutter/material.dart';

class ErrorBanner extends StatelessWidget {
  const ErrorBanner({
    required this.title,
    required this.message,
    this.type = AuthNoticeType.error,
    super.key,
  });

  factory ErrorBanner.fromContent(AuthBannerContent content, {Key? key}) =>
      ErrorBanner(
        key: key,
        title: content.title,
        message: content.message,
        type: content.type,
      );

  final String title;
  final String message;
  final AuthNoticeType type;

  @override
  Widget build(BuildContext context) {
    final isWarning = type == AuthNoticeType.warning;
    final fillColor = isWarning ? AppColors.amberFill : AppColors.errorFill;
    final strokeColor = isWarning ? AppColors.amberStroke : AppColors.error;
    final titleColor = isWarning ? AppColors.amberTitle : AppColors.errorTitle;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: fillColor,
        border: Border.all(color: strokeColor, width: 1.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ErrorBannerIcon(isWarning: isWarning),
          const SizedBox(width: 12),
          Expanded(
            child: ErrorBannerText(
              title: title,
              message: message,
              titleColor: titleColor,
            ),
          ),
        ],
      ),
    );
  }
}
