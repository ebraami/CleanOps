import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_badge.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_offline_map.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_report_image.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_surface.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_time.dart';
import 'package:clean_ops/features/ops/shared/presentation/utils/report_address.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';

class ReportOverview extends StatelessWidget {
  const ReportOverview({required this.report, required this.area, super.key});
  final SharedReport report;
  final SharedArea area;

  @override
  Widget build(BuildContext context) => DashboardSurface(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            children: [
              DashboardReportImage(
                source: report.beforePhotoUrl,
                height: 190,
                width: double.infinity,
              ),
              Positioned(
                top: 10,
                left: 10,
                child: DashboardBadge.status(report.status),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.location_on_outlined,
              size: 18,
              color: AppColors.orange,
            ),
            const SizedBox(width: 6),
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
                  Text(
                    '${report.location.areaName}${area.zoneCode == null ? '' : ' · ${area.zoneCode}'}',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        DashboardOfflineMap(
          latitude: report.location.latitude,
          longitude: report.location.longitude,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(Icons.schedule, size: 16, color: AppColors.muted),
            const SizedBox(width: 6),
            Flexible(
              child: DashboardRelativeTime(timestamp: report.createdAt, prefix: 'Reported '),
            ),
          ],
        ),
      ],
    ),
  );
}
