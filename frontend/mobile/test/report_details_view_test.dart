import 'package:clean_ops/features/citizen/report_details/presentation/view/report_details_view.dart';
import 'package:clean_ops/features/citizen/home/data/datasources/citizen_home_mock_data_source.dart';
import 'package:clean_ops/features/citizen/home/data/repositories/citizen_home_repository.dart';
import 'package:clean_ops/features/citizen/home/presentation/view/citizen_home_view.dart';
import 'package:clean_ops/features/citizen/reports/presentation/cubit/citizen_reports_cubit.dart';
import 'package:clean_ops/features/citizen/reports/presentation/view/citizen_reports_view.dart';
import 'package:clean_ops/features/citizen/reports/presentation/view/widgets/report_list_card.dart';
import 'package:clean_ops/features/citizen/reports/presentation/view/widgets/reports_filter_bar.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_reports_mock_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/models/cleanup_proof.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets(
    'shows loaded report content and does not add bottom navigation',
    (tester) async {
      final report = _report(CitizenReportStatus.analyzed);
      final repository = _repository(report);
      final router = _router(report.id);
      addTearDown(() async {
        router.dispose();
        await repository.dispose();
      });

      await tester.pumpWidget(_app(repository, router));
      await tester.pumpAndSettle();

      expect(find.text('Report Details'), findsOneWidget);
      expect(find.text('Street alpha'), findsOneWidget);
      expect(find.text('Nasr City'), findsOneWidget);
      expect(find.text('Organic/Trash'), findsOneWidget);
      expect(find.text('High'), findsNWidgets(2));
      expect(find.text('6.40 / 10'), findsOneWidget);
      expect(find.text('Waste beside the park entrance.'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Cleanup Proof'), findsNothing);
      expect(find.text('Home destination'), findsNothing);
    },
  );

  testWidgets(
    'pending AI uses a pending message and hides unavailable fields',
    (tester) async {
      final report = _report(CitizenReportStatus.pendingAi).copyWith(
        beforePhotoAsset: 'assets/images/figma/citizen_report_nasr.png',
      );
      final repository = _repository(report);
      final router = _router(report.id);
      addTearDown(() async {
        router.dispose();
        await repository.dispose();
      });

      await tester.pumpWidget(_app(repository, router));
      await tester.pumpAndSettle();

      expect(find.text('ANALYZING'), findsOneWidget);
      expect(find.text('Awaiting AI Assessment'), findsOneWidget);
      expect(find.text('Organic/Trash'), findsNothing);
      expect(find.text('Cleanup Proof'), findsNothing);
      expect(find.text('AI assessment pending'), findsOneWidget);
    },
  );

  testWidgets(
    'resolved report shows one photo when before and after paths match',
    (tester) async {
      final report = _report(CitizenReportStatus.resolved).copyWith(
        beforePhotoAsset: 'assets/images/figma/citizen_report_tahrir.png',
      );
      final repository = _repository(report);
      final router = _router(report.id);
      addTearDown(() async {
        router.dispose();
        await repository.dispose();
      });

      await tester.pumpWidget(_app(repository, router));
      await tester.pumpAndSettle();

      expect(find.text('Cleanup Proof'), findsOneWidget);
      expect(find.text('Demo cleanup note'), findsOneWidget);
      expect(find.text('APPROVED'), findsOneWidget);
      expect(find.text('Verified Field Crew'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Report photo'), findsOneWidget);
      expect(find.text('AFTER'), findsNothing);
      expect(find.text('Reopen Report'), findsOneWidget);
    },
  );

  testWidgets('renders two labeled images only when after image is distinct', (
    tester,
  ) async {
    final report = _report(
      CitizenReportStatus.resolved,
    ).copyWith(beforePhotoAsset: 'assets/images/figma/citizen_report_nasr.png');
    final repository = _repository(report);
    final router = _router(report.id);
    addTearDown(() async {
      router.dispose();
      await repository.dispose();
    });

    await tester.pumpWidget(_app(repository, router));
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsNWidgets(2));
    expect(find.text('BEFORE'), findsOneWidget);
    expect(find.text('AFTER'), findsOneWidget);
  });

  testWidgets('locked status shows disabled Edit and Delete actions', (
    tester,
  ) async {
    final report = _report(CitizenReportStatus.inProgress);
    final repository = _repository(report);
    final router = _router(report.id);
    addTearDown(() async {
      router.dispose();
      await repository.dispose();
    });

    await tester.pumpWidget(_app(repository, router));
    await tester.pumpAndSettle();

    final buttons = tester.widgetList<IconButton>(find.byType(IconButton));
    expect(
      buttons
          .singleWhere((button) => button.tooltip == 'Edit Report')
          .onPressed,
      isNull,
    );
    expect(
      buttons
          .singleWhere((button) => button.tooltip == 'Delete Report')
          .onPressed,
      isNull,
    );
    expect(
      find.text('Editing and deleting close once a crew is assigned.'),
      findsOneWidget,
    );
  });

  testWidgets('status actions match the complete eligibility table', (
    tester,
  ) async {
    for (final status in CitizenReportStatus.values) {
      final report = _report(status);
      final repository = _repository(report);
      final router = _router(report.id);
      await tester.pumpWidget(_app(repository, router));
      await tester.pumpAndSettle();

      final buttons = tester.widgetList<IconButton>(find.byType(IconButton));
      final edit = buttons.where((button) => button.tooltip == 'Edit Report');
      final delete = buttons.where(
        (button) => button.tooltip == 'Delete Report',
      );
      final allowsEditDelete =
          status.canEdit ||
          status == CitizenReportStatus.assigned ||
          status == CitizenReportStatus.inProgress ||
          status == CitizenReportStatus.pendingReview;
      expect(edit.isNotEmpty, allowsEditDelete, reason: status.name);
      expect(delete.isNotEmpty, allowsEditDelete, reason: status.name);
      if (allowsEditDelete && !status.canEdit) {
        expect(edit.single.onPressed, isNull, reason: status.name);
        expect(delete.single.onPressed, isNull, reason: status.name);
      } else if (status.canEdit) {
        expect(edit.single.onPressed, isNotNull, reason: status.name);
        expect(delete.single.onPressed, isNotNull, reason: status.name);
      }
      expect(
        find.text('Reopen Report').evaluate().isNotEmpty,
        status == CitizenReportStatus.resolved,
        reason: status.name,
      );
      expect(
        find.text(status.displayLabel.toUpperCase()),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
      await repository.dispose();
    }
  });

  testWidgets('retry recovers from a repository read failure', (tester) async {
    final report = _report(CitizenReportStatus.analyzed);
    final repository = _ReadFailureRepository(report);
    final router = _router(report.id);
    addTearDown(() async {
      router.dispose();
      await repository.dispose();
    });

    await tester.pumpWidget(_app(repository, router));
    await tester.pumpAndSettle();
    expect(find.text('Report unavailable'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    repository.failReads = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Street alpha'), findsOneWidget);
  });

  testWidgets(
    'renders each available cleanup proof without fake missing fields',
    (tester) async {
      final report = _report(CitizenReportStatus.resolved).copyWith(
        cleanupProofs: [
          const CleanupProof(reviewStatus: CleanupProofReviewStatus.pending),
          const CleanupProof(
            completionNotes: 'Second demo proof',
            reviewStatus: CleanupProofReviewStatus.rejected,
          ),
        ],
      );
      final repository = _repository(report);
      final router = _router(report.id);
      addTearDown(() async {
        router.dispose();
        await repository.dispose();
      });

      await tester.pumpWidget(_app(repository, router));
      await tester.pumpAndSettle();
      expect(find.text('PENDING'), findsOneWidget);
      expect(find.text('REJECTED'), findsOneWidget);
      expect(find.text('Field Crew Cleanup'), findsNWidgets(2));
      expect(find.text('Second demo proof'), findsOneWidget);
      expect(find.text('Reviewed'), findsNothing);
    },
  );

  testWidgets('fits a narrow viewport with enlarged text', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final report = _report(CitizenReportStatus.pendingReview);
    final repository = _repository(report);
    final router = _router(report.id);
    addTearDown(() async {
      router.dispose();
      await repository.dispose();
    });

    await tester.pumpWidget(_app(repository, router, textScale: 2));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Report Details'), findsOneWidget);
  });

  testWidgets('delete cancellation keeps report; confirmation cancels it', (
    tester,
  ) async {
    final report = _report(CitizenReportStatus.analyzed);
    final repository = _repository(report);
    final router = _router(report.id);
    addTearDown(() async {
      router.dispose();
      await repository.dispose();
    });

    await tester.pumpWidget(_app(repository, router));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete Report'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this report?'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Keep Report'));
    await tester.pumpAndSettle();
    expect(repository.getReportById(report.id)?.status, report.status);
    expect(find.text('Report Details'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete Report'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete Report'));
    await tester.pumpAndSettle();
    expect(
      repository.getReportById(report.id)?.status,
      CitizenReportStatus.cancelled,
    );
    expect(find.text('Reports destination'), findsOneWidget);
  });

  testWidgets(
    'reopen cancellation changes nothing; confirmation retains proof',
    (tester) async {
      final report = _report(CitizenReportStatus.resolved);
      final originalProofs = report.cleanupProofs;
      final repository = _repository(report);
      final router = _router(report.id);
      addTearDown(() async {
        router.dispose();
        await repository.dispose();
      });

      await tester.pumpWidget(_app(repository, router));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Reopen Report'));
      await tester.tap(find.text('Reopen Report'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Waste still present? Reopen for re-dispatch.'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(OutlinedButton, 'Not Now'));
      await tester.pumpAndSettle();
      expect(
        repository.getReportById(report.id)?.status,
        CitizenReportStatus.resolved,
      );

      await tester.ensureVisible(find.text('Reopen Report'));
      await tester.tap(find.text('Reopen Report'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Reopen Report'));
      await tester.pumpAndSettle();
      final updated = repository.getReportById(report.id)!;
      expect(updated.status, CitizenReportStatus.reopened);
      expect(updated.cleanupProofs, originalProofs);
      expect(updated.beforePhotoAsset, report.beforePhotoAsset);
      expect(updated.afterPhotoAsset, report.afterPhotoAsset);
      expect(find.text('Reopen requested'), findsOneWidget);
      expect(
        find.text('Your report was sent back for re-dispatch.'),
        findsOneWidget,
      );
      expect(find.text('Cleanup Proof'), findsOneWidget);
      expect(find.byTooltip('Edit Report'), findsNothing);
      expect(find.byTooltip('Delete Report'), findsNothing);
    },
  );

  testWidgets(
    'Edit pushes the existing route with report ID and refreshes on return',
    (tester) async {
      final report = _report(CitizenReportStatus.analyzed);
      final repository = _repository(report);
      final router = _router(report.id, start: '/citizen/reports');
      addTearDown(() async {
        router.dispose();
        await repository.dispose();
      });

      await tester.pumpWidget(_app(repository, router));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select ANALYZED filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open report ${report.id}'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit Report'));
      await tester.pumpAndSettle();
      expect(find.text('Edit destination: ${report.id}'), findsOneWidget);

      await tester.tap(find.text('Save mock edit'));
      await tester.pumpAndSettle();
      expect(find.text('Edited address'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Reports destination'), findsOneWidget);
      expect(find.text('Selected filter: ANALYZED'), findsOneWidget);
    },
  );

  testWidgets('Back returns to the actual Home route beneath Details', (
    tester,
  ) async {
    final report = _report(CitizenReportStatus.analyzed);
    final repository = _repository(report);
    final router = _router(report.id, start: '/citizen/home');
    addTearDown(() async {
      router.dispose();
      await repository.dispose();
    });

    await tester.pumpWidget(_app(repository, router));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open report ${report.id}'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Home destination'), findsOneWidget);
  });

  testWidgets('delete from actual Reports returns to same screen and Cubit', (
    tester,
  ) async {
    final report = _report(CitizenReportStatus.analyzed);
    final repository = _repository(report);
    final router = _appRouter(repository, start: '/citizen/reports');
    addTearDown(() async {
      router.dispose();
      await repository.dispose();
    });

    await tester.pumpWidget(_app(repository, router));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(ReportsFilterBar),
        matching: find.text('Analyzed'),
      ),
    );
    await tester.pumpAndSettle();
    final originalCubit = tester
        .element(find.byType(ReportListCard).first)
        .read<CitizenReportsCubit>();
    expect(originalCubit.state.filter, CitizenReportStatus.analyzed);

    await tester.tap(find.byType(ReportListCard).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete Report'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete Report'));
    await tester.pumpAndSettle();

    expect(find.byType(CitizenReportsView), findsOneWidget);
    expect(find.byType(ReportDetailsView), findsNothing);
    final filterBar = tester.widget<ReportsFilterBar>(
      find.byType(ReportsFilterBar),
    );
    expect(filterBar.selected, CitizenReportStatus.analyzed);
    final returnedCubit = tester
        .element(find.byType(ReportsFilterBar))
        .read<CitizenReportsCubit>();
    expect(returnedCubit, same(originalCubit));
    expect(
      repository.getReportById(report.id)?.status,
      CitizenReportStatus.cancelled,
    );
  });

  testWidgets('delete from actual Home goes to Reports, not back Home', (
    tester,
  ) async {
    final report = _report(CitizenReportStatus.analyzed);
    final repository = _repository(report);
    final router = _appRouter(repository, start: '/citizen/home');
    addTearDown(() async {
      router.dispose();
      await repository.dispose();
    });

    await tester.pumpWidget(_app(repository, router));
    await tester.pumpAndSettle();
    expect(find.byType(CitizenHomeView), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(report.displayTitle),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(report.displayTitle));
    await tester.pumpAndSettle();
    expect(find.byType(ReportDetailsView), findsOneWidget);
    await tester.tap(find.byTooltip('Delete Report'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete Report'));
    await tester.pumpAndSettle();

    expect(find.byType(CitizenReportsView), findsOneWidget);
    expect(find.byType(CitizenHomeView), findsNothing);
  });
}

CitizenReport _report(CitizenReportStatus status) => CitizenReport(
  id: 'report-detail-test',
  address: 'Street alpha',
  createdAt: DateTime(2026, 12, 10, 15),
  status: status,
  beforePhotoAsset: 'assets/images/figma/citizen_report_nasr.png',
  afterPhotoAsset: status == CitizenReportStatus.resolved
      ? 'assets/images/figma/citizen_report_tahrir.png'
      : null,
  cleanupProofs: status == CitizenReportStatus.resolved
      ? [
          CleanupProof(
            completionNotes: 'Demo cleanup note',
            reviewStatus: CleanupProofReviewStatus.approved,
            reviewedAt: DateTime(2026, 12, 12),
          ),
        ]
      : null,
  areaName: 'Nasr City',
  description: 'Waste beside the park entrance.',
  categoryName: status == CitizenReportStatus.pendingAi
      ? null
      : 'Organic/Trash',
  severityLevel: status == CitizenReportStatus.pendingAi ? null : 'HIGH',
  severityScore: status == CitizenReportStatus.pendingAi ? null : 6.4,
  priority: status == CitizenReportStatus.pendingAi ? null : 'HIGH',
);

CitizenReportsRepository _repository(CitizenReport report) =>
    CitizenReportsRepository(
      CitizenReportsMockDataSource(initialReports: [report]),
    );

class _ReadFailureRepository extends CitizenReportsRepository {
  _ReadFailureRepository(CitizenReport report)
    : super(CitizenReportsMockDataSource(initialReports: [report]));

  bool failReads = true;

  @override
  CitizenReport? getReportById(String id) {
    if (failReads) throw StateError('test read failure');
    return super.getReportById(id);
  }
}

Widget _app(
  CitizenReportsRepository repository,
  GoRouter router, {
  double textScale = 1,
}) => RepositoryProvider.value(
  value: repository,
  child: MaterialApp.router(
    routerConfig: router,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
  ),
);

GoRouter _router(String reportId, {String? start}) => GoRouter(
  initialLocation: start ?? '/citizen/reports/$reportId',
  routes: [
    GoRoute(
      path: '/citizen/home',
      builder: (context, state) =>
          _OriginPage(title: 'Home destination', reportId: reportId),
    ),
    GoRoute(
      path: '/citizen/reports',
      builder: (context, state) => _OriginPage(
        title: 'Reports destination',
        reportId: reportId,
        withFilter: true,
      ),
    ),
    GoRoute(
      path: '/citizen/reports/:id/edit',
      builder: (context, state) =>
          _EditDestination(reportId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/citizen/reports/:id',
      builder: (context, state) =>
          ReportDetailsView(reportId: state.pathParameters['id']!),
    ),
  ],
);

GoRouter _appRouter(
  CitizenReportsRepository repository, {
  required String start,
}) => GoRouter(
  initialLocation: start,
  routes: [
    GoRoute(
      path: '/citizen/home',
      builder: (context, state) => CitizenHomeView(
        repository: CitizenHomeRepository(
          const CitizenHomeMockDataSource(),
          repository,
        ),
      ),
    ),
    GoRoute(
      path: '/citizen/reports',
      builder: (context, state) => CitizenReportsView(repository: repository),
    ),
    GoRoute(
      path: '/citizen/reports/:id',
      builder: (context, state) =>
          ReportDetailsView(reportId: state.pathParameters['id']!),
    ),
  ],
);

class _OriginPage extends StatefulWidget {
  const _OriginPage({
    required this.title,
    required this.reportId,
    this.withFilter = false,
  });

  final String title;
  final String reportId;
  final bool withFilter;

  @override
  State<_OriginPage> createState() => _OriginPageState();
}

class _OriginPageState extends State<_OriginPage> {
  String filter = 'All';

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.title),
          if (widget.withFilter) ...[
            Text('Selected filter: $filter'),
            TextButton(
              onPressed: () => setState(() => filter = 'ANALYZED'),
              child: const Text('Select ANALYZED filter'),
            ),
          ],
          TextButton(
            onPressed: () =>
                context.push('/citizen/reports/${widget.reportId}'),
            child: Text('Open report ${widget.reportId}'),
          ),
        ],
      ),
    ),
  );
}

class _EditDestination extends StatelessWidget {
  const _EditDestination({required this.reportId});

  final String reportId;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Edit destination: $reportId'),
          TextButton(
            onPressed: () {
              context.read<CitizenReportsRepository>().updateReport(
                reportId,
                address: 'Edited address',
              );
              context.pop();
            },
            child: const Text('Save mock edit'),
          ),
        ],
      ),
    ),
  );
}
