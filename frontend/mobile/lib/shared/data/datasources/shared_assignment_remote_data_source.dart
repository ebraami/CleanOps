import 'dart:typed_data';

import 'package:clean_ops/core/errors/problem_detail_parser.dart';
import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_remote_data_source.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_conflict_exception.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:dio/dio.dart';

typedef SharedRemoteSnapshot = ({
  CitizenUserModel user,
  List<SharedArea> areas,
  List<SharedTeam> teams,
  List<SharedCleaner> cleaners,
  List<SharedUserReference> managers,
  List<SharedReport> reports,
  List<SharedAssignment> assignments,
  List<SharedProof> proofs,
  Set<String> activeCompanyIds,
});

abstract class SharedAssignmentRemoteDataSource {
  Future<CitizenUserModel> fetchCurrentUser();

  Future<SharedRemoteSnapshot> fetchSnapshot({CitizenUserModel? currentUser});

  Future<SharedReport> retryAiAnalysis(String reportId);

  Future<SharedAssignment> dispatchReport({
    required String reportId,
    required String teamId,
    String? instructions,
  });

  Future<SharedAssignment> startAssignment(String assignmentId);

  Future<SharedAssignment> cancelAssignment(String assignmentId);

  Future<String> uploadAssignmentAfterPhotoBytes(
    Uint8List bytes, {
    required String assignmentId,
    required String contentType,
    void Function(int sent, int total)? onSendProgress,
  });

  Future<SharedProof> submitProof({
    required String assignmentId,
    required String photoUrl,
    String? completionNotes,
  });

  Future<SharedProof> reviewProof({
    required String proofId,
    required bool approve,
    String? reviewNotes,
    String? rejectionReason,
  });
}

