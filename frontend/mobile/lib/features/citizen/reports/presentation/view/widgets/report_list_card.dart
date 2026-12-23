import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class ReportListCard extends StatelessWidget {
  const ReportListCard({required this.report, required this.onTap, super.key});

  final CitizenReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final paired =
        report.status == CitizenReportStatus.resolved &&
        (report.afterPhotoAsset?.trim().isNotEmpty ?? false);
    final category = report.categoryName?.trim();
    final severity = report.severityLevel?.trim();
    final priority = report.priority?.trim();
    final hasMetadata =
        (category?.isNotEmpty ?? false) ||
        (severity?.isNotEmpty ?? false) ||
        (priority?.isNotEmpty ?? false);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.inputBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 132),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (paired) ...[
                        _ReportPhoto(
                          asset: report.beforePhotoAsset,
                          tag: 'BEFORE',
                        ),
                        const SizedBox(width: 4),
                        _ReportPhoto(
                          asset: report.afterPhotoAsset!,
                          tag: 'AFTER',
                        ),
                      ] else
                        _ReportPhoto(
                          asset: report.beforePhotoAsset,
                          status: report.status,
                        ),
                      SizedBox(width: paired ? 8 : 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              report.displayTitle,
                              style: AppTextStyles.caption.copyWith(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.navy,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              report.createdLabel,
                              style: AppTextStyles.caption,
                            ),
                            const SizedBox(height: 6),
                            _ReportStatusLabel(status: report.status),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (report.status == CitizenReportStatus.pendingAi ||
                      hasMetadata) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (report.status == CitizenReportStatus.pendingAi)
                          _ReportLabel(
                            label: 'Pending AI Analysis',
                            background: const Color(0xFFEEF2F8),
                            foreground: AppColors.textSecondary,
                            icon: const Icon(
                              Icons.schedule,
                              size: 12,
                              color: AppColors.textSecondary,
                            ),
                            bold: false,
                          ),
                        if (category != null && category.isNotEmpty)
                          _ReportLabel(
                            label: category,
                            background: const Color(0xFFEEF2F8),
                            foreground: AppColors.navy,
                            bold: false,
                          ),
                        if (severity != null && severity.isNotEmpty)
                          _MetadataLabel(label: severity, severity: true),
                        if (priority != null && priority.isNotEmpty)
                          _MetadataLabel(label: priority, severity: false),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReportStatusLabel extends StatelessWidget {
  const _ReportStatusLabel({required this.status});

  final CitizenReportStatus status;

  @override
  Widget build(BuildContext context) {
    final (background, border, foreground) = switch (status) {
      CitizenReportStatus.submitted || CitizenReportStatus.pendingAi => (
        AppColors.amberFill,
        AppColors.amberStroke,
        AppColors.amberTitle,
      ),
      CitizenReportStatus.analyzed || CitizenReportStatus.assigned => (
        const Color(0xFFE8F1FD),
        const Color(0xFF3B82F6),
        const Color(0xFF1D4E9E),
      ),
      CitizenReportStatus.inProgress => (
        AppColors.orangeBadgeFill,
        AppColors.orange,
        AppColors.orangeBadgeText,
      ),
      CitizenReportStatus.pendingReview => (
        const Color(0xFFEEEDFD),
        const Color(0xFF6366F1),
        const Color(0xFF3C3FA8),
      ),
      CitizenReportStatus.resolved => (
        AppColors.successFill,
        AppColors.success,
        AppColors.successTitle,
      ),
      CitizenReportStatus.reopened => (
        const Color(0xFFFDEEEA),
        const Color(0xFFF0705A),
        const Color(0xFFA63A27),
      ),
      CitizenReportStatus.cancelled || CitizenReportStatus.unknown => (
        const Color(0xFFF0F2F5),
        const Color(0xFFA0A7B4),
        AppColors.textSecondary,
      ),
    };
    // Unknown values use the neutral cancelled palette.
    return _ReportLabel(
      label: status.label,
      background: background,
      border: border,
      foreground: foreground,
      verticalPadding: 5,
    );
  }
}

class _MetadataLabel extends StatelessWidget {
  const _MetadataLabel({required this.label, required this.severity});

  final String label;
  final bool severity;

  @override
  Widget build(BuildContext context) {
    final value = label.toUpperCase();
    final (fill, border, foreground) = switch ((severity, value)) {
      (false, 'LOW') => (
        AppColors.surface,
        const Color(0xFFA0A7B4),
        AppColors.textSecondary,
      ),
      (_, 'LOW') => (
        AppColors.successFill,
        AppColors.success,
        AppColors.successTitle,
      ),
      (_, 'MEDIUM') => (
        const Color(0xFFFFF8DB),
        const Color(0xFFE0B400),
        const Color(0xFF6B5500),
      ),
      (_, 'HIGH') => (
        AppColors.orangeBadgeFill,
        AppColors.orange,
        AppColors.orangeBadgeText,
      ),
      (_, 'CRITICAL') || (_, 'URGENT') => (
        AppColors.errorFill,
        AppColors.error,
        AppColors.errorTitle,
      ),
      (_, 'NORMAL') => (
        const Color(0xFFE8F1FD),
        const Color(0xFF3B82F6),
        const Color(0xFF1D4E9E),
      ),
      _ => (
        const Color(0xFFF0F2F5),
        const Color(0xFFA0A7B4),
        AppColors.textSecondary,
      ),
    };
    return _ReportLabel(
      label: value,
      background: severity ? fill : AppColors.surface,
      border: border,
      foreground: foreground,
      icon: severity
          ? Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: border, shape: BoxShape.circle),
            )
          : null,
    );
  }
}

