/// Wire values shared by the Operations Manager (MOB-3B) and Field Crew
/// (MOB-3C) flows. Values mirror the backend enums exactly.
library;

enum AssignmentStatus {
  assigned('ASSIGNED'),
  inProgress('IN_PROGRESS'),
  pendingReview('PENDING_REVIEW'),
  completed('COMPLETED'),
  cancelled('CANCELLED');

  const AssignmentStatus(this.wireValue);

  final String wireValue;

  static AssignmentStatus fromWireValue(String value) => values.firstWhere(
    (status) => status.wireValue == value,
    orElse: () =>
        throw ArgumentError.value(value, 'value', 'Unknown AssignmentStatus'),
  );
}

enum ProofReviewStatus {
  pending('PENDING'),
  approved('APPROVED'),
  rejected('REJECTED');

  const ProofReviewStatus(this.wireValue);

  final String wireValue;

  static ProofReviewStatus fromWireValue(String value) => values.firstWhere(
    (status) => status.wireValue == value,
    orElse: () =>
        throw ArgumentError.value(value, 'value', 'Unknown ProofReviewStatus'),
  );
}

enum ReportStatus {
  submitted('SUBMITTED'),
  analyzed('ANALYZED'),
  pendingAi('PENDING_AI'),
  assigned('ASSIGNED'),
  inProgress('IN_PROGRESS'),
  pendingReview('PENDING_REVIEW'),
  resolved('RESOLVED'),
  reopened('REOPENED'),
  cancelled('CANCELLED');

  const ReportStatus(this.wireValue);

  final String wireValue;

  static ReportStatus fromWireValue(String value) => values.firstWhere(
    (status) => status.wireValue == value,
    orElse: () =>
        throw ArgumentError.value(value, 'value', 'Unknown ReportStatus'),
  );
}

enum SeverityLevel {
  low('LOW'),
  medium('MEDIUM'),
  high('HIGH'),
  critical('CRITICAL');

  const SeverityLevel(this.wireValue);

  final String wireValue;

  static SeverityLevel fromWireValue(String value) => values.firstWhere(
    (level) => level.wireValue == value,
    orElse: () =>
        throw ArgumentError.value(value, 'value', 'Unknown SeverityLevel'),
  );
}

enum Priority {
  low('LOW'),
  normal('NORMAL'),
  high('HIGH'),
  urgent('URGENT');

  const Priority(this.wireValue);

  final String wireValue;

  static Priority fromWireValue(String value) => values.firstWhere(
    (priority) => priority.wireValue == value,
    orElse: () => throw ArgumentError.value(value, 'value', 'Unknown Priority'),
  );
}
