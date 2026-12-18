import 'dart:typed_data';

import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/citizen/home/data/datasources/citizen_home_mock_data_source.dart';
import 'package:clean_ops/features/citizen/home/data/repositories/citizen_home_repository.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_remote_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_reports_mock_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/shared/data/models/cleanup_proof.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:clean_ops/features/citizen/tickets/data/datasources/citizen_tickets_mock_data_source.dart';
import 'package:clean_ops/features/citizen/tickets/data/models/citizen_ticket.dart';
import 'package:clean_ops/features/citizen/tickets/data/repositories/citizen_tickets_repository.dart';
import 'package:clean_ops/features/profile/domain/repositories/user_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApiConsumer implements ApiConsumer {
  final List<(String method, String path, Object? data)> calls = [];
  Response<dynamic> Function(String method, String path, Object? data)? handler;

  Response<dynamic> _respond(String method, String path, Object? data) {
    calls.add((method, path, data));
    return handler!(method, path, data);
  }

  @override
  Future<Response> delete(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) async => _respond('DELETE', path, data);

  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async => _respond('GET', path, null);

  @override
  Future<Response> patch(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) async => _respond('PATCH', path, data);

  @override
  Future<Response> post(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) async => _respond('POST', path, data);

  @override
  Future<Response> put(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) async => _respond('PUT', path, data);
}

class _FakeUserRepository implements UserRepository {
  @override
  Future<CitizenUserModel> getMe() async => CitizenUserModel(
    id: 'user-1',
    fullName: 'Nadia Hassan',
    email: 'nadia@cleanops.io',
    role: 'CITIZEN',
    accountStatus: 'ACTIVE',
    authProvider: 'LOCAL',
  );

  @override
  Future<CitizenUserModel> updateMe({
    required String fullName,
    String? phone,
  }) => throw UnimplementedError();
}

Response<dynamic> _ok(String path, Object? data, {int statusCode = 200}) =>
    Response(
      requestOptions: RequestOptions(path: path),
      statusCode: statusCode,
      data: data,
    );

