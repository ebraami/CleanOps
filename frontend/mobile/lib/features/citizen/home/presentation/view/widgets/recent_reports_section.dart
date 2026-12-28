import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/home/presentation/view/widgets/home_section_label.dart';
import 'package:clean_ops/features/citizen/home/presentation/view/widgets/recent_report_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class RecentReportsSection extends StatelessWidget {
  const RecentReportsSection({
    required this.reports,
    required this.isLoading,
    required this.onViewAll,
    required this.onReportTap,
    this.onCreateReport,
    super.key,
  });
  final List<CitizenReport> reports;
  final bool isLoading;
  final VoidCallback onViewAll;
  final ValueChanged<CitizenReport> onReportTap;
  final VoidCallback? onCreateReport;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Expanded(child: HomeSectionLabel('RECENT REPORTS')),
          if (isLoading) ...[
            const SizedBox(width: 8),
            const _LoadingBlock(
              key: ValueKey('recent-reports-loading-link'),
              width: 66,
              height: 12,
            ),
          ] else if (reports.isNotEmpty) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: onViewAll,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.orange,
                padding: EdgeInsets.zero,
                minimumSize: const Size(44, 28),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'View All →',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.orange,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: 10),
      if (isLoading)
        const Column(
          children: [
            _ReportLoadingCard(key: ValueKey('recent-reports-loading-card-0')),
            SizedBox(height: 12),
            _ReportLoadingCard(key: ValueKey('recent-reports-loading-card-1')),
            SizedBox(height: 12),
            _ReportLoadingCard(key: ValueKey('recent-reports-loading-card-2')),
          ],
        )
      else if (reports.isEmpty)
        Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onCreateReport,
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 180),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.orange.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: SvgPicture.asset(
                      'assets/images/figma/citizen_nav_reports.svg',
                      key: const ValueKey('recent-reports-empty-icon'),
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
                    'No waste reports in your area yet',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.badge.copyWith(
                      color: AppColors.navy,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tap + Report Street Waste to start',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w400,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        )
      else
        for (final (index, report) in reports.take(3).indexed) ...[
          if (index > 0) const SizedBox(height: 12),
          RecentReportCard(report: report, onTap: () => onReportTap(report)),
        ],
    ],
  );
}

class _ReportLoadingCard extends StatelessWidget {
  const _ReportLoadingCard({super.key});

  @override
  Widget build(BuildContext context) => Container(
    height: 88,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surface.withValues(alpha: 0.8),
      border: Border.all(color: AppColors.inputBorder),
      borderRadius: BorderRadius.circular(18),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _LoadingBlock(width: 52, height: 52, radius: 12),
        SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _LoadingBlock(width: 180, height: 14),
                SizedBox(height: 6),
                _LoadingBlock(width: 110, height: 11),
                SizedBox(height: 6),
                _LoadingBlock(width: 88, height: 20),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _LoadingBlock extends StatelessWidget {
  const _LoadingBlock({
    required this.width,
    required this.height,
    this.radius,
    super.key,
  });
  final double width;
  final double height;
  final double? radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: const Color(0xFFE6EBF2),
      borderRadius: BorderRadius.circular(radius ?? height / 2),
    ),
  );
}
