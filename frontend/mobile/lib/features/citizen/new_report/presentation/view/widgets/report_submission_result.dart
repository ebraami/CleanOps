import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:flutter/material.dart';

class ReportSubmissionResult extends StatelessWidget {
  const ReportSubmissionResult({
    required this.report,
    required this.isEditing,
    required this.onViewReport,
    super.key,
  });

  final CitizenReport report;
  final bool isEditing;
  final VoidCallback onViewReport;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircleAvatar(
            radius: 30,
            backgroundColor: AppColors.successFill,
            child: Icon(Icons.check, color: AppColors.success),
          ),
          const SizedBox(height: 16),
          Text(
            isEditing ? 'Changes Saved' : 'Report Submitted',
            style: AppTextStyles.screenTitle,
          ),
          const SizedBox(height: 8),
          Text(
            isEditing
                ? 'Your report has been updated.'
                : 'Your report is saved safely.',
            textAlign: TextAlign.center,
            style: AppTextStyles.subtitle,
          ),
          if (!isEditing) ...[
            const SizedBox(height: 12),
            Text(
              'Report Submitted — AI Analysis Pending',
              style: AppTextStyles.caption,
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: onViewReport,
            child: const Text('View Report'),
          ),
        ],
      ),
    ),
  );
}
