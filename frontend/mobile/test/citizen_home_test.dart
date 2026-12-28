import 'dart:async';

import 'package:clean_ops/features/citizen/home/data/datasources/citizen_home_mock_data_source.dart';
import 'package:clean_ops/features/citizen/home/data/models/citizen_home_data.dart';
import 'package:clean_ops/features/citizen/home/data/repositories/citizen_home_repository.dart';
import 'package:clean_ops/features/citizen/home/presentation/cubit/citizen_home_cubit.dart';
import 'package:clean_ops/features/citizen/home/presentation/view/citizen_home_view.dart';
import 'package:clean_ops/features/citizen/home/presentation/view/widgets/area_impact_section.dart';
import 'package:clean_ops/features/citizen/home/presentation/view/widgets/kpi_card.dart';
import 'package:clean_ops/features/citizen/home/presentation/view/widgets/recent_report_card.dart';
import 'package:clean_ops/features/citizen/home/presentation/view/widgets/recent_reports_section.dart';
import 'package:clean_ops/features/citizen/reports/presentation/view/citizen_reports_view.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_reports_mock_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'test_session_helper.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  CitizenHomeRepository homeRepository(
    CitizenHomeMockDataSource source, [
    CitizenReportsRepository? shared,
  ]) {
    if (shared != null) return CitizenHomeRepository(source, shared);
    final reports = CitizenReportsRepository(
      CitizenReportsMockDataSource.seeded(),
    );
    addTearDown(reports.dispose);
    return CitizenHomeRepository(source, reports);
  }

  Future<GoRouter> pumpHome(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double scale = 1,
    CitizenHomeMockDataSource source = const CitizenHomeMockDataSource(),
    CitizenReportsRepository? reportsRepository,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final repository = homeRepository(source, reportsRepository);
    final router = GoRouter(
      initialLocation: '/citizen/home',
      routes: [
        GoRoute(
          path: '/citizen/home',
          builder: (_, _) => CitizenHomeView(repository: repository),
        ),
        for (final path in [
          '/citizen/report/new',
          '/citizen/reports',
          '/citizen/reports/:id',
          '/citizen/tickets',
          '/citizen/profile',
        ])
          GoRoute(
            path: path,
            builder: (_, state) =>
                Scaffold(body: Text('Destination: ${state.uri.path}')),
          ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
      ),
    );
    await tester.pump();
    return router;
  }

  Future<void> finishLoading(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  testWidgets('loading changes to visible, equal-height KPI cards', (
    tester,
  ) async {
    await pumpHome(tester);
    expect(find.byType(KpiLoadingRow), findsOneWidget);
    expect(find.byType(KpiCard), findsNothing);
    await finishLoading(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Hello, Mariam'), findsOneWidget);
    expect(find.text('AREA IMPACT · NASR CITY').hitTestable(), findsOneWidget);
    expect(find.text('1,248'), findsOneWidget);
    expect(find.text('962'), findsOneWidget);
    expect(find.text('86'), findsOneWidget);
    final cards = find.byType(KpiCard);
    expect(cards, findsNWidgets(3));
    final heights = List.generate(3, (i) => tester.getSize(cards.at(i)).height);
    expect(heights, everyElement(closeTo(heights.first, 0.01)));
    expect(
      tester.getRect(cards.first).overlaps(const Rect.fromLTWH(0, 0, 390, 844)),
      isTrue,
    );
  });

  testWidgets('empty reports update when the first report is created', (
    tester,
  ) async {
    final reports = CitizenReportsRepository(
      CitizenReportsMockDataSource(initialReports: const []),
    );
    addTearDown(reports.dispose);
    await pumpHome(tester, reportsRepository: reports);
    await finishLoading(tester);
    expect(tester.takeException(), isNull);
    final emptyMessage = find.text('No waste reports in your area yet');
    expect(emptyMessage, findsOneWidget);
    expect(
      find.byKey(const ValueKey('recent-reports-empty-icon')),
      findsOneWidget,
    );
    expect(find.byType(SvgPicture), findsWidgets);
    expect(find.text('Tap + Report Street Waste to start'), findsOneWidget);
    expect(find.text('View All →'), findsNothing);
    expect(find.byType(RecentReportCard), findsNothing);
    final homeCubit = tester.element(emptyMessage).read<CitizenHomeCubit>();

    reports.createReport(
      address: 'First report street',
      beforePhotoAsset: 'assets/images/figma/citizen_report_nasr.png',
      latitude: 30.0567,
      longitude: 31.3308,
    );
    await tester.pump();
    await finishLoading(tester);

    final newTitle = find.text('First report street');
    expect(emptyMessage, findsNothing);
    expect(find.byType(RecentReportCard), findsOneWidget);
    expect(newTitle, findsOneWidget);
    expect(find.text('View All →'), findsOneWidget);
    expect(tester.element(newTitle).read<CitizenHomeCubit>(), same(homeCubit));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Recent Reports loading shows three non-interactive rows', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RecentReportsSection(
            reports: const [],
            isLoading: true,
            onViewAll: () => tapped = true,
            onReportTap: (_) => tapped = true,
          ),
        ),
      ),
    );
    expect(find.text('RECENT REPORTS'), findsOneWidget);
    expect(find.text('View All →'), findsNothing);
    final link = find.byKey(const ValueKey('recent-reports-loading-link'));
    expect(link, findsOneWidget);
    expect(tester.getSize(link), const Size(66, 12));
    expect(
      find.ancestor(of: link, matching: find.byType(TextButton)),
      findsNothing,
    );
    for (var i = 0; i < 3; i++) {
      final row = find.byKey(ValueKey('recent-reports-loading-card-$i'));
      expect(row, findsOneWidget);
      expect(tester.getSize(row).height, 88);
    }
    await tester.tapAt(tester.getCenter(link));
    expect(tapped, isFalse);
  });

  testWidgets('Recent Reports displays at most three cards and View All', (
    tester,
  ) async {
    final seeded = CitizenReportsMockDataSource.seeded().reports;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: RecentReportsSection(
              reports: [...seeded, ...seeded],
              isLoading: false,
              onViewAll: () {},
              onReportTap: (_) {},
            ),
          ),
        ),
      ),
    );
    expect(find.byType(RecentReportCard), findsNWidgets(3));
    expect(find.text('View All →'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('error offers retry and does not show misleading zero KPIs', (
    tester,
  ) async {
    await pumpHome(
      tester,
      source: const CitizenHomeMockDataSource(failLoad: true),
    );
    await finishLoading(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Area overview unavailable'), findsOneWidget);
    expect(find.byType(KpiCard), findsNothing);
    await tester.tap(find.text('Try Again'));
    await tester.pump();
    expect(find.byType(KpiLoadingRow), findsOneWidget);
    await finishLoading(tester);
    expect(find.text('Area overview unavailable'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (size, scale) in [
    (const Size(390, 844), 1.5),
    (const Size(390, 844), 2.0),
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 1.5),
    (const Size(320, 568), 2.0),
  ]) {
    testWidgets('Home lays out at $size with text scale $scale', (
      tester,
    ) async {
      await pumpHome(tester, size: size, scale: scale);
      await finishLoading(tester);
      expect(tester.takeException(), isNull);
      final cards = find.byType(KpiCard);
      await tester.scrollUntilVisible(find.text('Total Reports in Area'), 160);
      expect(cards, findsNWidgets(3));
      final heights = List.generate(
        3,
        (i) => tester.getSize(cards.at(i)).height,
      );
      expect(heights, everyElement(closeTo(heights.first, 0.01)));
      await tester.ensureVisible(find.text('AREA IMPACT · NASR CITY'));
      await tester.pump();
      expect(
        find.text('AREA IMPACT · NASR CITY').hitTestable(),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(find.text('RECENT REPORTS'), 160);
      await tester.pump();
      expect(find.text('RECENT REPORTS').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Home actions navigate to the requested destinations', (
    tester,
  ) async {
    final router = await pumpHome(tester);
    await finishLoading(tester);
    await tester.tap(find.text('Report Street Waste'));
    await tester.pumpAndSettle();
    expect(find.text('Destination: /citizen/report/new'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    await finishLoading(tester);
    await tester.ensureVisible(find.text('Al-Nasr Rd, near school gate'));
    await tester.tap(find.text('Al-Nasr Rd, near school gate'));
    await tester.pumpAndSettle();
    expect(
      find.text('Destination: /citizen/reports/report-nasr-road'),
      findsOneWidget,
    );
    router.pop();
    await tester.pumpAndSettle();
    await finishLoading(tester);
    await tester.ensureVisible(find.text('View All →'));
    await tester.tap(find.text('View All →'));
    await tester.pumpAndSettle();
    expect(find.text('Destination: /citizen/reports'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('unknown status is neutral and known wire values are preserved', () {
    expect(
      CitizenReportStatus.fromWireValue('ANALYZED'),
      CitizenReportStatus.analyzed,
    );
    expect(
      CitizenReportStatus.fromWireValue('FUTURE_STATUS'),
      CitizenReportStatus.unknown,
    );
  });

  testWidgets('Home refreshes when the shared reports change', (tester) async {
    final reports = CitizenReportsRepository(
      CitizenReportsMockDataSource.seeded(),
    );
    addTearDown(reports.dispose);
    await pumpHome(tester, reportsRepository: reports);
    await finishLoading(tester);
    reports.updateReport('report-nasr-road', address: 'Updated street');
    await tester.pump();
    await finishLoading(tester);
    expect(find.text('Updated street'), findsOneWidget);
    expect(find.text('Al-Nasr Rd, near school gate'), findsNothing);
  });

  testWidgets('Reports can be pushed from Home and popped back', (
    tester,
  ) async {
    addTearDown(installTestSessionToken());
    await tester.pumpWidget(const CleanOpsApp());
    AppRouter.router.go('/citizen/home');
    await tester.pump();
    await finishLoading(tester);
    final home = find.byType(CitizenHomeView);
    expect(home, findsOneWidget);
    final viewAll = find.text('View All →');
    await tester.ensureVisible(viewAll);
    await tester.tap(viewAll);
    await tester.pumpAndSettle();
    expect(find.byType(CitizenReportsView), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await finishLoading(tester);
    expect(home, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('app router retains the shared repository across tabs', (
    tester,
  ) async {
    addTearDown(installTestSessionToken());
    await tester.pumpWidget(const CleanOpsApp());
    AppRouter.router.go('/citizen/home');
    await tester.pump();
    await finishLoading(tester);
    final home = find.byType(CitizenHomeView);
    expect(home, findsOneWidget);
    final reports = tester.element(home).read<CitizenReportsRepository>();
    reports.updateReport('report-nasr-road', address: 'Shared street');
    AppRouter.router.go('/citizen/reports');
    await tester.pumpAndSettle();
    AppRouter.router.go('/citizen/home');
    await tester.pump();
    await finishLoading(tester);
    expect(
      tester.element(home).read<CitizenReportsRepository>(),
      same(reports),
    );
    expect(
      find.descendant(of: home, matching: find.text('Shared street')),
      findsOneWidget,
    );
  });

  test('closing during load does not emit into a closed Cubit', () async {
    final source = _PendingSource();
    final cubit = CitizenHomeCubit(homeRepository(source));
    final loading = cubit.load();
    await cubit.close();
    source.result.complete(
      const CitizenHomeData(
        fullName: 'Mariam Hassan',
        areaName: 'Nasr City',
        totalReports: 0,
        resolvedCleanups: 0,
        activeCleanups: 0,
        recentReports: [],
      ),
    );
    await expectLater(loading, completes);
  });
}

class _PendingSource extends CitizenHomeMockDataSource {
  final result = Completer<CitizenHomeData>();

  @override
  Future<CitizenHomeData> loadHomeData() => result.future;
}