class _ReportLabel extends StatelessWidget {
  const _ReportLabel({
    required this.label,
    required this.background,
    required this.foreground,
    this.border,
    this.icon,
    this.bold = true,
    this.verticalPadding = 3,
  });

  final String label;
  final Color background;
  final Color foreground;
  final Color? border;
  final Widget? icon;
  final bool bold;
  final double verticalPadding;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: 10, vertical: verticalPadding),
    decoration: BoxDecoration(
      color: background,
      border: border == null ? null : Border.all(color: border!),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[icon!, const SizedBox(width: 5)],
        Flexible(
          child: Text(
            label,
            style: AppTextStyles.badge.copyWith(
              color: foreground,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class _ReportPhoto extends StatelessWidget {
  const _ReportPhoto({required this.asset, this.tag, this.status});

  final String asset;
  final String? tag;
  final CitizenReportStatus? status;

  @override
  Widget build(BuildContext context) {
    final paired = tag != null;
    final width = paired ? 48.0 : 80.0;
    final icon = switch (status) {
      CitizenReportStatus.analyzed =>
        'assets/images/figma/citizen_status_analyzed.svg',
      CitizenReportStatus.inProgress =>
        'assets/images/figma/citizen_status_in_progress.svg',
      CitizenReportStatus.resolved =>
        'assets/images/figma/citizen_status_resolved.svg',
      _ => null,
    };
    final caption = switch (status) {
      CitizenReportStatus.analyzed => 'Analyzed',
      CitizenReportStatus.pendingAi => 'Pending',
      CitizenReportStatus.inProgress => 'In Progress',
      _ => null,
    };
    final (fill, border, foreground) = switch (status) {
      CitizenReportStatus.analyzed => (
        const Color(0xFFE8F1FD),
        const Color(0xFF3B82F6),
        const Color(0xFF1D4E9E),
      ),
      CitizenReportStatus.inProgress => (
        AppColors.orangeBadgeFill,
        AppColors.orange,
        AppColors.orangeBadgeText,
      ),
      _ => (AppColors.amberFill, AppColors.amberStroke, AppColors.amberTitle),
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: width,
        height: 80,
        child: Stack(
          children: [
            const Positioned.fill(
              child: ColoredBox(
                color: AppColors.inputBorder,
                child: Icon(Icons.image_outlined, color: AppColors.muted),
              ),
            ),
            if (asset.trim().isNotEmpty)
              if (CitizenImage.isNetworkUrl(asset))
                Positioned.fill(
                  child: CitizenImage(
                    source: asset,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                )
              else
                Positioned(
                  left: paired
                      ? -width * (tag == 'AFTER' ? 1.7222 : 0.2407)
                      : -width * 0.0252,
                  top: paired ? 0 : -80 * 0.109,
                  width: width * (paired ? 2.963 : 2.1008),
                  height: paired ? 80 : 80 * 1.1817,
                  child: Image.asset(
                    asset,
                    fit: BoxFit.fill,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
            if (tag != null)
              Positioned(
                top: 4,
                left: 3,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: tag == 'AFTER' ? AppColors.success : AppColors.navy,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    tag!,
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 1.2),
                    style: AppTextStyles.badge.copyWith(
                      fontSize: 7.5,
                      color: AppColors.surface,
                    ),
                  ),
                ),
              ),
            if (tag == 'AFTER' ||
                (!paired && status == CitizenReportStatus.resolved))
              Positioned(
                right: 2,
                bottom: 2,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.surface, width: 1.5),
                  ),
                  child: const Icon(
                    Icons.check,
                    size: 12,
                    color: AppColors.surface,
                  ),
                ),
              ),
            if (caption != null)
              Positioned(
                left: 3,
                bottom: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: fill,
                    border: Border.all(color: border),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null)
                        SvgPicture.asset(icon, width: 10, height: 10)
                      else
                        Icon(Icons.schedule, size: 10, color: foreground),
                      const SizedBox(width: 2),
                      Text(
                        caption,
                        textScaler: MediaQuery.textScalerOf(
                          context,
                        ).clamp(maxScaleFactor: 1.2),
                        style: AppTextStyles.badge.copyWith(
                          fontSize: 8.5,
                          color: foreground,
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
}
