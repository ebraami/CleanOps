import 'package:clean_ops/features/citizen/tickets/data/datasources/citizen_tickets_mock_data_source.dart';
import 'package:clean_ops/features/citizen/tickets/data/models/citizen_ticket.dart';

enum TicketDraftField { ticketType, reportId, subject, description }

class TicketValidationException implements Exception {
  const TicketValidationException(this.field, this.message);

  final TicketDraftField field;
  final String message;

  @override
  String toString() => message;
}

class CitizenTicketsRepository {
  CitizenTicketsRepository(
    CitizenTicketsMockDataSource source, {
    DateTime Function()? clock,
  }) : _source = source,
       _clock = clock ?? DateTime.now;

  final CitizenTicketsMockDataSource _source;
  final DateTime Function() _clock;
  int _nextId = 1;

  List<CitizenTicket> getTickets() {
    final active =
        _source.tickets
            .where((ticket) => ticket.status != CitizenTicketStatus.cancelled)
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(active);
  }

  List<CitizenTicket> getAllTickets() => _source.tickets;

  CitizenTicket? getTicketById(String id) => _source.find(id);

  String? validateTicketType(CitizenTicketType? type) =>
      type == null ? 'Choose a ticket type.' : null;

  String? validateReportId(CitizenTicketType? type, String? reportId) {
    if (type == CitizenTicketType.reportIssue &&
        (reportId == null || reportId.trim().isEmpty)) {
      return 'Select one of your reports.';
    }
    return null;
  }

  String? validateSubject(String value) {
    final length = value.trim().length;
    if (length == 0) return 'Enter a subject.';
    if (length < 3 || length > 200) {
      return 'Subject must be between 3 and 200 characters.';
    }
    return null;
  }

  String? validateDescription(String value) {
    if (value.trim().isEmpty) return 'Enter a description.';
    if (value.trim().length < 5) {
      return 'Description must be at least 5 characters.';
    }
    return null;
  }

  CitizenTicket createTicket({
    required CitizenTicketType? ticketType,
    required String subject,
    required String description,
    String? reportId,
  }) {
    _validateDraft(
      ticketType: ticketType,
      reportId: reportId,
      subject: subject,
      description: description,
    );
    final type = ticketType!;
    String id;
    do {
      id = 'local-ticket-${_nextId++}';
    } while (_source.find(id) != null);
    final ticket = CitizenTicket(
      id: id,
      ticketType: type,
      subject: subject.trim(),
      description: description.trim(),
      createdAt: _clock(),
      status: CitizenTicketStatus.open,
      reportId: type == CitizenTicketType.reportIssue ? reportId : null,
    );
    _source.save(ticket);
    return ticket;
  }

  CitizenTicket updateTicket(
    String id, {
    required String subject,
    required String description,
  }) {
    _validateDraft(
      ticketType: CitizenTicketType.generalAppFeedback,
      subject: subject,
      description: description,
    );
    final ticket = _requireTicket(id);
    if (!ticket.canEdit) {
      throw StateError('Only OPEN tickets can be edited.');
    }
    final updated = ticket.copyWith(
      subject: subject.trim(),
      description: description.trim(),
    );
    _source.save(updated);
    return updated;
  }

  CitizenTicket cancelTicket(String id) {
    final ticket = _requireTicket(id);
    if (!ticket.canDelete) {
      throw StateError('Only OPEN tickets can be cancelled.');
    }
    final updated = ticket.copyWith(status: CitizenTicketStatus.cancelled);
    _source.save(updated);
    return updated;
  }

  CitizenTicket confirmResolution(String id) {
    final ticket = _requireTicket(id);
    if (!ticket.canConfirmResolution) {
      throw StateError('Only RESOLVED tickets can be confirmed.');
    }
    final updated = ticket.copyWith(status: CitizenTicketStatus.closed);
    _source.save(updated);
    return updated;
  }

  CitizenTicket _requireTicket(String id) =>
      _source.find(id) ?? (throw StateError('Ticket not found: $id'));

  void _validateDraft({
    required CitizenTicketType? ticketType,
    required String subject,
    required String description,
    String? reportId,
  }) {
    final typeError = validateTicketType(ticketType);
    if (typeError != null) {
      throw TicketValidationException(TicketDraftField.ticketType, typeError);
    }
    final reportError = validateReportId(ticketType, reportId);
    if (reportError != null) {
      throw TicketValidationException(TicketDraftField.reportId, reportError);
    }
    final subjectError = validateSubject(subject);
    if (subjectError != null) {
      throw TicketValidationException(TicketDraftField.subject, subjectError);
    }
    final descriptionError = validateDescription(description);
    if (descriptionError != null) {
      throw TicketValidationException(
        TicketDraftField.description,
        descriptionError,
      );
    }
  }
}
