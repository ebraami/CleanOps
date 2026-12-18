import 'dart:async';

import 'package:clean_ops/features/citizen/home/data/datasources/citizen_home_mock_data_source.dart';
import 'package:clean_ops/features/citizen/home/data/repositories/citizen_home_repository.dart';
import 'package:clean_ops/features/citizen/home/presentation/view/citizen_home_view.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/view/new_report_view.dart';
import 'package:clean_ops/features/citizen/report_details/presentation/view/report_details_view.dart';
import 'package:clean_ops/features/citizen/reports/presentation/cubit/citizen_reports_cubit.dart';
import 'package:clean_ops/features/citizen/reports/presentation/view/citizen_reports_view.dart';
import 'package:clean_ops/features/citizen/reports/presentation/view/widgets/report_list_card.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_reports_mock_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late CitizenReportsRepository repository;
  late GoRouter router;

  setUp(() {
    repository = CitizenReportsRepository(
      CitizenReportsMockDataSource.seeded(),
    );
    router = GoRouter(
      initialLocation: '/citizen/report/new',
      routes: [
        GoRoute(
          path: '/citizen/home',
          builder: (_, _) => CitizenHomeView(
            repository: CitizenHomeRepository(
              const CitizenHomeMockDataSource(),
              repository,
            ),
          ),
        ),
        GoRoute(
          path: '/citizen/reports',
          builder: (_, _) => CitizenReportsView(repository: repository),
        ),
        GoRoute(
          path: '/citizen/report/new',
          builder: (_, _) => NewReportView(repository: repository),
        ),
        GoRoute(
          path: '/citizen/reports/:id/edit',
          builder: (_, state) => NewReportView(
            repository: repository,
            reportId: state.pathParameters['id'],
          ),
        ),
        GoRoute(
          path: '/citizen/reports/:id',
          builder: (_, state) =>
              ReportDetailsView(reportId: state.pathParameters['id']!),
        ),
      ],
    );
  });

  tearDown(() async {
    router.dispose();
    await repository.dispose();
  });

  Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<String> createReport(WidgetTester tester) async {
    await tapText(tester, 'From Gallery');
    await tapText(tester, 'Sample 1');
    await tapText(tester, 'Choose Location');
    await tapText(tester, 'Nasr City');
    await tapText(tester, 'Confirm Location');
    await tapText(tester, 'Submit Report');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('Report Submitted'), findsOneWidget);
    return repository.getReports().first.id;
  }

  Widget testApp() => RepositoryProvider.value(
    value: repository,
    child: MaterialApp.router(routerConfig: router),
  );

  testWidgets('creates a report and opens details using the saved ID', (
    tester,
  ) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final submit = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Submit Report'),
    );
    expect(submit.onPressed, isNull);
    await tapText(tester, 'From Gallery');
    await tapText(tester, 'Sample 1');
    await tapText(tester, 'Choose Location');
    await tapText(tester, 'Nasr City');
    await tapText(tester, 'Confirm Location');
    await tapText(tester, 'Submit Report');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Report Submitted'), findsOneWidget);
    final report = repository.getReports().first;
    await tapText(tester, 'View Report');
    _expectDetailsFor(tester, report.id);
  });

  testWidgets(
    'create from Reports replaces the form and returns to its filtered list',
    (tester) async {
      router.go('/citizen/reports');
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('ANALYZED').first);
      await tester.pump();

      final reportsCubit = tester
          .element(find.byType(ReportListCard).first)
          .read<CitizenReportsCubit>();
      final quickReport = find.byWidgetPredicate(
        (widget) =>
            widget is Semantics && widget.properties.label == 'New Report',
      );
      await tester.tap(quickReport);
      await tester.pumpAndSettle();
      final reportId = await createReport(tester);

      await tapText(tester, 'View Report');
      expect(find.byType(ReportDetailsView), findsOneWidget);
      _expectDetailsFor(tester, reportId);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(CitizenReportsView), findsOneWidget);
      final returnedCard = find.byType(ReportListCard).first;
      expect(
        tester.element(returnedCard).read<CitizenReportsCubit>(),
        same(reportsCubit),
      );
      expect(reportsCubit.state.filter?.label, 'ANALYZED');
    },
  );

  testWidgets('create from Home returns to Home from the new Details route', (
    tester,
  ) async {
    router.go('/citizen/home');
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await tapText(tester, 'Report Street Waste');

    final reportId = await createReport(tester);
    await tapText(tester, 'View Report');
    expect(find.byType(ReportDetailsView), findsOneWidget);
    _expectDetailsFor(tester, reportId);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(CitizenHomeView), findsOneWidget);
    expect(find.byType(NewReportView), findsNothing);
  });

  testWidgets(
    'editing from Details pops to that route with its updated report',
    (tester) async {
      const reportId = 'report-nasr-road';
      router.go('/citizen/reports/$reportId');
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      final detailsElement = tester.element(find.byType(ReportDetailsView));

      unawaited(router.push('/citizen/reports/$reportId/edit'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Report'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).first,
        'Updated Nasr Rd',
      );
      await tester.pump();
      await tester.ensureVisible(find.text('Save Changes'));
      await tester.tap(find.text('Save Changes'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      _expectDetailsFor(tester, reportId);
      expect(
        tester.element(find.byType(ReportDetailsView)),
        same(detailsElement),
      );
      expect(repository.getReportById(reportId)?.address, 'Updated Nasr Rd');
    },
  );

  testWidgets(
    'unserved demo is rejected on submit and location can be adjusted',
    (tester) async {
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      await tapText(tester, 'From Gallery');
      await tapText(tester, 'Sample 1');
      await tapText(tester, 'Choose Location');
      await tapText(tester, 'Unserved demo location');
      await tapText(tester, 'Confirm Location');
      await tapText(tester, 'Submit Report');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Area Not Served Yet'), findsOneWidget);
      await tapText(tester, 'Adjust Location');
      expect(find.text('Select Location'), findsOneWidget);
      await tapText(tester, 'Nasr City');
      await tapText(tester, 'Confirm Location');
      await tapText(tester, 'Submit Report');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Report Submitted'), findsOneWidget);
    },
  );

  testWidgets('manual unserved coordinates show the same rejection', (
    tester,
  ) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await tapText(tester, 'From Gallery');
    await tapText(tester, 'Sample 1');
    await tapText(tester, 'Choose Location');
    final fields = find.byType(TextField);
    await tester.enterText(
      fields.at(fields.evaluate().length - 2),
      CitizenReportsMockDataSource.demoUnservedLatitude.toString(),
    );
    await tester.enterText(
      fields.last,
      CitizenReportsMockDataSource.demoUnservedLongitude.toString(),
    );
    await tester.pumpAndSettle();
    await tapText(tester, 'Confirm Location');
    await tapText(tester, 'Submit Report');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Area Not Served Yet'), findsOneWidget);
    await tapText(tester, 'Go Back');
    expect(find.text('Area Not Served Yet'), findsNothing);
  });

  testWidgets('confirming unchanged edit location preserves area and report', (
    tester,
  ) async {
    final original = repository.createReport(
      address: 'Street',
      beforePhotoAsset: 'assets/images/figma/citizen_report_nasr.png',
      latitude: 30,
      longitude: 31,
      areaName: 'Original area',
      description: 'Original notes',
    );
    router.go('/citizen/reports/${original.id}/edit');
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await tapText(tester, 'Change Location');
    await tapText(tester, 'Confirm Location');
    await tapText(tester, 'Save Changes');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    _expectDetailsFor(tester, original.id);
    final saved = repository.getReportById(original.id)!;
    expect(saved.areaName, 'Original area');
    expect(saved.latitude, original.latitude);
    expect(saved.longitude, original.longitude);
    expect(saved.address, original.address);
    expect(saved.description, original.description);
    expect(saved.beforePhotoAsset, original.beforePhotoAsset);
    expect(saved.status, original.status);
  });

  testWidgets(
    'changing edit location saves its name and coordinates together',
    (tester) async {
      final original = repository.createReport(
        address: 'Street',
        beforePhotoAsset: 'assets/images/figma/citizen_report_nasr.png',
        latitude: 30,
        longitude: 31,
        areaName: 'Original area',
        description: 'Original notes',
      );
      router.go('/citizen/reports/${original.id}/edit');
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      await tapText(tester, 'Change Location');
      await tapText(tester, 'Nasr City');
      await tapText(tester, 'Confirm Location');
      await tapText(tester, 'Save Changes');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      _expectDetailsFor(tester, original.id);
      final saved = repository.getReportById(original.id)!;
      expect(
        (saved.latitude, saved.longitude, saved.areaName),
        (30.0567, 31.3308, 'Nasr City'),
      );
      expect(saved.address, original.address);
      expect(saved.description, original.description);
      expect(saved.beforePhotoAsset, original.beforePhotoAsset);
      expect(saved.createdAt, original.createdAt);
    },
  );

  testWidgets('edit route pre-fills and rejects locked or missing IDs', (
    tester,
  ) async {
    router.go('/citizen/reports/report-nasr-road/edit');
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    expect(find.text('Edit Report'), findsOneWidget);
    expect(find.text('Al-Nasr Rd, near school gate'), findsOneWidget);
    router.go('/citizen/reports/report-makram-ebeid/edit');
    await tester.pumpAndSettle();
    expect(find.text('This report can no longer be edited.'), findsOneWidget);
    router.go('/citizen/reports/missing/edit');
    await tester.pumpAndSettle();
    expect(find.text('Report not found.'), findsOneWidget);
  });
}

void _expectDetailsFor(WidgetTester tester, String reportId) {
  final detailsFinder = find.byType(ReportDetailsView);
  expect(detailsFinder, findsOneWidget);
  expect(tester.widget<ReportDetailsView>(detailsFinder).reportId, reportId);
  expect(find.text('Report Details'), findsOneWidget);
}
