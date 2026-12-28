import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/features/company/data/datasources/company_manager_mock_data_source.dart';
import 'package:clean_ops/features/company/data/models/company_profile.dart';
import 'package:clean_ops/features/company/data/models/company_team.dart';
import 'package:clean_ops/features/company/data/repositories/mock_company_manager_repository.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_dashboard_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_profile_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_reports_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_staff_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_teams_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_tickets_cubit.dart';
import 'package:clean_ops/features/company/presentation/views/company_dashboard_view.dart';
import 'package:clean_ops/features/company/presentation/views/company_profile_view.dart';
import 'package:clean_ops/features/company/presentation/views/company_reports_view.dart';
import 'package:clean_ops/features/company/presentation/views/company_staff_view.dart';
import 'package:clean_ops/features/company/presentation/views/company_teams_view.dart';
import 'package:clean_ops/features/company/presentation/views/company_tickets_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('Company Manager DI', () {
    setUp(() async {
      await getIt.reset();
      configureDependencies();
    });

    tearDown(() async {
      await getIt.reset();
    });

    test('registers CompanyManagerRepository and all 6 Company cubits', () async {
      final dashboardCubit = getIt<CompanyDashboardCubit>();
      final profileCubit = getIt<CompanyProfileCubit>();
      final staffCubit = getIt<CompanyStaffCubit>();
      final teamsCubit = getIt<CompanyTeamsCubit>();
      final reportsCubit = getIt<CompanyReportsCubit>();
      final ticketsCubit = getIt<CompanyTicketsCubit>();

      expect(dashboardCubit, isA<CompanyDashboardCubit>());
      expect(profileCubit, isA<CompanyProfileCubit>());
      expect(staffCubit, isA<CompanyStaffCubit>());
      expect(teamsCubit, isA<CompanyTeamsCubit>());
      expect(reportsCubit, isA<CompanyReportsCubit>());
      expect(ticketsCubit, isA<CompanyTicketsCubit>());

      await dashboardCubit.close();
      await profileCubit.close();
      await staffCubit.close();
      await teamsCubit.close();
      await reportsCubit.close();
      await ticketsCubit.close();
    });
  });

  group('Company Manager Views', () {
    testWidgets(
      'Dashboard active view navigates to CompanyReportsView and detail view',
      (tester) async {
        final repo = MockCompanyManagerRepository(
          CompanyManagerMockDataSource.seeded(),
        );
        final router = GoRouter(
          initialLocation: '/company/dashboard',
          routes: [
            GoRoute(
              path: '/company/dashboard',
              builder: (_, _) => BlocProvider(
                create: (_) => CompanyDashboardCubit(repo)..loadDashboard(),
                child: const CompanyDashboardView(),
              ),
            ),
            GoRoute(
              path: '/company/reports',
              builder: (_, _) => BlocProvider(
                create: (_) => CompanyReportsCubit(repo)..loadReports(),
                child: const CompanyReportsView(),
              ),
              routes: [
                GoRoute(
                  path: ':id',
                  builder: (_, state) => BlocProvider(
                    create: (_) =>
                        CompanyReportsCubit(repo)
                          ..loadReportById(state.pathParameters['id']!),
                    child: CompanyReportDetailView(
                      reportId: state.pathParameters['id']!,
                    ),
                  ),
                ),
              ],
            ),
          ],
        );

        await tester.pumpWidget(MaterialApp.router(routerConfig: router));
        await tester.pumpAndSettle();

        expect(find.text('Resolution Rate'), findsOneWidget);
        expect(find.text('Open Backlog'), findsOneWidget);
        expect(find.text('Active Teams'), findsOneWidget);
        expect(find.text('Escalated Tickets'), findsOneWidget);
        expect(find.text('Company Reports'), findsOneWidget);
        expect(find.text('3 reports · 1 resolved'), findsOneWidget);

        await tester.ensureVisible(find.text('Company Reports'));
        await tester.tap(find.text('Company Reports'));
        await tester.pumpAndSettle();

        expect(find.text('Accumulated Waste'), findsOneWidget);
        expect(find.text('Street Cleaning'), findsOneWidget);
        expect(find.text('NO PROOF YET'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Illegal Dumping'),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.text('Illegal Dumping'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Company Managers cannot edit reports'),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.text('Company Managers cannot edit reports'), findsOneWidget);

        await tester.drag(find.byType(ListView), const Offset(0, 1200));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Accumulated Waste'));
        await tester.pumpAndSettle();

        expect(find.text('Report Details'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Company Managers cannot edit reports'),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.text('8.5 / 10'), findsOneWidget);
        expect(
          find.text('The waste was collected and the area cleaned.'),
          findsOneWidget,
        );
        expect(find.text('Company Managers cannot edit reports'), findsOneWidget);
      },
    );

    testWidgets('Dashboard Setup Mode shows Setup Required banner', (
      tester,
    ) async {
      final setupData = CompanyManagerMockDataSource(
        profile: const CompanyProfile(
          id: 'company-setup',
          name: 'Setup Co',
          status: CompanyStatus.active,
          regionName: 'Maadi',
          inviteCode: 'SETUP-1234',
          maxOpsManagers: 3,
          maxTeamMembers: 10,
          occupiedOpsManagers: 0,
          occupiedTeamMembers: 0,
          activeTeamsCount: 0,
          contactEmail: 'ops@setup.co',
        ),
        teams: const [
          CompanyTeam(
            id: 'team-inactive',
            name: 'Maadi Setup Team',
            status: CompanyTeamStatus.inactive,
            maxMembers: 5,
            activeMembersCount: 0,
            pendingMembersCount: 0,
          ),
        ],
      );
      final repo = MockCompanyManagerRepository(setupData);

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider(
            create: (_) => CompanyDashboardCubit(repo)..loadDashboard(),
            child: const CompanyDashboardView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Setup Required'), findsOneWidget);
      expect(find.text('Go to Teams'), findsOneWidget);
      expect(find.text('No reports yet'), findsAtLeastNWidgets(2));
    });

    testWidgets('CompanyProfileView renders invite code and company details', (
      tester,
    ) async {
      final repo = MockCompanyManagerRepository(
        CompanyManagerMockDataSource.seeded(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider(
            create: (_) => CompanyProfileCubit(repo)..loadProfile(),
            child: const CompanyProfileView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('INVITE CODE'), findsOneWidget);
      expect(find.text('COMPANY PROFILE'), findsOneWidget);
      expect(find.text('Green Cairo Cleaning Services'), findsOneWidget);
    });

    testWidgets('CompanyStaffView renders segmented tabs and staff items', (
      tester,
    ) async {
      final repo = MockCompanyManagerRepository(
        CompanyManagerMockDataSource.seeded(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider(
            create: (_) => CompanyStaffCubit(repo)..loadStaff(),
            child: const CompanyStaffView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Approvals & team assignment'), findsOneWidget);
      expect(find.textContaining('Pending Approval ('), findsOneWidget);
      expect(find.textContaining('Ops Managers ('), findsOneWidget);
      expect(find.textContaining('Team Members ('), findsOneWidget);
      expect(find.text('Review Application'), findsAtLeastNWidgets(1));
    });

    testWidgets('CompanyTeamsView renders 1 Team = 1 Service Area cards', (
      tester,
    ) async {
      final repo = MockCompanyManagerRepository(
        CompanyManagerMockDataSource.seeded(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider(
            create: (_) => CompanyTeamsCubit(repo)..loadTeams(),
            child: const CompanyTeamsView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('1 Team = 1 Service Area'), findsOneWidget);
      expect(find.text('Create Team'), findsOneWidget);
    });

    testWidgets('CompanyTicketsView validates note before resolving ticket', (
      tester,
    ) async {
      final repo = MockCompanyManagerRepository(
        CompanyManagerMockDataSource.seeded(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider(
            create: (_) => CompanyTicketsCubit(repo)..loadTickets(),
            child: const CompanyTicketsView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Report requires management attention'), findsOneWidget);

      await tester.tap(find.text('Resolve Ticket'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Resolve Ticket').last);
      await tester.pumpAndSettle();
      expect(find.text('Resolution note is required.'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField),
        'Crew assigned and site cleared',
      );
      await tester.tap(find.text('Resolve Ticket').last);
      await tester.pumpAndSettle();

      expect(find.text('No Escalated Tickets'), findsOneWidget);
    });
  });
}
