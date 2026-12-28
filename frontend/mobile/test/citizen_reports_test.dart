import 'dart:async';

import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/features/citizen/reports/presentation/cubit/citizen_reports_cubit.dart';
import 'package:clean_ops/features/citizen/reports/presentation/cubit/citizen_reports_state.dart';
import 'package:clean_ops/features/citizen/reports/presentation/view/citizen_reports_view.dart';
import 'package:clean_ops/features/citizen/reports/presentation/view/widgets/report_list_card.dart';
import 'package:clean_ops/features/citizen/reports/presentation/view/widgets/reports_empty_state.dart';
import 'package:clean_ops/features/citizen/reports/presentation/view/widgets/reports_filter_bar.dart';
import 'package:clean_ops/features/citizen/reports/presentation/view/widgets/reports_loading_card.dart';
import 'package:clean_ops/features/citizen/report_details/presentation/view/report_details_view.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_reports_mock_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:clean_ops/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'test_session_helper.dart';

CitizenReport _report(CitizenReportStatus status, int index) => CitizenReport(
  id: 'report-$index',
  address: 'Street $index',
  createdAt: DateTime(2026, 1, 1).add(Duration(minutes: index)),
  status: status,
  beforePhotoAsset: 'assets/images/figma/citizen_report_nasr.png',
  afterPhotoAsset: status == CitizenReportStatus.resolved
      ? 'assets/images/figma/citizen_report_tahrir.png'
      : null,
  categoryName: status == CitizenReportStatus.analyzed ? 'Organic/Trash' : null,
  severityLevel: status == CitizenReportStatus.analyzed ? 'HIGH' : null,
  priority: status == CitizenReportStatus.analyzed ? 'HIGH' : null,
);

