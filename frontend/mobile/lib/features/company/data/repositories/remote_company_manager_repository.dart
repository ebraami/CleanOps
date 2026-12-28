import 'dart:async';

import 'package:clean_ops/core/errors/problem_detail_parser.dart';
import 'package:clean_ops/features/company/data/datasources/company_manager_remote_data_source.dart';
import 'package:clean_ops/features/company/data/models/company_area.dart';
import 'package:clean_ops/features/company/data/models/company_profile.dart';
import 'package:clean_ops/features/company/data/models/company_report.dart';
import 'package:clean_ops/features/company/data/models/company_staff.dart';
import 'package:clean_ops/features/company/data/models/company_team.dart';
import 'package:clean_ops/features/company/data/models/company_ticket.dart';
import 'package:clean_ops/features/company/data/repositories/company_manager_repository.dart';
import 'package:clean_ops/features/company/data/repositories/mock_company_manager_repository.dart';
import 'package:dio/dio.dart';

class RemoteCompanyManagerRepository implements CompanyManagerRepository {
  RemoteCompanyManagerRepository({required this.remoteDataSource});

  final CompanyManagerRemoteDataSource remoteDataSource;
  final StreamController<void> _changesController =
      StreamController<void>.broadcast();

  void _notifyChanges() {
    if (!_changesController.isClosed) {
      _changesController.add(null);
    }
  }

  void dispose() {
    _changesController.close();
  }

  @override
  Stream<void> watchChanges() => _changesController.stream;

  @override
  Future<CompanyProfile> getCompanyProfile() async {
    return _guard(() async {
      final results = await Future.wait<Object>([
        remoteDataSource.fetchCompanyProfile(),
        remoteDataSource.fetchStaff(),
        remoteDataSource.fetchTeams(),
      ]);

      final companyJson = results[0] as Map<String, dynamic>;
      final staff = (results[1] as List<Map<String, dynamic>>)
          .map(_parseStaff)
          .toList();
      final teamList = results[2] as List<Map<String, dynamic>>;

      final occupiedOps = staff
          .where(
            (s) =>
                s.role == CompanyStaffRole.operationsManager &&
                (s.status == CompanyStaffStatus.active ||
                    s.status == CompanyStaffStatus.pendingApproval),
          )
          .length;

      final occupiedMembers = staff
          .where(
            (s) =>
                s.role == CompanyStaffRole.teamMember &&
                (s.status == CompanyStaffStatus.active ||
                    s.status == CompanyStaffStatus.pendingApproval),
          )
          .length;

      final activeTeamsCount = teamList
          .where((t) => t['active'] == true)
          .length;

      final isActive = companyJson['active'] != false;

      return CompanyProfile(
        id: companyJson['id']?.toString() ?? '',
        name: companyJson['name']?.toString() ?? '',
        regionName: companyJson['regionName']?.toString() ?? '',
        contactEmail: companyJson['contactEmail']?.toString() ?? '',
        contactPhone: _nullableString(companyJson['contactPhone']),
        headquartersAddress: _nullableString(
          companyJson['headquartersAddress'],
        ),
        registrationNo: _nullableString(companyJson['registrationNo']),
        description: _nullableString(companyJson['description']),
        maxOpsManagers: _asInt(companyJson['maxOpsManagers'], fallback: 1),
        maxTeamMembers: _asInt(companyJson['maxTeamMembers'], fallback: 1),
        occupiedOpsManagers: occupiedOps,
        occupiedTeamMembers: occupiedMembers,
        activeTeamsCount: activeTeamsCount,
        status: isActive ? CompanyStatus.active : CompanyStatus.inactive,
        inviteCode: companyJson['inviteCode']?.toString() ?? '',
      );
    });
  }

