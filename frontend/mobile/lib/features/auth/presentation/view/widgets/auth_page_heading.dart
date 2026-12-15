import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

class AuthPageHeading extends StatelessWidget {
  const AuthPageHeading({
    required this.title,
    required this.subtitle,
    this.compact = false,
    this.titleFontSize,
    this.titleLineHeight,
    this.subtitleSpacing,
    this.subtitleFontSize,
    this.subtitleLineHeight,
    super.key,
  });

  final String title;
  final String subtitle;
  final bool compact;
  final double? titleFontSize;
  final double? titleLineHeight;
  final double? subtitleSpacing;
  final double? subtitleFontSize;
  final double? subtitleLineHeight;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Column(
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: AppTextStyles.screenTitle.copyWith(
            color: AppColors.navyDeep,
            fontSize:
                titleFontSize ??
                (width * (compact ? 0.067 : 0.072))
                    .clamp(21, compact ? 26 : 29)
                    .toDouble(),
            height: titleLineHeight ?? (compact ? 1.35 : 1.14),
          ),
        ),
        SizedBox(height: subtitleSpacing ?? (compact ? 7 : 10)),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: AppTextStyles.subtitle.copyWith(
            fontSize: subtitleFontSize,
            height: subtitleLineHeight,
          ),
        ),
      ],
    );
  }
}