CitizenReportsRepository _repository(Iterable<CitizenReport> reports) =>
    CitizenReportsRepository(
      CitizenReportsMockDataSource(initialReports: reports),
    );

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('initial load sorts all reports and filters each approved status', () {
    final reports = [
      for (final (index, status) in CitizenReportStatus.values.indexed)
        _report(status, index),
    ];
    final repository = _repository(reports);
    final cubit = CitizenReportsCubit(repository);
    addTearDown(() async {
      await cubit.close();
      await repository.dispose();
    });
    expect(cubit.state.status, CitizenReportsStatus.loading);
    cubit.load();
    expect(cubit.state.status, CitizenReportsStatus.loaded);
    expect(
      cubit.state.visibleReports.map((r) => r.id),
      reports.reversed
          .where((r) => r.status != CitizenReportStatus.cancelled)
          .map((r) => r.id),
    );
    expect(
      cubit.state.visibleReports.every(
        (report) => report.status != CitizenReportStatus.cancelled,
      ),
      isTrue,
    );
    expect(citizenReportsFilters, [
      null,
      CitizenReportStatus.pendingAi,
      CitizenReportStatus.analyzed,
      CitizenReportStatus.assigned,
      CitizenReportStatus.inProgress,
      CitizenReportStatus.pendingReview,
      CitizenReportStatus.resolved,
      CitizenReportStatus.reopened,
      CitizenReportStatus.cancelled,
    ]);
    for (final filter in citizenReportsFilters.skip(1)) {
      cubit.selectFilter(filter);
      expect(cubit.state.visibleReports.map((r) => r.status), [filter]);
    }
    cubit.selectFilter(CitizenReportStatus.submitted);
    expect(cubit.state.filter, CitizenReportStatus.cancelled);
    cubit.selectFilter(null);
    expect(
      cubit.state.visibleReports.any(
        (r) => r.status == CitizenReportStatus.submitted,
      ),
      isTrue,
    );
  });

  test(
    'creation and editing update the shared snapshot; refresh keeps the filter',
    () async {
      final repository = _repository([
        _report(CitizenReportStatus.analyzed, 1),
      ]);
      final cubit = CitizenReportsCubit(repository)..load();
      addTearDown(() async {
        await cubit.close();
        await repository.dispose();
      });
      cubit.selectFilter(CitizenReportStatus.analyzed);
      var next = cubit.stream.first;
      repository.updateReport('report-1', address: 'Updated street');
      expect((await next).visibleReports.single.address, 'Updated street');
      next = cubit.stream.first;
      final created = repository.createReport(
        address: 'New street',
        beforePhotoAsset: 'photo',
        latitude: 30,
        longitude: 31,
      );
      expect((await next).filter, CitizenReportStatus.analyzed);
      expect(cubit.state.visibleReports.single.id, 'report-1');
      next = cubit.stream.first;
      await cubit.refresh();
      final refreshed = await next;
      expect(refreshed.status, CitizenReportsStatus.loaded);
      expect(refreshed.filter, CitizenReportStatus.analyzed);
      expect(refreshed.visibleReports.single.address, 'Updated street');
      cubit.selectFilter(null);
      expect(cubit.state.visibleReports.any((r) => r.id == created.id), isTrue);
    },
  );

  test('cancel and reopen move reports between filters', () async {
    final repository = _repository([
      _report(CitizenReportStatus.analyzed, 1),
      _report(CitizenReportStatus.resolved, 2),
    ]);
    final cubit = CitizenReportsCubit(repository)..load();
    addTearDown(() async {
      await cubit.close();
      await repository.dispose();
    });
    cubit.selectFilter(CitizenReportStatus.cancelled);
    var next = cubit.stream.first;
    repository.deleteReport('report-1');
    expect((await next).visibleReports.single.id, 'report-1');
    expect(
      repository.getReportById('report-1')?.status,
      CitizenReportStatus.cancelled,
    );
    cubit.selectFilter(CitizenReportStatus.resolved);
    expect(cubit.state.visibleReports.single.id, 'report-2');
    next = cubit.stream.first;
    repository.reopenReport('report-2');
    expect((await next).visibleReports, isEmpty);
    cubit.selectFilter(CitizenReportStatus.reopened);
    expect(cubit.state.visibleReports.single.id, 'report-2');
    cubit.selectFilter(null);
    expect(cubit.state.visibleReports.map((r) => r.id), ['report-2']);
  });

  test('closing cancels the repository subscription', () async {
    final repository = _TrackingRepository();
    final cubit = CitizenReportsCubit(repository);
    expect(repository.events.hasListener, isTrue);
    await cubit.close();
    expect(repository.events.hasListener, isFalse);
    await repository.dispose();
  });

  test(
    'read failure preserves the last snapshot and can be refreshed',
    () async {
      final repository = _TrackingRepository();
      final cubit = CitizenReportsCubit(repository)..load();
      addTearDown(() async {
        await cubit.close();
        await repository.dispose();
      });
      repository.failRead = true;
      await cubit.refresh();
      expect(cubit.state.status, CitizenReportsStatus.failure);
      expect(cubit.state.reports, hasLength(1));
      repository.failRead = false;
      await cubit.refresh();
      expect(cubit.state.status, CitizenReportsStatus.loaded);
    },
  );

  testWidgets('initial loading, empty filter and clear filter', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final repository = _repository([_report(CitizenReportStatus.analyzed, 1)]);
    addTearDown(repository.dispose);
    await tester.pumpWidget(
      MaterialApp(home: CitizenReportsView(repository: repository)),
    );
    expect(find.byType(ReportsLoadingCard), findsNWidgets(4));
    expect(find.byType(ReportsFilterBar), findsOneWidget);
    await tester.pump();
    expect(find.byType(ReportListCard), findsOneWidget);
    await tester.ensureVisible(find.text('CANCELLED'));
    await tester.tap(find.text('CANCELLED'));
    await tester.pump();
    expect(find.text('No CANCELLED reports'), findsOneWidget);
    expect(
      find.text('Reports with this status will show up here.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Clear filter'));
    await tester.pump();
    expect(find.byType(ReportListCard), findsOneWidget);
    expect(find.byType(ReportsEmptyState), findsNothing);
  });

  testWidgets('empty All shows the first-report action', (tester) async {
    final repository = _repository([]);
    addTearDown(repository.dispose);
    await tester.pumpWidget(
      MaterialApp(home: CitizenReportsView(repository: repository)),
    );
    await tester.pump();
    expect(find.text('No reports yet'), findsOneWidget);
    expect(
      find.text('Create your first report to get started.'),
      findsOneWidget,
    );
    expect(find.text('Create report'), findsOneWidget);
  });

  testWidgets('Reports routes push and return with the selected filter', (
    tester,
  ) async {
    addTearDown(installTestSessionToken());
    await tester.pumpWidget(const CleanOpsApp());
    AppRouter.router.go('/citizen/reports');
    await tester.pumpAndSettle();
    expect(find.byType(CitizenReportsView), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            w.properties.label == 'Reports' &&
            w.properties.selected == true,
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(ReportsFilterBar),
        matching: find.text('ANALYZED'),
      ),
    );
    await tester.pump();
    final card = find.byType(ReportListCard);
    expect(card, findsOneWidget);
    final cubit = tester.element(card).read<CitizenReportsCubit>();
    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(card, findsOneWidget);
    expect(cubit.state.filter, CitizenReportStatus.analyzed);
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.byType(ReportDetailsView), findsOneWidget);
    expect(
      tester.widget<ReportDetailsView>(find.byType(ReportDetailsView)).reportId,
      'report-nasr-road',
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.element(card).read<CitizenReportsCubit>(), same(cubit));
    expect(cubit.state.filter, CitizenReportStatus.analyzed);
    final quick = find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.label == 'New Report',
    );
    await tester.tap(quick);
    await tester.pumpAndSettle();
    expect(find.text('New Waste Report'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.element(card).read<CitizenReportsCubit>(), same(cubit));
    expect(cubit.state.filter, CitizenReportStatus.analyzed);
  });

  for (final scale in [1.5, 2.0]) {
    testWidgets('Reports fits a narrow screen at text scale $scale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final repository = _repository([
        _report(CitizenReportStatus.resolved, 1),
        _report(CitizenReportStatus.analyzed, 2),
      ]);
      addTearDown(repository.dispose);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: CitizenReportsView(repository: repository),
        ),
      );
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('Street 1'),
        120,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }
}

class _TrackingRepository extends CitizenReportsRepository {
  _TrackingRepository()
    : super(
        CitizenReportsMockDataSource(
          initialReports: [_report(CitizenReportStatus.analyzed, 1)],
        ),
      );

  final events = StreamController<void>.broadcast();
  bool failRead = false;

  @override
  Stream<void> get changes => events.stream;

  @override
  List<CitizenReport> getReports() {
    if (failRead) throw StateError('Local read failed');
    return super.getReports();
  }

  @override
  Future<void> dispose() async {
    await events.close();
    await super.dispose();
  }
}