  @override
  Future<void> updateCompanyProfile(CompanyProfile profile) async {
    await _guard(() async {
      final payload = <String, dynamic>{
        'name': profile.name.trim(),
        'regionName': profile.regionName.trim(),
        'contactEmail': profile.contactEmail.trim(),
        'contactPhone': profile.contactPhone?.trim(),
        'headquartersAddress': profile.headquartersAddress?.trim(),
        'registrationNo': profile.registrationNo?.trim(),
        'description': profile.description?.trim(),
        'maxOpsManagers': profile.maxOpsManagers,
        'maxTeamMembers': profile.maxTeamMembers,
      };
      await remoteDataSource.updateCompanyProfile(payload);
      _notifyChanges();
    });
  }

  @override
  Future<String> regenerateInviteCode() async {
    return _guard(() async {
      final code = await remoteDataSource.regenerateInviteCode();
      _notifyChanges();
      return code;
    });
  }

  @override
  Future<List<CompanyStaff>> getStaff() async {
    return _guard(() async {
      final raw = await remoteDataSource.fetchStaff();
      return raw.map(_parseStaff).toList();
    });
  }

  @override
  Future<void> approveStaff({required String staffId, String? teamId}) async {
    await _guard(() async {
      await remoteDataSource.decideStaff(
        staffId: staffId,
        decision: 'APPROVED',
        teamId: teamId,
      );
      _notifyChanges();
    });
  }

  @override
  Future<void> rejectStaff(String staffId) async {
    await _guard(() async {
      await remoteDataSource.decideStaff(
        staffId: staffId,
        decision: 'REJECTED',
      );
      _notifyChanges();
    });
  }

  @override
  Future<void> updateStaff({
    required String staffId,
    String? teamId,
    CompanyStaffStatus? status,
  }) async {
    await _guard(() async {
      final statusString = switch (status) {
        CompanyStaffStatus.active => 'ACTIVE',
        CompanyStaffStatus.suspended => 'SUSPENDED',
        _ => null,
      };
      await remoteDataSource.updateStaff(
        staffId: staffId,
        teamId: teamId,
        accountStatus: statusString,
      );
      _notifyChanges();
    });
  }

  @override
  Future<List<CompanyTeam>> getTeams() async {
    return _guard(() async {
      final results = await Future.wait<List<Map<String, dynamic>>>([
        remoteDataSource.fetchTeams(),
        remoteDataSource.fetchAreas(),
        remoteDataSource.fetchStaff(),
      ]);

      final rawTeams = results[0];
      final rawAreas = results[1];
      final staffList = results[2].map(_parseStaff).toList();

      final staffById = <String, CompanyStaff>{
        for (final member in staffList) member.id: member,
      };
      final areasByTeamId = <String, CompanyArea>{};
      for (final json in rawAreas) {
        final teamId = json['teamId']?.toString();
        if (teamId != null && teamId.isNotEmpty) {
          areasByTeamId[teamId] = _parseArea(json);
        }
      }

      return rawTeams.map((json) {
        final id = json['id']?.toString() ?? '';
        final opsId = json['opsManagerId']?.toString();
        final isActive = json['active'] == true;
        final activeCleaners = _asInt(json['activeCleanersCount']);

        final pendingMembersCount = staffList
            .where(
              (s) =>
                  s.teamId == id &&
                  s.role == CompanyStaffRole.teamMember &&
                  s.status == CompanyStaffStatus.pendingApproval,
            )
            .length;

        return CompanyTeam(
          id: id,
          name: json['name']?.toString() ?? 'Team',
          status: isActive
              ? CompanyTeamStatus.active
              : CompanyTeamStatus.inactive,
          maxMembers: _asInt(json['maxMembers'], fallback: 1),
          activeMembersCount: activeCleaners,
          pendingMembersCount: pendingMembersCount,
          operationsManager: opsId != null ? staffById[opsId] : null,
          area: areasByTeamId[id],
        );
      }).toList();
    });
  }

