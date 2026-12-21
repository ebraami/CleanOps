import 'dart:io';
import 'dart:typed_data';

import 'package:clean_ops/features/citizen/new_report/data/services/location_service.dart';
import 'package:clean_ops/features/citizen/new_report/data/services/photo_picker_service.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/cubit/new_report_cubit.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/view/new_report_view.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_remote_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_reports_mock_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:clean_ops/features/citizen/tickets/data/models/citizen_ticket.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeLocationService implements LocationService {
  int detectCalls = 0;
  int settingsCalls = 0;
  LocationFailureKind? lastSettingsKind;
  LocationFailure? failureToThrow;
  DeviceLocation nextLocation = const DeviceLocation(
    latitude: 30.05671,
    longitude: 31.33082,
    accuracyMeters: 6.4,
    areaName: 'Nasr City',
    address: 'Al-Nasr Rd, Nasr City, Cairo',
  );

  @override
  Future<DeviceLocation> getCurrentLocation() async {
    detectCalls++;
    if (failureToThrow != null) throw failureToThrow!;
    return nextLocation;
  }

  @override
  Future<({String? areaName, String? address})> reverseGeocode(
    double latitude,
    double longitude,
  ) async => (areaName: nextLocation.areaName, address: nextLocation.address);

  @override
  Future<void> openSettings(LocationFailureKind kind) async {
    settingsCalls++;
    lastSettingsKind = kind;
  }
}

class _FakePhotoPicker implements PhotoPickerService {
  final List<PhotoSource> calls = [];
  String? pathToReturn;
  PhotoPickerFailure? failureToThrow;

  @override
  Future<String?> pickPhoto(PhotoSource source) async {
    calls.add(source);
    if (failureToThrow != null) throw failureToThrow!;
    return pathToReturn;
  }
}

class _RecordingRemoteDataSource implements CitizenRemoteDataSource {
  Uint8List? uploadedBytes;
  String? uploadedContentType;
  String? createdPhotoUrl;

  @override
  Future<String> uploadReportPhotoBytes(
    Uint8List bytes, {
    required String contentType,
  }) async {
    uploadedBytes = bytes;
    uploadedContentType = contentType;
    return 'https://proj.supabase.co/storage/v1/object/public/cleanops-media/real.jpg';
  }

  @override
  Future<CitizenReport> createReport({
    required double latitude,
    required double longitude,
    required String addressText,
    required String photoUrl,
    String? description,
  }) async {
    createdPhotoUrl = photoUrl;
    return CitizenReport(
      id: 'srv-rep-1',
      address: addressText,
      createdAt: DateTime(2026, 12, 21, 12, 0),
      status: CitizenReportStatus.submitted,
      beforePhotoAsset: photoUrl,
      latitude: latitude,
      longitude: longitude,
      description: description,
      areaName: 'Nasr City',
    );
  }

  @override
  Future<CitizenReport> cancelReport(String reportId) => throw UnimplementedError();
  @override
  Future<CitizenTicket> cancelTicket(String ticketId) => throw UnimplementedError();
  @override
  Future<CitizenTicket> confirmTicketResolution(String ticketId, {required bool confirmed}) => throw UnimplementedError();
  @override
  Future<CitizenTicket> createTicket({required CitizenTicketType ticketType, required String subject, required String description, String? reportId}) => throw UnimplementedError();
  @override
  Future<CitizenAreaStatsDto> fetchAreaStats() => throw UnimplementedError();
  @override
  Future<CitizenReport> fetchReportById(String reportId) => throw UnimplementedError();
  @override
  Future<List<CitizenReport>> fetchReports() => throw UnimplementedError();
  @override
  Future<List<CitizenTicket>> fetchTickets() => throw UnimplementedError();
  @override
  Future<CitizenReport> reopenReport(String reportId) => throw UnimplementedError();
  @override
  Future<CitizenReport> updateReport(String reportId, {double? latitude, double? longitude, String? addressText, String? photoUrl, String? description}) => throw UnimplementedError();
  @override
  Future<CitizenTicket> updateTicket(String ticketId, {required String subject, required String description}) => throw UnimplementedError();
}

