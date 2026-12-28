import 'dart:async';

import '../datasources/company_manager_mock_data_source.dart';
import '../models/company_area.dart';
import '../models/company_profile.dart';
import '../models/company_report.dart';
import '../models/company_staff.dart';
import '../models/company_team.dart';
import '../models/company_ticket.dart';
import 'company_manager_repository.dart';

class CompanyManagerException implements Exception {
  const CompanyManagerException({required this.code, required this.message});

  final String code;
  final String message;

  @override
  String toString() => '$code: $message';
}

class MockCompanyManagerRepository implements CompanyManagerRepository {
  MockCompanyManagerRepository(this._dataSource);

  final CompanyManagerMockDataSource _dataSource;

  final StreamController<void> _changesController =
      StreamController<void>.broadcast();

  int _nextId = 1;

  String _generateId(String prefix) {
    return '$prefix-${_nextId++}';
  }

  void _notifyChanges() {
    if (!_changesController.isClosed) {
      _changesController.add(null);
    }
  }

  Never _throwError(String code, String message) {
    throw CompanyManagerException(code: code, message: message);
  }

  CompanyProfile _requireProfile() {
    final profile = _dataSource.profile;

    if (profile == null) {
      throw StateError('Company profile is not available.');
    }

    return profile;
  }

  CompanyStaff _requireStaff(String id) {
    final staff = _dataSource.findStaff(id);

    if (staff == null) {
      throw StateError('Staff member $id was not found.');
    }

    return staff;
  }

  CompanyTeam _requireTeam(String id) {
    final team = _dataSource.findTeam(id);

    if (team == null) {
      throw StateError('Team $id was not found.');
    }

    return team;
  }

  // ---------------------------------------------------------------------------
  // Shared Helpers
  // ---------------------------------------------------------------------------

  void _refreshProfileCounts() {
    final profile = _requireProfile();
    final staff = _dataSource.staff;

    final occupiedOpsManagers = staff.where((item) {
      return item.role == CompanyStaffRole.operationsManager &&
          (item.status == CompanyStaffStatus.active ||
              item.status == CompanyStaffStatus.pendingApproval);
    }).length;

    final occupiedTeamMembers = staff.where((item) {
      return item.role == CompanyStaffRole.teamMember &&
          (item.status == CompanyStaffStatus.active ||
              item.status == CompanyStaffStatus.pendingApproval);
    }).length;

    final activeTeams = _dataSource.activeTeams.length;

    _dataSource.saveProfile(
      CompanyProfile(
        id: profile.id,
        name: profile.name,
        regionName: profile.regionName,
        contactEmail: profile.contactEmail,
        contactPhone: profile.contactPhone,
        headquartersAddress: profile.headquartersAddress,
        registrationNo: profile.registrationNo,
        description: profile.description,
        maxOpsManagers: profile.maxOpsManagers,
        maxTeamMembers: profile.maxTeamMembers,
        occupiedOpsManagers: occupiedOpsManagers,
        occupiedTeamMembers: occupiedTeamMembers,
        activeTeamsCount: activeTeams,
        status: profile.status,
        inviteCode: profile.inviteCode,
      ),
    );
  }

  void _refreshTeamCounts(String teamId) {
    final team = _dataSource.findTeam(teamId);

    if (team == null) return;

    final members = _dataSource.staff.where(
      (item) =>
          item.teamId == teamId && item.role == CompanyStaffRole.teamMember,
    );

    final activeCount = members
        .where((item) => item.status == CompanyStaffStatus.active)
        .length;

    final pendingCount = members
        .where((item) => item.status == CompanyStaffStatus.pendingApproval)
        .length;

    _dataSource.saveTeam(
      CompanyTeam(
        id: team.id,
        name: team.name,
        status: team.status,
        maxMembers: team.maxMembers,
        activeMembersCount: activeCount,
        pendingMembersCount: pendingCount,
        operationsManager: team.operationsManager,
        area: team.area,
      ),
    );
  }