  @override
  Future<void> createTeam({
    required String name,
    required String operationsManagerId,
    required int maxMembers,
  }) async {
    await _guard(() async {
      await remoteDataSource.createTeam(
        name: name,
        opsManagerId: operationsManagerId,
        maxMembers: maxMembers,
      );
      _notifyChanges();
    });
  }

  @override
  Future<void> updateTeam({
    required String teamId,
    required String name,
    required String operationsManagerId,
    required int maxMembers,
  }) async {
    await _guard(() async {
      await remoteDataSource.updateTeam(
        teamId: teamId,
        name: name,
        opsManagerId: operationsManagerId,
        maxMembers: maxMembers,
      );
      _notifyChanges();
    });
  }

  @override
  Future<void> activateTeam(String teamId) async {
    await _guard(() async {
      await remoteDataSource.activateTeam(teamId);
      _notifyChanges();
    });
  }

  @override
  Future<void> deactivateTeam(String teamId) async {
    await _guard(() async {
      await remoteDataSource.deactivateTeam(teamId);
      _notifyChanges();
    });
  }

  @override
  Future<void> saveTeamArea({
    required String teamId,
    required CompanyArea area,
  }) async {
    await _guard(() async {
      final payload = <String, dynamic>{
        'name': area.name.trim(),
        'zoneCode': area.zoneCode?.trim(),
        'centerLatitude': area.latitude,
        'centerLongitude': area.longitude,
        'coverageRadiusKm': area.radiusKm,
        'description': area.description?.trim(),
      };

      final isTemporaryClientId =
          area.id.trim().isEmpty || area.id.startsWith('area-');

      String? existingAreaId = isTemporaryClientId ? null : area.id;
      if (existingAreaId == null) {
        final areas = await remoteDataSource.fetchAreas();
        for (final entry in areas) {
          if (entry['teamId']?.toString() == teamId &&
              entry['id']?.toString().isNotEmpty == true) {
            existingAreaId = entry['id'].toString();
            break;
          }
        }
      }

      if (existingAreaId != null) {
        await remoteDataSource.updateArea(
          areaId: existingAreaId,
          payload: payload,
        );
      } else {
        await remoteDataSource.createArea(
          teamId: teamId,
          payload: payload,
        );
      }

      _notifyChanges();
    });
  }

  @override
  Future<List<CompanyReport>> getReports() async {
    return _guard(() async {
      final raw = await remoteDataSource.fetchReports();
      final reports = raw.map(_parseReport).toList();
      reports.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return reports;
    });
  }

  @override
  Future<CompanyReport> getReportById(String reportId) async {
    return _guard(() async {
      final json = await remoteDataSource.fetchReportById(reportId);
      return _parseReport(json);
    });
  }

  @override
  Future<List<CompanyTicket>> getEscalatedTickets() async {
    return _guard(() async {
      final results = await Future.wait<List<Map<String, dynamic>>>([
        remoteDataSource.fetchTickets(),
        remoteDataSource.fetchReports(),
      ]);

      final reportsById = <String, CompanyReport>{};
      for (final rawReport in results[1]) {
        final parsed = _parseReport(rawReport);
        reportsById[parsed.id] = parsed;
      }

      final tickets = results[0]
          .map((json) => _parseTicket(json, reportsById))
          .where((ticket) => ticket.type == CompanyTicketType.reportIssue)
          .toList();

      tickets.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return tickets;
    });
  }

  @override
  Future<void> resolveTicket({
    required String ticketId,
    required String resolutionNote,
  }) async {
    await _guard(() async {
      await remoteDataSource.resolveTicket(
        ticketId: ticketId,
        resolutionNote: resolutionNote,
      );
      _notifyChanges();
    });
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on CompanyManagerException {
      rethrow;
    } on DioException catch (error) {
      throw _translateDioError(error);
    } catch (error) {
      throw CompanyManagerException(
        code: 'UNKNOWN_ERROR',
        message: error.toString(),
      );
    }
  }

