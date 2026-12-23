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

    final rows = <(String, String)>[];
    if (_hasText(report.categoryName)) {
      rows.add(('Category', report.categoryName!.trim()));
    }
    if (_hasText(report.severityLevel)) {
      final score = report.severityScore;
      rows.add((
        'Severity',
        score == null
            ? report.severityLevel!.trim()
            : '${report.severityLevel!.trim()}  ${score.toStringAsFixed(2)} / 10',
      ));
    }
    if (_hasText(report.priority)) {
      rows.add(('Priority', report.priority!.trim()));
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(row.$1, style: AppTextStyles.caption),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          row.$2,
                          textAlign: TextAlign.end,
                          style: AppTextStyles.inputText.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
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