void main() {
  group('CitizenRemoteDataSourceImpl', () {
    test('parses report JSON with approved cleanup proof', () {
      final report = CitizenRemoteDataSourceImpl.parseReportJson({
        'id': 'rep-100',
        'status': 'RESOLVED',
        'categoryName': 'Plastic',
        'severityScore': 7.5,
        'severityLevel': 'HIGH',
        'priority': 'URGENT',
        'beforePhotoUrl': 'https://proj.supabase.co/storage/v1/object/public/cleanops-media/before.png',
        'description': 'Overflowing bin near gate',
        'location': {
          'areaId': 'area-1',
          'areaName': 'Nasr City',
          'latitude': 30.0567,
          'longitude': 31.3308,
          'addressText': 'Al-Nasr Rd',
        },
        'proofs': [
          {
            'id': 'proof-1',
            'photoUrl': 'https://proj.supabase.co/storage/v1/object/public/cleanops-media/after.png',
            'completionNotes': 'Cleaned and sanitized',
            'reviewStatus': 'APPROVED',
            'reviewedAt': '2026-12-18T10:30:00Z',
          },
        ],
        'createdAt': '2026-12-18T08:00:00Z',
      });

      expect(report.id, 'rep-100');
      expect(report.status, CitizenReportStatus.resolved);
      expect(report.categoryName, 'Plastic');
      expect(report.severityScore, 7.5);
      expect(report.areaName, 'Nasr City');
      expect(report.address, 'Al-Nasr Rd');
      expect(
        report.afterPhotoAsset,
        'https://proj.supabase.co/storage/v1/object/public/cleanops-media/after.png',
      );
      expect(report.cleanupProofs?.single.reviewStatus, CleanupProofReviewStatus.approved);
      expect(report.cleanupProofs?.single.completionNotes, 'Cleaned and sanitized');
    });

    test('maps AREA_NOT_SERVED 422 response to AreaNotServedException', () async {
      final api = _FakeApiConsumer()
        ..handler = (_, path, _) => throw DioException(
          requestOptions: RequestOptions(path: path),
          response: Response(
            requestOptions: RequestOptions(path: path),
            statusCode: 422,
            data: {
              'code': 'AREA_NOT_SERVED',
              'detail': 'area / region not served yet',
            },
          ),
        );
      final remote = CitizenRemoteDataSourceImpl(apiConsumer: api);

      expect(
        () => remote.createReport(
          latitude: 31.2,
          longitude: 29.9,
          addressText: 'Outside Area',
          photoUrl: 'https://proj.supabase.co/storage/v1/object/public/cleanops-media/x.png',
        ),
        throwsA(isA<AreaNotServedException>()),
      );
    });

    test('parses TicketView JSON cleanly', () {
      final ticket = CitizenRemoteDataSourceImpl.parseTicketJson({
        'id': 't-1',
        'createdBy': 'u-1',
        'reportId': 'rep-1',
        'ticketType': 'REPORT_ISSUE',
        'subject': 'Missed collection',
        'description': 'Crew did not arrive on time',
        'status': 'RESOLVED',
        'createdAt': '2026-12-18T09:00:00Z',
      });

      expect(ticket.id, 't-1');
      expect(ticket.ticketType, CitizenTicketType.reportIssue);
      expect(ticket.status, CitizenTicketStatus.resolved);
      expect(ticket.reportId, 'rep-1');
      expect(ticket.canConfirmResolution, isTrue);
    });

    test('upload grant requests signed URL and uploads raw bytes without API auth', () async {
      final api = _FakeApiConsumer()
        ..handler = (method, path, data) {
          expect(method, 'POST');
          expect(path, ApiEndpoint.storageUploadGrant);
          return _ok(path, {
            'signedUploadUrl': 'https://upload.example.test/signed-put',
            'publicPhotoUrl': 'https://proj.supabase.co/storage/v1/object/public/cleanops-media/u.png',
            'objectPath': 'reports/u.png',
            'expiresInSeconds': 300,
          });
        };

      final uploadDio = Dio();
      RequestOptions? capturedUpload;
      uploadDio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            capturedUpload = options;
            handler.resolve(
              Response<void>(requestOptions: options, statusCode: 200),
            );
          },
        ),
      );

      final remote = CitizenRemoteDataSourceImpl(
        apiConsumer: api,
        uploadDio: uploadDio,
      );
      final publicUrl = await remote.uploadReportPhotoBytes(
        Uint8List.fromList([1, 2, 3, 4]),
        contentType: 'image/png',
      );

      expect(
        publicUrl,
        'https://proj.supabase.co/storage/v1/object/public/cleanops-media/u.png',
      );
      expect(capturedUpload?.method, 'PUT');
      expect(capturedUpload?.headers.containsKey('Authorization'), isFalse);
      expect(capturedUpload?.headers[Headers.contentTypeHeader], 'image/png');
    });
  });

  group('Remote-backed citizen repositories', () {
    test('CitizenHomeRepository loads live user, area stats, and reports', () async {
      final api = _FakeApiConsumer()
        ..handler = (method, path, data) {
          if (path == ApiEndpoint.areaStats) {
            return _ok(path, {
              'areaId': 'a-1',
              'areaName': 'Maadi',
              'totalReports': 12,
              'resolvedReports': 8,
              'activeReports': 4,
              'resolutionRatePct': 66.67,
              'avgCleanupHours': 5.2,
            });
          }
          if (path == ApiEndpoint.reports) {
            return _ok(path, [
              {
                'id': 'r-1',
                'status': 'ANALYZED',
                'beforePhotoUrl': 'https://proj.supabase.co/storage/v1/object/public/cleanops-media/1.png',
                'location': {
                  'areaId': 'a-1',
                  'areaName': 'Maadi',
                  'latitude': 29.96,
                  'longitude': 31.25,
                  'addressText': 'Road 9',
                },
                'createdAt': '2026-12-18T12:00:00Z',
              },
            ]);
          }
          throw StateError('Unexpected $method $path');
        };
      final remote = CitizenRemoteDataSourceImpl(apiConsumer: api);
      final reportsRepo = CitizenReportsRepository(
        CitizenReportsMockDataSource(initialReports: const []),
        remoteDataSource: remote,
      );
      final homeRepo = CitizenHomeRepository(
        const CitizenHomeMockDataSource(),
        reportsRepo,
        remoteDataSource: remote,
        userRepository: _FakeUserRepository(),
      );

      final home = await homeRepo.loadHomeData();
      expect(home.fullName, 'Nadia Hassan');
      expect(home.areaName, 'Maadi');
      expect(home.totalReports, 12);
      expect(home.resolvedCleanups, 8);
      expect(home.activeCleanups, 4);
      expect(home.recentReports.single.id, 'r-1');

      reportsRepo.clear(notify: false);
      expect(reportsRepo.getReports(), isEmpty);
      await reportsRepo.dispose();
    });

    test('CitizenTicketsRepository syncs and clears remote tickets', () async {
      final api = _FakeApiConsumer()
        ..handler = (method, path, data) {
          if (method == 'GET' && path == ApiEndpoint.tickets) {
            return _ok(path, [
              {
                'id': 't-10',
                'ticketType': 'GENERAL_APP_FEEDBACK',
                'subject': 'Smooth experience',
                'description': 'Works great on Android',
                'status': 'OPEN',
                'createdAt': '2026-12-18T10:00:00Z',
              },
            ]);
          }
          if (method == 'DELETE' && path == '${ApiEndpoint.tickets}/t-10') {
            return _ok(path, {
              'id': 't-10',
              'ticketType': 'GENERAL_APP_FEEDBACK',
              'subject': 'Smooth experience',
              'description': 'Works great on Android',
              'status': 'CANCELLED',
              'createdAt': '2026-12-18T10:00:00Z',
            });
          }
          throw StateError('Unexpected $method $path');
        };
      final repo = CitizenTicketsRepository(
        CitizenTicketsMockDataSource(tickets: const []),
        remoteDataSource: CitizenRemoteDataSourceImpl(apiConsumer: api),
      );

      final loaded = await repo.refreshFromRemote();
      expect(loaded.single.id, 't-10');

      await repo.cancelTicketAsync('t-10');
      expect(repo.getTickets(), isEmpty);

      repo.clear();
      expect(repo.getAllTickets(), isEmpty);
    });
  });
}
