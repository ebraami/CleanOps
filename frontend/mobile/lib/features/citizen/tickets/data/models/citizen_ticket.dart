enum CitizenTicketType {
  reportIssue('REPORT_ISSUE'),
  generalAppFeedback('GENERAL_APP_FEEDBACK');

  const CitizenTicketType(this.label);

  final String label;
}

enum CitizenTicketStatus {
  open('OPEN'),
  inReview('IN_REVIEW'),
  escalated('ESCALATED'),
  resolved('RESOLVED'),
  closed('CLOSED'),
  cancelled('CANCELLED');

  const CitizenTicketStatus(this.label);

  final String label;
}

class CitizenTicket {
  const CitizenTicket({
    required this.id,
    required this.ticketType,
    required this.subject,
    required this.description,
    required this.createdAt,
    required this.status,
    this.reportId,
    this.resolutionNote,
    this.resolvedAt,
  });

  final String id;
  final CitizenTicketType ticketType;
  final String subject;
  final String description;
  final DateTime createdAt;
  final CitizenTicketStatus status;
  final String? reportId;
  final String? resolutionNote;
  final DateTime? resolvedAt;

  bool get canEdit => status == CitizenTicketStatus.open;
  bool get canDelete => status == CitizenTicketStatus.open;
  bool get canConfirmResolution => status == CitizenTicketStatus.resolved;

  CitizenTicket copyWith({
    String? subject,
    String? description,
    CitizenTicketStatus? status,
    String? resolutionNote,
    bool clearResolutionNote = false,
    DateTime? resolvedAt,
    bool clearResolvedAt = false,
  }) => CitizenTicket(
    id: id,
    ticketType: ticketType,
    subject: subject ?? this.subject,
    description: description ?? this.description,
    createdAt: createdAt,
    status: status ?? this.status,
    reportId: reportId,
    resolutionNote: clearResolutionNote
        ? null
        : (resolutionNote ?? this.resolutionNote),
    resolvedAt: clearResolvedAt ? null : (resolvedAt ?? this.resolvedAt),
  );
}
