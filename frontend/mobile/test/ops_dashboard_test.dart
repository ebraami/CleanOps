import 'package:clean_ops/features/ops/dashboard/presentation/cubit/ops_dashboard_cubit.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/cubit/ops_dashboard_state.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/ops_dashboard_view.dart';
import 'package:clean_ops/features/ops/shared/presentation/view/ops_navigation_shell.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_badge.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_time.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/assignment_detail_view.dart';
import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/shared/data/datasources/shared_assignment_mock_data_source.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'test_session_helper.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  SharedAssignmentRepository repository() {
    final result = SharedAssignmentRepository(
      SharedAssignmentMockDataSource.seeded(),
      clock: () => DateTime(2026, 12, 21, 12),
    );
    addTearDown(result.dispose);
    return result;
  }

  test(
    'loads the paired area, filters and follows repository updates',
    () async {
      final repo = repository();
      final cubit = OpsDashboardCubit(repo);
      addTearDown(cubit.close);
      expect(cubit.state, isA<OpsDashboardLoading>());
      cubit.load();
      var state = cubit.state as OpsDashboardReady;
      expect(state.area.teamId, state.team.id);
      expect(state.reports, isNotEmpty);
      expect(
        state.reports.every(
          (report) => report.location.areaId == state.area.id,
        ),
        isTrue,
      );
      expect(state.pendingProofReviews, 1);
      cubit.selectFilter(ReportStatus.pendingAi);
      state = cubit.state as OpsDashboardReady;
      expect(state.visibleReports.map((report) => report.id), [
        'report-dispatch-pending-ai',
      ]);
      repo.retryAiAnalysis(
        reportId: 'report-dispatch-pending-ai',
        operationsManagerId: state.team.opsManagerId,
      );
      await Future<void>.delayed(Duration.zero);
      state = cubit.state as OpsDashboardReady;
      expect(state.filter, ReportStatus.pendingAi);
      expect(state.visibleReports, isEmpty);
      expect(
        state.reports
            .singleWhere((report) => report.id == 'report-dispatch-pending-ai')
            .status,
        ReportStatus.analyzed,
      );
    },
  );

  test('missing manager shows a recoverable failure', () async {
    final cubit = OpsDashboardCubit(
      repository(),
      operationsManagerId: 'unknown',
    );
    addTearDown(cubit.close);
    cubit.load();
    expect(cubit.state, isA<OpsDashboardFailure>());
    cubit.load();
    expect(cubit.state, isA<OpsDashboardFailure>());
  });

  test(
    'all dashboard filters use the paired area and reopened can dispatch',
    () async {
      final repo = repository();
      final cubit = OpsDashboardCubit(repo, mockActionDelay: Duration.zero)
        ..load();
      addTearDown(cubit.close);
      for (final filter in OpsDashboardView.filters) {
        cubit.selectFilter(filter);
        final state = cubit.state as OpsDashboardReady;
        expect(
          state.visibleReports,
          repo.reports(areaId: state.area.id, status: filter),
        );
      }
      expect(await cubit.dispatch('report-dispatch-reopened', null), isTrue);
      expect(
        repo.reportById('report-dispatch-reopened')!.status,
        ReportStatus.assigned,
      );
    },
  );

  test(
    'dispatch updates the shared repository and reports conflicts',
    () async {
      final repo = repository();
      final cubit = OpsDashboardCubit(repo)..load();
      addTearDown(cubit.close);
      final first = cubit.dispatch(
        'report-dispatch-analyzed',
        'Use the north gate',
      );
      expect(await cubit.dispatch('report-dispatch-analyzed', null), isFalse);
      expect(await first, isTrue);
      expect(
        repo.reportById('report-dispatch-analyzed')!.status,
        ReportStatus.assigned,
      );
      expect(
        repo
            .assignments()
            .singleWhere((item) => item.reportId == 'report-dispatch-analyzed')
            .instructions,
        'Use the north gate',
      );
      expect(await cubit.dispatch('report-dispatch-analyzed', null), isFalse);
      expect(
        (cubit.state as OpsDashboardReady).actionError,
        'This report already has an active assignment.',
      );
    },
  );

  testWidgets('filter, retry and dispatch use the same repository', (
    tester,
  ) async {
    final repo = repository();
    await tester.pumpWidget(
      MaterialApp(home: OpsDashboardView(repository: repo)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nasr City'), findsOneWidget);
    expect(find.text('Open Area Backlog'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Analyzing'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Makram Ebeid St, Block 7'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Makram Ebeid St, Block 7'));
    await tester.pumpAndSettle();
    expect(find.textContaining('AI analysis unavailable'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Retry AI Analysis'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Retry AI Analysis'));
    await tester.pump();
    expect(find.text('Retrying…'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(
      repo.reportById('report-dispatch-pending-ai')!.status,
      ReportStatus.analyzed,
    );
    expect(find.text('Dispatch'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Dispatch'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(
      find.widgetWithText(OutlinedButton, 'Dispatch'),
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Dispatch'));
    await tester.pumpAndSettle();
    expect(
      find.text('Only your own paired team can receive this dispatch'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), 'Bring bags');
    await tester.ensureVisible(find.text('Confirm Dispatch'));
    await tester.tap(find.text('Confirm Dispatch'));
    await tester.pump();
    expect(find.text('Dispatching…'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(
      repo.reportById('report-dispatch-pending-ai')!.status,
      ReportStatus.assigned,
    );
    expect(
      repo
          .assignments()
          .singleWhere((item) => item.reportId == 'report-dispatch-pending-ai')
          .instructions,
      'Bring bags',
    );
    expect(find.text('Dispatch'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('No reports for this filter.'), findsOneWidget);
  });

  testWidgets('stale dispatch displays the conflict banner', (tester) async {
    final repo = repository();
    await tester.pumpWidget(
      MaterialApp(home: OpsDashboardView(repository: repo)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Analyzed'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Al-Nasr Rd, near school gate'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Al-Nasr Rd, near school gate'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Dispatch'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(
      find.widgetWithText(OutlinedButton, 'Dispatch'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Dispatch'));
    await tester.pumpAndSettle();
    repo.dispatchReport(
      reportId: 'report-dispatch-analyzed',
      teamId: 'team-a',
      operationsManagerId: 'user-ops-manager',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Dispatch'));
    await tester.pumpAndSettle();
    expect(
      find.text('This report already has an active assignment.'),
      findsOneWidget,
    );
    expect(
      repo.assignments().where(
        (item) => item.reportId == 'report-dispatch-analyzed',
      ),
      hasLength(1),
    );
  });

  testWidgets('KPI cards select report filters and open pending reviews', (
    tester,
  ) async {
    final repo = repository();
    getIt.registerSingleton<SharedAssignmentRepository>(repo);
    addTearDown(installTestSessionToken());
    addTearDown(() async => getIt.unregister<SharedAssignmentRepository>());
    final router = AppRouter.router..go('/ops/dashboard');
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    for (final entry in {
      'Analyzing Queue': 'Analyzing',
      'Reopened Alerts': 'Reopened',
      'Open Area Backlog': 'All',
    }.entries) {
      await tester.ensureVisible(find.text(entry.key));
      await tester.tap(find.text(entry.key));
      await tester.pumpAndSettle();
      final chip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, entry.value),
      );
      expect(chip.selected, isTrue);
    }

    await tester.ensureVisible(find.text('Pending Proof Reviews'));
    await tester.tap(find.text('Pending Proof Reviews'));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/ops/assignments');
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Pending Review'))
          .selected,
      isTrue,
    );

    Finder navTab(String label) => find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          widget.properties.button == true &&
          widget.properties.label == label,
    );
    await tester.tap(navTab('Assignments'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Assigned'));
    await tester.pumpAndSettle();
    await tester.tap(navTab('Dashboard'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Pending Proof Reviews'));
    await tester.tap(find.text('Pending Proof Reviews'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Pending Review'))
          .selected,
      isTrue,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'active assignment statuses open the report-matched detail and preserve filter',
    (tester) async {
      final repo = repository();
      getIt.registerSingleton<SharedAssignmentRepository>(repo);
      addTearDown(installTestSessionToken());
      addTearDown(() async => getIt.unregister<SharedAssignmentRepository>());
      final router = AppRouter.router..go('/ops/dashboard');
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pending Proof Reviews'));
      await tester.pumpAndSettle();
      final cancelledFilter = find.widgetWithText(ChoiceChip, 'Cancelled');
      await tester.ensureVisible(cancelledFilter);
      await tester.pumpAndSettle();
      await tester.tap(cancelledFilter);
      await tester.pumpAndSettle();
      Finder navTab(String label) => find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.button == true &&
            widget.properties.label == label,
      );
      await tester.tap(navTab('Dashboard'));
      await tester.pumpAndSettle();

      final cases = <({String filter, String address, String assignmentId})>[
        (
          filter: 'Assigned',
          address: 'Nasr City, Block 12',
          assignmentId: 'assignment-assigned',
        ),
        (
          filter: 'In Progress',
          address: 'Makram Ebeid St, Block 3',
          assignmentId: 'assignment-in-progress',
        ),
        (
          filter: 'Pending Review',
          address: 'Al-Nasr Rd, near metro',
          assignmentId: 'assignment-pending-review',
        ),
      ];
      for (var index = 0; index < cases.length; index++) {
        if (index > 0) {
          await tester.tap(navTab('Dashboard'));
          await tester.pumpAndSettle();
          await tester.pageBack();
          await tester.pumpAndSettle();
        }
        final testCase = cases[index];
        await tester.ensureVisible(
          find.widgetWithText(ChoiceChip, testCase.filter),
        );
        await tester.tap(find.widgetWithText(ChoiceChip, testCase.filter));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text(testCase.address),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text(testCase.address));
        await tester.tap(find.text(testCase.address));
        await tester.pumpAndSettle();
        expect(find.text('View in Assignments'), findsOneWidget);
        await tester.ensureVisible(find.text('View in Assignments'));
        await tester.tap(find.text('View in Assignments'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<AssignmentDetailView>(find.byType(AssignmentDetailView))
              .assignmentId,
          testCase.assignmentId,
        );

        if (index == 0) {
          // A duplicate route request must replace the current detail route,
          // not stack another copy or disturb the existing Assignments Cubit.
          router.go(
            '/ops/assignments',
            extra: <String, String>{
              'assignmentId': testCase.assignmentId,
              'reportId': 'report-assigned',
            },
          );
          await tester.pumpAndSettle();
          expect(find.byType(AssignmentDetailView), findsOneWidget);
        }

        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Cancelled'))
              .selected,
          isTrue,
        );
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('completed and cancelled assignments do not show a detail link', (
    tester,
  ) async {
    for (final terminalStatus in [
      AssignmentStatus.completed,
      AssignmentStatus.cancelled,
    ]) {
      final seed = SharedAssignmentMockDataSource.seeded();
      final source = SharedAssignmentMockDataSource(
        areas: seed.areas,
        teams: seed.teams,
        cleaners: seed.cleaners,
        managers: seed.managers,
        reports: seed.reports,
        assignments: seed.assignments.map(
          (assignment) => assignment.reportId == 'report-assigned'
              ? assignment.copyWith(status: terminalStatus)
              : assignment,
        ),
        proofs: seed.proofs,
        activeCompanyIds: const ['company-cleanops'],
      );
      final repo = SharedAssignmentRepository(source);
      await tester.pumpWidget(
        MaterialApp(home: OpsDashboardView(repository: repo)),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Assigned'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Assigned'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Nasr City, Block 12'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Nasr City, Block 12'));
      await tester.pumpAndSettle();
      expect(find.text('Report Details'), findsOneWidget);
      expect(find.text('View in Assignments'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      repo.dispose();
    }
  });

  testWidgets('mismatched assignment request never opens another report', (
    tester,
  ) async {
    final repo = repository();
    getIt.registerSingleton<SharedAssignmentRepository>(repo);
    addTearDown(installTestSessionToken());
    addTearDown(() async => getIt.unregister<SharedAssignmentRepository>());
    final router = AppRouter.router
      ..go(
        '/ops/assignments',
        extra: <String, String>{
          'assignmentId': 'assignment-assigned',
          'reportId': 'different-report',
        },
      );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.byType(AssignmentDetailView), findsNothing);
    expect(find.text('Assignment not found for this report.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'assigned report without a matching assignment offers no detail link',
    (tester) async {
      final seed = SharedAssignmentMockDataSource.seeded();
      final source = SharedAssignmentMockDataSource(
        areas: seed.areas,
        teams: seed.teams,
        cleaners: seed.cleaners,
        managers: seed.managers,
        reports: seed.reports,
        assignments: seed.assignments.where(
          (a) => a.reportId != 'report-assigned',
        ),
        proofs: seed.proofs,
        activeCompanyIds: const ['company-cleanops'],
      );
      final repo = SharedAssignmentRepository(source);
      addTearDown(repo.dispose);
      await tester.pumpWidget(
        MaterialApp(home: OpsDashboardView(repository: repo)),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.widgetWithText(ChoiceChip, 'Assigned'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Assigned'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Assigned'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Nasr City, Block 12'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Nasr City, Block 12'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nasr City, Block 12'));
      await tester.pumpAndSettle();
      expect(find.text('Report Details'), findsOneWidget);
      expect(find.text('View in Assignments'), findsNothing);
    },
  );

  test('severity and priority badges use distinct tones', () {
    expect(
      DashboardBadge.severity(SeverityLevel.low, 1).foreground,
      AppColors.successTitle,
    );
    expect(
      DashboardBadge.severity(SeverityLevel.medium, 5).foreground,
      AppColors.amberTitle,
    );
    expect(
      DashboardBadge.severity(SeverityLevel.high, 8).foreground,
      AppColors.orangeBadgeText,
    );
    expect(
      DashboardBadge.severity(SeverityLevel.critical, 10).foreground,
      AppColors.errorTitle,
    );
    expect(
      DashboardBadge.priority(Priority.low).foreground,
      AppColors.successTitle,
    );
    expect(
      DashboardBadge.priority(Priority.normal).foreground,
      const Color(0xFF1D4ED8),
    );
    expect(
      DashboardBadge.priority(Priority.high).foreground,
      AppColors.orangeBadgeText,
    );
    expect(
      DashboardBadge.priority(Priority.urgent).foreground,
      AppColors.errorTitle,
    );
  });

  test('relative time handles past, future and missing values', () {
    final now = DateTime(2026, 1, 1, 12);
    expect(dashboardRelativeTime(null, now: now), 'Time unavailable');
    expect(
      dashboardRelativeTime(now.add(const Duration(seconds: 5)), now: now),
      'In less than a minute',
    );
    expect(
      dashboardRelativeTime(now.add(const Duration(hours: 2)), now: now),
      'In 2 hours',
    );
    expect(
      dashboardRelativeTime(
        now.subtract(const Duration(minutes: 20)),
        now: now,
      ),
      '20 min ago',
    );
    expect(
      dashboardRelativeTime(now.subtract(const Duration(days: 2)), now: now),
      '2 days ago',
    );
  });

  testWidgets('relative time refreshes while mounted and cancels its timer', (
    tester,
  ) async {
    var now = DateTime(2026, 1, 1, 12);
    final timestamp = now;
    await tester.pumpWidget(
      MaterialApp(
        home: DashboardRelativeTime(timestamp: timestamp, clock: () => now),
      ),
    );
    expect(find.text('Just now'), findsOneWidget);
    now = now.add(const Duration(minutes: 1));
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('1 min ago'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'loading, empty filter and read-only details on a narrow viewport',
    (tester) async {
      final repo = repository();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 700);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.4)),
            child: child!,
          ),
          home: OpsDashboardView(repository: repo),
        ),
      );
      expect(find.bySemanticsLabel('Loading dashboard'), findsOneWidget);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('AREA REPORTS'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Cancelled'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Cancelled'));
      await tester.pumpAndSettle();
      expect(find.text('No reports for this filter.'), findsOneWidget);
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Assigned'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Assigned'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Nasr City, Block 12'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Nasr City, Block 12'));
      await tester.pumpAndSettle();
      expect(find.text('Report Details'), findsOneWidget);
      expect(find.text('Dispatch'), findsNothing);
      expect(find.text('Retry AI Analysis'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
