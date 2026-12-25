import '../models/company_area.dart';
import '../models/company_profile.dart';
import '../models/company_report.dart';
import '../models/company_staff.dart';
import '../models/company_team.dart';
import '../models/company_ticket.dart';

class CompanyManagerMockDataSource {
  CompanyManagerMockDataSource({
    required CompanyProfile profile,
    Iterable<CompanyStaff> staff = const [],
    Iterable<CompanyTeam> teams = const [],
    Iterable<CompanyReport> reports = const [],
    Iterable<CompanyTicket> tickets = const [],
  }) : _profile = profile,
       _staff = {for (final item in staff) item.id: item},
       _teams = {for (final item in teams) item.id: item},
       _reports = {for (final item in reports) item.id: item},
       _tickets = {for (final item in tickets) item.id: item};

  CompanyProfile? _profile;

  final Map<String, CompanyStaff> _staff;
  final Map<String, CompanyTeam> _teams;
  final Map<String, CompanyReport> _reports;
  final Map<String, CompanyTicket> _tickets;

  // Read-only access to stored data.

  CompanyProfile? get profile => _profile;

  List<CompanyStaff> get staff => List.unmodifiable(_staff.values);

  List<CompanyTeam> get teams => List.unmodifiable(_teams.values);

  List<CompanyReport> get reports => List.unmodifiable(_reports.values);

  List<CompanyTicket> get tickets => List.unmodifiable(_tickets.values);

  List<CompanyStaff> get pendingStaff => staff
      .where((item) => item.status == CompanyStaffStatus.pendingApproval)
      .toList();

  List<CompanyStaff> get activeOperationsManagers => staff
      .where(
        (item) =>
            item.role == CompanyStaffRole.operationsManager &&
            item.status == CompanyStaffStatus.active,
      )
      .toList();

  List<CompanyStaff> get activeTeamMembers => staff
      .where(
        (item) =>
            item.role == CompanyStaffRole.teamMember &&
            item.status == CompanyStaffStatus.active,
      )
      .toList();

  List<CompanyStaff> get rejectedStaff => staff
      .where((item) => item.status == CompanyStaffStatus.rejected)
      .toList();

  List<CompanyTicket> get escalatedTickets =>
      tickets.where((item) => item.canResolve).toList();

  List<CompanyTeam> get activeTeams =>
      teams.where((item) => item.isActive).toList();

  // Find operations.

  CompanyStaff? findStaff(String id) => _staff[id];

  CompanyTeam? findTeam(String id) => _teams[id];

  CompanyReport? findReport(String id) => _reports[id];

  CompanyTicket? findTicket(String id) => _tickets[id];

  // Save operations.

  void saveProfile(CompanyProfile profile) {
    _profile = profile;
  }

  void saveStaff(CompanyStaff staff) {
    _staff[staff.id] = staff;
  }

  void saveTeam(CompanyTeam team) {
    _teams[team.id] = team;
  }

  void saveReport(CompanyReport report) {
    _reports[report.id] = report;
  }

  void saveTicket(CompanyTicket ticket) {
    _tickets[ticket.id] = ticket;
  }

  // Replace operations.

  void replaceStaff(Iterable<CompanyStaff> staff) {
    _staff
      ..clear()
      ..addEntries(staff.map((item) => MapEntry(item.id, item)));
  }

  void replaceTeams(Iterable<CompanyTeam> teams) {
    _teams
      ..clear()
      ..addEntries(teams.map((item) => MapEntry(item.id, item)));
  }

  void replaceReports(Iterable<CompanyReport> reports) {
    _reports
      ..clear()
      ..addEntries(reports.map((item) => MapEntry(item.id, item)));
  }

  void replaceTickets(Iterable<CompanyTicket> tickets) {
    _tickets
      ..clear()
      ..addEntries(tickets.map((item) => MapEntry(item.id, item)));
  }

  // Remove operations.

  void removeStaff(String id) {
    _staff.remove(id);
  }

  void removeTeam(String id) {
    _teams.remove(id);
  }

  void removeTicket(String id) {
    _tickets.remove(id);
  }

  void clear() {
    _profile = null;
    _staff.clear();
    _teams.clear();
    _reports.clear();
    _tickets.clear();
  }

  // Demo data.

