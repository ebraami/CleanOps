import 'package:clean_ops/features/company/data/models/company_report.dart';

enum CompanyTicketType {
  reportIssue('REPORT_ISSUE'),
  generalAppFeedback('GENERAL_APP_FEEDBACK');

  const CompanyTicketType(this.value);

  final String value;
}

enum CompanyTicketStatus {
  open('OPEN'),
  inReview('IN_REVIEW'),
  escalated('ESCALATED'),
  resolved('RESOLVED'),
  closed('CLOSED'),
  cancelled('CANCELLED');

  const CompanyTicketStatus(this.value);

  final String value;
}

class CompanyTicket {
  const CompanyTicket({
    required this.id,
    required this.type,
    required this.status,
    required this.subject,
    required this.description,
    required this.createdAt,
    this.reportId,
    this.reportAddress,
    this.reportStatus,
    this.reportBeforePhotoUrl,
    this.escalatedAt,
    this.resolutionNote,
    this.resolvedAt,
  });

  final String id;
  final CompanyTicketType type;
  final CompanyTicketStatus status;

  final String subject;
  final String description;
  final DateTime createdAt;

  final String? reportId;
  final String? reportAddress;
  final CompanyReportStatus? reportStatus;
  final String? reportBeforePhotoUrl;

  final DateTime? escalatedAt;
  final String? resolutionNote;
  final DateTime? resolvedAt;

  bool get isEscalated => status == CompanyTicketStatus.escalated;

  bool get canResolve => type == CompanyTicketType.reportIssue && isEscalated;
}
