import 'dart:typed_data';

import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/shared/data/datasources/shared_assignment_mock_data_source.dart';
import 'package:clean_ops/shared/data/datasources/shared_assignment_remote_data_source.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_conflict_exception.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:clean_ops/shared/domain/models/field_enums.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApiConsumer implements ApiConsumer {
  final List<(String method, String path, Object? data)> calls = [];
  Response<dynamic> Function(String method, String path, Object? data)? handler;

  Response<dynamic> _dispatch(String method, String path, Object? data) {
    calls.add((method, path, data));
    return handler!(method, path, data);
  }

  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async => _dispatch('GET', path, null);

  @override
  Future<Response> post(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) async => _dispatch('POST', path, data);

  @override
  Future<Response> patch(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) async => _dispatch('PATCH', path, data);

  @override
  Future<Response> put(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) async => _dispatch('PUT', path, data);

  @override
  Future<Response> delete(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) async => _dispatch('DELETE', path, data);
}

class _FakeUploadAdapter implements HttpClientAdapter {
  int putCount = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    putCount += 1;
    await requestStream?.drain<void>();
    return ResponseBody.fromString('', 200);
  }
}

Response<dynamic> _ok(String path, Object? data, {int code = 200}) =>
    Response(
      requestOptions: RequestOptions(path: path),
      statusCode: code,
      data: data,
    );

