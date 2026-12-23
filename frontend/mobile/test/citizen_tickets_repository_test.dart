import 'package:clean_ops/features/citizen/tickets/data/datasources/citizen_tickets_mock_data_source.dart';
import 'package:clean_ops/features/citizen/tickets/data/models/citizen_ticket.dart';
import 'package:clean_ops/features/citizen/tickets/data/repositories/citizen_tickets_repository.dart';
import 'package:flutter_test/flutter_test.dart';

CitizenTicket _ticket({
  String id = 'ticket-1',
  CitizenTicketStatus status = CitizenTicketStatus.open,
  CitizenTicketType type = CitizenTicketType.reportIssue,
}) => CitizenTicket(
  id: id,
  ticketType: type,
  subject: 'Issue with a bin',
  description: 'The bin needs attention.',
  createdAt: DateTime(2026, 12, 18),
  status: status,
  reportId: type == CitizenTicketType.reportIssue ? 'report-1' : null,
);

void main() {
  late CitizenTicketsRepository repository;

  setUp(() {
    repository = CitizenTicketsRepository(
      CitizenTicketsMockDataSource(tickets: [_ticket()]),
      clock: () => DateTime(2026, 12, 20),
    );
  });

  test('creates both ticket types and persists their request data', () {
    final reportIssue = repository.createTicket(
      ticketType: CitizenTicketType.reportIssue,
      reportId: 'report-1',
      subject: '  Waste pickup  ',
      description: '  The pickup did not happen.  ',
    );
    final feedback = repository.createTicket(
      ticketType: CitizenTicketType.generalAppFeedback,
      reportId: 'report-1',
      subject: 'App suggestion',
      description: 'Please improve the map.',
    );

    expect(reportIssue.ticketType, CitizenTicketType.reportIssue);
    expect(reportIssue.reportId, 'report-1');
    expect(reportIssue.subject, 'Waste pickup');
    expect(reportIssue.description, 'The pickup did not happen.');
    expect(feedback.ticketType, CitizenTicketType.generalAppFeedback);
    expect(feedback.reportId, isNull);
    expect(repository.getTicketById(feedback.id), same(feedback));
    expect(
      repository.getTickets().take(2).toList(),
      containsAll([feedback, reportIssue]),
    );
  });

  test('rejects invalid request fields and missing linked report', () {
    expect(
      () => repository.createTicket(
        ticketType: CitizenTicketType.reportIssue,
        subject: 'ok',
        description: 'valid description',
      ),
      throwsA(isA<TicketValidationException>()),
    );
    expect(
      () => repository.createTicket(
        ticketType: CitizenTicketType.generalAppFeedback,
        subject: 'x',
        description: 'tiny',
      ),
      throwsA(isA<TicketValidationException>()),
    );
    expect(
      () => repository.createTicket(
        ticketType: CitizenTicketType.generalAppFeedback,
        subject: 'valid subject',
        description: '1234',
      ),
      throwsA(isA<TicketValidationException>()),
    );
    expect(
      () => repository.createTicket(
        ticketType: CitizenTicketType.generalAppFeedback,
        subject: List.filled(201, 'a').join(),
        description: 'valid description',
      ),
      throwsA(isA<TicketValidationException>()),
    );
  });

  test('accepts and rejects the exact validation boundaries', () {
    expect(repository.validateSubject('abc'), isNull);
    expect(repository.validateSubject(List.filled(200, 'x').join()), isNull);
    expect(repository.validateSubject('ab'), isNotNull);
    expect(repository.validateSubject(List.filled(201, 'x').join()), isNotNull);
    expect(repository.validateDescription('abcde'), isNull);
    expect(repository.validateDescription('abcd'), isNotNull);
    expect(repository.validateTicketType(null), 'Choose a ticket type.');
  });

  test('updates only the editable fields of an OPEN ticket', () {
    final updated = repository.updateTicket(
      'ticket-1',
      subject: 'Updated subject',
      description: 'Updated description',
    );

    expect(updated.subject, 'Updated subject');
    expect(updated.description, 'Updated description');
    expect(updated.ticketType, CitizenTicketType.reportIssue);
    expect(updated.reportId, 'report-1');
    expect(updated.status, CitizenTicketStatus.open);
    expect(repository.getTicketById('ticket-1'), same(updated));
  });

  test('does not edit, cancel, or confirm tickets in ineligible states', () {
    final resolved = _ticket(
      id: 'resolved',
      status: CitizenTicketStatus.resolved,
    );
    final review = _ticket(id: 'review', status: CitizenTicketStatus.inReview);
    final guarded = CitizenTicketsRepository(
      CitizenTicketsMockDataSource(tickets: [resolved, review]),
    );

    expect(
      () => guarded.updateTicket(
        'review',
        subject: 'Updated subject',
        description: 'Updated description',
      ),
      throwsStateError,
    );
    expect(() => guarded.cancelTicket('resolved'), throwsStateError);
    expect(() => guarded.confirmResolution('review'), throwsStateError);
  });

  test('cancels an OPEN ticket while retaining its repository record', () {
    final cancelled = repository.cancelTicket('ticket-1');

    expect(cancelled.status, CitizenTicketStatus.cancelled);
    expect(
      repository.getTicketById('ticket-1')?.status,
      CitizenTicketStatus.cancelled,
    );
    expect(repository.getAllTickets(), contains(cancelled));
    expect(repository.getTickets(), isEmpty);
  });

  test('confirms a RESOLVED ticket by moving it to CLOSED', () {
    final resolved = _ticket(
      id: 'resolved',
      status: CitizenTicketStatus.resolved,
    );
    final repository = CitizenTicketsRepository(
      CitizenTicketsMockDataSource(tickets: [resolved]),
    );

    final closed = repository.confirmResolution('resolved');

    expect(closed.status, CitizenTicketStatus.closed);
    expect(repository.getTicketById('resolved'), same(closed));
    expect(repository.getTickets(), contains(closed));
  });
}
