import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/widgets/status_badge.dart';
import 'package:clean_ops/core/widgets/status_badge_tone.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/crew_photo_viewer.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/task_detail_sections.dart';
import 'package:clean_ops/shared/domain/models/field_enums.dart';
import 'package:clean_ops/shared/domain/models/shared_proof.dart';
import 'package:flutter/material.dart';

class CrewSubmittedProofCard extends StatelessWidget {
  const CrewSubmittedProofCard({
    required this.proof,
    required this.readOnly,
    super.key,
  });
  final SharedProof proof;
  final bool readOnly;

  @override
  Widget build(BuildContext context) => CrewSectionCard(
    title: 'Cleanup Proof',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CrewPhotoViewer(source: proof.photoUrl, label: 'AFTER', height: 190),
        const SizedBox(height: 10),
        if (proof.completionNotes?.trim().isNotEmpty == true)
          Text(proof.completionNotes!, style: crewBodyStyle),
        if (!readOnly) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.amberFill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              children: [
                Icon(Icons.schedule, color: AppColors.amberTitle),
                SizedBox(width: 8),
                Expanded(child: Text('Awaiting Operations Manager review')),
              ],
            ),
          ),
        ] else ...[
          const SizedBox(height: 10),
          StatusBadge(
            label: proof.reviewStatus.displayLabel,
            tone: switch (proof.reviewStatus) {
              ProofReviewStatus.approved => StatusBadgeTone.green,
              ProofReviewStatus.rejected => StatusBadgeTone.red,
              ProofReviewStatus.pending => StatusBadgeTone.amber,
            },
            preserveLabel: true,
          ),
          if (proof.reviewedAt != null) ...[
            const SizedBox(height: 8),
            Text(
              'Reviewed ${crewFormatTime(proof.reviewedAt!)}',
              style: crewMutedStyle,
            ),
          ],
          if (proof.reviewNotes?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 6),
            Text(proof.reviewNotes!, style: crewBodyStyle),
          ],
        ],
      ],
    ),
  );
}

class CrewCancelledBanner extends StatelessWidget {
  const CrewCancelledBanner({super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.errorFill,
      borderRadius: BorderRadius.circular(14),
    ),
    child: const Row(
      children: [
        Icon(Icons.cancel_outlined, color: AppColors.error),
        SizedBox(width: 9),
        Expanded(child: Text('Cancelled by Operations')),
      ],
    ),
  );
}
