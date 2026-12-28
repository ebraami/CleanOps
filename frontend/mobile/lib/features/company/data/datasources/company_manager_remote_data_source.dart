import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';

abstract class CompanyManagerRemoteDataSource {
  Future<Map<String, dynamic>> fetchCompanyProfile();

  Future<Map<String, dynamic>> updateCompanyProfile(
    Map<String, dynamic> payload,
  );

  Future<String> regenerateInviteCode();

  Future<List<Map<String, dynamic>>> fetchStaff();

  Future<void> decideStaff({
    required String staffId,
    required String decision,
    String? teamId,
  });

  Future<Map<String, dynamic>> updateStaff({
    required String staffId,
    String? teamId,
    String? accountStatus,
  });

  Future<List<Map<String, dynamic>>> fetchTeams();

  Future<Map<String, dynamic>> createTeam({
    required String name,
    required String opsManagerId,
    required int maxMembers,
  });

  Future<Map<String, dynamic>> updateTeam({
    required String teamId,
    required String name,
    required String opsManagerId,
    required int maxMembers,
  });

  Future<Map<String, dynamic>> activateTeam(String teamId);

  Future<Map<String, dynamic>> deactivateTeam(String teamId);

  Future<List<Map<String, dynamic>>> fetchAreas();

  Future<Map<String, dynamic>> createArea({
    required String teamId,
    required Map<String, dynamic> payload,
  });

  Future<Map<String, dynamic>> updateArea({
    required String areaId,
    required Map<String, dynamic> payload,
  });

  Future<List<Map<String, dynamic>>> fetchReports();

  Future<Map<String, dynamic>> fetchReportById(String reportId);

  Future<List<Map<String, dynamic>>> fetchTickets();

  Future<Map<String, dynamic>> resolveTicket({
    required String ticketId,
    required String resolutionNote,
  });
}

class CompanyManagerRemoteDataSourceImpl
    implements CompanyManagerRemoteDataSource {
  CompanyManagerRemoteDataSourceImpl({required this.apiConsumer});

  final ApiConsumer apiConsumer;

  @override
  Future<Map<String, dynamic>> fetchCompanyProfile() async {
    final response = await apiConsumer.get(ApiEndpoint.companyMe);
    return _asMap(response.data);
  }

  @override
  Future<Map<String, dynamic>> updateCompanyProfile(
    Map<String, dynamic> payload,
  ) async {
    final response = await apiConsumer.patch(
      ApiEndpoint.companyMe,
      data: payload,
    );
    return _asMap(response.data);
  }

  @override
  Future<String> regenerateInviteCode() async {
    final response = await apiConsumer.post(
      ApiEndpoint.companyRegenerateInviteCode,
    );
    final data = _asMap(response.data);
    return data['inviteCode']?.toString() ?? '';
  }

  @override
  Future<List<Map<String, dynamic>>> fetchStaff() async {
    final response = await apiConsumer.get(ApiEndpoint.companyStaff);
    return _asMapList(response.data);
  }

  @override
  Future<void> decideStaff({
    required String staffId,
    required String decision,
    String? teamId,
  }) async {
    await apiConsumer.patch(
      '${ApiEndpoint.companyStaff}/$staffId/decision',
      data: {
        'decision': decision,
        if (teamId != null && teamId.trim().isNotEmpty) 'teamId': teamId.trim(),
      },
    );
  }

  @override
  Future<Map<String, dynamic>> updateStaff({
    required String staffId,
    String? teamId,
    String? accountStatus,
  }) async {
    final response = await apiConsumer.patch(
      '${ApiEndpoint.companyStaff}/$staffId',
      data: {
        if (teamId != null && teamId.trim().isNotEmpty) 'teamId': teamId.trim(),
        if (accountStatus != null && accountStatus.trim().isNotEmpty)
          'accountStatus': accountStatus.trim(),
      },
    );
    return _asMap(response.data);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchTeams() async {
    final response = await apiConsumer.get(ApiEndpoint.teams);
    return _asMapList(response.data);
  }

  @override
  Future<Map<String, dynamic>> createTeam({
    required String name,
    required String opsManagerId,
    required int maxMembers,
  }) async {
    final response = await apiConsumer.post(
      ApiEndpoint.teams,
      data: {
        'name': name.trim(),
        'opsManagerId': opsManagerId,
        'maxMembers': maxMembers,
      },
    );
    return _asMap(response.data);
  }

  @override
  Future<Map<String, dynamic>> updateTeam({
    required String teamId,
    required String name,
    required String opsManagerId,
    required int maxMembers,
  }) async {
    final response = await apiConsumer.patch(
      '${ApiEndpoint.teams}/$teamId',
      data: {
        'name': name.trim(),
        'opsManagerId': opsManagerId,
        'maxMembers': maxMembers,
      },
    );
    return _asMap(response.data);
  }

  @override
  Future<Map<String, dynamic>> activateTeam(String teamId) async {
    final response = await apiConsumer.post(
      '${ApiEndpoint.teams}/$teamId/activate',
    );
    return _asMap(response.data);
  }

  @override
  Future<Map<String, dynamic>> deactivateTeam(String teamId) async {
    final response = await apiConsumer.patch(
      '${ApiEndpoint.teams}/$teamId',
      data: {'active': false},
    );
    return _asMap(response.data);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchAreas() async {
    final response = await apiConsumer.get(ApiEndpoint.areas);
    return _asMapList(response.data);
  }

  @override
  Future<Map<String, dynamic>> createArea({
    required String teamId,
    required Map<String, dynamic> payload,
  }) async {
    final response = await apiConsumer.post(
      ApiEndpoint.areas,
      data: {'teamId': teamId, ...payload},
    );
    return _asMap(response.data);
  }

  @override
  Future<Map<String, dynamic>> updateArea({
    required String areaId,
    required Map<String, dynamic> payload,
  }) async {
    final response = await apiConsumer.patch(
      '${ApiEndpoint.areas}/$areaId',
      data: payload,
    );
    return _asMap(response.data);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchReports() async {
    final response = await apiConsumer.get(ApiEndpoint.reports);
    return _asMapList(response.data);
  }

  @override
  Future<Map<String, dynamic>> fetchReportById(String reportId) async {
    final response = await apiConsumer.get('${ApiEndpoint.reports}/$reportId');
    return _asMap(response.data);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchTickets() async {
    final response = await apiConsumer.get(ApiEndpoint.tickets);
    return _asMapList(response.data);
  }

  @override
  Future<Map<String, dynamic>> resolveTicket({
    required String ticketId,
    required String resolutionNote,
  }) async {
    final response = await apiConsumer.post(
      '${ApiEndpoint.tickets}/$ticketId/resolve',
      data: {'resolutionNote': resolutionNote.trim()},
    );
    return _asMap(response.data);
  }

  static Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    return const <String, dynamic>{};
  }

  static List<Map<String, dynamic>> _asMapList(dynamic data) {
    if (data is! List) return const <Map<String, dynamic>>[];
    return data
        .whereType<Map>()
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
  }
}
