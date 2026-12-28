import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/widgets/status_badge.dart';
import 'package:clean_ops/core/widgets/status_badge_tone.dart';
import 'package:clean_ops/features/citizen/report_details/presentation/view/widgets/details_section_card.dart';
import 'package:clean_ops/features/citizen/shared/data/models/cleanup_proof.dart';
import 'package:flutter/material.dart';

class CleanupProofSection extends StatelessWidget {
  const CleanupProofSection({required this.proofs, super.key});

  final List<CleanupProof> proofs;

  @override
  Widget build(BuildContext context) {
    if (proofs.isEmpty) return const SizedBox.shrink();
    return DetailsSectionCard(
      title: 'Cleanup Proof',
      icon: Icons.verified_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (index, proof) in proofs.indexed) ...[
            if (index > 0) const Divider(height: 24),
            _ProofItem(proof: proof),
          ],
        ],
      ),
    );
  }
}

class _ProofItem extends StatelessWidget {
  const _ProofItem({required this.proof});

  final CleanupProof proof;

  @override
  Widget build(BuildContext context) {
    final tone = switch (proof.reviewStatus) {
      CleanupProofReviewStatus.pending => StatusBadgeTone.amber,
      CleanupProofReviewStatus.approved => StatusBadgeTone.green,
      CleanupProofReviewStatus.rejected => StatusBadgeTone.red,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(
              proof.reviewStatus == CleanupProofReviewStatus.approved
                  ? Icons.shield_outlined
                  : Icons.groups_outlined,
              color: proof.reviewStatus == CleanupProofReviewStatus.approved
                  ? AppColors.success
                  : AppColors.navy,
              size: 19,
            ),
            Text(
              proof.reviewStatus == CleanupProofReviewStatus.approved
                  ? 'Verified Field Crew'
                  : 'Field Crew Cleanup',
              style: const TextStyle(
                color: AppColors.navy,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            StatusBadge(
              label: proof.reviewStatus.label,
              tone: tone,
              preserveLabel: true,
            ),
          ],
        ),
        if (_hasText(proof.completionNotes)) ...[
          const SizedBox(height: 12),
          Text(proof.completionNotes!.trim(), style: AppTextStyles.subtitle),
        ],
        if (proof.reviewedAt != null) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.schedule, size: 16, color: AppColors.muted),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Reviewed ${MaterialLocalizations.of(context).formatMediumDate(proof.reviewedAt!)}',
                  style: AppTextStyles.caption,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  bool _hasText(String? text) => text != null && text.trim().isNotEmpty;
}
