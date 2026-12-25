/// State conflicts mirrored from the backend `STATE_CONFLICT` responses.
enum SharedConflictReason {
  activeAssignment,
  invalidReportStatus,
  invalidAssignmentStatus,
  pendingProofExists,
  noSecondTeamCoverage,
}

class SharedAssignmentConflictException implements Exception {
  const SharedAssignmentConflictException(this.reason, this.message);

  final SharedConflictReason reason;
  final String message;

  @override
  String toString() => message;
}