  void _ensureCompanyCapacity({required CompanyStaffRole role}) {
    final profile = _requireProfile();

    final occupiedCount = role == CompanyStaffRole.operationsManager
        ? profile.occupiedOpsManagers
        : profile.occupiedTeamMembers;

    final maxCount = role == CompanyStaffRole.operationsManager
        ? profile.maxOpsManagers
        : profile.maxTeamMembers;

    if (occupiedCount >= maxCount) {
      final roleName = role == CompanyStaffRole.operationsManager
          ? 'Operations Managers'
          : 'Team Members';

      _throwError(
        'CAPACITY_EXCEEDED',
        'Company has reached its maximum $roleName capacity.',
      );
    }
  }

  CompanyStaff _copyStaff(
    CompanyStaff staff, {
    CompanyStaffStatus? status,
    String? teamId,
    String? teamName,
    DateTime? approvedAt,
    DateTime? rejectedAt,
    bool clearTeam = false,
  }) {
    return CompanyStaff(
      id: staff.id,
      fullName: staff.fullName,
      email: staff.email,
      phone: staff.phone,
      role: staff.role,
      status: status ?? staff.status,
      teamId: clearTeam ? null : (teamId ?? staff.teamId),
      teamName: clearTeam ? null : (teamName ?? staff.teamName),
      appliedAt: staff.appliedAt,
      approvedAt: approvedAt ?? staff.approvedAt,
      rejectedAt: rejectedAt ?? staff.rejectedAt,
    );
  }

  // ---------------------------------------------------------------------------
  // Dashboard & Company Profile
  // ---------------------------------------------------------------------------

  @override
  Future<CompanyProfile> getCompanyProfile() async {
    _refreshProfileCounts();
    return _requireProfile();
  }

  @override
  Future<void> updateCompanyProfile(CompanyProfile updated) async {
    _refreshProfileCounts();

    final current = _requireProfile();

    if (updated.maxOpsManagers < 1 || updated.maxTeamMembers < 1) {
      _throwError('VALIDATION_ERROR', 'Capacity limits must be at least 1.');
    }

    if (updated.maxOpsManagers < current.occupiedOpsManagers) {
      _throwError(
        'CAPACITY_EXCEEDED',
        'Operations Managers capacity cannot be lower than '
            '${current.occupiedOpsManagers} occupied slots.',
      );
    }

    if (updated.maxTeamMembers < current.occupiedTeamMembers) {
      _throwError(
        'CAPACITY_EXCEEDED',
        'Team Members capacity cannot be lower than '
            '${current.occupiedTeamMembers} occupied slots.',
      );
    }

    _dataSource.saveProfile(
      CompanyProfile(
        id: current.id,
        name: updated.name,
        regionName: updated.regionName,
        contactEmail: updated.contactEmail,
        contactPhone: updated.contactPhone,
        headquartersAddress: updated.headquartersAddress,
        registrationNo: updated.registrationNo,
        description: updated.description,
        maxOpsManagers: updated.maxOpsManagers,
        maxTeamMembers: updated.maxTeamMembers,
        occupiedOpsManagers: current.occupiedOpsManagers,
        occupiedTeamMembers: current.occupiedTeamMembers,
        activeTeamsCount: current.activeTeamsCount,
        status: updated.status,
        inviteCode: current.inviteCode,
      ),
    );

    _notifyChanges();
  }

  @override
  Future<String> regenerateInviteCode() async {
    final profile = _requireProfile();

    final timestamp = DateTime.now().microsecondsSinceEpoch.toString();
    final code = 'GC-OPS-${timestamp.substring(7)}';

    _dataSource.saveProfile(
      CompanyProfile(
        id: profile.id,
        name: profile.name,
        regionName: profile.regionName,
        contactEmail: profile.contactEmail,
        contactPhone: profile.contactPhone,
        headquartersAddress: profile.headquartersAddress,
        registrationNo: profile.registrationNo,
        description: profile.description,
        maxOpsManagers: profile.maxOpsManagers,
        maxTeamMembers: profile.maxTeamMembers,
        occupiedOpsManagers: profile.occupiedOpsManagers,
        occupiedTeamMembers: profile.occupiedTeamMembers,
        activeTeamsCount: profile.activeTeamsCount,
        status: profile.status,
        inviteCode: code,
      ),
    );

    _notifyChanges();

    return code;
  }