void main() {
  testWidgets(
    'NewReportView auto-detects real GPS, populates address, and uses real camera/gallery picker',
    (tester) async {
      final repo = CitizenReportsRepository(
        CitizenReportsMockDataSource(initialReports: const []),
      );
      addTearDown(repo.dispose);

      final location = _FakeLocationService();
      final picker = _FakePhotoPicker()
        ..pathToReturn = 'assets/images/figma/citizen_report_nasr.png';

      await tester.pumpWidget(
        MaterialApp(
          home: NewReportView(
            repository: repo,
            locationService: location,
            photoPickerService: picker,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // GPS automatically triggered and reverse-geocoded address populated.
      expect(location.detectCalls, 1);
      expect(find.text('Nasr City'), findsOneWidget);
      expect(find.textContaining('30.05671, 31.33082'), findsOneWidget);
      expect(find.textContaining('±6 m'), findsOneWidget);
      expect(find.text('Al-Nasr Rd, Nasr City, Cairo'), findsOneWidget);

      // No corny demo preset labels exist anywhere.
      expect(find.text('Unserved demo location'), findsNothing);
      expect(find.textContaining('local sample'), findsNothing);

      // Take Photo launches real camera source.
      await tester.tap(find.text('Take Photo'));
      await tester.pumpAndSettle();
      expect(picker.calls, [PhotoSource.camera]);
      expect(find.text('Photo ready to upload'), findsOneWidget);

      // Gallery launches real gallery source.
      await tester.tap(find.text('Gallery'));
      await tester.pumpAndSettle();
      expect(picker.calls, [PhotoSource.camera, PhotoSource.gallery]);
    },
  );

  testWidgets(
    'NewReportView shows clear GPS permission error and Open Device Settings button',
    (tester) async {
      final repo = CitizenReportsRepository(
        CitizenReportsMockDataSource(initialReports: const []),
      );
      addTearDown(repo.dispose);

      final location = _FakeLocationService()
        ..failureToThrow = const LocationFailure(
          LocationFailureKind.permissionDeniedForever,
          'Location permission is permanently denied.',
        );

      await tester.pumpWidget(
        MaterialApp(
          home: NewReportView(
            repository: repo,
            locationService: location,
            photoPickerService: _FakePhotoPicker(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Location permission is permanently denied.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Open Device Settings'));
      await tester.pumpAndSettle();
      expect(location.settingsCalls, 1);
      expect(
        location.lastSettingsKind,
        LocationFailureKind.permissionDeniedForever,
      );
    },
  );

  test('NewReportCubit keeps manual address unless overwriteAddress is true', () async {
    final repo = CitizenReportsRepository(
      CitizenReportsMockDataSource(initialReports: const []),
    );
    addTearDown(repo.dispose);
    final location = _FakeLocationService();
    final cubit = NewReportCubit(repo, locationService: location);
    addTearDown(cubit.close);

    cubit.setAddress('Custom Landmark 42');
    await cubit.detectLocation();
    expect(cubit.state.address, 'Custom Landmark 42');
    expect(cubit.state.latitude, 30.05671);

    await cubit.detectLocation(overwriteAddress: true);
    expect(cubit.state.address, 'Al-Nasr Rd, Nasr City, Cairo');
  });

  test('NewReportCubit surfaces camera permission errors cleanly', () async {
    final repo = CitizenReportsRepository(
      CitizenReportsMockDataSource(initialReports: const []),
    );
    addTearDown(repo.dispose);
    final picker = _FakePhotoPicker()
      ..failureToThrow = const PhotoPickerFailure(
        'Camera permission denied. Allow camera access in App Settings.',
      );
    final cubit = NewReportCubit(repo, photoPickerService: picker);
    addTearDown(cubit.close);

    await cubit.pickPhoto(PhotoSource.camera);
    expect(cubit.state.photo, isNull);
    expect(
      cubit.state.photoError,
      'Camera permission denied. Allow camera access in App Settings.',
    );
  });

  test('CitizenReportsRepository uploads raw bytes from a real device file path', () async {
    final tempDir = await Directory.systemTemp.createTemp('cleanops_photo_test_');
    final file = File('${tempDir.path}/capture.jpg');
    final sampleBytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);
    await file.writeAsBytes(sampleBytes);
    addTearDown(() => tempDir.delete(recursive: true));

    final remote = _RecordingRemoteDataSource();
    final repo = CitizenReportsRepository(
      CitizenReportsMockDataSource(initialReports: const []),
      remoteDataSource: remote,
    );
    addTearDown(repo.dispose);

    final created = await repo.createReportAsync(
      address: 'Tahrir Square',
      beforePhotoAsset: file.path,
      latitude: 30.0444,
      longitude: 31.2357,
    );

    expect(remote.uploadedBytes, sampleBytes);
    expect(remote.uploadedContentType, 'image/jpeg');
    expect(
      remote.createdPhotoUrl,
      'https://proj.supabase.co/storage/v1/object/public/cleanops-media/real.jpg',
    );
    expect(created.id, 'srv-rep-1');
  });
}
