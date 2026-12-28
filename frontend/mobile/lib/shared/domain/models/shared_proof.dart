import 'package:clean_ops/shared/domain/models/field_enums.dart';
import 'package:equatable/equatable.dart';

const _unchangedCompletionNotes = Object();
const _unchangedReviewNotes = Object();
const _unchangedRejectionReason = Object();
const _unchangedReviewedAt = Object();
const _unchangedReviewedBy = Object();

/// Shared Proof contract for MOB-3B proof review and MOB-3C proof submission.
///
/// `photoUrl` is the AFTER photo field used by the backend `Proof` entity.
/// `beforePhotoUrl` comes from the linked report and is kept here so both
/// flows can render the BEFORE/AFTER pair from a single object.
class SharedProof extends Equatable {
  const SharedProof({
    required this.id,
    required this.assignmentId,
    required this.reportId,
    required this.beforePhotoUrl,
    required this.photoUrl,
    required this.reviewStatus,
    required this.submittedAt,
    required this.submittedById,
    this.completionNotes,
    this.reviewNotes,
    this.rejectionReason,
    this.reviewedAt,
    this.reviewedById,
    this.submittedByName,
    this.aiCleared,
    this.aiDuplicateSuspect,
    this.aiAfterScore,
    this.aiAuditSummary,
    this.aiBlurWarning,
  });

  final String id;
  final String assignmentId;
  final String reportId;
  final String beforePhotoUrl;
  final String photoUrl;
  final ProofReviewStatus reviewStatus;
  final DateTime submittedAt;
  final String submittedById;
  final String? submittedByName;
  final String? completionNotes;
  final String? reviewNotes;
  final String? rejectionReason;
  final DateTime? reviewedAt;
  final String? reviewedById;
  final bool? aiCleared;
  final bool? aiDuplicateSuspect;
  final double? aiAfterScore;
  final String? aiAuditSummary;
  final bool? aiBlurWarning;

  bool get hasAiAudit =>
      aiCleared != null ||
      aiDuplicateSuspect != null ||
      aiAfterScore != null ||
      (aiAuditSummary?.trim().isNotEmpty ?? false) ||
      aiBlurWarning != null;

  String get afterPhotoUrl => photoUrl;

  SharedProof copyWith({
    String? id,
    String? assignmentId,
    String? reportId,
    String? beforePhotoUrl,
    String? photoUrl,
    ProofReviewStatus? reviewStatus,
    DateTime? submittedAt,
    String? submittedById,
    Object? completionNotes = _unchangedCompletionNotes,
    Object? reviewNotes = _unchangedReviewNotes,
    Object? rejectionReason = _unchangedRejectionReason,
    Object? reviewedAt = _unchangedReviewedAt,
    Object? reviewedById = _unchangedReviewedBy,
  }) {
    return SharedProof(
      id: id ?? this.id,
      assignmentId: assignmentId ?? this.assignmentId,
      reportId: reportId ?? this.reportId,
      beforePhotoUrl: beforePhotoUrl ?? this.beforePhotoUrl,
      photoUrl: photoUrl ?? this.photoUrl,
      reviewStatus: reviewStatus ?? this.reviewStatus,
      submittedAt: submittedAt ?? this.submittedAt,
      submittedById: submittedById ?? this.submittedById,
      completionNotes: identical(completionNotes, _unchangedCompletionNotes)
          ? this.completionNotes
          : completionNotes as String?,
      reviewNotes: identical(reviewNotes, _unchangedReviewNotes)
          ? this.reviewNotes
          : reviewNotes as String?,
      rejectionReason: identical(rejectionReason, _unchangedRejectionReason)
          ? this.rejectionReason
          : rejectionReason as String?,
      reviewedAt: identical(reviewedAt, _unchangedReviewedAt)
          ? this.reviewedAt
          : reviewedAt as DateTime?,
      reviewedById: identical(reviewedById, _unchangedReviewedBy)
          ? this.reviewedById
          : reviewedById as String?,
      submittedByName: submittedByName,
      aiCleared: aiCleared,
      aiDuplicateSuspect: aiDuplicateSuspect,
      aiAfterScore: aiAfterScore,
      aiAuditSummary: aiAuditSummary,
      aiBlurWarning: aiBlurWarning,
    );
  }

  @override
  List<Object?> get props => [
    id,
    assignmentId,
    reportId,
    beforePhotoUrl,
    photoUrl,
    reviewStatus,
    submittedAt,
    submittedById,
    submittedByName,
    completionNotes,
    reviewNotes,
    rejectionReason,
    reviewedAt,
    reviewedById,
    aiCleared,
    aiDuplicateSuspect,
    aiAfterScore,
    aiAuditSummary,
    aiBlurWarning,
  ];
}