  // ---------------------------------------------------------------------------
  // Staff Management
  // ---------------------------------------------------------------------------

  @override
  Future<List<CompanyStaff>> getStaff() async {
    return _dataSource.staff;
  }

  @override
  Future<void> approveStaff({required String staffId, String? teamId}) async {
    final staff = _requireStaff(staffId);

    if (staff.status != CompanyStaffStatus.pendingApproval) {
      _throwError(
        'STATE_CONFLICT',
        'Only pending staff applications can be approved.',
      );
    }

    _refreshProfileCounts();

    CompanyTeam? selectedTeam;

    if (staff.role == CompanyStaffRole.teamMember) {
      if (teamId == null) {
        _throwError(
          'VALIDATION_ERROR',
          'A team must be selected for a Team Member.',
        );
      }

      _ensureCompanyCapacity(role: CompanyStaffRole.teamMember);

      selectedTeam = _requireTeam(teamId);

      if (selectedTeam.occupiedMembersCount >= selectedTeam.maxMembers) {
        _throwError(
          'CAPACITY_EXCEEDED',
          'The selected team has no available member slots.',
        );
      }
    } else {
      if (teamId != null) {
        _throwError(
          'VALIDATION_ERROR',
          'Operations Managers are approved into the company pool.',
        );
      }

      _ensureCompanyCapacity(role: CompanyStaffRole.operationsManager);
    }

    final approvedStaff = _copyStaff(
      staff,
      status: CompanyStaffStatus.active,
      teamId: selectedTeam?.id,
      teamName: selectedTeam?.name,
      approvedAt: DateTime.now(),
      clearTeam: selectedTeam == null,
    );

    _dataSource.saveStaff(approvedStaff);

    if (selectedTeam != null) {
      _refreshTeamCounts(selectedTeam.id);
    }

    _refreshProfileCounts();
    _notifyChanges();
  }

  @override
  Future<void> rejectStaff(String staffId) async {
    final staff = _requireStaff(staffId);

    if (staff.status != CompanyStaffStatus.pendingApproval) {
      _throwError(
        'STATE_CONFLICT',
        'Only pending staff applications can be rejected.',
      );
    }

    _dataSource.saveStaff(
      _copyStaff(
        staff,
        status: CompanyStaffStatus.rejected,
        rejectedAt: DateTime.now(),
        clearTeam: true,
      ),
    );

    _refreshProfileCounts();
    _notifyChanges();
  }

  @override
  Future<void> updateStaff({
    required String staffId,
    String? teamId,
    CompanyStaffStatus? status,
  }) async {
    final staff = _requireStaff(staffId);
    final oldTeamId = staff.teamId;
    final nextStatus = status ?? staff.status;
    CompanyTeam? nextTeam = oldTeamId == null ? null : _dataSource.findTeam(oldTeamId);

    if (teamId != null && teamId.isNotEmpty) {
      nextTeam = _requireTeam(teamId);
    }

    _dataSource.saveStaff(
      _copyStaff(
        staff,
        status: nextStatus,
        teamId: nextTeam?.id,
        teamName: nextTeam?.name,
        clearTeam: nextTeam == null,
      ),
    );

    if (oldTeamId != null) _refreshTeamCounts(oldTeamId);
    if (nextTeam != null && nextTeam.id != oldTeamId) {
      _refreshTeamCounts(nextTeam.id);
    }
    _refreshProfileCounts();
    _notifyChanges();
  }

  // ---------------------------------------------------------------------------
  // Teams Management
  // ---------------------------------------------------------------------------

  @override
  Future<List<CompanyTeam>> getTeams() async {
    return _dataSource.teams;
  }