  static CompanyManagerException _translateDioError(DioException error) {
    final problem = ProblemDetailParser.parse(error);
    final statusCode = problem?.statusCode ?? error.response?.statusCode;
    final code = problem?.code?.trim().isNotEmpty == true
        ? problem!.code!.trim()
        : switch (statusCode) {
            400 => 'VALIDATION_ERROR',
            401 => 'UNAUTHORIZED',
            403 => 'FORBIDDEN',
            404 => 'NOT_FOUND',
            409 => 'STATE_CONFLICT',
            429 => 'RATE_LIMIT_EXCEEDED',
            _ => 'NETWORK_ERROR',
          };

    final detail = problem?.detail?.trim();
    final title = problem?.title?.trim();
    final message = (detail != null && detail.isNotEmpty)
        ? detail
        : ((title != null && title.isNotEmpty)
              ? title
              : 'Request failed. Please check your connection and try again.');

    return CompanyManagerException(code: code, message: message);
  }

  static CompanyStaff _parseStaff(Map<String, dynamic> json) {
    final roleRaw = json['role']?.toString().toUpperCase();
    final statusRaw = json['accountStatus']?.toString().toUpperCase();

    return CompanyStaff(
      id: json['id']?.toString() ?? '',
      fullName: json['fullName']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      phone: _nullableString(json['phone']),
      role: roleRaw == 'OPERATIONS_MANAGER'
          ? CompanyStaffRole.operationsManager
          : CompanyStaffRole.teamMember,
      status: switch (statusRaw) {
        'ACTIVE' => CompanyStaffStatus.active,
        'SUSPENDED' => CompanyStaffStatus.suspended,
        'REJECTED' => CompanyStaffStatus.rejected,
        _ => CompanyStaffStatus.pendingApproval,
      },
      teamId: _nullableString(json['teamId']),
      teamName: _nullableString(json['teamName']),
      approvedAt: _parseDateTime(json['approvedAt']),
      appliedAt: _parseDateTime(json['createdAt']),
    );
  }

  static CompanyArea _parseArea(Map<String, dynamic> json) {
    return CompanyArea(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Service Area',
      zoneCode: _nullableString(json['zoneCode']),
      latitude: _asDouble(json['centerLatitude']) ?? 30.0444,
      longitude: _asDouble(json['centerLongitude']) ?? 31.2357,
      radiusKm: _asDouble(json['coverageRadiusKm']) ?? 3.0,
      description: _nullableString(json['description']),
    );
  }

  static CompanyReport _parseReport(Map<String, dynamic> json) {
    final locationMap = json['location'] is Map
        ? Map<String, dynamic>.from(json['location'] as Map)
        : const <String, dynamic>{};

    final rawProofs = json['proofs'] is List
        ? (json['proofs'] as List)
        : const [];

    return CompanyReport(
      id: json['id']?.toString() ?? '',
      status: _parseReportStatus(json['status']?.toString()),
      beforePhotoUrl: json['beforePhotoUrl']?.toString() ?? '',
      location: CompanyReportLocation(
        areaId: locationMap['areaId']?.toString() ?? '',
        areaName: locationMap['areaName']?.toString() ?? 'Assigned Area',
        latitude: _asDouble(locationMap['latitude']) ?? 0.0,
        longitude: _asDouble(locationMap['longitude']) ?? 0.0,
        address: _nullableString(locationMap['addressText']),
      ),
      categoryName: _nullableString(json['categoryName']),
      severityScore: _asDouble(json['severityScore']),
      severityLevel: _parseSeverityLevel(json['severityLevel']?.toString()),
      priority: _parsePriority(json['priority']?.toString()),
      description: _nullableString(json['description']),
      proofs: rawProofs.whereType<Map>().map((entry) {
        final proof = Map<String, dynamic>.from(entry);
        return CompanyCleanupProof(
          id: proof['id']?.toString() ?? '',
          photoUrl: proof['photoUrl']?.toString() ?? '',
          reviewStatus: switch (proof['reviewStatus']
              ?.toString()
              .toUpperCase()) {
            'APPROVED' => CompanyProofStatus.approved,
            'REJECTED' => CompanyProofStatus.rejected,
            _ => CompanyProofStatus.pending,
          },
          completionNotes: _nullableString(proof['completionNotes']),
          reviewedAt: _parseDateTime(proof['reviewedAt']),
        );
      }).toList(),
      createdAt: _parseDateTime(json['createdAt']) ?? DateTime.now(),
      resolvedAt: _parseDateTime(json['resolvedAt']),
    );
  }

