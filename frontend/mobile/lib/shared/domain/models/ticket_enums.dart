/// Canonical ticket enums shared across Citizen, Field Crew, Operations Manager,
/// and Company Manager experiences.
enum TicketType {
  reportIssue('REPORT_ISSUE', 'Report Issue'),
  generalAppFeedback('GENERAL_APP_FEEDBACK', 'General Feedback');

  const TicketType(this.wireValue, this.displayLabel);

  final String wireValue;
  final String displayLabel;

  static TicketType fromWireValue(String? raw) {
    final normalized = raw?.trim().toUpperCase() ?? '';
    return normalized == reportIssue.wireValue
        ? TicketType.reportIssue
        : TicketType.generalAppFeedback;
  }
}

enum TicketStatus {
  open('OPEN', 'Open'),
  inReview('IN_REVIEW', 'In Review'),
  escalated('ESCALATED', 'Escalated'),
  resolved('RESOLVED', 'Resolved'),
  closed('CLOSED', 'Closed'),
  cancelled('CANCELLED', 'Cancelled');

  const TicketStatus(this.wireValue, this.displayLabel);

  final String wireValue;
  final String displayLabel;

  static TicketStatus fromWireValue(String? raw) {
    final normalized = raw?.trim().toUpperCase() ?? '';
    // Map legacy Company Manager typo IN_PROGRESS -> IN_REVIEW.
    if (normalized == 'IN_PROGRESS') return TicketStatus.inReview;
    for (final value in TicketStatus.values) {
      if (value.wireValue == normalized) return value;
    }
    return TicketStatus.open;
  }
}