void main() {
  test(
    'Ops Manager hydration and mutations call real endpoints and translate 409 conflicts',
    () async {
      final api = _FakeApiConsumer()
        ..handler = (method, path, data) {
          if (path == ApiEndpoint.currentUser) {
            return _ok(path, {
              'id': 'ops-1',
              'fullName': 'Omar Ops',
              'email': 'omar@gc.io',
              'role': 'OPERATIONS_MANAGER',
              'accountStatus': 'ACTIVE',
              'authProvider': 'LOCAL',
              'companyId': 'comp-1',
              'teamId': 'team-1',
            });
          }
          if (path == ApiEndpoint.teams) {
            return _ok(path, [
              {
                'id': 'team-1',
                'companyId': 'comp-1',
                'opsManagerId': 'ops-1',
                'name': 'Nasr Alpha',
                'maxMembers': 5,
                'active': true,
                'activeCleanersCount': 2,
                'createdAt': '2026-12-01T10:00:00Z',
              },
            ]);
          }
          if (path == ApiEndpoint.areas) {
            return _ok(path, [
              {
                'id': 'area-1',
                'companyId': 'comp-1',
                'teamId': 'team-1',
                'name': 'Nasr City',
                'zoneCode': 'NC-01',
                'centerLatitude': 30.05,
                'centerLongitude': 31.33,
                'coverageRadiusKm': 2.5,
                'active': true,
              },
            ]);
          }
          if (path == ApiEndpoint.companyStaff) {
            return _ok(path, [
              {
                'id': 'tm-1',
                'fullName': 'Ahmed Ali',
                'email': 'ahmed@gc.io',
                'role': 'TEAM_MEMBER',
                'accountStatus': 'ACTIVE',
                'authProvider': 'LOCAL',
                'companyId': 'comp-1',
                'teamId': 'team-1',
              },
            ]);
          }
          if (path == ApiEndpoint.reports) {
            return _ok(path, [
              {
                'id': 'rep-1',
                'status': 'ANALYZED',
                'beforePhotoUrl': 'https://cdn.example.com/before.jpg',
                'categoryName': 'Plastic',
                'severityLevel': 'HIGH',
                'severityScore': 7.8,
                'priority': 'HIGH',
                'location': {
                  'areaId': 'area-1',
                  'areaName': 'Nasr City',
                  'latitude': 30.05,
                  'longitude': 31.33,
                  'addressText': 'Abbas El Akkad',
                },
                'createdAt': '2026-12-20T09:00:00Z',
              },
            ]);
          }
          if (path == ApiEndpoint.assignments && method == 'GET') {
            return _ok(path, [
              {
                'id': 'assign-1',
                'teamId': 'team-1',
                'teamName': 'Nasr Alpha',
                'status': 'PENDING_REVIEW',
                'assignedAt': '2026-12-20T10:00:00Z',
                'report': {
                  'id': 'rep-1',
                  'status': 'PENDING_REVIEW',
                  'beforePhotoUrl': 'https://cdn.example.com/before.jpg',
                  'location': {
                    'areaId': 'area-1',
                    'areaName': 'Nasr City',
                    'latitude': 30.05,
                    'longitude': 31.33,
                    'addressText': 'Abbas El Akkad',
                  },
                },
                'team': {'id': 'team-1', 'name': 'Nasr Alpha'},
                'operationsManager': {'id': 'ops-1', 'fullName': 'Omar Ops'},
                'proofs': [
                  {
                    'id': 'proof-1',
                    'photoUrl': 'https://cdn.example.com/after.jpg',
                    'completionNotes': 'Swept street',
                    'reviewStatus': 'PENDING',
                    'submittedAt': '2026-12-20T11:00:00Z',
                  },
                ],
              },
            ]);
          }
          if (path == '${ApiEndpoint.assignments}/assign-1/cancel') {
            throw DioException(
              requestOptions: RequestOptions(path: path),
              response: Response(
                requestOptions: RequestOptions(path: path),
                statusCode: 409,
                data: {
                  'code': 'STATE_CONFLICT',
                  'detail': 'No second active team covers this location.',
                },
              ),
            );
          }
          if (path == '${ApiEndpoint.assignmentProofs}/proof-1/review') {
            return _ok(path, {
              'id': 'proof-1',
              'photoUrl': 'https://cdn.example.com/after.jpg',
              'reviewStatus': 'REJECTED',
              'reviewNotes': 'Corner trash remains',
              'reviewedAt': '2026-12-20T12:00:00Z',
            });
          }
          return _ok(path, {'id': 'assign-2', 'status': 'ASSIGNED'});
        };

      final repo = SharedAssignmentRepository(
        SharedAssignmentMockDataSource.empty(),
        remoteDataSource: SharedAssignmentRemoteDataSourceImpl(apiConsumer: api),
      );
      addTearDown(repo.dispose);

      await repo.refreshFromRemote();
      expect(repo.currentUser?.id, 'ops-1');
      expect(repo.teams(), hasLength(1));
      expect(repo.areas(), hasLength(1));
      expect(repo.cleaners(teamId: 'team-1'), hasLength(1));
      expect(repo.reports(), hasLength(1));
      expect(repo.assignments(), hasLength(1));

      await expectLater(
        () => repo.cancelAssignmentAsync('assign-1'),
        throwsA(
          isA<SharedAssignmentConflictException>().having(
            (e) => e.reason,
            'reason',
            SharedConflictReason.noSecondTeamCoverage,
          ),
        ),
      );

      final reviewed = await repo.reviewProofAsync(
        proofId: 'proof-1',
        decision: ProofReviewStatus.rejected,
        reviewedById: 'ops-1',
        rejectionReason: 'Corner trash remains',
      );
      final reviewCall = api.calls.firstWhere(
        (c) => c.$2 == '${ApiEndpoint.assignmentProofs}/proof-1/review',
      );
      expect(reviewCall.$3, {
        'decision': 'REJECTED',
        'approved': false,
        'reviewNotes': 'Corner trash remains',
      });
      expect(reviewed.reviewStatus, ProofReviewStatus.pending);
    },
  );

  test(
    'TEAM_MEMBER hydration avoids 403 endpoints and uploads ASSIGNMENT_AFTER photo before proof submit',
    () async {
      final uploadAdapter = _FakeUploadAdapter();
      final uploadDio = Dio()..httpClientAdapter = uploadAdapter;

      final api = _FakeApiConsumer()
        ..handler = (method, path, data) {
          if (path == ApiEndpoint.assignments && method == 'GET') {
            return _ok(path, [
              {
                'id': 'assign-crew-1',
                'teamId': 'team-1',
                'teamName': 'Nasr Alpha',
                'status': 'IN_PROGRESS',
                'assignedAt': '2026-12-20T10:00:00Z',
                'report': {
                  'id': 'rep-1',
                  'status': 'IN_PROGRESS',
                  'beforePhotoUrl': 'https://cdn.example.com/before.jpg',
                  'location': {
                    'areaId': 'area-1',
                    'areaName': 'Nasr City',
                    'latitude': 30.05,
                    'longitude': 31.33,
                    'addressText': 'Abbas El Akkad',
                  },
                },
                'team': {'id': 'team-1', 'name': 'Nasr Alpha'},
                'operationsManager': {'id': 'ops-1', 'fullName': 'Omar Ops'},
                'proofs': const [],
              },
            ]);
          }
          if (path == ApiEndpoint.storageUploadGrant) {
            return _ok(path, {
              'signedUploadUrl': 'https://storage.example.com/signed-after',
              'publicPhotoUrl':
                  'https://supabase.example.com/storage/v1/object/public/cleanops-media/after.png',
              'objectPath': 'assignments/assign-crew-1/after.png',
              'expiresInSeconds': 300,
            });
          }
          if (path == '${ApiEndpoint.assignments}/assign-crew-1/proofs') {
            return _ok(path, {
              'id': 'proof-new',
              'photoUrl':
                  'https://supabase.example.com/storage/v1/object/public/cleanops-media/after.png',
              'completionNotes': 'Area sanitized',
              'reviewStatus': 'PENDING',
              'submittedAt': '2026-12-20T13:00:00Z',
            });
          }
          return _ok(path, {});
        };

      final repo = SharedAssignmentRepository(
        SharedAssignmentMockDataSource.empty(),
        remoteDataSource: SharedAssignmentRemoteDataSourceImpl(
          apiConsumer: api,
          uploadDio: uploadDio,
        ),
        assetLoader: (_) async => Uint8List.fromList([137, 80, 78, 71]),
      );
      addTearDown(repo.dispose);

      const crewUser = CitizenUserModel(
        id: 'tm-1',
        fullName: 'Ahmed Ali',
        email: 'ahmed@gc.io',
        role: 'TEAM_MEMBER',
        accountStatus: 'ACTIVE',
        authProvider: 'LOCAL',
        companyId: 'comp-1',
        teamId: 'team-1',
      );

      await repo.refreshFromRemote(currentUser: crewUser);

      // Must NEVER call GET /teams, GET /areas, or GET /companies/me/staff for TEAM_MEMBER
      expect(
        api.calls.map((c) => c.$2),
        isNot(contains(ApiEndpoint.teams)),
      );
      expect(
        api.calls.map((c) => c.$2),
        isNot(contains(ApiEndpoint.areas)),
      );
      expect(
        api.calls.map((c) => c.$2),
        isNot(contains(ApiEndpoint.companyStaff)),
      );

      await repo.submitProofAsync(
        assignmentId: 'assign-crew-1',
        photoPathOrUrl: 'assets/images/mock/mock_proof_approved_after.png',
        submittedById: 'tm-1',
        completionNotes: 'Area sanitized',
      );

      expect(uploadAdapter.putCount, 1);
      final grantCall = api.calls.firstWhere(
        (c) => c.$2 == ApiEndpoint.storageUploadGrant,
      );
      expect(grantCall.$3, {
        'purpose': 'ASSIGNMENT_AFTER',
        'assignmentId': 'assign-crew-1',
        'contentType': 'image/png',
      });
      final proofCall = api.calls.firstWhere(
        (c) => c.$2 == '${ApiEndpoint.assignments}/assign-crew-1/proofs',
      );
      expect(proofCall.$3, {
        'photoUrl':
            'https://supabase.example.com/storage/v1/object/public/cleanops-media/after.png',
        'completionNotes': 'Area sanitized',
      });
    },
  );

  test(
    'crew snapshot preserves real team active state and fails closed when inactive',
    () async {
      var returnActive = true;
      var returnAssignments = true;
      final api = _FakeApiConsumer()
        ..handler = (method, path, _) {
          if (path == ApiEndpoint.assignments && method == 'GET') {
          return _ok(
            path,
            returnAssignments
                ? [
                    {
                      'id': 'assign-crew-2',
                      'teamId': 'team-1',
                      'teamName': 'Nasr Alpha',
                      'status': 'IN_PROGRESS',
                      'assignedAt': '2026-12-20T10:00:00Z',
                      'report': {
                        'id': 'rep-2',
                        'status': 'IN_PROGRESS',
                        'beforePhotoUrl': 'https://cdn.example.com/before.jpg',
                        'location': {
                          'areaId': 'area-1',
                          'areaName': 'Nasr City',
                          'latitude': 30.05,
                          'longitude': 31.33,
                        },
                      },
                      'team': {
                        'id': 'team-1',
                        'name': 'Nasr Alpha',
                        'active': returnActive,
                      },
                      'operationsManager': {'id': 'ops-1', 'fullName': 'Omar'},
                      'proofs': const [],
                    },
                  ]
                : const [],
          );
        }
          return _ok(path, {});
        };

      final repo = SharedAssignmentRepository(
        SharedAssignmentMockDataSource.empty(),
        remoteDataSource: SharedAssignmentRemoteDataSourceImpl(apiConsumer: api),
      );
      addTearDown(repo.dispose);

      const activeCrew = CitizenUserModel(
        id: 'tm-1',
        fullName: 'Ahmed Ali',
        email: 'ahmed@gc.io',
        role: 'TEAM_MEMBER',
        accountStatus: 'ACTIVE',
        authProvider: 'LOCAL',
        companyId: 'comp-1',
        teamId: 'team-1',
        teamName: 'Nasr Alpha',
        teamActive: true,
      );

      await repo.refreshFromRemote(currentUser: activeCrew);
      expect(repo.teamById('team-1')?.active, isTrue);

      returnAssignments = false;
      await repo.refreshFromRemote(currentUser: activeCrew);
      expect(repo.teamById('team-1')?.active, isTrue);
      expect(repo.teamById('team-1')?.name, 'Nasr Alpha');

      returnAssignments = true;
      returnActive = false;
      const inactiveCrew = CitizenUserModel(
        id: 'tm-1',
        fullName: 'Ahmed Ali',
        email: 'ahmed@gc.io',
        role: 'TEAM_MEMBER',
        accountStatus: 'ACTIVE',
        authProvider: 'LOCAL',
        companyId: 'comp-1',
        teamId: 'team-1',
        teamName: 'Nasr Alpha',
        teamActive: false,
      );
      await repo.refreshFromRemote(currentUser: inactiveCrew);
      expect(repo.teamById('team-1')?.active, isFalse);
    },
  );
}
