import 'package:clean_ops/features/citizen/shared/data/models/cleanup_proof.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('represents optional notes and review time for each review status', () {
    final reviewedAt = DateTime(2026, 12, 12, 17, 20);

    for (final status in CleanupProofReviewStatus.values) {
      final proof = CleanupProof(
        reviewStatus: status,
        completionNotes: 'Mock completion note',
        reviewedAt: status == CleanupProofReviewStatus.pending
            ? null
            : reviewedAt,
      );

      expect(proof.reviewStatus, status);
      expect(proof.reviewStatus.label, status.name.toUpperCase());
      expect(proof.completionNotes, 'Mock completion note');
      expect(
        proof.reviewedAt,
        status == CleanupProofReviewStatus.pending ? isNull : reviewedAt,
      );
    }

    const pendingWithoutOptionalData = CleanupProof(
      reviewStatus: CleanupProofReviewStatus.pending,
    );
    expect(pendingWithoutOptionalData.completionNotes, isNull);
    expect(pendingWithoutOptionalData.reviewedAt, isNull);
  });
}
