import 'dart:async';

import 'package:clean_ops/features/citizen/report_details/presentation/cubit/report_details_cubit.dart';
import 'package:clean_ops/features/citizen/report_details/presentation/cubit/report_details_state.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_reports_mock_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _TestReportsRepository repository;
  late CitizenReport report;

  setUp(() {
    report = CitizenReportsMockDataSource.seeded(
      now: DateTime(2026, 12, 18),
    ).find('report-tahrir-side-street')!;
    repository = _TestReportsRepository({report.id: report});
  });

  tearDown(() => repository.closeEvents());

  test('loads an existing report with image and cleanup proof data', () async {
    final cubit = ReportDetailsCubit(repository, reportId: report.id);
    expect(cubit.state.status, ReportDetailsStatus.loading);
    cubit.load();

    expect(cubit.state.status, ReportDetailsStatus.loaded);
    expect(cubit.state.report, same(report));
    expect(cubit.state.report!.beforePhotoAsset, report.beforePhotoAsset);
    expect(cubit.state.report!.afterPhotoAsset, report.afterPhotoAsset);
    expect(cubit.state.report!.cleanupProofs, report.cleanupProofs);
    await cubit.close();
  });

  test('returns a distinct not found state for an unknown ID', () async {
    final cubit = ReportDetailsCubit(repository, reportId: 'missing')..load();
    expect(cubit.state.status, ReportDetailsStatus.notFound);
    expect(cubit.state.report, isNull);
    await cubit.close();
  });

  test('exposes a retryable error and loads on retry', () async {
    repository.failReads = true;
    final cubit = ReportDetailsCubit(repository, reportId: report.id)..load();
    expect(cubit.state.status, ReportDetailsStatus.error);
    expect(cubit.state.message, contains('Try again'));

    repository.failReads = false;
    await cubit.retry();
    expect(cubit.state.status, ReportDetailsStatus.loaded);
    expect(cubit.state.report, same(report));
    await cubit.close();
  });

  test(
    're-reads the current report when the shared repository changes',
    () async {
      final cubit = ReportDetailsCubit(repository, reportId: report.id)..load();
      final updated = report.copyWith(address: 'Updated address');
      final next = cubit.stream.firstWhere(
        (state) => state.report?.address == 'Updated address',
      );
      repository.replaceAndNotify(updated);

      expect((await next).report, same(updated));
      await cubit.close();
    },
  );

  test('clears a loaded report if it disappears from the repository', () async {
    final cubit = ReportDetailsCubit(repository, reportId: report.id)..load();
    final missing = cubit.stream.firstWhere(
      (state) => state.status == ReportDetailsStatus.notFound,
    );
    repository.removeAndNotify(report.id);

    final state = await missing;
    expect(state.report, isNull);
    expect(state.message, contains('could not be found'));
    await cubit.close();
  });

  test('cancels the changes subscription when closed', () async {
    final cubit = ReportDetailsCubit(repository, reportId: report.id);
    expect(repository.events.hasListener, isTrue);
    await cubit.close();
    expect(repository.events.hasListener, isFalse);
    expect(repository.wasCancelled, isTrue);
  });

  test(
    'action eligibility follows report status and repository rules',
    () async {
      final cubit = ReportDetailsCubit(repository, reportId: report.id)..load();
      expect(cubit.canReopen, isTrue);
      expect(cubit.canEdit, isFalse);
      expect(cubit.canDelete, isFalse);
      expect(await cubit.deleteReport(), isFalse);
      expect(await cubit.reopenReport(), isTrue);
      expect(cubit.state.report?.status, CitizenReportStatus.reopened);
      expect(cubit.state.report?.cleanupProofs, report.cleanupProofs);
      expect(cubit.canReopen, isFalse);
      await cubit.close();
    },
  );

  test('guards unsupported and repeated actions', () async {
    final editable = report.copyWith(status: CitizenReportStatus.analyzed);
    final firstRepository = _TestReportsRepository({editable.id: editable});
    final firstCubit = ReportDetailsCubit(
      firstRepository,
      reportId: editable.id,
    )..load();
    final firstDelete = firstCubit.deleteReport();
    final repeatedDelete = firstCubit.deleteReport();

    expect(await firstDelete, isTrue);
    expect(await repeatedDelete, isFalse);
    expect(firstRepository.deleteCalls, 1);
    expect(firstCubit.state.status, ReportDetailsStatus.loaded);
    expect(firstCubit.state.report?.status, CitizenReportStatus.cancelled);
    await firstCubit.close();
    await firstRepository.closeEvents();

    final nonResolved = report.copyWith(status: CitizenReportStatus.analyzed);
    final secondRepository = _TestReportsRepository({
      nonResolved.id: nonResolved,
    });
    final secondCubit = ReportDetailsCubit(
      secondRepository,
      reportId: nonResolved.id,
    )..load();
    expect(await secondCubit.reopenReport(), isFalse);
    expect(secondRepository.reopenCalls, 0);
    await secondCubit.close();
    await secondRepository.closeEvents();
  });
}

class _TestReportsRepository extends CitizenReportsRepository {
  _TestReportsRepository(Map<String, CitizenReport> initial)
    : reports = Map.of(initial),
      super(CitizenReportsMockDataSource(initialReports: initial.values)) {
    events = StreamController<void>.broadcast(
      onCancel: () => wasCancelled = true,
    );
  }

  final Map<String, CitizenReport> reports;
  late final StreamController<void> events;
  bool failReads = false;
  bool wasCancelled = false;
  int deleteCalls = 0;
  int reopenCalls = 0;

  @override
  Stream<void> get changes => events.stream;

  @override
  CitizenReport? getReportById(String id) {
    if (failReads) throw StateError('test read failure');
    return reports[id];
  }

  @override
  CitizenReport deleteReport(String id) {
    deleteCalls++;
    final current = reports[id]!;
    final updated = current.copyWith(status: CitizenReportStatus.cancelled);
    reports[id] = updated;
    events.add(null);
    return updated;
  }

  @override
  CitizenReport reopenReport(String id) {
    reopenCalls++;
    final current = reports[id]!;
    final updated = current.copyWith(status: CitizenReportStatus.reopened);
    reports[id] = updated;
    events.add(null);
    return updated;
  }

  void replaceAndNotify(CitizenReport report) {
    reports[report.id] = report;
    events.add(null);
  }

  void removeAndNotify(String id) {
    reports.remove(id);
    events.add(null);
  }

  Future<void> closeEvents() => events.close();
}
