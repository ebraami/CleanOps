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
import 'package:flutter/services.dart';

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
        if (report.description?.trim().isNotEmpty == true) ...[
          const SizedBox(height: 10),
          Text(
            report.description!.trim(),
            style: AppTextStyles.subtitle,
          ),
        ],
        const SizedBox(height: 12),
        DashboardOfflineMap(
          latitude: report.location.latitude,
          longitude: report.location.longitude,
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () async {
              final url =
                  'https://www.google.com/maps/search/?api=1&query=${report.location.latitude},${report.location.longitude}';
              await Clipboard.setData(ClipboardData(text: url));
              if (!context.mounted) return;
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                const SnackBar(
                  content: Text('Google Maps link copied.'),
                ),
              );
            },
            icon: const Icon(Icons.directions_outlined, size: 18),
            label: const Text('Copy Google Maps Link'),
          ),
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
