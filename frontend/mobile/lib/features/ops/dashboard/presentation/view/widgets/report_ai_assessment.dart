import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_badge.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_surface.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';

class ReportAiAssessment extends StatelessWidget {
  const ReportAiAssessment({required this.report, super.key});
  final SharedReport report;

  @override
  Widget build(BuildContext context) {
    if (report.status == ReportStatus.pendingAi) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.amberFill,
          border: Border.all(color: AppColors.amberStroke),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: AppColors.amberTitle,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AI analysis unavailable',
                    style: AppTextStyles.inputText.copyWith(
                      color: AppColors.amberTitle,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'You can still retry the analysis or dispatch the report manually.',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    String humanize(String raw) => raw
        .split('_')
        .where((p) => p.isNotEmpty)
        .map((p) => '${p[0].toUpperCase()}${p.substring(1).toLowerCase()}')
        .join(' ');
    return DashboardSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('AI Assessment', style: AppTextStyles.secondaryButton),
          const SizedBox(height: 10),
          _row('Category', report.category),
          _row(
            'Severity',
            report.severityLevel == null
                ? null
                : '${humanize(report.severityLevel!.wireValue)}${report.severityScore == null ? '' : ' · ${report.severityScore!.toStringAsFixed(1)}'}',
          ),
          _row(
            'Priority',
            report.priority == null ? null : humanize(report.priority!.wireValue),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String? value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(child: Text(label, style: AppTextStyles.caption)),
        Flexible(
          child: DashboardBadge(
            label: value ?? 'Unavailable',
            foreground: AppColors.textSecondary,
            background: AppColors.authGradientBottom,
            border: AppColors.border,
          ),
        ),
      ],
    ),
  );
}
