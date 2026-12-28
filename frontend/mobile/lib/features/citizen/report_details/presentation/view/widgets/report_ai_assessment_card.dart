import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/citizen/report_details/presentation/view/widgets/details_section_card.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:flutter/material.dart';

class ReportAiAssessmentCard extends StatelessWidget {
  const ReportAiAssessmentCard({required this.report, super.key});

  final CitizenReport report;

  @override
  Widget build(BuildContext context) {
    if (report.status == CitizenReportStatus.pendingAi) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.amberFill,
          border: Border.all(color: AppColors.amberStroke),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.hourglass_top, color: AppColors.amberTitle),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Awaiting AI Assessment',
                    style: AppTextStyles.modalTitle,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Your report is waiting for AI analysis.',
                    style: AppTextStyles.subtitle,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    String titleCase(String raw) {
      final t = raw.trim();
      return t.isEmpty ? '' : '${t[0].toUpperCase()}${t.substring(1).toLowerCase()}';
    }

    final rows = <(String, Widget)>[];
    if (_hasText(report.categoryName)) {
      rows.add((
        'Category',
        Text(
          report.categoryName!.trim(),
          textAlign: TextAlign.end,
          style: AppTextStyles.inputText.copyWith(fontWeight: FontWeight.w700),
        ),
      ));
    }
    if (_hasText(report.severityLevel)) {
      final rawSev = report.severityLevel!.trim();
      final upper = rawSev.toUpperCase();
      final sevColor = switch (upper) {
        'CRITICAL' => AppColors.error,
        'HIGH' => AppColors.orange,
        'MEDIUM' => AppColors.amberStroke,
        _ => AppColors.success,
      };
      final score = report.severityScore;
      rows.add((
        'Severity',
        Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: sevColor.withValues(alpha: 0.14),
                border: Border.all(color: sevColor),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(color: sevColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      titleCase(rawSev),
                      style: AppTextStyles.badge.copyWith(color: AppColors.navy),
                    ),
                  ),
                ],
              ),
            ),
            if (score != null)
              Text(
                '${score.toStringAsFixed(2)} / 10',
                style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w600),
              ),
          ],
        ),
      ));
    }
    if (_hasText(report.priority)) {
      final rawPri = report.priority!.trim();
      final priColor = switch (rawPri.toUpperCase()) {
        'URGENT' => AppColors.error,
        'HIGH' => AppColors.orange,
        'NORMAL' => const Color(0xFF3B82F6),
        _ => AppColors.muted,
      };
      rows.add((
        'Priority',
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border.all(color: priColor),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            titleCase(rawPri),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.badge.copyWith(color: priColor),
          ),
        ),
      ));
    }

    return DetailsSectionCard(
      title: 'AI Assessment',
      icon: Icons.auto_awesome_outlined,
      child: rows.isEmpty
          ? Text(
              'AI assessment details are not available.',
              style: AppTextStyles.subtitle,
            )
          : Column(
              children: [
                for (final (index, row) in rows.indexed) ...[
                  if (index > 0) const Divider(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          row.$1,
                          style: AppTextStyles.caption,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: row.$2,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
    );
  }

  static bool _hasText(String? value) =>
      value != null && value.trim().isNotEmpty;
}
