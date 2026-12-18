enum CleanupProofReviewStatus {
  pending('PENDING'),
  approved('APPROVED'),
  rejected('REJECTED');

  const CleanupProofReviewStatus(this.label);

  final String label;
}

class CleanupProof {
  const CleanupProof({
    required this.reviewStatus,
    this.completionNotes,
    this.reviewedAt,
  });

  final String? completionNotes;
  final CleanupProofReviewStatus reviewStatus;
  final DateTime? reviewedAt;
}
