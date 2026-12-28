import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_reports_mock_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/features/citizen/home/presentation/view/citizen_home_view.dart';
import 'package:clean_ops/features/citizen/reports/presentation/view/citizen_reports_view.dart';
import 'package:clean_ops/features/citizen/tickets/data/datasources/citizen_tickets_mock_data_source.dart';
import 'package:clean_ops/features/citizen/tickets/data/models/citizen_ticket.dart';
import 'package:clean_ops/features/citizen/tickets/data/repositories/citizen_tickets_repository.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/cubit/citizen_tickets_cubit.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/view/citizen_tickets_view.dart';
import 'package:clean_ops/core/widgets/clean_ops_feedback.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/view/widgets/citizen_ticket_card.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/view/widgets/ticket_badges.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/view/widgets/ticket_form_sheet.dart';
import 'package:clean_ops/shared/presentation/widgets/tickets/ticket_badges.dart';
import 'package:clean_ops/shared/presentation/widgets/tickets/ticket_loading_list.dart';
import 'package:clean_ops/core/widgets/primary_button.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/profile/domain/repositories/user_repository.dart';
import 'package:clean_ops/features/profile/presentation/view/citizen_profile_view.dart';
import 'package:clean_ops/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'test_session_helper.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late CitizenTicketsRepository ticketsRepository;
  late CitizenReportsRepository reportsRepository;

  setUp(() {
    ticketsRepository = CitizenTicketsRepository(
      CitizenTicketsMockDataSource.seeded(now: DateTime(2026, 12, 18)),
      clock: () => DateTime(2026, 12, 18, 12),
    );
    reportsRepository = CitizenReportsRepository(
      CitizenReportsMockDataSource.seeded(now: DateTime(2026, 12, 18)),
    );
  });

  tearDown(() async => reportsRepository.dispose());

  Widget app({
    CitizenTicketsRepository? tickets,
    CitizenReportsRepository? reports,
    double textScale = 1,
  }) => MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: CitizenTicketsView(
      ticketsRepository: tickets ?? ticketsRepository,
      reportsRepository: reports ?? reportsRepository,
    ),
  );

  Future<void> tap(WidgetTester tester, String label) async {
    final finder = find.text(label).last;
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Color badgeBackground(WidgetTester tester, Finder badge) {
    final container = tester.widget<Container>(
      find.descendant(of: badge, matching: find.byType(Container)).first,
    );
    return (container.decoration! as BoxDecoration).color!;
  }

  Finder formTypeBadge() => find.descendant(
    of: find.byType(TicketFormSheet),
    matching: find.byType(TicketTypeBadge),
  );

  testWidgets('shows the ticket list and selected shared bottom tab', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    expect(find.byType(SharedTicketLoadingList), findsOneWidget);
    await tester.pumpAndSettle();

    expect(find.text('Support & Tickets'), findsOneWidget);
    expect(find.text('Help with a report or the app'), findsOneWidget);
    expect(ticketsRepository.getTickets(), hasLength(5));
    await tester.scrollUntilVisible(
      find.text('Escalated demo support ticket'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    expect(find.text('Escalated'), findsOneWidget);
    expect(find.byType(CitizenTicketCard), findsAtLeastNWidgets(1));
    expect(find.text('Tickets'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.selected == true &&
            widget.properties.label == 'Tickets',
      ),
      findsOneWidget,
    );
    final escalatedBadge = find.ancestor(
      of: find.text('Escalated'),
      matching: find.byType(SharedTicketStatusBadge),
    );
    expect(
      badgeBackground(tester, escalatedBadge.first),
      const Color(0xFFFDEEEA),
    );
  });

  testWidgets('shows the empty state and keeps New Ticket and bottom nav', (
    tester,
  ) async {
    final emptyRepository = CitizenTicketsRepository(
      CitizenTicketsMockDataSource(tickets: []),
    );
    await tester.pumpWidget(app(tickets: emptyRepository));
    await tester.pumpAndSettle();

    expect(find.text('No tickets yet'), findsOneWidget);
    expect(find.text('New Ticket'), findsOneWidget);
    expect(find.text('Tickets'), findsOneWidget);
  });

  testWidgets('error state offers Retry and reloads the list', (tester) async {
    final failingRepository = _FailOnceUiRepository(
      CitizenTicketsMockDataSource.seeded(now: DateTime(2026, 12, 18)),
    );
    await tester.pumpWidget(app(tickets: failingRepository));
    await tester.pumpAndSettle();

    expect(find.text('Unable to load tickets'), findsOneWidget);
    await tap(tester, 'Retry');
    expect(ticketsRepository.getTickets(), hasLength(5));
    expect(find.byType(CitizenTicketCard), findsAtLeastNWidgets(1));
  });

  testWidgets('switching type hides and restores the linked report selector', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tap(tester, 'New Ticket');

    expect(find.text('LINKED REPORT · REQUIRED'), findsOneWidget);
    await tap(tester, 'App Issue / General Feedback');
    expect(find.text('LINKED REPORT · REQUIRED'), findsNothing);
    await tap(tester, 'Issue with a Waste Report');
    expect(find.text('LINKED REPORT · REQUIRED'), findsOneWidget);
  });

  testWidgets('first created ticket moves the same screen out of Empty', (
    tester,
  ) async {
    final emptyRepository = CitizenTicketsRepository(
      CitizenTicketsMockDataSource(tickets: []),
      clock: () => DateTime(2026, 12, 18, 12),
    );
    await tester.pumpWidget(app(tickets: emptyRepository));
    await tester.pumpAndSettle();
    expect(find.text('No tickets yet'), findsOneWidget);
    final originatingCubit = tester
        .element(find.byType(CleanOpsEmptyState))
        .read<CitizenTicketsCubit>();

    await tap(tester, 'New Ticket');
    await tap(tester, 'App Issue / General Feedback');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Map suggestion');
    await tester.enterText(fields.at(1), 'The map needs clearer labels.');
    await tap(tester, 'Submit Ticket');

    expect(find.text('No tickets yet'), findsNothing);
    expect(find.text('Map suggestion'), findsOneWidget);
    expect(
      tester
          .element(find.byType(CitizenTicketCard).first)
          .read<CitizenTicketsCubit>(),
      same(originatingCubit),
    );
  });

  testWidgets(
    'validates required fields and does not submit without a report',
    (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tap(tester, 'New Ticket');
      await tap(tester, 'Submit Ticket');

      expect(find.text('Select one of your reports.'), findsOneWidget);
      expect(find.text('Enter a subject.'), findsOneWidget);
      expect(find.text('Enter a description.'), findsOneWidget);
      expect(ticketsRepository.getAllTickets(), hasLength(6));
    },
  );

  testWidgets('creates REPORT_ISSUE with a selected shared report', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    final originatingCubit = tester
        .element(find.byType(CitizenTicketCard).first)
        .read<CitizenTicketsCubit>();
    await tap(tester, 'New Ticket');
    await tap(tester, 'Select one of your reports');
    await tap(tester, 'Al-Nasr Rd, near school gate');

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Overflowing bin');
    await tester.enterText(fields.at(1), 'The bin is still overflowing.');
    await tap(tester, 'Submit Ticket');

    expect(find.text('Overflowing bin'), findsOneWidget);
    final created = ticketsRepository.getAllTickets().singleWhere(
      (ticket) => ticket.subject == 'Overflowing bin',
    );
    expect(created.ticketType, CitizenTicketType.reportIssue);
    expect(created.reportId, 'report-nasr-road');
    expect(
      tester
          .element(find.byType(CitizenTicketCard).first)
          .read<CitizenTicketsCubit>(),
      same(originatingCubit),
    );
  });

  testWidgets('edits only subject and description of an OPEN ticket', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    final cubit = tester
        .element(find.byType(CitizenTicketCard).first)
        .read<CitizenTicketsCubit>();
    final original = ticketsRepository.getTicketById('demo-ticket-open')!;
    await tap(tester, 'Edit');

    expect(find.text('TICKET TYPE · CANNOT BE CHANGED'), findsOneWidget);
    expect(find.text('LINKED REPORT'), findsOneWidget);
    expect(badgeBackground(tester, formTypeBadge()), const Color(0xFFEEEDFD));
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Updated ticket subject');
    await tester.enterText(fields.at(1), 'Updated issue description.');
    await tap(tester, 'Save Changes');

    final updated = ticketsRepository.getTicketById(original.id)!;
    expect(updated.subject, 'Updated ticket subject');
    expect(updated.description, 'Updated issue description.');
    expect(updated.ticketType, original.ticketType);
    expect(updated.reportId, original.reportId);
    expect(
      tester
          .element(find.byType(CitizenTicketCard).first)
          .read<CitizenTicketsCubit>(),
      same(cubit),
    );
  });

  testWidgets('Edit shows the General Feedback type color', (tester) async {
    final feedback = CitizenTicket(
      id: 'open-feedback',
      ticketType: CitizenTicketType.generalAppFeedback,
      subject: 'Map feedback',
      description: 'Please improve the map.',
      createdAt: DateTime(2026, 12, 18),
      status: CitizenTicketStatus.open,
    );
    final repository = CitizenTicketsRepository(
      CitizenTicketsMockDataSource(tickets: [feedback]),
    );
    await tester.pumpWidget(app(tickets: repository));
    await tester.pumpAndSettle();
    await tap(tester, 'Edit');

    expect(badgeBackground(tester, formTypeBadge()), const Color(0xFFF1EEFB));
    expect(
      tester.widget<TicketTypeBadge>(formTypeBadge()).type,
      CitizenTicketType.generalAppFeedback,
    );
  });

  testWidgets(
    'empty report choices are disabled and REPORT_ISSUE cannot submit',
    (tester) async {
      final noReportsRepository = CitizenReportsRepository(
        CitizenReportsMockDataSource(initialReports: const []),
      );
      addTearDown(noReportsRepository.dispose);
      final ticketCount = ticketsRepository.getAllTickets().length;
      await tester.pumpWidget(app(reports: noReportsRepository));
      await tester.pumpAndSettle();
      await tap(tester, 'New Ticket');
      // With zero active reports, the form defaults to General Feedback (#123).
      await tap(tester, 'Issue with a Waste Report');

      expect(find.text('No reports available'), findsOneWidget);
      final reportSelector = find
          .ancestor(
            of: find.text('No reports available'),
            matching: find.byType(InkWell),
          )
          .first;
      expect(tester.widget<InkWell>(reportSelector).onTap, isNull);
      await tester.tap(find.text('No reports available'));
      await tester.pumpAndSettle();
      expect(find.text('Select a report'), findsNothing);

      final issueFields = find.byType(TextFormField);
      await tester.enterText(issueFields.at(0), 'Waste issue');
      await tester.enterText(issueFields.at(1), 'The report needs attention.');
      await tap(tester, 'Submit Ticket');
      expect(find.text('Select one of your reports.'), findsOneWidget);
      expect(ticketsRepository.getAllTickets(), hasLength(ticketCount));
    },
  );

  testWidgets('General Feedback submits with no available report choices', (
    tester,
  ) async {
    final noReportsRepository = CitizenReportsRepository(
      CitizenReportsMockDataSource(initialReports: const []),
    );
    addTearDown(noReportsRepository.dispose);
    await tester.pumpWidget(app(reports: noReportsRepository));
    await tester.pumpAndSettle();
    await tap(tester, 'New Ticket');
    await tap(tester, 'App Issue / General Feedback');
    expect(find.text('No reports available'), findsNothing);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'App feedback');
    await tester.enterText(fields.at(1), 'Please improve the map.');
    await tap(tester, 'Submit Ticket');

    final created = ticketsRepository.getAllTickets().singleWhere(
      (ticket) => ticket.subject == 'App feedback',
    );
    expect(created.ticketType, CitizenTicketType.generalAppFeedback);
    expect(created.reportId, isNull);
  });

  testWidgets(
    'rapid duplicate Submit creates one ticket and can submit again',
    (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      final ticketCount = ticketsRepository.getAllTickets().length;
      await tap(tester, 'New Ticket');
      await tap(tester, 'Select one of your reports');
      await tap(tester, 'Al-Nasr Rd, near school gate');
      final firstFields = find.byType(TextFormField);
      await tester.enterText(firstFields.at(0), 'Rapid submit test');
      await tester.enterText(firstFields.at(1), 'A valid ticket description.');

      final submit = tester.widget<PrimaryButton>(find.byType(PrimaryButton));
      final submitCallback = submit.onPressed!;
      submitCallback();
      submitCallback();
      await tester.pumpAndSettle();

      expect(ticketsRepository.getAllTickets(), hasLength(ticketCount + 1));
      expect(
        ticketsRepository.getAllTickets().where(
          (ticket) => ticket.subject == 'Rapid submit test',
        ),
        hasLength(1),
      );

      await tap(tester, 'New Ticket');
      await tap(tester, 'App Issue / General Feedback');
      final secondFields = find.byType(TextFormField);
      await tester.enterText(secondFields.at(0), 'Second valid ticket');
      await tester.enterText(secondFields.at(1), 'A second description.');
      await tap(tester, 'Submit Ticket');
      expect(ticketsRepository.getAllTickets(), hasLength(ticketCount + 2));
    },
  );

  testWidgets('rapid duplicate Save updates an OPEN ticket once', (
    tester,
  ) async {
    final repository = _CountingTicketsRepository(
      CitizenTicketsMockDataSource.seeded(now: DateTime(2026, 12, 18)),
    );
    await tester.pumpWidget(app(tickets: repository));
    await tester.pumpAndSettle();
    await tap(tester, 'Edit');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Saved once');
    await tester.enterText(fields.at(1), 'Updated description.');

    final submit = tester.widget<PrimaryButton>(find.byType(PrimaryButton));
    final saveCallback = submit.onPressed!;
    saveCallback();
    saveCallback();
    await tester.pumpAndSettle();

    expect(repository.updateCalls, 1);
    expect(repository.getTicketById('demo-ticket-open')?.subject, 'Saved once');
  });

  testWidgets('closing Edit discards unsaved field changes', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    final original = ticketsRepository.getTicketById('demo-ticket-open')!;
    await tap(tester, 'Edit');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Unsaved subject');
    await tester.enterText(fields.at(1), 'Unsaved description.');
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    final unchanged = ticketsRepository.getTicketById(original.id)!;
    expect(unchanged.subject, original.subject);
    expect(unchanged.description, original.description);
  });

  testWidgets('actual GoRouter provides repositories and routes Citizen tabs', (
    tester,
  ) async {
    getIt.registerSingleton<CitizenReportsRepository>(
      CitizenReportsRepository(CitizenReportsMockDataSource.seeded()),
    );
    getIt.registerSingleton<CitizenTicketsRepository>(
      CitizenTicketsRepository(CitizenTicketsMockDataSource.seeded()),
    );
    configureDependencies();
    if (getIt.isRegistered<UserRepository>()) {
      getIt.unregister<UserRepository>();
    }
    getIt.registerSingleton<UserRepository>(_StubCitizenUserRepository());
    addTearDown(installTestSessionToken());
    addTearDown(getIt.reset);
    await tester.pumpWidget(const CleanOpsApp());
    AppRouter.router.go('/citizen/tickets');
    await tester.pumpAndSettle();

    final ticketsView = find.byType(CitizenTicketsView);
    expect(ticketsView, findsOneWidget);
    final tickets = tester
        .element(ticketsView)
        .read<CitizenTicketsRepository>();
    final reports = tester
        .element(ticketsView)
        .read<CitizenReportsRepository>();
    expect(tickets.getTickets(), isNotEmpty);
    expect(reports.getReports(), isNotEmpty);
    final cubit = tester
        .element(find.byType(CitizenTicketCard).first)
        .read<CitizenTicketsCubit>();

    await tap(tester, 'New Ticket');
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(
      tester
          .element(find.byType(CitizenTicketCard).first)
          .read<CitizenTicketsCubit>(),
      same(cubit),
    );

    Future<void> tapTab(String label, String path, Type viewType) async {
      await tester.tap(find.text(label).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(viewType), findsOneWidget);
      expect(
        AppRouter.router.routerDelegate.currentConfiguration.uri.path,
        path,
      );
    }

    await tapTab('Reports', '/citizen/reports', CitizenReportsView);
    await tapTab('Tickets', '/citizen/tickets', CitizenTicketsView);
    await tapTab('Home', '/citizen/home', CitizenHomeView);
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    expect(find.byType(CitizenProfileView), findsOneWidget);
    expect(
      AppRouter.router.routerDelegate.currentConfiguration.uri.path,
      '/citizen/profile',
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a narrow viewport with larger text and a scrollable form', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 560);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(app(textScale: 1.4));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tap(tester, 'New Ticket');
    await tester.ensureVisible(find.text('DESCRIPTION · REQUIRED'));
    await tester.pump();
    await tester.ensureVisible(find.text('Submit Ticket'));
    await tester.pump();

    expect(find.text('Submit Ticket'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Keep and Delete have distinct outcomes and retain history', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tap(tester, 'Delete');
    await tap(tester, 'Keep Ticket');
    expect(
      ticketsRepository.getTicketById('demo-ticket-open')?.status,
      CitizenTicketStatus.open,
    );

    await tap(tester, 'Delete');
    await tap(tester, 'Delete Ticket');
    expect(find.text('Bin still overflowing after cleanup'), findsNothing);
    expect(
      ticketsRepository.getTicketById('demo-ticket-open')?.status,
      CitizenTicketStatus.cancelled,
    );
  });

  testWidgets(
    'confirmation closes a resolved ticket without leaving the list',
    (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Map pin feedback'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      final confirmButton = find.widgetWithText(
        FilledButton,
        'Confirm Resolution',
      );
      await tester.ensureVisible(confirmButton);
      await tester.pumpAndSettle();
      await tester.tap(confirmButton);
      await tester.pumpAndSettle();
      expect(find.text('Confirm resolution?'), findsOneWidget);
      await tap(tester, 'Keep Open');
      expect(
        ticketsRepository.getTicketById('demo-ticket-resolved')?.status,
        CitizenTicketStatus.resolved,
      );
      await tap(tester, 'Confirm Resolution');
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Confirm Resolution'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        ticketsRepository.getTicketById('demo-ticket-resolved')?.status,
        CitizenTicketStatus.closed,
      );
      expect(find.text('Support & Tickets'), findsOneWidget);
      expect(find.text('Confirm Resolution'), findsNothing);
      expect(find.text('Closed'), findsNWidgets(2));
    },
  );
}

class _StubCitizenUserRepository implements UserRepository {
  @override
  Future<CitizenUserModel> getMe() async => const CitizenUserModel(
    id: 'cit-test-1',
    fullName: 'Mariam Test',
    email: 'mariam@cleanops.test',
    role: 'CITIZEN',
    accountStatus: 'ACTIVE',
    authProvider: 'LOCAL',
  );

  @override
  Future<CitizenUserModel> updateMe({
    required String fullName,
    String? phone,
  }) => getMe();
}

class _FailOnceUiRepository extends CitizenTicketsRepository {
  _FailOnceUiRepository(super.source);

  bool _shouldFail = true;

  @override
  List<CitizenTicket> getTickets() {
    if (_shouldFail) {
      _shouldFail = false;
      throw StateError('temporary ticket read failure');
    }
    return super.getTickets();
  }
}

class _CountingTicketsRepository extends CitizenTicketsRepository {
  _CountingTicketsRepository(super.source);

  int updateCalls = 0;

  @override
  CitizenTicket updateTicket(
    String id, {
    required String subject,
    required String description,
  }) {
    updateCalls++;
    return super.updateTicket(id, subject: subject, description: description);
  }
}
