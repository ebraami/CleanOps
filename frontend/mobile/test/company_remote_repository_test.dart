import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';
import 'package:clean_ops/features/company/data/datasources/company_manager_remote_data_source.dart';
import 'package:clean_ops/features/company/data/models/company_area.dart';
import 'package:clean_ops/features/company/data/models/company_profile.dart';
import 'package:clean_ops/features/company/data/models/company_report.dart';
import 'package:clean_ops/features/company/data/models/company_team.dart';
import 'package:clean_ops/features/company/data/repositories/mock_company_manager_repository.dart';
import 'package:clean_ops/features/company/data/repositories/remote_company_manager_repository.dart';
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

Response<dynamic> _json(String path, Object? data, {int code = 200}) =>
    Response(
      requestOptions: RequestOptions(path: path),
      statusCode: code,
      data: data,
    );

void main() {
  late _FakeApiConsumer api;
  late RemoteCompanyManagerRepository repository;

  setUp(() {
    api = _FakeApiConsumer();
    repository = RemoteCompanyManagerRepository(
      remoteDataSource: CompanyManagerRemoteDataSourceImpl(apiConsumer: api),
    );
  });

  tearDown(() => repository.dispose());

  test('getCompanyProfile aggregates slot usage and active teams count', () async {
    api.handler = (_, path, _) {
      if (path == ApiEndpoint.companyMe) {
        return _json(path, {
          'id': 'comp-1',
          'name': 'GreenCairo Co.',
          'regionName': 'East Cairo',
          'contactEmail': 'ops@greencairo.io',
          'contactPhone': '+201001112233',
          'maxOpsManagers': 4,
          'maxTeamMembers': 12,
          'active': true,
          'inviteCode': 'GC-2026-XYZ',
        });
      }
      if (path == ApiEndpoint.companyStaff) {
        return _json(path, [
          {
            'id': 'ops-1',
            'fullName': 'Omar Ops',
            'email': 'omar@gc.io',
            'role': 'OPERATIONS_MANAGER',
            'accountStatus': 'ACTIVE',
          },
          {
            'id': 'ops-2',
            'fullName': 'Laila Pending',
            'email': 'laila@gc.io',
            'role': 'OPERATIONS_MANAGER',
            'accountStatus': 'PENDING_APPROVAL',
          },
          {
            'id': 'tm-1',
            'fullName': 'Ali Cleaner',
            'email': 'ali@gc.io',
            'role': 'TEAM_MEMBER',
            'accountStatus': 'ACTIVE',
            'teamId': 'team-1',
          },
          {
            'id': 'tm-rejected',
            'fullName': 'Old Applicant',
            'email': 'old@gc.io',
            'role': 'TEAM_MEMBER',
            'accountStatus': 'REJECTED',
          },
        ]);
      }
      if (path == ApiEndpoint.teams) {
        return _json(path, [
          {
            'id': 'team-1',
            'companyId': 'comp-1',
            'opsManagerId': 'ops-1',
            'name': 'Nasr Alpha',
            'maxMembers': 6,
            'active': true,
            'activeCleanersCount': 1,
          },
          {
            'id': 'team-2',
            'companyId': 'comp-1',
            'opsManagerId': 'ops-1',
            'name': 'Maadi Beta',
            'maxMembers': 5,
            'active': false,
            'activeCleanersCount': 0,
          },
        ]);
      }
      return _json(path, []);
    };

    final profile = await repository.getCompanyProfile();
    expect(profile.name, 'GreenCairo Co.');
    expect(profile.occupiedOpsManagers, 2);
    expect(profile.occupiedTeamMembers, 1);
    expect(profile.activeTeamsCount, 1);
    expect(profile.status, CompanyStatus.active);
    expect(profile.inviteCode, 'GC-2026-XYZ');
  });

  test('getTeams joins manager and area metadata per team', () async {
    api.handler = (_, path, _) {
      if (path == ApiEndpoint.teams) {
        return _json(path, [
          {
            'id': 'team-1',
            'companyId': 'comp-1',
            'opsManagerId': 'ops-1',
            'name': 'Nasr Alpha',
            'maxMembers': 6,
            'active': true,
            'activeCleanersCount': 2,
          },
        ]);
      }
      if (path == ApiEndpoint.areas) {
        return _json(path, [
          {
            'id': 'area-uuid-1',
            'companyId': 'comp-1',
            'teamId': 'team-1',
            'name': 'Nasr City North',
            'zoneCode': 'NC-01',
            'centerLatitude': 30.06,
            'centerLongitude': 31.33,
            'coverageRadiusKm': 2.5,
            'active': true,
          },
        ]);
      }
      return _json(path, [
        {
          'id': 'ops-1',
          'fullName': 'Omar Ops',
          'email': 'omar@gc.io',
          'role': 'OPERATIONS_MANAGER',
          'accountStatus': 'ACTIVE',
        },
        {
          'id': 'tm-pending',
          'fullName': 'Sara Pending',
          'email': 'sara@gc.io',
          'role': 'TEAM_MEMBER',
          'accountStatus': 'PENDING_APPROVAL',
          'teamId': 'team-1',
        },
      ]);
    };

    final teams = await repository.getTeams();
    expect(teams, hasLength(1));
    expect(teams.first.status, CompanyTeamStatus.active);
    expect(teams.first.operationsManager?.fullName, 'Omar Ops');
    expect(teams.first.area?.name, 'Nasr City North');
    expect(teams.first.pendingMembersCount, 1);
  });

  test('saveTeamArea POSTs for client placeholder area ID and PATCHes for existing UUID', () async {
    api.handler = (method, path, _) {
      if (method == 'GET' && path == ApiEndpoint.areas) {
        return _json(path, []);
      }
      return _json(path, {'id': 'area-server-1'});
    };

    await repository.saveTeamArea(
      teamId: 'team-new',
      area: const CompanyArea(
        id: 'area-1760000000',
        name: 'New Cairo Zone',
        latitude: 30.02,
        longitude: 31.48,
        radiusKm: 3.0,
        zoneCode: 'NC-02',
      ),
    );
    expect(api.calls.last.$1, 'POST');
    expect(api.calls.last.$2, ApiEndpoint.areas);

    await repository.saveTeamArea(
      teamId: 'team-existing',
      area: const CompanyArea(
        id: '550e8400-e29b-41d4-a716-446655440000',
        name: 'Nasr Updated',
        latitude: 30.06,
        longitude: 31.34,
        radiusKm: 2.0,
      ),
    );
    expect(api.calls.last.$1, 'PATCH');
    expect(
      api.calls.last.$2,
      '${ApiEndpoint.areas}/550e8400-e29b-41d4-a716-446655440000',
    );
  });

  test('getEscalatedTickets enriches ticket cards with linked report metadata and translates 409', () async {
    api.handler = (method, path, _) {
      if (path == ApiEndpoint.tickets) {
        return _json(path, [
          {
            'id': 'tick-1',
            'ticketType': 'REPORT_ISSUE',
            'status': 'ESCALATED',
            'subject': 'Reopened dump pile',
            'description': 'Citizen escalated persistent trash',
            'reportId': 'rep-1',
            'createdAt': '2026-12-20T10:00:00Z',
          },
        ]);
      }
      if (path == ApiEndpoint.reports) {
        return _json(path, [
          {
            'id': 'rep-1',
            'status': 'REOPENED',
            'beforePhotoUrl': 'https://cdn.example.com/before.jpg',
            'location': {
              'areaId': 'area-1',
              'areaName': 'Nasr City',
              'latitude': 30.06,
              'longitude': 31.33,
              'addressText': '14 Abbas El Akkad St',
            },
            'createdAt': '2026-12-19T12:00:00Z',
          },
        ]);
      }
      throw DioException(
        requestOptions: RequestOptions(path: path),
        response: Response(
          requestOptions: RequestOptions(path: path),
          statusCode: 409,
          data: {'code': 'CAPACITY_EXCEEDED', 'detail': 'Team is full.'},
        ),
      );
    };

    final tickets = await repository.getEscalatedTickets();
    expect(tickets, hasLength(1));
    expect(tickets.first.reportAddress, '14 Abbas El Akkad St');
    expect(tickets.first.reportStatus, CompanyReportStatus.reopened);
    expect(tickets.first.reportBeforePhotoUrl, 'https://cdn.example.com/before.jpg');

    await expectLater(
      () => repository.approveStaff(staffId: 'tm-1', teamId: 'team-1'),
      throwsA(
        isA<CompanyManagerException>()
            .having((e) => e.code, 'code', 'CAPACITY_EXCEEDED')
            .having((e) => e.message, 'message', 'Team is full.'),
      ),
    );
  });
}