  factory CompanyManagerMockDataSource.seeded({bool setupMode = false}) {
    final now = DateTime.now();

    final area = CompanyArea(
      id: 'area-001',
      name: 'Nasr City Zone',
      zoneCode: 'NC-01',
      latitude: 30.0561,
      longitude: 31.3300,
      radiusKm: 2.5,
      description: 'Residential and commercial coverage area.',
      address: 'Nasr City, Cairo, Egypt',
    );

    final operationsManager = CompanyStaff(
      id: 'staff-001',
      fullName: 'Ahmed Mohamed',
      email: 'ahmed.manager@example.com',
      phone: '+201001234567',
      role: CompanyStaffRole.operationsManager,
      status: CompanyStaffStatus.active,
      teamId: 'team-001',
      teamName: 'Nasr City Team',
      approvedAt: now.subtract(const Duration(days: 20)),
    );

    final freeOperationsManager = CompanyStaff(
      id: 'staff-002',
      fullName: 'Omar Hassan',
      email: 'omar.manager@example.com',
      phone: '+201002345678',
      role: CompanyStaffRole.operationsManager,
      status: CompanyStaffStatus.active,
      approvedAt: now.subtract(const Duration(days: 12)),
    );

    final pendingOperationsManager = CompanyStaff(
      id: 'staff-003',
      fullName: 'Mahmoud Ali',
      email: 'mahmoud.manager@example.com',
      phone: '+201003456789',
      role: CompanyStaffRole.operationsManager,
      status: CompanyStaffStatus.pendingApproval,
      appliedAt: now.subtract(const Duration(days: 2)),
    );

    final teamMemberOne = CompanyStaff(
      id: 'staff-004',
      fullName: 'Mohamed Ibrahim',
      email: 'mohamed.cleaner@example.com',
      phone: '+201004567890',
      role: CompanyStaffRole.teamMember,
      status: CompanyStaffStatus.active,
      teamId: 'team-001',
      teamName: 'Nasr City Team',
      approvedAt: now.subtract(const Duration(days: 15)),
    );

    final teamMemberTwo = CompanyStaff(
      id: 'staff-005',
      fullName: 'Youssef Adel',
      email: 'youssef.cleaner@example.com',
      phone: '+201005678901',
      role: CompanyStaffRole.teamMember,
      status: CompanyStaffStatus.active,
      teamId: 'team-001',
      teamName: 'Nasr City Team',
      approvedAt: now.subtract(const Duration(days: 10)),
    );

    final pendingTeamMember = CompanyStaff(
      id: 'staff-006',
      fullName: 'Mostafa Samir',
      email: 'mostafa.cleaner@example.com',
      phone: '+201006789012',
      role: CompanyStaffRole.teamMember,
      status: CompanyStaffStatus.pendingApproval,
      appliedAt: now.subtract(const Duration(days: 1)),
    );

    final rejectedMember = CompanyStaff(
      id: 'staff-007',
      fullName: 'Khaled Said',
      email: 'khaled@example.com',
      role: CompanyStaffRole.teamMember,
      status: CompanyStaffStatus.rejected,
      rejectedAt: now.subtract(const Duration(days: 4)),
    );

    final team = CompanyTeam(
      id: 'team-001',
      name: 'Nasr City Team',
      status: setupMode ? CompanyTeamStatus.inactive : CompanyTeamStatus.active,
      maxMembers: 8,
      activeMembersCount: setupMode ? 0 : 2,
      pendingMembersCount: 1,
      operationsManager: operationsManager,
      area: setupMode ? null : area,
    );

    final secondTeam = CompanyTeam(
      id: 'team-002',
      name: 'Heliopolis Team',
      status: CompanyTeamStatus.inactive,
      maxMembers: 6,
      activeMembersCount: 0,
      pendingMembersCount: 0,
    );

    final profile = CompanyProfile(
      id: 'company-001',
      name: 'Green Cairo Cleaning Services',
      regionName: 'Greater Cairo',
      contactEmail: 'contact@greencairo.example.com',
      contactPhone: '+20223456789',
      headquartersAddress: 'Nasr City, Cairo, Egypt',
      registrationNo: 'GC-2025-001',
      description: 'Environmental cleaning and waste management services.',
      maxOpsManagers: 4,
      maxTeamMembers: 12,
      occupiedOpsManagers: 3,
      occupiedTeamMembers: 3,
      activeTeamsCount: setupMode ? 0 : 1,
      status: CompanyStatus.active,
      inviteCode: 'GC-OPS-2026',
    );

    final staff = [
      operationsManager,
      freeOperationsManager,
      pendingOperationsManager,
      teamMemberOne,
      teamMemberTwo,
      pendingTeamMember,
      rejectedMember,
    ];

    if (setupMode) {
      return CompanyManagerMockDataSource(
        profile: profile,
        staff: staff,
        teams: [team, secondTeam],
      );
    }

    final reports = [
      CompanyReport(
        id: 'report-001',
        status: CompanyReportStatus.resolved,
        beforePhotoUrl: 'assets/images/figma/citizen_report_nasr.png',
        location: CompanyReportLocation(
          areaId: area.id,
          areaName: area.name,
          latitude: area.latitude,
          longitude: area.longitude,
          address: 'Abbas El Akkad Street, Nasr City, Cairo',
        ),
        createdAt: now.subtract(const Duration(days: 5)),
        categoryName: 'Accumulated Waste',
        severityScore: 8.5,
        severityLevel: CompanySeverityLevel.high,
        priority: CompanyReportPriority.urgent,
        description: 'Large amount of waste accumulated near the sidewalk.',
        proofs: [
          CompanyCleanupProof(
            id: 'proof-001',
            photoUrl: 'assets/images/mock/mock_proof_approved_after.png',
            reviewStatus: CompanyProofStatus.approved,
            completionNotes: 'The waste was collected and the area cleaned.',
            reviewedAt: now.subtract(const Duration(days: 2)),
          ),
        ],
        resolvedAt: now.subtract(const Duration(days: 2)),
      ),
      CompanyReport(
        id: 'report-002',
        status: CompanyReportStatus.inProgress,
        beforePhotoUrl: 'assets/images/figma/citizen_report_tahrir.png',
        location: CompanyReportLocation(
          areaId: area.id,
          areaName: area.name,
          latitude: area.latitude + 0.002,
          longitude: area.longitude + 0.001,
          address: 'Makram Ebeid Street, Nasr City, Cairo',
        ),
        createdAt: now.subtract(const Duration(days: 2)),
        categoryName: 'Street Cleaning',
        severityScore: 5.5,
        severityLevel: CompanySeverityLevel.medium,
        priority: CompanyReportPriority.normal,
        description: 'Street requires cleaning and waste collection.',
      ),
      CompanyReport(
        id: 'report-003',
        status: CompanyReportStatus.pendingReview,
        beforePhotoUrl: 'assets/images/figma/citizen_report_makram.png',
        location: CompanyReportLocation(
          areaId: area.id,
          areaName: area.name,
          latitude: area.latitude - 0.001,
          longitude: area.longitude + 0.002,
          address: 'Mostafa El Nahas Street, Nasr City, Cairo',
        ),
        createdAt: now.subtract(const Duration(hours: 8)),
        categoryName: 'Illegal Dumping',
        severityScore: 9.0,
        severityLevel: CompanySeverityLevel.critical,
        priority: CompanyReportPriority.urgent,
        description: 'Illegal dumping reported near a residential building.',
        proofs: [
          CompanyCleanupProof(
            id: 'proof-003',
            photoUrl: 'assets/images/mock/mock_proof_pending_after.png',
            reviewStatus: CompanyProofStatus.pending,
            completionNotes: 'Cleaning team submitted completion evidence.',
          ),
        ],
      ),
    ];

    final tickets = [
      CompanyTicket(
        id: 'ticket-001',
        type: CompanyTicketType.reportIssue,
        status: CompanyTicketStatus.escalated,
        subject: 'Report requires management attention',
        description: 'The cleaning operation needs further investigation.',
        createdAt: now.subtract(const Duration(days: 2)),
        reportId: 'report-002',
        reportAddress: 'Makram Ebeid Street, Nasr City, Cairo',
        reportStatus: CompanyReportStatus.inProgress,
        reportBeforePhotoUrl: 'assets/images/figma/citizen_report_tahrir.png',
        escalatedAt: now.subtract(const Duration(hours: 5)),
      ),
    ];

    return CompanyManagerMockDataSource(
      profile: profile,
      staff: staff,
      teams: [team, secondTeam],
      reports: reports,
      tickets: tickets,
    );
  }
}
