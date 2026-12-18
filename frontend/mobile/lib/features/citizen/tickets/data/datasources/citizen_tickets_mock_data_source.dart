import 'package:clean_ops/features/citizen/tickets/data/models/citizen_ticket.dart';

class CitizenTicketsMockDataSource {
  CitizenTicketsMockDataSource({required Iterable<CitizenTicket> tickets})
    : _tickets = {for (final ticket in tickets) ticket.id: ticket};

  factory CitizenTicketsMockDataSource.seeded({DateTime? now}) {
    final time = now ?? DateTime.now();
    return CitizenTicketsMockDataSource(
      tickets: [
        CitizenTicket(
          id: 'demo-ticket-open',
          ticketType: CitizenTicketType.reportIssue,
          subject: 'Bin still overflowing after cleanup',
          description: 'The bin was emptied but litter is still around it.',
          createdAt: time.subtract(const Duration(hours: 2)),
          status: CitizenTicketStatus.open,
          reportId: 'report-nasr-road',
        ),
        CitizenTicket(
          id: 'demo-ticket-review',
          ticketType: CitizenTicketType.reportIssue,
          subject: 'Collection vehicle did not arrive',
          description: 'The reported collection has not taken place yet.',
          createdAt: time.subtract(const Duration(days: 1)),
          status: CitizenTicketStatus.inReview,
          reportId: 'report-makram-ebeid',
        ),
        CitizenTicket(
          id: 'demo-ticket-resolved',
          ticketType: CitizenTicketType.generalAppFeedback,
          subject: 'Map pin feedback',
          description: 'The map pin was difficult to adjust.',
          createdAt: time.subtract(const Duration(days: 6)),
          status: CitizenTicketStatus.resolved,
        ),
        CitizenTicket(
          id: 'demo-ticket-closed',
          ticketType: CitizenTicketType.generalAppFeedback,
          subject: 'Thank you for the support',
          description: 'The app issue has been resolved.',
          createdAt: time.subtract(const Duration(days: 8)),
          status: CitizenTicketStatus.closed,
        ),
        CitizenTicket(
          id: 'demo-ticket-escalated',
          ticketType: CitizenTicketType.generalAppFeedback,
          subject: 'Escalated demo support ticket',
          description: 'Demo fixture for the escalated status appearance.',
          createdAt: time.subtract(const Duration(days: 4)),
          status: CitizenTicketStatus.escalated,
        ),
        // Kept as a demo history record; cancelled tickets are not active-list rows.
        CitizenTicket(
          id: 'demo-ticket-cancelled',
          ticketType: CitizenTicketType.generalAppFeedback,
          subject: 'Cancelled demo ticket',
          description: 'Demo history fixture.',
          createdAt: time.subtract(const Duration(days: 10)),
          status: CitizenTicketStatus.cancelled,
        ),
      ],
    );
  }

  final Map<String, CitizenTicket> _tickets;

  List<CitizenTicket> get tickets => List.unmodifiable(_tickets.values);

  CitizenTicket? find(String id) => _tickets[id];

  void save(CitizenTicket ticket) => _tickets[ticket.id] = ticket;

  void replaceAll(Iterable<CitizenTicket> tickets) {
    _tickets
      ..clear()
      ..addEntries(tickets.map((ticket) => MapEntry(ticket.id, ticket)));
  }

  void clear() => _tickets.clear();
}