  @override
  Future<void> createTeam({
    required String name,
    required String operationsManagerId,
    required int maxMembers,
  }) async {
    final trimmedName = name.trim();

    if (trimmedName.isEmpty) {
      _throwError('VALIDATION_ERROR', 'Team name is required.');
    }

    if (maxMembers < 1) {
      _throwError(
        'VALIDATION_ERROR',
        'Maximum team members must be at least 1.',
      );
    }

    final manager = _requireStaff(operationsManagerId);

    if (manager.role != CompanyStaffRole.operationsManager ||
        manager.status != CompanyStaffStatus.active ||
        manager.teamId != null) {
      _throwError(
        'STATE_CONFLICT',
        'Select an active Operations Manager without a team.',
      );
    }

    final teamId = _generateId('team');

    final assignedManager = _copyStaff(
      manager,
      teamId: teamId,
      teamName: trimmedName,
    );

    _dataSource.saveStaff(assignedManager);

    _dataSource.saveTeam(
      CompanyTeam(
        id: teamId,
        name: trimmedName,
        status: CompanyTeamStatus.inactive,
        maxMembers: maxMembers,
        activeMembersCount: 0,
        pendingMembersCount: 0,
        operationsManager: assignedManager,
      ),
    );

    _refreshProfileCounts();
    _notifyChanges();
  }

  @override
  Future<void> updateTeam({
    required String teamId,
    required String name,
    required String operationsManagerId,
    required int maxMembers,
  }) async {
    final current = _requireTeam(teamId);
    final trimmedName = name.trim();

    if (trimmedName.isEmpty) {
      _throwError('VALIDATION_ERROR', 'Team name is required.');
    }

    if (maxMembers < 1) {
      _throwError(
        'VALIDATION_ERROR',
        'Maximum team members must be at least 1.',
      );
    }

    if (maxMembers < current.occupiedMembersCount) {
      _throwError(
        'CAPACITY_EXCEEDED',
        'Team capacity cannot be lower than '
            '${current.occupiedMembersCount} occupied slots.',
      );
    }

    final manager = _requireStaff(operationsManagerId);

    if (manager.role != CompanyStaffRole.operationsManager ||
        manager.status != CompanyStaffStatus.active ||
        (manager.teamId != null && manager.teamId != teamId)) {
      _throwError(
        'STATE_CONFLICT',
        'Select an active Operations Manager without another team.',
      );
    }

    final oldManager = current.operationsManager;

    if (oldManager != null && oldManager.id != manager.id) {
      final actualOldManager = _dataSource.findStaff(oldManager.id);

      if (actualOldManager != null) {
        _dataSource.saveStaff(_copyStaff(actualOldManager, clearTeam: true));
      }
    }

    final assignedManager = _copyStaff(
      manager,
      teamId: teamId,
      teamName: trimmedName,
    );

    _dataSource.saveStaff(assignedManager);

    // Keep team names synchronized for all assigned members.
    final assignedMembers = _dataSource.staff.where(
      (item) =>
          item.teamId == teamId && item.role == CompanyStaffRole.teamMember,
    );

    for (final member in assignedMembers) {
      _dataSource.saveStaff(_copyStaff(member, teamName: trimmedName));
    }

    _dataSource.saveTeam(
      CompanyTeam(
        id: current.id,
        name: trimmedName,
        status: current.status,
        maxMembers: maxMembers,
        activeMembersCount: current.activeMembersCount,
        pendingMembersCount: current.pendingMembersCount,
        operationsManager: assignedManager,
        area: current.area,
      ),
    );

    _notifyChanges();
  }

  @override
  Future<void> activateTeam(String teamId) async {
    final team = _requireTeam(teamId);

    final manager = team.operationsManager;
    final actualManager = manager == null
        ? null
        : _dataSource.findStaff(manager.id);

    final hasActiveManager =
        actualManager != null &&
        actualManager.role == CompanyStaffRole.operationsManager &&
        actualManager.status == CompanyStaffStatus.active &&
        actualManager.teamId == teamId;

    final hasArea = team.area != null;

    final hasActiveCleaner = _dataSource.staff.any(
      (item) =>
          item.teamId == teamId &&
          item.role == CompanyStaffRole.teamMember &&
          item.status == CompanyStaffStatus.active,
    );

    if (!hasArea || !hasActiveManager || !hasActiveCleaner) {
      _throwError(
        'STATE_CONFLICT',
        'A team requires a paired Area, an ACTIVE Operations Manager, '
            'and at least one ACTIVE cleaner before activation.',
      );
    }

    _refreshTeamCounts(teamId);

    final refreshedTeam = _requireTeam(teamId);

    _dataSource.saveTeam(
      CompanyTeam(
        id: refreshedTeam.id,
        name: refreshedTeam.name,
        status: CompanyTeamStatus.active,
        maxMembers: refreshedTeam.maxMembers,
        activeMembersCount: refreshedTeam.activeMembersCount,
        pendingMembersCount: refreshedTeam.pendingMembersCount,
        operationsManager: actualManager,
        area: refreshedTeam.area,
      ),
    );

    _refreshProfileCounts();
    _notifyChanges();
  }

