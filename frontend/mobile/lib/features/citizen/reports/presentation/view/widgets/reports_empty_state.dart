import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class ReportsEmptyState extends StatelessWidget {
  const ReportsEmptyState({
    required this.filter,
    required this.onClear,
    required this.onCreate,
    super.key,
  });

  final CitizenReportStatus? filter;
  final VoidCallback onClear;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 200),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      border: Border.all(color: AppColors.inputBorder),
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [
        BoxShadow(
          color: AppColors.shadow,
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 64,
          height: 64,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.orange.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: SvgPicture.asset(
            'assets/images/figma/citizen_nav_reports.svg',
            width: 32,
            height: 32,
            colorFilter: const ColorFilter.mode(
              AppColors.orange,
              BlendMode.srcIn,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          filter == null
              ? 'No reports yet'
              : 'No ${filter!.displayLabel} reports',
          textAlign: TextAlign.center,
          style: AppTextStyles.badge.copyWith(
            fontSize: 15,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          filter == null
              ? 'Create your first report to get started.'
              : 'Reports with this status will show up here.',
          textAlign: TextAlign.center,
          style: AppTextStyles.caption.copyWith(
            fontSize: 13.5,
            fontWeight: FontWeight.w400,
          ),
        ),
        const SizedBox(height: 4),
        TextButton(
          onPressed: filter == null ? onCreate : onClear,
          style: TextButton.styleFrom(foregroundColor: AppColors.orange),
          child: Text(
            filter == null ? 'Create report' : 'Clear filter',
            style: AppTextStyles.caption.copyWith(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.orange,
            ),
          ),
        ),
      ],
    ),
  );
}
