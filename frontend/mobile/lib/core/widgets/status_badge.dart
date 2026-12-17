import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/widgets/status_badge_tone.dart';
import 'package:flutter/material.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    required this.label,
    this.tone = StatusBadgeTone.neutral,
    this.preserveLabel = false,
    super.key,
  });

  final String label;
  final StatusBadgeTone tone;
  final bool preserveLabel;

  @override
  Widget build(BuildContext context) {
    final (bg, border, text) = switch (tone) {
      StatusBadgeTone.orange => (
        AppColors.orangeBadgeFill,
        AppColors.orange,
        AppColors.orangeBadgeText,
      ),
      StatusBadgeTone.green => (
        AppColors.successFill,
        AppColors.success,
        AppColors.successTitle,
      ),
      StatusBadgeTone.amber => (
        AppColors.amberFill,
        AppColors.amberStroke,
        AppColors.amberTitle,
      ),
      StatusBadgeTone.red => (
        AppColors.errorFill,
        AppColors.error,
        AppColors.errorTitle,
      ),
      StatusBadgeTone.neutral => (
        const Color(0xFFE7EDF5),
        AppColors.border,
        AppColors.navy,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        preserveLabel ? label : label.replaceAll('_', ' '),
        style: AppTextStyles.badge.copyWith(color: text),
      ),
    );
  }
}
