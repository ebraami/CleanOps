import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_image.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignment_relative_time.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignment_card_style.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignment_status_badge.dart';
import 'package:clean_ops/features/ops/shared/presentation/utils/report_address.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';

class AssignmentCard extends StatelessWidget {
  const AssignmentCard({
    required this.assignment,
    required this.onTap,
    super.key,
  });
  final SharedAssignment assignment;
  final VoidCallback onTap;

  Widget _timestamp(String prefix, DateTime timestamp) => Row(
    children: [
      const Icon(Icons.schedule, size: 14, color: AppColors.textSecondary),
      const SizedBox(width: 5),
      Expanded(
        child: Row(
          children: [
            Flexible(
              child: Text(
                '$prefix ',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption,
              ),
            ),
            Flexible(child: AssignmentRelativeTime(value: timestamp)),
          ],
        ),
      ),
    ],
  );

  Widget _reviewButton() => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      backgroundColor: AppColors.orange,
      foregroundColor: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      minimumSize: const Size(118, 32),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: const StadiumBorder(),
    ),
    child: const Text('Review Proof'),
  );

  @override
  Widget build(BuildContext context) {
    final timestamp = switch (assignment.status) {
      AssignmentStatus.pendingReview when assignment.proofs.isNotEmpty =>
        assignment.proofs.first.submittedAt,
      AssignmentStatus.completed =>
        assignment.completedAt ?? assignment.assignedAt,
      _ => assignment.assignedAt,
    };
    final prefix = switch (assignment.status) {
      AssignmentStatus.pendingReview => 'Proof submitted',
      AssignmentStatus.completed => 'Completed',
      AssignmentStatus.cancelled => 'Cancelled',
      _ => 'Assigned',
    };
    return Card(
      elevation: 3,
      shadowColor: assignmentCardShadow,
      shape: assignmentCardShape,
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 124),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(11, 11, 11, 9),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: CitizenImage(
                    source: assignment.report.beforePhotoUrl,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reportAddress(assignment.report),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.inputText.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${assignment.report.location.areaName} — ${assignment.team.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption,
                      ),
                      const SizedBox(height: 3),
                      AssignmentStatusBadge(status: assignment.status),
                      if (assignment.instructions?.trim().isNotEmpty == true)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            assignment.instructions!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption,
                          ),
                        ),
                      const SizedBox(height: 5),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final pending =
                              assignment.status ==
                              AssignmentStatus.pendingReview;
                          if (pending && constraints.maxWidth < 220) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _timestamp(prefix, timestamp),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: _reviewButton(),
                                ),
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: _timestamp(prefix, timestamp)),
                              if (pending) _reviewButton(),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
