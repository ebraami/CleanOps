import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignment_card_style.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';

class AssignmentEmptyState extends StatelessWidget {
  const AssignmentEmptyState({required this.filter, super.key});

  final AssignmentStatus? filter;

  @override
  Widget build(BuildContext context) {
    final status = filter?.displayLabel;
    return Card(
      elevation: 3,
      shadowColor: assignmentCardShadow,
      shape: assignmentCardShape,
      margin: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: SizedBox(
        height: 200,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: AppColors.orangeBadgeFill,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.assignment_outlined,
                color: AppColors.orange,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              status == null ? 'No assignments yet' : 'No $status assignments',
              style: AppTextStyles.secondaryButton.copyWith(fontSize: 17),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Text(
                status == null
                    ? 'Assignments will show up here.'
                    : 'Assignments with this status will show up here.',
                style: AppTextStyles.caption.copyWith(fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
