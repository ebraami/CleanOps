import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_reports_mock_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/models/cleanup_proof.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late CitizenReportsRepository repository;
  final now = DateTime(2026, 12, 18, 12);

  setUp(() {
    repository = CitizenReportsRepository(
      CitizenReportsMockDataSource.seeded(now: now),
      clock: () => now,
    );
  });
  tearDown(() => repository.dispose());

  CitizenReport create() => repository.createReport(
    address: 'Test street',
    beforePhotoAsset: 'assets/test.png',
    latitude: 30.05,
    longitude: 31.25,
    description: 'Waste near the road',
  );

  test(
    'display title uses address, area, then fallback without changing data',
    () {
      final report = create();
      expect(report.displayTitle, 'Test street');
      final area = report.copyWith(address: '  ', areaName: ' Nasr City ');
      expect(area.displayTitle, 'Nasr City');
      expect(area.address, '  ');
      final pinned = area.copyWith(areaName: null);
      expect(pinned.displayTitle, 'Pinned location');
      expect(pinned.address, '  ');
      final withoutAddress = repository.createReport(
        address: '',
        beforePhotoAsset: 'photo',
        latitude: 30,
        longitude: 31,
      );
      expect(withoutAddress.address, isEmpty);
      expect(withoutAddress.displayTitle, 'Pinned location');
    },
  );

  test('demo coverage rejection does not save or update reports', () {
    final report = create();
    expect(
      () => repository.createReport(
        address: '',
        beforePhotoAsset: 'photo',
        latitude: CitizenReportsMockDataSource.demoUnservedLatitude,
        longitude: CitizenReportsMockDataSource.demoUnservedLongitude,
      ),
      throwsA(isA<AreaNotServedException>()),
    );
    expect(
      () => repository.updateReport(
        report.id,
        latitude: CitizenReportsMockDataSource.demoUnservedLatitude,
        longitude: CitizenReportsMockDataSource.demoUnservedLongitude,
      ),
      throwsA(isA<AreaNotServedException>()),
    );
    expect(repository.getReportById(report.id), same(report));
    expect(repository.getReports().length, 4);
  });

  test(
    'copy and update preserve omitted description and clear explicit null',
    () {
      final report = create();
      expect(report.copyWith().description, 'Waste near the road');
      expect(report.copyWith(description: null).description, isNull);
      expect(
        repository.updateReport(report.id, address: 'Other').description,
        'Waste near the road',
      );
      repository.updateReport(report.id, description: null);
      expect(repository.getReportById(report.id)?.description, isNull);
    },
  );

  test(
    'CitizenReport copyWith preserves, replaces, and clears cleanup proofs',
    () {
      final proof = CleanupProof(
        completionNotes: 'Mock cleanup note',
        reviewStatus: CleanupProofReviewStatus.approved,
        reviewedAt: DateTime(2026, 12, 12, 17, 20),
      );
      final otherProof = CleanupProof(
        reviewStatus: CleanupProofReviewStatus.rejected,
      );
      final report = create().copyWith(cleanupProofs: [proof]);

      expect(report.copyWith().cleanupProofs, same(report.cleanupProofs));
      expect(report.copyWith(cleanupProofs: [otherProof]).cleanupProofs, [
        otherProof,
      ]);
      expect(report.copyWith(cleanupProofs: null).cleanupProofs, isNull);
      expect(report.copyWith(cleanupProofs: []).cleanupProofs, isEmpty);
    },
  );

  test('loads seeded reports newest first and returns an immutable list', () {
    final reports = repository.getReports();
    expect(reports.map((report) => report.id), [
      'report-nasr-road',
      'report-makram-ebeid',
      'report-tahrir-side-street',
    ]);
    expect(() => reports.clear(), throwsUnsupportedError);
  });

  test('resolved mock report has an explicitly synthetic cleanup proof', () {
    final report = repository.getReportById('report-tahrir-side-street')!;
    final proof = report.cleanupProofs!.single;

    expect(report.status, CitizenReportStatus.resolved);
    expect(report.beforePhotoAsset, report.afterPhotoAsset);
    expect(
      report.beforePhotoAsset,
      'assets/images/figma/citizen_report_tahrir.png',
    );
    expect(proof.completionNotes, startsWith('Demo:'));
    expect(proof.reviewStatus, CleanupProofReviewStatus.approved);
    expect(proof.reviewedAt, DateTime(2026, 12, 12, 17, 20));
  });

  test('gets a report by ID and returns null for a missing ID', () {
    expect(
      repository.getReportById('report-nasr-road')?.address,
      'Al-Nasr Rd, near school gate',
    );
    expect(repository.getReportById('missing'), isNull);
  });

  test('creates a submitted report visible on the same instance', () {
    final report = create();
    expect(report.status, CitizenReportStatus.submitted);
    expect(report.createdAt, now);
    expect(repository.getReportById(report.id), same(report));
    expect(repository.getReports().first.id, report.id);
    expect(create().id, isNot(report.id));
  });

  test('updates fields without changing the ID or creation time', () {
    final original = create();
    final updated = repository.updateReport(
      original.id,
      address: 'New street',
      description: 'Updated notes',
      latitude: 30.06,
    );
    expect(updated.id, original.id);
    expect(updated.createdAt, original.createdAt);
    expect(updated.address, 'New street');
    expect(updated.description, 'Updated notes');
    expect(updated.latitude, 30.06);
    expect(updated.longitude, 31.25);
    expect(repository.getReportById(original.id), same(updated));
  });

  test('updateReport preserves an attached cleanup proof list', () async {
    final proof = CleanupProof(
      completionNotes: 'Synthetic proof fixture',
      reviewStatus: CleanupProofReviewStatus.pending,
    );
    final proofs = [proof];
    final report = CitizenReport(
      id: 'editable-with-proof',
      address: 'Fixture street',
      createdAt: now,
      status: CitizenReportStatus.analyzed,
      beforePhotoAsset: 'before.png',
      cleanupProofs: proofs,
    );
    final localRepository = CitizenReportsRepository(
      CitizenReportsMockDataSource(initialReports: [report]),
    );
    addTearDown(localRepository.dispose);

    final updated = localRepository.updateReport(
      report.id,
      address: 'Updated fixture street',
    );

    expect(updated.address, 'Updated fixture street');
    expect(updated.cleanupProofs, same(proofs));
    expect(
      localRepository.getReportById(report.id)?.cleanupProofs,
      same(proofs),
    );
  });

  test('deletes by cancelling and retains the record for status filtering', () {
    final report = create();
    final cancelled = repository.deleteReport(report.id);
    expect(cancelled.status, CitizenReportStatus.cancelled);
    expect(
      repository.getReportById(report.id)?.status,
      CitizenReportStatus.cancelled,
    );
  });

  test('reopens only resolved reports', () {
    final original = repository.getReportById('report-tahrir-side-street')!;
    final originalProofs = original.cleanupProofs;
    final reopened = repository.reopenReport(original.id);
    expect(reopened.status, CitizenReportStatus.reopened);
    expect(reopened.cleanupProofs, same(originalProofs));
    expect(
      reopened.cleanupProofs?.single.reviewedAt,
      DateTime(2026, 12, 12, 17, 20),
    );
    expect(
      repository.getReportById(reopened.id)?.status,
      CitizenReportStatus.reopened,
    );
    expect(() => repository.reopenReport('report-nasr-road'), throwsStateError);
  });

  test('rejects missing IDs and changes after assignment', () {
    expect(
      () => repository.updateReport('missing', address: 'x'),
      throwsStateError,
    );
    expect(() => repository.deleteReport('missing'), throwsStateError);
    expect(() => repository.reopenReport('missing'), throwsStateError);
    expect(
      () => repository.updateReport('report-makram-ebeid', address: 'x'),
      throwsStateError,
    );
    expect(
      () => repository.deleteReport('report-makram-ebeid'),
      throwsStateError,
    );
  });

  test('rejects invalid coordinates and empty photo references', () {
    expect(
      () => repository.createReport(
        address: '',
        beforePhotoAsset: 'photo',
        latitude: 91,
        longitude: 0,
      ),
      throwsArgumentError,
    );
    expect(
      () => repository.createReport(
        address: '',
        beforePhotoAsset: '',
        latitude: 0,
        longitude: 0,
      ),
      throwsArgumentError,
    );
    expect(
      () => repository.updateReport('report-nasr-road', longitude: double.nan),
      throwsArgumentError,
    );
  });

  test('notifies listeners after successful changes', () async {
    final notifications = <void>[];
    final subscription = repository.changes.listen(notifications.add);
    create();
    repository.updateReport('report-nasr-road', address: 'Updated');
    repository.deleteReport('report-nasr-road');
    repository.reopenReport('report-tahrir-side-street');
    await Future<void>.delayed(Duration.zero);
    expect(notifications.length, 4);
    await subscription.cancel();
  });
}
