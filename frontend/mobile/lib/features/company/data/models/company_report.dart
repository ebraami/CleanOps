enum CompanyReportStatus {
  submitted('SUBMITTED'),
  analyzed('ANALYZED'),
  pendingAi('PENDING_AI'),
  assigned('ASSIGNED'),
  inProgress('IN_PROGRESS'),
  pendingReview('PENDING_REVIEW'),
  resolved('RESOLVED'),
  reopened('REOPENED'),
  cancelled('CANCELLED');

  const CompanyReportStatus(this.value);

  final String value;
}

enum CompanySeverityLevel {
  low('LOW'),
  medium('MEDIUM'),
  high('HIGH'),
  critical('CRITICAL');

  const CompanySeverityLevel(this.value);

  final String value;
}

enum CompanyReportPriority {
  low('LOW'),
  normal('NORMAL'),
  high('HIGH'),
  urgent('URGENT');

  const CompanyReportPriority(this.value);

  final String value;
}

enum CompanyProofStatus {
  pending('PENDING'),
  approved('APPROVED'),
  rejected('REJECTED');

  const CompanyProofStatus(this.value);

  final String value;
}

class CompanyReportLocation {
  const CompanyReportLocation({
    required this.areaId,
    required this.areaName,
    required this.latitude,
    required this.longitude,
    this.address,
  });

  final String areaId;
  final String areaName;
  final double latitude;
  final double longitude;
  final String? address;
}

class CompanyCleanupProof {
  const CompanyCleanupProof({
    required this.id,
    required this.photoUrl,
    required this.reviewStatus,
    this.completionNotes,
    this.reviewedAt,
  });

  final String id;
  final String photoUrl;
  final CompanyProofStatus reviewStatus;
  final String? completionNotes;
  final DateTime? reviewedAt;
}

class CompanyReport {
  const CompanyReport({
    required this.id,
    required this.status,
    required this.beforePhotoUrl,
    required this.location,
    required this.createdAt,
    this.categoryName,
    this.severityScore,
    this.severityLevel,
    this.priority,
    this.description,
    this.proofs = const [],
    this.resolvedAt,
  });

  final String id;
  final CompanyReportStatus status;
  final String beforePhotoUrl;
  final CompanyReportLocation location;
  final DateTime createdAt;

  final String? categoryName;
  final double? severityScore;
  final CompanySeverityLevel? severityLevel;
  final CompanyReportPriority? priority;
  final String? description;

  final List<CompanyCleanupProof> proofs;
  final DateTime? resolvedAt;

  CompanyCleanupProof? get latestProof => proofs.isEmpty ? null : proofs.last;

  bool get isResolved => status == CompanyReportStatus.resolved;
}
