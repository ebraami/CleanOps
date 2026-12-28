import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/citizen/report_details/presentation/view/widgets/details_section_card.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:flutter/material.dart';

class ReportStatusTimeline extends StatelessWidget {
  const ReportStatusTimeline({
    required this.status,
    required this.createdAt,
    super.key,
  });

  final CitizenReportStatus status;
  final DateTime createdAt;

  static const _labels = [
    'Submitted',
    'Analyzed',
    'Assigned',
    'In Progress',
    'Resolved',
  ];

  @override
  Widget build(BuildContext context) {
    final progress = _progressFor(status);
    if (progress == null) {
      return DetailsSectionCard(
        title: 'Status Timeline',
        icon: Icons.timeline,
        child: Text(
          status == CitizenReportStatus.cancelled
              ? 'This report was cancelled.'
              : 'Timeline details are not available for this status.',
          style: AppTextStyles.subtitle,
        ),
      );
    }

    return DetailsSectionCard(
      title: 'Status Timeline',
      icon: Icons.timeline,
      child: Column(
        children: [
          for (var index = 0; index < _labels.length; index++)
            _TimelineStep(
              label: _labels[index],
              state: index < progress.completed
                  ? _StepState.completed
                  : index == progress.current
                  ? _StepState.current
                  : _StepState.pending,
              isLast: index == _labels.length - 1,
              detail: index == 0
                  ? MaterialLocalizations.of(
                      context,
                    ).formatMediumDate(createdAt)
                  : (index == 1 && status == CitizenReportStatus.reopened
                        ? 'Reopened for review'
                        : null),
            ),
        ],
      ),
    );
  }

  static ({int completed, int current})? _progressFor(
    CitizenReportStatus status,
  ) => switch (status) {
    CitizenReportStatus.submitted => (completed: 0, current: 0),
    CitizenReportStatus.pendingAi => (completed: 1, current: 1),
    CitizenReportStatus.analyzed => (completed: 2, current: -1),
    CitizenReportStatus.assigned => (completed: 2, current: 2),
    CitizenReportStatus.inProgress => (completed: 3, current: 3),
    CitizenReportStatus.pendingReview => (completed: 4, current: 4),
    CitizenReportStatus.resolved => (completed: 5, current: -1),
    CitizenReportStatus.reopened => (completed: 1, current: 1),
    CitizenReportStatus.cancelled || CitizenReportStatus.unknown => null,
  };
}

enum _StepState { completed, current, pending }

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({
    required this.label,
    required this.state,
    required this.isLast,
    this.detail,
  });

  final String label;
  final _StepState state;
  final bool isLast;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final color = switch (state) {
      _StepState.completed => AppColors.success,
      _StepState.current => AppColors.orange,
      _StepState.pending => AppColors.border,
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: state == _StepState.pending
                        ? AppColors.surface
                        : color,
                    border: Border.all(color: color, width: 2),
                  ),
                  child: state == _StepState.completed
                      ? const Icon(Icons.check, size: 12, color: Colors.white)
                      : null,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(width: 2, color: color.withAlpha(90)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppTextStyles.inputText.copyWith(
                      fontWeight: state == _StepState.current
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: state == _StepState.pending
                          ? AppColors.muted
                          : AppColors.navy,
                    ),
                  ),
                  if (detail != null) ...[
                    const SizedBox(height: 3),
                    Text(detail!, style: AppTextStyles.caption),
                  ],
                  if (state == _StepState.current &&
                      label == 'Analyzed' &&
                      detail == null) ...[
                    const SizedBox(height: 3),
                    Text('AI assessment pending', style: AppTextStyles.caption),
                  ],
                  if (state == _StepState.current && label == 'Resolved') ...[
                    const SizedBox(height: 3),
                    Text('Awaiting review', style: AppTextStyles.caption),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