  static CompanyTicket _parseTicket(
    Map<String, dynamic> json,
    Map<String, CompanyReport> reportsById,
  ) {
    final reportId = _nullableString(json['reportId']);
    final linkedReport = reportId != null ? reportsById[reportId] : null;
    final statusRaw = json['status']?.toString().toUpperCase();
    final typeRaw = json['ticketType']?.toString().toUpperCase();

    return CompanyTicket(
      id: json['id']?.toString() ?? '',
      type: typeRaw == 'REPORT_ISSUE'
          ? CompanyTicketType.reportIssue
          : CompanyTicketType.generalAppFeedback,
      status: switch (statusRaw) {
        'IN_REVIEW' || 'IN_PROGRESS' => CompanyTicketStatus.inReview,
        'ESCALATED' => CompanyTicketStatus.escalated,
        'RESOLVED' => CompanyTicketStatus.resolved,
        'CLOSED' => CompanyTicketStatus.closed,
        'CANCELLED' => CompanyTicketStatus.cancelled,
        _ => CompanyTicketStatus.open,
      },
      subject: json['subject']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      createdAt: _parseDateTime(json['createdAt']) ?? DateTime.now(),
      reportId: reportId,
      reportAddress: linkedReport?.location.address ?? linkedReport?.location.areaName,
      reportStatus: linkedReport?.status,
      reportBeforePhotoUrl: linkedReport?.beforePhotoUrl,
      resolutionNote: _nullableString(json['resolutionNote']),
      resolvedAt: _parseDateTime(json['resolvedAt']),
    );
  }

  static CompanyReportStatus _parseReportStatus(String? value) {
    return switch (value?.toUpperCase()) {
      'ANALYZED' => CompanyReportStatus.analyzed,
      'PENDING_AI' => CompanyReportStatus.pendingAi,
      'ASSIGNED' => CompanyReportStatus.assigned,
      'IN_PROGRESS' => CompanyReportStatus.inProgress,
      'PENDING_REVIEW' => CompanyReportStatus.pendingReview,
      'RESOLVED' => CompanyReportStatus.resolved,
      'REOPENED' => CompanyReportStatus.reopened,
      'CANCELLED' => CompanyReportStatus.cancelled,
      _ => CompanyReportStatus.submitted,
    };
  }

  static CompanySeverityLevel? _parseSeverityLevel(String? value) {
    return switch (value?.toUpperCase()) {
      'LOW' => CompanySeverityLevel.low,
      'MEDIUM' => CompanySeverityLevel.medium,
      'HIGH' => CompanySeverityLevel.high,
      'CRITICAL' => CompanySeverityLevel.critical,
      _ => null,
    };
  }

  static CompanyReportPriority? _parsePriority(String? value) {
    return switch (value?.toUpperCase()) {
      'LOW' => CompanyReportPriority.low,
      'NORMAL' => CompanyReportPriority.normal,
      'HIGH' => CompanyReportPriority.high,
      'URGENT' => CompanyReportPriority.urgent,
      _ => null,
    };
  }

  static String? _nullableString(dynamic value) {
    final text = value?.toString().trim();
    return (text == null || text.isEmpty) ? null : text;
  }

  static int _asInt(dynamic value, {int fallback = 0}) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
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
