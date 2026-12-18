import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/widgets/status_badge.dart';
import 'package:clean_ops/core/widgets/status_badge_tone.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class RecentReportCard extends StatelessWidget {
  const RecentReportCard({
    required this.report,
    required this.onTap,
    super.key,
  });
  final CitizenReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 88),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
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
        child: Row(
          children: [
            _ReportThumbnail(report: report),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    report.displayTitle,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.navy,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(report.createdLabel, style: AppTextStyles.caption),
                  const SizedBox(height: 5),
                  ReportStatusBadge(status: report.status),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class ReportStatusBadge extends StatelessWidget {
  const ReportStatusBadge({required this.status, super.key});
  final CitizenReportStatus status;

  @override
  Widget build(BuildContext context) {
    final tone = switch (status) {
      CitizenReportStatus.submitted ||
      CitizenReportStatus.pendingAi => StatusBadgeTone.amber,
      CitizenReportStatus.inProgress => StatusBadgeTone.orange,
      CitizenReportStatus.resolved => StatusBadgeTone.green,
      CitizenReportStatus.cancelled ||
      CitizenReportStatus.unknown => StatusBadgeTone.neutral,
      _ => null,
    };
    if (tone != null) {
      return StatusBadge(label: status.label, tone: tone, preserveLabel: true);
    }
    // The shared badge has no blue, indigo or coral tones. These colors follow the Citizen spec.
    final (background, border, foreground) = switch (status) {
      CitizenReportStatus.analyzed || CitizenReportStatus.assigned => (
        const Color(0xFFE8F1FD),
        const Color(0xFF3B82F6),
        const Color(0xFF1D4E9E),
      ),
      CitizenReportStatus.pendingReview => (
        const Color(0xFFEEEDFD),
        const Color(0xFF6366F1),
        const Color(0xFF3C3FA8),
      ),
      CitizenReportStatus.reopened => (
        const Color(0xFFFDEEEA),
        const Color(0xFFF0705A),
        const Color(0xFFA63A27),
      ),
      _ => (AppColors.surface, AppColors.border, AppColors.navy),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status.label,
        style: AppTextStyles.badge.copyWith(color: foreground),
      ),
    );
  }
}

class _ReportThumbnail extends StatelessWidget {
  const _ReportThumbnail({required this.report});
  final CitizenReport report;

  @override
  Widget build(BuildContext context) {
    final after = report.afterPhotoAsset;
    if (report.status == CitizenReportStatus.resolved && after != null) {
      return SizedBox(
        width: 92,
        height: 52,
        child: Row(
          children: [
            _PhotoTile(
              asset: report.beforePhotoAsset,
              width: 44,
              tag: 'BEFORE',
            ),
            const SizedBox(width: 4),
            _PhotoTile(
              asset: after,
              width: 44,
              tag: 'AFTER',
              cropAfter: true,
              statusIcon: 'assets/images/figma/citizen_status_resolved.svg',
            ),
          ],
        ),
      );
    }
    final icon = switch (report.status) {
      CitizenReportStatus.analyzed =>
        'assets/images/figma/citizen_status_analyzed.svg',
      CitizenReportStatus.inProgress =>
        'assets/images/figma/citizen_status_in_progress.svg',
      CitizenReportStatus.resolved =>
        'assets/images/figma/citizen_status_resolved.svg',
      _ => null,
    };
    return _PhotoTile(
      asset: report.beforePhotoAsset,
      width: 52,
      statusIcon: icon,
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.asset,
    required this.width,
    this.tag,
    this.cropAfter = false,
    this.statusIcon,
  });
  final String asset;
  final double width;
  final String? tag;
  final bool cropAfter;
  final String? statusIcon;

  @override
  Widget build(BuildContext context) {
    // The supplied Figma images contain before and after halves side by side.
    final imageWidth = width * 2.1008;
    final chipSize =
        statusIcon == 'assets/images/figma/citizen_status_resolved.svg'
        ? 16.0
        : 18.0;
    final cacheWidth = (imageWidth * MediaQuery.devicePixelRatioOf(context))
        .ceil()
        .clamp(1, 1536);
    final iconFill = switch (statusIcon) {
      'assets/images/figma/citizen_status_analyzed.svg' => const Color(
        0xFFE8F1FD,
      ),
      'assets/images/figma/citizen_status_in_progress.svg' =>
        AppColors.orangeBadgeFill,
      _ => AppColors.successFill,
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: width,
        height: 52,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (CitizenImage.isNetworkUrl(asset))
              Positioned.fill(
                child: CitizenImage(
                  source: asset,
                  fit: BoxFit.cover,
                  cacheWidth: cacheWidth,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, _, _) => const ColoredBox(
                    color: AppColors.inputBorder,
                    child: Icon(Icons.image_outlined, color: AppColors.muted),
                  ),
                ),
              )
            else
              Positioned(
                left: cropAfter ? -width * 1.0758 : -width * 0.0252,
                top: tag == null ? -52 * 0.109 : 0,
                child: Image.asset(
                  asset,
                  width: imageWidth,
                  height: imageWidth / 1.7778,
                  fit: BoxFit.cover,
                  cacheWidth: cacheWidth,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, _, _) => const ColoredBox(
                    color: AppColors.inputBorder,
                    child: Icon(Icons.image_outlined, color: AppColors.muted),
                  ),
                ),
              ),
            if (tag != null)
              Positioned(
                top: 3,
                left: 3,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: tag == 'AFTER' ? AppColors.success : AppColors.navy,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    tag!,
                    style: AppTextStyles.badge.copyWith(
                      color: AppColors.surface,
                      fontSize: 6.5,
                    ),
                  ),
                ),
              ),
            if (statusIcon != null)
              Positioned(
                right: 2,
                bottom: 2,
                child: Container(
                  width: chipSize,
                  height: chipSize,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: tag == 'AFTER' ? AppColors.success : iconFill,
                    border: Border.all(color: AppColors.surface, width: 1.2),
                    borderRadius: BorderRadius.circular(chipSize / 2),
                  ),
                  child: SvgPicture.asset(statusIcon!, width: 10, height: 10),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
