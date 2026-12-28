import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/citizen/report_details/presentation/view/widgets/details_section_card.dart';
import 'package:clean_ops/features/citizen/report_details/presentation/view/widgets/report_status_pill.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_image.dart';
import 'package:flutter/material.dart';

class OriginalSubmissionCard extends StatelessWidget {
  const OriginalSubmissionCard({required this.report, super.key});

  final CitizenReport report;

  @override
  Widget build(BuildContext context) => DetailsSectionCard(
    title: 'Original Submission',
    icon: Icons.description_outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _photoPair(context),
        const SizedBox(height: 14),
        Text(
          MaterialLocalizations.of(context).formatMediumDate(report.createdAt),
          style: AppTextStyles.caption,
        ),
        if (report.address.trim().isNotEmpty) ...[
          const SizedBox(height: 12),
          _InfoRow(icon: Icons.location_on_outlined, text: report.address),
        ],
        if (_hasText(report.areaName)) ...[
          const SizedBox(height: 7),
          _InfoRow(icon: Icons.map_outlined, text: report.areaName!.trim()),
        ],
        if (_hasText(report.description)) ...[
          const SizedBox(height: 12),
          Text(report.description!.trim(), style: AppTextStyles.subtitle),
        ],
      ],
    ),
  );

  Widget _photoPair(BuildContext context) {
    final after = report.afterPhotoAsset?.trim();
    final hasDistinctAfter =
        report.status == CitizenReportStatus.resolved &&
        after != null &&
        after.isNotEmpty &&
        after != report.beforePhotoAsset;
    if (!hasDistinctAfter) {
      final isSameSource =
          after != null && after.isNotEmpty && after == report.beforePhotoAsset;
      return _ReportPhoto(
        asset: report.beforePhotoAsset,
        label: isSameSource ? 'Report photo' : 'BEFORE',
        height: 190,
        statusLabel: report.status.displayLabel.toUpperCase(),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxWidth < 320 ? 150.0 : 180.0;
        return Row(
          children: [
            Expanded(
              child: _ReportPhoto(
                asset: report.beforePhotoAsset,
                label: 'BEFORE',
                height: height,
                statusLabel: report.status.displayLabel.toUpperCase(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ReportPhoto(
                asset: after,
                label: 'AFTER',
                height: height,
                isAfter: true,
              ),
            ),
          ],
        );
      },
    );
  }

  static bool _hasText(String? value) =>
      value != null && value.trim().isNotEmpty;
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 17, color: AppColors.muted),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: AppTextStyles.subtitle)),
    ],
  );
}

class _ReportPhoto extends StatelessWidget {
  const _ReportPhoto({
    required this.asset,
    required this.label,
    required this.height,
    this.isAfter = false,
    this.statusLabel,
  });

  final String asset;
  final String label;
  final double height;
  final bool isAfter;
  final String? statusLabel;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CitizenImage(
            source: asset,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => const ColoredBox(
              color: Color(0xFFF0F2F5),
              child: Center(
                child: Icon(Icons.image_outlined, color: AppColors.muted),
              ),
            ),
          ),
          if (statusLabel != null)
            Positioned(
              top: 8,
              left: 8,
              right: 8,
              child: Align(
                alignment: Alignment.topLeft,
                child: ReportStatusPill(label: statusLabel!),
              ),
            ),
          Positioned(
            left: 8,
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isAfter ? AppColors.success : AppColors.navy,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isAfter) ...[
                    const Icon(
                      Icons.check_circle,
                      size: 13,
                      color: AppColors.white,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    label,
                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
