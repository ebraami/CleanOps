import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_reports_mock_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:clean_ops/features/citizen/tickets/data/datasources/citizen_tickets_mock_data_source.dart';
import 'package:clean_ops/features/citizen/tickets/data/models/citizen_ticket.dart';
import 'package:clean_ops/features/citizen/tickets/data/repositories/citizen_tickets_repository.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/cubit/citizen_tickets_cubit.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/cubit/citizen_tickets_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late CitizenTicketsRepository ticketsRepository;
  late CitizenReportsRepository reportsRepository;
  late CitizenTicketsCubit cubit;

  setUp(() {
    ticketsRepository = CitizenTicketsRepository(
      CitizenTicketsMockDataSource.seeded(now: DateTime(2026, 12, 18)),
    );
    reportsRepository = CitizenReportsRepository(
      CitizenReportsMockDataSource.seeded(now: DateTime(2026, 12, 18)),
    );
    cubit = CitizenTicketsCubit(ticketsRepository, reportsRepository);
  });

  tearDown(() async {
    await cubit.close();
    await reportsRepository.dispose();
  });

  test('emits loading then loaded with report choices', () {
    expect(cubit.state.status, CitizenTicketsStatus.loading);
    cubit.load();

    expect(cubit.state.status, CitizenTicketsStatus.loaded);
    expect(cubit.state.tickets, hasLength(5));
    expect(cubit.state.availableReports, hasLength(3));
  });

  test('emits empty when no active tickets exist', () {
    final emptyTicketsRepository = CitizenTicketsRepository(
      CitizenTicketsMockDataSource(tickets: []),
    );
    final emptyCubit = CitizenTicketsCubit(
      emptyTicketsRepository,
      reportsRepository,
    );
    addTearDown(emptyCubit.close);

    emptyCubit.load();

    expect(emptyCubit.state.status, CitizenTicketsStatus.empty);
    expect(emptyCubit.state.tickets, isEmpty);
  });

  test('reports load error and Retry reloads successfully', () {
    final failing = _FailOnceRepository(
      CitizenTicketsMockDataSource.seeded(now: DateTime(2026, 12, 18)),
    );
    final retryCubit = CitizenTicketsCubit(failing, reportsRepository);
    addTearDown(retryCubit.close);

    retryCubit.load();
    expect(retryCubit.state.status, CitizenTicketsStatus.error);
    expect(retryCubit.state.errorMessage, isNotNull);

    retryCubit.retry();
    expect(retryCubit.state.status, CitizenTicketsStatus.loaded);
    expect(retryCubit.state.tickets, hasLength(5));
  });

  test(
    'create, cancel, and confirm update the current list immediately',
    () async {
      cubit.load();
      final reportId = reportsRepository.getReports().first.id;
      final created = await cubit.createTicket(
        ticketType: CitizenTicketType.reportIssue,
        reportId: reportId,
        subject: 'New ticket',
        description: 'A valid description.',
      );
      expect(created, isTrue);
      expect(cubit.state.tickets.first.subject, 'New ticket');

      final open = cubit.state.tickets.first;
      expect(await cubit.cancelTicket(open.id), isTrue);
      expect(
        cubit.state.tickets.any((ticket) => ticket.id == open.id),
        isFalse,
      );
      expect(
        ticketsRepository.getTicketById(open.id)?.status,
        CitizenTicketStatus.cancelled,
      );

      expect(await cubit.confirmResolution('demo-ticket-resolved'), isTrue);
      expect(
        cubit.state.tickets
            .firstWhere((ticket) => ticket.id == 'demo-ticket-resolved')
            .status,
        CitizenTicketStatus.closed,
      );
    },
  );

  test('prevents create without a selected own report', () async {
    cubit.load();
    final result = await cubit.createTicket(
      ticketType: CitizenTicketType.reportIssue,
      subject: 'Waste issue',
      description: 'A valid description.',
    );

    expect(result, isFalse);
    expect(cubit.state.errorMessage, 'Select one of your reports.');
    expect(ticketsRepository.getAllTickets(), hasLength(6));
  });

  test('rejects status-ineligible update and delete operations', () async {
    cubit.load();
    final inReview = ticketsRepository.getTicketById('demo-ticket-review')!;
    final resolved = ticketsRepository.getTicketById('demo-ticket-resolved')!;

    expect(
      await cubit.updateTicket(
        id: inReview.id,
        subject: 'Updated subject',
        description: 'Updated description.',
      ),
      isFalse,
    );
    expect(await cubit.cancelTicket(resolved.id), isFalse);
    expect(
      ticketsRepository.getTicketById(inReview.id)?.subject,
      inReview.subject,
    );
    expect(
      ticketsRepository.getTicketById(resolved.id)?.status,
      CitizenTicketStatus.resolved,
    );
  });
}

class _FailOnceRepository extends CitizenTicketsRepository {
  _FailOnceRepository(super.source);

  bool _shouldFail = true;

  @override
  List<CitizenTicket> getTickets() {
    if (_shouldFail) {
      _shouldFail = false;
      throw StateError('temporary fixture read failure');
    }
    return super.getTickets();
  }
}
