import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignment_card_style.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';

class AssignmentInformation extends StatelessWidget {
  const AssignmentInformation({required this.assignment, super.key});

  final SharedAssignment assignment;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    String format(DateTime time) =>
        '${localizations.formatMediumDate(time)} · ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(time))}';
    return Card(
      elevation: 3,
      shadowColor: assignmentCardShadow,
      shape: assignmentCardShape,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('ASSIGNMENT', style: AppTextStyles.sectionLabel),
            const SizedBox(height: 12),
            _InformationRow(
              label: 'Team',
              value:
                  '${assignment.report.location.areaName} — ${assignment.team.name}',
            ),
            _InformationRow(
              label: 'Ops Manager',
              value: assignment.operationsManager.fullName,
            ),
            _InformationRow(
              label: 'Assigned at',
              value: format(assignment.assignedAt),
            ),
            _InformationRow(
              label: 'Started at',
              value: assignment.startedAt == null
                  ? 'Not started yet'
                  : format(assignment.startedAt!),
              muted: assignment.startedAt == null,
            ),
            if (assignment.completedAt != null)
              _InformationRow(
                label: 'Completed at',
                value: format(assignment.completedAt!),
              ),
            const SizedBox(height: 8),
            Text('Instructions', style: AppTextStyles.caption),
            const SizedBox(height: 4),
            Text(
              assignment.instructions?.trim().isNotEmpty == true
                  ? assignment.instructions!
                  : 'None',
              style: AppTextStyles.inputText,
            ),
          ],
        ),
      ),
    );
  }
}

class _InformationRow extends StatelessWidget {
  const _InformationRow({
    required this.label,
    required this.value,
    this.muted = false,
  });

  final String label;
  final String value;
  final bool muted;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: AppTextStyles.caption)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTextStyles.inputText.copyWith(
              fontWeight: FontWeight.w600,
              color: muted ? AppColors.muted : null,
            ),
          ),
        ),
      ],
    ),
  );
}