  @override
  Future<void> deactivateTeam(String teamId) async {
    final team = _requireTeam(teamId);
    _dataSource.saveTeam(
      CompanyTeam(
        id: team.id,
        name: team.name,
        status: CompanyTeamStatus.inactive,
        maxMembers: team.maxMembers,
        activeMembersCount: team.activeMembersCount,
        pendingMembersCount: team.pendingMembersCount,
        operationsManager: team.operationsManager,
        area: team.area,
      ),
    );
    _refreshProfileCounts();
    _notifyChanges();
  }

  // ---------------------------------------------------------------------------
  // Areas Management
  // ---------------------------------------------------------------------------

  @override
  Future<void> saveTeamArea({
    required String teamId,
    required CompanyArea area,
  }) async {
    final team = _requireTeam(teamId);

    if (area.name.trim().isEmpty) {
      _throwError('VALIDATION_ERROR', 'Area name is required.');
    }

    if (area.radiusKm <= 0) {
      _throwError(
        'VALIDATION_ERROR',
        'Coverage radius must be greater than zero.',
      );
    }

    _dataSource.saveTeam(
      CompanyTeam(
        id: team.id,
        name: team.name,
        status: team.status,
        maxMembers: team.maxMembers,
        activeMembersCount: team.activeMembersCount,
        pendingMembersCount: team.pendingMembersCount,
        operationsManager: team.operationsManager,
        area: area,
      ),
    );

    _notifyChanges();
  }

  // ---------------------------------------------------------------------------
  // Reports (Read Only)
  // ---------------------------------------------------------------------------

  @override
  Future<List<CompanyReport>> getReports() async {
    return _dataSource.reports;
  }

  @override
  Future<CompanyReport> getReportById(String reportId) async {
    final report = _dataSource.findReport(reportId);

    if (report == null) {
      throw StateError('Report $reportId was not found.');
    }

    return report;
  }

  // ---------------------------------------------------------------------------
  // Tickets Management
  // ---------------------------------------------------------------------------

  @override
  Future<List<CompanyTicket>> getEscalatedTickets() async {
    return _dataSource.escalatedTickets;
  }

  @override
  Future<void> resolveTicket({
    required String ticketId,
    required String resolutionNote,
  }) async {
    final ticket = _dataSource.findTicket(ticketId);

    if (ticket == null || !ticket.canResolve) {
      _throwError('STATE_CONFLICT', 'This ticket cannot be resolved.');
    }

    final trimmedNote = resolutionNote.trim();

    if (trimmedNote.isEmpty) {
      _throwError('VALIDATION_ERROR', 'Resolution note is required.');
    }

    _dataSource.saveTicket(
      CompanyTicket(
        id: ticket.id,
        type: ticket.type,
        status: CompanyTicketStatus.resolved,
        subject: ticket.subject,
        description: ticket.description,
        createdAt: ticket.createdAt,
        reportId: ticket.reportId,
        reportAddress: ticket.reportAddress,
        reportStatus: ticket.reportStatus,
        reportBeforePhotoUrl: ticket.reportBeforePhotoUrl,
        escalatedAt: ticket.escalatedAt,
        resolutionNote: trimmedNote,
        resolvedAt: DateTime.now(),
      ),
    );

    _notifyChanges();
  }

  // ---------------------------------------------------------------------------
  // Data Updates & Lifecycle
  // ---------------------------------------------------------------------------

  @override
  Stream<void> watchChanges() => _changesController.stream;

  Future<void> dispose() async {
    await _changesController.close();
  }
}
