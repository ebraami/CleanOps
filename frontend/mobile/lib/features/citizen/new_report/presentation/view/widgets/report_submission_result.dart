import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/widgets/primary_button.dart';
import 'package:clean_ops/core/widgets/status_badge.dart';
import 'package:clean_ops/core/widgets/status_badge_tone.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:flutter/material.dart';

class ReportSubmissionResult extends StatelessWidget {
  const ReportSubmissionResult({
    required this.report,
    required this.isEditing,
    required this.onViewReport,
    this.onViewMyReports,
    super.key,
  });

  final CitizenReport report;
  final bool isEditing;
  final VoidCallback onViewReport;
  final VoidCallback? onViewMyReports;

  String _titleCase(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    return '${trimmed[0].toUpperCase()}${trimmed.substring(1).toLowerCase()}';
  }

  @override
  Widget build(BuildContext context) {
    final isAnalyzed = !isEditing && report.status == CitizenReportStatus.analyzed;
    final isPendingAi = !isEditing && !isAnalyzed;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: CircleAvatar(
                radius: 36,
                backgroundColor: isPendingAi
                    ? AppColors.amberFill
                    : AppColors.successFill,
                child: Icon(
                  isPendingAi
                      ? Icons.hourglass_top_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 38,
                  color: isPendingAi ? AppColors.amberTitle : AppColors.success,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isEditing
                  ? 'Changes Saved'
                  : (isAnalyzed ? 'Report Analyzed' : 'AI Analysis Pending'),
              textAlign: TextAlign.center,
              style: AppTextStyles.screenTitle,
            ),
            const SizedBox(height: 8),
            Text(
              isEditing
                  ? 'Your report details have been updated.'
                  : (isAnalyzed
                        ? 'Your waste report was analyzed and routed for cleanup.'
                        : 'Your report is saved safely. AI classification will finish shortly.'),
              textAlign: TextAlign.center,
              style: AppTextStyles.subtitle,
            ),
            if (isAnalyzed) ...[
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('AI ASSESSMENT', style: AppTextStyles.sectionLabel),
                        const Spacer(),
                        StatusBadge(
                          label: report.status.displayLabel,
                          tone: StatusBadgeTone.green,
                          preserveLabel: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _ResultRow(
                      label: 'Category',
                      child: Text(
                        report.categoryName?.trim().isNotEmpty == true
                            ? report.categoryName!.trim()
                            : 'Detected Waste',
                        style: AppTextStyles.inputText.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (report.severityLevel?.trim().isNotEmpty == true) ...[
                      const Divider(height: 18),
                      _ResultRow(
                        label: 'Severity',
                        child: _DotChip(
                          label: _titleCase(report.severityLevel!),
                          filled: true,
                        ),
                      ),
                    ],
                    if (report.priority?.trim().isNotEmpty == true) ...[
                      const Divider(height: 18),
                      _ResultRow(
                        label: 'Priority',
                        child: _DotChip(
                          label: _titleCase(report.priority!),
                          filled: false,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ] else if (isPendingAi) ...[
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.amberFill,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.amberStroke),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Report Submitted — AI Analysis Pending',
                      style: AppTextStyles.inputText.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.amberTitle,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const _ResultRow(
                      label: 'Severity',
                      child: Text('Pending', style: TextStyle(color: AppColors.amberTitle, fontWeight: FontWeight.w600)),
                    ),
                    const Divider(height: 16),
                    const _ResultRow(
                      label: 'Priority',
                      child: Text('Pending', style: TextStyle(color: AppColors.amberTitle, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            PrimaryButton(
              label: isPendingAi && onViewMyReports != null
                  ? 'View My Reports'
                  : 'View Report',
              onPressed: isPendingAi && onViewMyReports != null
                  ? onViewMyReports
                  : onViewReport,
            ),
            if (isPendingAi && onViewMyReports != null) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: onViewReport,
                child: const Text('View Report'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(label, style: AppTextStyles.caption)),
      child,
    ],
  );
}

class _DotChip extends StatelessWidget {
  const _DotChip({required this.label, required this.filled});

  final String label;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final upper = label.toUpperCase();
    final color = switch (upper) {
      'CRITICAL' || 'URGENT' => AppColors.error,
      'HIGH' => AppColors.orange,
      'MEDIUM' => AppColors.amberStroke,
      'LOW' => AppColors.success,
      _ => const Color(0xFF3B82F6),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: filled ? color.withValues(alpha: 0.14) : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (filled) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: AppTextStyles.badge.copyWith(color: AppColors.navy),
          ),
        ],
      ),
    );
  }
}
