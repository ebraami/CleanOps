import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_badge.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_report_image.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_surface.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_time.dart';
import 'package:clean_ops/features/ops/shared/presentation/utils/report_address.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';

class DashboardReportCard extends StatelessWidget {
  const DashboardReportCard({
    required this.report,
    required this.onTap,
    super.key,
  });
  final SharedReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: DashboardSurface(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: DashboardReportImage(
                    source: report.beforePhotoUrl,
                    width: 80,
                    height: 80,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reportAddress(report),
                        style: AppTextStyles.inputText.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      DashboardRelativeTime(timestamp: report.createdAt),
                      const SizedBox(height: 6),
                      DashboardBadge.status(report.status),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (report.category != null ||
                    report.status == ReportStatus.pendingAi)
                  DashboardBadge(
                    label: report.category ?? 'Pending AI',
                    foreground: AppColors.textSecondary,
                    background: AppColors.authGradientBottom,
                    border: AppColors.border,
                  ),
                if (report.severityLevel != null &&
                    report.severityScore != null)
                  DashboardBadge.severity(report.severityLevel!, report.severityScore!),
                if (report.priority != null)
                  DashboardBadge.priority(report.priority!),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