class SharedAssignmentRemoteDataSourceImpl
    implements SharedAssignmentRemoteDataSource {
  SharedAssignmentRemoteDataSourceImpl({
    required this.apiConsumer,
    Dio? uploadDio,
  }) : _uploadDio =
           uploadDio ??
           Dio(
             BaseOptions(
               connectTimeout: ApiEndpoint.connectTimeout,
               receiveTimeout: const Duration(seconds: 30),
               sendTimeout: const Duration(seconds: 30),
             ),
           );

  final ApiConsumer apiConsumer;
  final Dio _uploadDio;

  @override
  Future<CitizenUserModel> fetchCurrentUser() async {
    return _guard(() async {
      final response = await apiConsumer.get(ApiEndpoint.currentUser);
      return CitizenUserModel.fromJson(_asMap(response.data));
    });
  }

  @override
  Future<SharedRemoteSnapshot> fetchSnapshot({
    CitizenUserModel? currentUser,
  }) async {
    return _guard(() async {
      final user = currentUser ?? await fetchCurrentUser();

      if (user.role == 'TEAM_MEMBER') {
        return _fetchCrewSnapshot(user);
      }

      return _fetchOperationsSnapshot(user);
    });
  }

  Future<SharedRemoteSnapshot> _fetchCrewSnapshot(CitizenUserModel user) async {
    final assignmentsRes = await apiConsumer.get(ApiEndpoint.assignments);
    final rawAssignments = _asMapList(assignmentsRes.data);

    final reportCreatedAtById = <String, DateTime>{};
    final reportMap = <String, SharedReport>{};
    final areaMap = <String, SharedArea>{};
    final managerMap = <String, SharedUserReference>{};
    final proofList = <SharedProof>[];
    final teamMap = <String, SharedTeam>{};

    final companyId = user.companyId ?? 'cleanops-company';
    final cleaner = SharedCleaner(
      id: user.id,
      fullName: user.fullName,
      email: user.email,
      role: user.role,
      accountStatus: user.accountStatus,
      authProvider: user.authProvider,
      companyId: companyId,
      teamId: user.teamId,
      phone: user.phone,
    );

    final assignments = <SharedAssignment>[];
    for (final json in rawAssignments) {
      final parsed = _parseAssignmentEntry(
        json,
        companyId: companyId,
        teamsById: teamMap,
        reportCreatedAtById: reportCreatedAtById,
        userTeamId: user.teamId,
        userTeamActive: user.teamActive == true,
      );
      assignments.add(parsed.assignment);
      reportMap[parsed.assignment.report.id] = parsed.assignment.report;
      managerMap[parsed.assignment.operationsManager.id] =
          parsed.assignment.operationsManager;
      teamMap[parsed.assignment.team.id] = parsed.assignment.team;
      proofList.addAll(parsed.proofs);

      final loc = parsed.assignment.report.location;
      if (loc.areaId.isNotEmpty) {
        areaMap.putIfAbsent(
          loc.areaId,
          () => SharedArea(
            id: loc.areaId,
            companyId: companyId,
            teamId: parsed.assignment.teamId,
            name: loc.areaName,
            centerLatitude: loc.latitude,
            centerLongitude: loc.longitude,
            coverageRadiusKm: 0.0,
            active: true,
          ),
        );
      }
    }

    if (user.teamId != null &&
        user.teamId!.isNotEmpty &&
        !teamMap.containsKey(user.teamId)) {
      teamMap[user.teamId!] = SharedTeam(
        id: user.teamId!,
        companyId: companyId,
        opsManagerId: '',
        name: user.teamName ?? 'Field Team',
        active: user.teamActive == true,
        activeCleanersCount: 1,
        createdAt: DateTime.now(),
      );
    }

    return (
      user: user,
      areas: List<SharedArea>.unmodifiable(areaMap.values),
      teams: List<SharedTeam>.unmodifiable(teamMap.values),
      cleaners: List<SharedCleaner>.unmodifiable([cleaner]),
      managers: List<SharedUserReference>.unmodifiable(managerMap.values),
      reports: List<SharedReport>.unmodifiable(reportMap.values),
      assignments: List<SharedAssignment>.unmodifiable(assignments),
      proofs: List<SharedProof>.unmodifiable(proofList),
      activeCompanyIds: Set<String>.unmodifiable({companyId}),
    );
  }

  Future<SharedRemoteSnapshot> _fetchOperationsSnapshot(
    CitizenUserModel user,
  ) async {
    final results = await Future.wait([
      apiConsumer.get(ApiEndpoint.teams),
      apiConsumer.get(ApiEndpoint.areas),
      apiConsumer.get(ApiEndpoint.companyStaff),
      apiConsumer.get(ApiEndpoint.reports),
      apiConsumer.get(ApiEndpoint.assignments),
    ]);

    final rawTeams = _asMapList(results[0].data);
    final rawAreas = _asMapList(results[1].data);
    final rawStaff = _asMapList(results[2].data);
    final rawReports = _asMapList(results[3].data);
    final rawAssignments = _asMapList(results[4].data);

    final activeCompanyIds = <String>{};
    if (user.companyId != null && user.companyId!.isNotEmpty) {
      activeCompanyIds.add(user.companyId!);
    }

    final teams = <SharedTeam>[];
    final teamsById = <String, SharedTeam>{};
    for (final json in rawTeams) {
      final team = _parseTeam(json);
      teams.add(team);
      teamsById[team.id] = team;
      if (team.companyId.isNotEmpty) {
        activeCompanyIds.add(team.companyId);
      }
    }

    final areas = rawAreas.map((json) {
      final area = _parseArea(json);
      if (area.companyId.isNotEmpty) {
        activeCompanyIds.add(area.companyId);
      }
      return area;
    }).toList();

    final cleaners = <SharedCleaner>[];
    final managersById = <String, SharedUserReference>{
      user.id: SharedUserReference(id: user.id, fullName: user.fullName),
    };

    for (final json in rawStaff) {
      final role = json['role']?.toString().toUpperCase();
      final id = json['id']?.toString() ?? '';
      final fullName = json['fullName']?.toString() ?? '';
      if (role == 'OPERATIONS_MANAGER') {
        if (id.isNotEmpty) {
          managersById[id] = SharedUserReference(id: id, fullName: fullName);
        }
      } else {
        cleaners.add(_parseCleaner(json, fallbackCompanyId: user.companyId));
      }
    }

    final reports = <SharedReport>[];
    final reportCreatedAtById = <String, DateTime>{};
    for (final json in rawReports) {
      final parsed = _parseReport(json);
      reports.add(parsed);
      reportCreatedAtById[parsed.id] = parsed.createdAt;
    }

    final assignments = <SharedAssignment>[];
    final proofs = <SharedProof>[];
    final companyId =
        user.companyId ??
        (activeCompanyIds.isNotEmpty ? activeCompanyIds.first : '');

    for (final json in rawAssignments) {
      final parsed = _parseAssignmentEntry(
        json,
        companyId: companyId,
        teamsById: teamsById,
        reportCreatedAtById: reportCreatedAtById,
      );
      assignments.add(parsed.assignment);
      managersById.putIfAbsent(
        parsed.assignment.operationsManager.id,
        () => parsed.assignment.operationsManager,
      );
      proofs.addAll(parsed.proofs);
    }

    return (
      user: user,
      areas: List<SharedArea>.unmodifiable(areas),
      teams: List<SharedTeam>.unmodifiable(teams),
      cleaners: List<SharedCleaner>.unmodifiable(cleaners),
      managers: List<SharedUserReference>.unmodifiable(managersById.values),
      reports: List<SharedReport>.unmodifiable(reports),
      assignments: List<SharedAssignment>.unmodifiable(assignments),
      proofs: List<SharedProof>.unmodifiable(proofs),
      activeCompanyIds: Set<String>.unmodifiable(activeCompanyIds),
    );
  }

  @override
  Future<SharedReport> retryAiAnalysis(String reportId) async {
    return _guard(() async {
      final response = await apiConsumer.post(
        '${ApiEndpoint.reports}/$reportId/retry-ai',
      );
      return _parseReport(_asMap(response.data));
    });
  }

  @override
  Future<SharedAssignment> dispatchReport({
    required String reportId,
    required String teamId,
    String? instructions,
  }) async {
    return _guard(() async {
      final trimmedInstructions = instructions?.trim();
      final response = await apiConsumer.post(
        ApiEndpoint.assignments,
        data: {
          'reportId': reportId,
          'teamId': teamId,
          if (trimmedInstructions != null && trimmedInstructions.isNotEmpty)
            'instructions': trimmedInstructions,
        },
      );
      return _parseAssignmentEntry(_asMap(response.data)).assignment;
    });
  }

  @override
  Future<SharedAssignment> startAssignment(String assignmentId) async {
    return _guard(() async {
      final response = await apiConsumer.post(
        '${ApiEndpoint.assignments}/$assignmentId/start',
      );
      return _parseAssignmentEntry(_asMap(response.data)).assignment;
    });
  }

  @override
  Future<SharedAssignment> cancelAssignment(String assignmentId) async {
    return _guard(() async {
      final response = await apiConsumer.post(
        '${ApiEndpoint.assignments}/$assignmentId/cancel',
      );
      return _parseAssignmentEntry(_asMap(response.data)).assignment;
    });
  }

  @override
  Future<String> uploadAssignmentAfterPhotoBytes(
    Uint8List bytes, {
    required String assignmentId,
    required String contentType,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    return _guard(() async {
      final grantResponse = await apiConsumer.post(
        ApiEndpoint.storageUploadGrant,
        data: {
          'purpose': 'ASSIGNMENT_AFTER',
          'assignmentId': assignmentId,
          'contentType': contentType,
        },
      );
      final grant = StorageUploadGrantDto.fromJson(
        _asMap(grantResponse.data),
      );
      if (grant.signedUploadUrl.isEmpty || grant.publicPhotoUrl.isEmpty) {
        throw StateError('Storage upload grant response was incomplete.');
      }

      await _uploadDio.put<void>(
        grant.signedUploadUrl,
        data: Stream.fromIterable(<List<int>>[bytes]),
        onSendProgress: onSendProgress,
        options: Options(
          headers: {
            Headers.contentTypeHeader: contentType,
            Headers.contentLengthHeader: bytes.length,
          },
          responseType: ResponseType.plain,
        ),
      );
      return grant.publicPhotoUrl;
    });
  }

  @override
  Future<SharedProof> submitProof({
    required String assignmentId,
    required String photoUrl,
    String? completionNotes,
  }) async {
    return _guard(() async {
      final trimmedNotes = completionNotes?.trim();
      final response = await apiConsumer.post(
        '${ApiEndpoint.assignments}/$assignmentId/proofs',
        data: {
          'photoUrl': photoUrl.trim(),
          if (trimmedNotes != null && trimmedNotes.isNotEmpty)
            'completionNotes': trimmedNotes,
        },
      );
      return _parseProof(
        _asMap(response.data),
        assignmentId: assignmentId,
        reportId: '',
        beforePhotoUrl: '',
        fallbackSubmittedAt: DateTime.now(),
      );
    });
  }

  @override
  Future<SharedProof> reviewProof({
    required String proofId,
    required bool approve,
    String? reviewNotes,
    String? rejectionReason,
  }) async {
    return _guard(() async {
      final effectiveNotes = approve
          ? _nullableString(reviewNotes)
          : _nullableString(rejectionReason);
      final response = await apiConsumer.post(
        '${ApiEndpoint.assignmentProofs}/$proofId/review',
        data: {
          'decision': approve ? 'APPROVED' : 'REJECTED',
          'approved': approve,
          if (effectiveNotes != null) 'reviewNotes': effectiveNotes,
        },
      );
      return _parseProof(
        _asMap(response.data),
        assignmentId: '',
        reportId: '',
        beforePhotoUrl: '',
        fallbackSubmittedAt: DateTime.now(),
      );
    });
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on SharedAssignmentConflictException {
      rethrow;
    } on DioException catch (error) {
      throw _translateDioError(error);
    }
  }

  static Exception _translateDioError(DioException error) {
    final problem = ProblemDetailParser.parse(error);
    final statusCode = problem?.statusCode ?? error.response?.statusCode;
    final code = problem?.code?.trim().toUpperCase() ?? '';
    final detail = problem?.detail?.trim() ?? '';
    final lower = '$code $detail'.toLowerCase();

    if (statusCode == 409 || code == 'STATE_CONFLICT') {
      if (lower.contains('active assignment')) {
        return SharedAssignmentConflictException(
          SharedConflictReason.activeAssignment,
          detail.isNotEmpty
              ? detail
              : 'This report already has an active assignment.',
        );
      }
      if (lower.contains('second') || lower.contains('coverage')) {
        return SharedAssignmentConflictException(
          SharedConflictReason.noSecondTeamCoverage,
          detail.isNotEmpty
              ? detail
              : 'No second active Team covers this location',
        );
      }
      if (lower.contains('pending proof')) {
        return SharedAssignmentConflictException(
          SharedConflictReason.pendingProofExists,
          detail.isNotEmpty ? detail : 'A proof is already awaiting review',
        );
      }
      if (lower.contains('report')) {
        return SharedAssignmentConflictException(
          SharedConflictReason.invalidReportStatus,
          detail.isNotEmpty
              ? detail
              : 'Report status does not allow this action.',
        );
      }
      return SharedAssignmentConflictException(
        SharedConflictReason.invalidAssignmentStatus,
        detail.isNotEmpty
            ? detail
            : 'Assignment state conflict occurred.',
      );
    }

    return error;
  }

  static SharedTeam _parseTeam(Map<String, dynamic> json) => SharedTeam(
    id: json['id']?.toString() ?? '',
    companyId: json['companyId']?.toString() ?? '',
    opsManagerId: json['opsManagerId']?.toString() ?? '',
    name: json['name']?.toString() ?? 'Team',
    maxMembers: _asIntOrNull(json['maxMembers']),
    active: json['active'] == true,
    activeCleanersCount: _asIntOrNull(json['activeCleanersCount']) ?? 0,
    createdAt: _parseDateTime(json['createdAt']) ?? DateTime.now(),
  );

  static SharedArea _parseArea(Map<String, dynamic> json) => SharedArea(
    id: json['id']?.toString() ?? '',
    companyId: json['companyId']?.toString() ?? '',
    teamId: json['teamId']?.toString() ?? '',
    name: json['name']?.toString() ?? 'Service Area',
    zoneCode: _nullableString(json['zoneCode']),
    centerLatitude: _asDouble(json['centerLatitude']) ?? 0.0,
    centerLongitude: _asDouble(json['centerLongitude']) ?? 0.0,
    coverageRadiusKm: _asDouble(json['coverageRadiusKm']) ?? 3.0,
    description: _nullableString(json['description']),
    active: json['active'] != false,
  );

  static SharedCleaner _parseCleaner(
    Map<String, dynamic> json, {
    String? fallbackCompanyId,
  }) => SharedCleaner(
    id: json['id']?.toString() ?? '',
    fullName: json['fullName']?.toString() ?? '',
    email: json['email']?.toString() ?? '',
    role: json['role']?.toString() ?? 'TEAM_MEMBER',
    accountStatus: json['accountStatus']?.toString() ?? 'ACTIVE',
    authProvider: json['authProvider']?.toString() ?? 'LOCAL',
    companyId:
        _nullableString(json['companyId']) ?? fallbackCompanyId ?? '',
    teamId: _nullableString(json['teamId']),
    phone: _nullableString(json['phone']),
    approvedAt: _parseDateTime(json['approvedAt']),
  );

  static SharedReport _parseReport(
    Map<String, dynamic> json, {
    DateTime? fallbackCreatedAt,
  }) {
    final locMap = json['location'] is Map
        ? Map<String, dynamic>.from(json['location'] as Map)
        : const <String, dynamic>{};

    return SharedReport(
      id: json['id']?.toString() ?? '',
      status: _parseReportStatus(json['status']?.toString()),
      beforePhotoUrl: json['beforePhotoUrl']?.toString() ?? '',
      description: _nullableString(json['description']),
      location: SharedLocation(
        areaId: locMap['areaId']?.toString() ?? '',
        areaName:
            _nullableString(locMap['areaName']) ??
            _nullableString(json['areaName']) ??
            'Assigned Area',
        latitude:
            _asDouble(locMap['latitude']) ??
            _asDouble(json['latitude']) ??
            0.0,
        longitude:
            _asDouble(locMap['longitude']) ??
            _asDouble(json['longitude']) ??
            0.0,
        addressText:
            _nullableString(locMap['addressText']) ??
            _nullableString(json['addressText']),
      ),
      category:
          _nullableString(json['categoryName']) ??
          _nullableString(json['category']),
      severityLevel: _parseSeverityLevel(json['severityLevel']?.toString()),
      severityScore: _asDouble(json['severityScore']),
      priority: _parsePriority(json['priority']?.toString()),
      createdAt:
          _parseDateTime(json['createdAt']) ??
          fallbackCreatedAt ??
          DateTime.now(),
    );
  }

  static ({SharedAssignment assignment, List<SharedProof> proofs})
  _parseAssignmentEntry(
    Map<String, dynamic> json, {
    String companyId = '',
    Map<String, SharedTeam>? teamsById,
    Map<String, DateTime>? reportCreatedAtById,
    String? userTeamId,
    bool userTeamActive = false,
  }) {
    final id = json['id']?.toString() ?? '';
    final assignedAt = _parseDateTime(json['assignedAt']) ?? DateTime.now();

    final reportJson = json['report'] is Map
        ? Map<String, dynamic>.from(json['report'] as Map)
        : const <String, dynamic>{};
    final reportId = reportJson['id']?.toString() ?? '';
    final parsedReport = _parseReport(
      reportJson,
      fallbackCreatedAt: reportCreatedAtById?[reportId] ?? assignedAt,
    );

    final teamJson = json['team'] is Map
        ? Map<String, dynamic>.from(json['team'] as Map)
        : const <String, dynamic>{};
    final teamId =
        _nullableString(json['teamId']) ?? teamJson['id']?.toString() ?? '';

    final managerJson = json['operationsManager'] is Map
        ? Map<String, dynamic>.from(json['operationsManager'] as Map)
        : const <String, dynamic>{};
    final manager = SharedUserReference(
      id: managerJson['id']?.toString() ?? '',
      fullName: managerJson['fullName']?.toString() ?? 'Operations Manager',
    );

    final bool? parsedTeamActive =
        teamJson['active'] is bool ? teamJson['active'] as bool : null;
    final resolvedTeam =
        teamsById?[teamId] ??
        SharedTeam(
          id: teamId,
          companyId: companyId,
          opsManagerId: manager.id,
          name:
              _nullableString(json['teamName']) ??
              _nullableString(teamJson['name']) ??
              'Assigned Team',
          active:
              parsedTeamActive ??
              (userTeamId != null && userTeamId == teamId && userTeamActive),
          activeCleanersCount: 1,
          createdAt: assignedAt,
        );

    final rawProofs = <Map<String, dynamic>>[];
    final seenIds = <String>{};
    if (json['proofs'] is List) {
      for (final item in json['proofs'] as List) {
        if (item is Map) {
          final map = Map<String, dynamic>.from(item);
          final proofId = map['id']?.toString() ?? '';
          if (proofId.isEmpty || seenIds.add(proofId)) {
            rawProofs.add(map);
          }
        }
      }
    }
    if (json['proof'] is Map) {
      final map = Map<String, dynamic>.from(json['proof'] as Map);
      final proofId = map['id']?.toString() ?? '';
      if (proofId.isEmpty || seenIds.add(proofId)) {
        rawProofs.add(map);
      }
    }

    final parsedProofs = rawProofs
        .map(
          (proofMap) => _parseProof(
            proofMap,
            assignmentId: id,
            reportId: parsedReport.id,
            beforePhotoUrl: parsedReport.beforePhotoUrl,
            fallbackSubmittedAt: assignedAt,
          ),
        )
        .toList();

    final assignment = SharedAssignment(
      id: id,
      reportId: parsedReport.id,
      report: parsedReport,
      teamId: teamId,
      team: resolvedTeam,
      operationsManager: manager,
      status: _parseAssignmentStatus(json['status']?.toString()),
      instructions: _nullableString(json['instructions']),
      assignedAt: assignedAt,
      startedAt: _parseDateTime(json['startedAt']),
      completedAt: _parseDateTime(json['completedAt']),
      proofs: List.unmodifiable(parsedProofs),
    );

    return (assignment: assignment, proofs: parsedProofs);
  }

  static SharedProof _parseProof(
    Map<String, dynamic> json, {
    required String assignmentId,
    required String reportId,
    required String beforePhotoUrl,
    required DateTime fallbackSubmittedAt,
  }) {
    final reviewStatus = _parseProofStatus(json['reviewStatus']?.toString());
    final reviewNotes = _nullableString(json['reviewNotes']);
    final isRejected = reviewStatus == ProofReviewStatus.rejected;

    final submittedByMap = json['submittedBy'] is Map
        ? Map<String, dynamic>.from(json['submittedBy'] as Map)
        : null;
    final rawScore = json['aiAfterScore'];
    final double? aiAfterScore = rawScore is num
        ? rawScore.toDouble()
        : double.tryParse(rawScore?.toString() ?? '');
    return SharedProof(
      id: json['id']?.toString() ?? '',
      assignmentId: _nullableString(json['assignmentId']) ?? assignmentId,
      reportId: _nullableString(json['reportId']) ?? reportId,
      beforePhotoUrl:
          _nullableString(json['beforePhotoUrl']) ?? beforePhotoUrl,
      photoUrl: json['photoUrl']?.toString() ?? '',
      reviewStatus: reviewStatus,
      submittedAt: _parseDateTime(json['submittedAt']) ?? fallbackSubmittedAt,
      submittedById:
          _nullableString(json['submittedById']) ??
          submittedByMap?['id']?.toString() ??
          '',
      submittedByName: _nullableString(submittedByMap?['fullName']),
      completionNotes: _nullableString(json['completionNotes']),
      reviewNotes: isRejected ? null : reviewNotes,
      rejectionReason:
          _nullableString(json['rejectionReason']) ??
          (isRejected ? reviewNotes : null),
      reviewedAt: _parseDateTime(json['reviewedAt']),
      reviewedById: _nullableString(json['reviewedById']),
      aiCleared: json['aiCleared'] is bool ? json['aiCleared'] as bool : null,
      aiDuplicateSuspect: json['aiDuplicateSuspect'] is bool
          ? json['aiDuplicateSuspect'] as bool
          : null,
      aiAfterScore: aiAfterScore,
      aiAuditSummary: _nullableString(json['aiAuditSummary']),
      aiBlurWarning: json['aiBlurWarning'] is bool
          ? json['aiBlurWarning'] as bool
          : null,
    );
  }

  static ReportStatus _parseReportStatus(String? value) {
    for (final status in ReportStatus.values) {
      if (status.wireValue == value) return status;
    }
    return ReportStatus.submitted;
  }

  static AssignmentStatus _parseAssignmentStatus(String? value) {
    for (final status in AssignmentStatus.values) {
      if (status.wireValue == value) return status;
    }
    return AssignmentStatus.assigned;
  }

  static ProofReviewStatus _parseProofStatus(String? value) {
    for (final status in ProofReviewStatus.values) {
      if (status.wireValue == value) return status;
    }
    return ProofReviewStatus.pending;
  }

  static SeverityLevel? _parseSeverityLevel(String? value) {
    if (value == null || value.isEmpty) return null;
    for (final level in SeverityLevel.values) {
      if (level.wireValue == value) return level;
    }
    return null;
  }

  static Priority? _parsePriority(String? value) {
    if (value == null || value.isEmpty) return null;
    for (final priority in Priority.values) {
      if (priority.wireValue == value) return priority;
    }
    return null;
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

  static String? _nullableString(dynamic value) {
    final text = value?.toString().trim();
    return (text == null || text.isEmpty) ? null : text;
  }

  static int? _asIntOrNull(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  static double? _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  static DateTime? _parseDateTime(dynamic value) {
    final raw = value?.toString().trim();
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw)?.toLocal();
  }
}
