import 'package:clean_ops/features/citizen/home/data/datasources/citizen_home_mock_data_source.dart';
import 'package:clean_ops/features/citizen/home/data/repositories/citizen_home_repository.dart';
import 'package:clean_ops/features/citizen/home/presentation/cubit/citizen_home_cubit.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/cubit/new_report_cubit.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/cubit/new_report_state.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_reports_mock_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/models/cleanup_proof.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FailOnceRepository extends CitizenReportsRepository {
  _FailOnceRepository() : super(CitizenReportsMockDataSource.seeded());

  bool fail = true;

  @override
  CitizenReport createReport({
    required String address,
    required String beforePhotoAsset,
    required double latitude,
    required double longitude,
    String? description,
    String? areaName,
  }) {
    if (fail) {
      fail = false;
      throw StateError('Local failure');
    }
    return super.createReport(
      address: address,
      beforePhotoAsset: beforePhotoAsset,
      latitude: latitude,
      longitude: longitude,
      description: description,
      areaName: areaName,
    );
  }
}

Future<void> _noPause() async {}

void main() {
  late CitizenReportsRepository repository;
  late NewReportCubit cubit;

  setUp(() {
    repository = CitizenReportsRepository(
      CitizenReportsMockDataSource.seeded(),
    );
    cubit = NewReportCubit(repository, pause: _noPause);
  });

  tearDown(() async {
    await cubit.close();
    await repository.dispose();
  });

  Future<void> fill() async {
    await cubit.selectPhoto('photo.png');
    cubit.selectLocation(30, 31, areaName: 'Nasr City');
  }

  test('initial state requires both photo and valid coordinates', () async {
    expect(cubit.state.phase, NewReportPhase.editing);
    expect(cubit.state.canSubmit, isFalse);
    expect(cubit.selectLocation(91, 31), isFalse);
    expect(cubit.selectLocation(30, double.nan), isFalse);
    expect(cubit.selectLocation(30, 181), isFalse);
    await cubit.selectPhoto('photo.png');
    expect(cubit.state.canSubmit, isFalse);
    expect(cubit.selectLocation(-90, 180), isTrue);
    expect(cubit.state.canSubmit, isTrue);
    cubit.removePhoto();
    expect(cubit.state.canSubmit, isFalse);
  });

  test('validates optional field lengths', () async {
    await fill();
    cubit.setAddress('a' * 256);
    expect(cubit.state.canSubmit, isFalse);
    cubit.setAddress('a' * 255);
    cubit.setDescription('b' * 2001);
    expect(cubit.state.canSubmit, isFalse);
    cubit.setDescription('b' * 2000);
    expect(cubit.state.canSubmit, isTrue);
  });

  test('creates through shared repository and propagates to Home', () async {
    final home = CitizenHomeCubit(
      CitizenHomeRepository(const CitizenHomeMockDataSource(), repository),
    );
    addTearDown(home.close);
    await home.load();
    await fill();
    cubit.setAddress('New street');
    await cubit.submit();
    expect(cubit.state.phase, NewReportPhase.success);
    final report = cubit.state.result!;
    expect(repository.getReportById(report.id), same(report));
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(
      home.state.data?.recentReports.any((item) => item.id == report.id),
      isTrue,
    );
  });

  test('failed creation retains form and can be retried', () async {
    final failing = _FailOnceRepository();
    final form = NewReportCubit(failing, pause: _noPause);
    addTearDown(() async {
      await form.close();
      await failing.dispose();
    });
    await form.selectPhoto('photo.png');
    form.selectLocation(30, 31);
    form.setAddress('Street');
    await form.submit();
    expect(form.state.phase, NewReportPhase.failure);
    expect(form.state.result, isNull);
    expect(form.state.address, 'Street');
    await form.submit();
    expect(form.state.phase, NewReportPhase.success);
  });

  test('edit loads existing values and saves to the same report', () async {
    final edit = NewReportCubit(
      repository,
      reportId: 'report-nasr-road',
      pause: _noPause,
    );
    addTearDown(edit.close);
    expect(edit.state.address, 'Al-Nasr Rd, near school gate');
    expect(edit.state.canSubmit, isTrue);
    edit.setAddress('Updated street');
    edit.setDescription('');
    await edit.submit();
    expect(edit.state.phase, NewReportPhase.success);
    expect(
      repository.getReportById('report-nasr-road')?.address,
      'Updated street',
    );
  });

  test(
    'New Report edit retains cleanup proofs on the updated report',
    () async {
      final proof = CleanupProof(
        completionNotes: 'Synthetic retained proof',
        reviewStatus: CleanupProofReviewStatus.approved,
        reviewedAt: DateTime(2026, 12, 12, 17, 20),
      );
      final proofs = [proof];
      final report = CitizenReport(
        id: 'editable-with-proof',
        address: 'Fixture street',
        createdAt: DateTime(2026, 12, 18, 12),
        status: CitizenReportStatus.analyzed,
        beforePhotoAsset: 'before.png',
        latitude: 30.05,
        longitude: 31.25,
        cleanupProofs: proofs,
      );
      final editRepository = CitizenReportsRepository(
        CitizenReportsMockDataSource(initialReports: [report]),
      );
      final edit = NewReportCubit(
        editRepository,
        reportId: report.id,
        pause: _noPause,
      );
      addTearDown(() async {
        await edit.close();
        await editRepository.dispose();
      });

      edit.setAddress('Edited fixture street');
      await edit.submit();

      final updated = editRepository.getReportById(report.id)!;
      expect(edit.state.phase, NewReportPhase.success);
      expect(updated.address, 'Edited fixture street');
      expect(updated.cleanupProofs, same(proofs));
    },
  );

  test('locked and missing reports cannot be edited', () async {
    for (final entry in {
      'report-makram-ebeid': NewReportPhase.locked,
      'missing': NewReportPhase.notFound,
    }.entries) {
      final edit = NewReportCubit(
        repository,
        reportId: entry.key,
        pause: _noPause,
      );
      expect(edit.state.phase, entry.value);
      edit.setAddress('Changed');
      await edit.submit();
      expect(edit.state.phase, entry.value);
      await edit.close();
    }
  });

  test('clears an existing description through the edit flow', () async {
    final report = repository.createReport(
      address: 'Street',
      beforePhotoAsset: 'photo',
      latitude: 30,
      longitude: 31,
      description: 'Original notes',
    );
    final edit = NewReportCubit(
      repository,
      reportId: report.id,
      pause: _noPause,
    );
    addTearDown(edit.close);
    expect(edit.state.description, 'Original notes');
    edit.setDescription('');
    await edit.submit();
    expect(edit.state.phase, NewReportPhase.success);
    expect(repository.getReportById(report.id)?.description, isNull);
  });

  test('demo rejection is distinct from general failure', () async {
    await cubit.selectPhoto('photo');
    cubit.selectLocation(
      CitizenReportsMockDataSource.demoUnservedLatitude,
      CitizenReportsMockDataSource.demoUnservedLongitude,
    );
    await cubit.submit();
    expect(cubit.state.phase, NewReportPhase.areaNotServed);
    expect(cubit.state.result, isNull);
    cubit.dismissAreaNotServed();
    cubit.selectLocation(30, 31);
    await cubit.submit();
    expect(cubit.state.phase, NewReportPhase.success);
  });
}
