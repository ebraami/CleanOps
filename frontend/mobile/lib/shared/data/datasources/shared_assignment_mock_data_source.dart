import 'package:clean_ops/shared/domain/models/shared_models.dart';

typedef SharedMockAiAssessment = ({
  String category,
  SeverityLevel severityLevel,
  double severityScore,
  Priority priority,
});

/// Failure points used to prove the staged mock re-route commit is atomic.
enum SharedRerouteFailurePoint { createReplacementAssignment, updateReport }

/// Failure points used to verify that proof reviews commit all related records.
enum SharedProofReviewFailurePoint {
  updateProof,
  updateAssignment,
  updateReport,
}

/// In-memory fixture store for the shared MOB-3B / MOB-3C foundation.
///
/// It holds no HTTP client and performs no backend calls. All reads and writes
/// are synchronous map operations; the repository owns state publication.
class SharedAssignmentMockDataSource {
  SharedAssignmentMockDataSource({
    required Iterable<SharedArea> areas,
    required Iterable<SharedTeam> teams,
    required Iterable<SharedCleaner> cleaners,
    required Iterable<SharedUserReference> managers,
    required Iterable<SharedReport> reports,
    required Iterable<SharedAssignment> assignments,
    required Iterable<SharedProof> proofs,
    required Iterable<String> activeCompanyIds,
    Map<String, SharedMockAiAssessment> retryAssessments = const {},
    this.rerouteFailurePoint,
    this.proofReviewFailurePoint,
  }) : _areas = {for (final item in areas) item.id: item},
       _teams = {for (final item in teams) item.id: item},
       _cleaners = {for (final item in cleaners) item.id: item},
       _managers = {for (final item in managers) item.id: item},
       _reports = {for (final item in reports) item.id: item},
       _assignments = {for (final item in assignments) item.id: item},
       _proofs = {for (final item in proofs) item.id: item},
        _activeCompanyIds = Set<String>.from(activeCompanyIds),
        _retryAssessments = Map.unmodifiable(retryAssessments);

  factory SharedAssignmentMockDataSource.empty() => SharedAssignmentMockDataSource(
    areas: const [],
    teams: const [],
    cleaners: const [],
    managers: const [],
    reports: const [],
    assignments: const [],
    proofs: const [],
    activeCompanyIds: const [],
  );

  factory SharedAssignmentMockDataSource.seeded({
    DateTime? now,
    bool includeBackupArea = true,
    SharedRerouteFailurePoint? rerouteFailurePoint,
    SharedProofReviewFailurePoint? proofReviewFailurePoint,
  }) {
    final date = now ?? DateTime(2026, 12, 21, 12);
    const companyId = 'company-cleanops';
    const opsManagerId = 'user-ops-manager';
    const teamId = 'team-a';
    const areaId = 'area-nasr';

    SharedLocation location(
      String address, {
      double? latitude,
      double? longitude,
    }) {
      return SharedLocation(
        areaId: areaId,
        areaName: 'Nasr City',
        latitude: latitude ?? 30.0567,
        longitude: longitude ?? 31.3308,
        addressText: address,
      );
    }

    final area = SharedArea(
      id: areaId,
      companyId: companyId,
      teamId: teamId,
      name: 'Nasr City',
      zoneCode: 'NC-01',
      centerLatitude: 30.0567,
      centerLongitude: 31.3308,
      coverageRadiusKm: 2.5,
      description: 'Paired area for Team A',
      active: true,
    );

    final team = SharedTeam(
      id: teamId,
      companyId: companyId,
      opsManagerId: opsManagerId,
      name: 'Team A',
      maxMembers: 5,
      active: true,
      activeCleanersCount: 3,
      createdAt: date.subtract(const Duration(days: 30)),
    );

    final manager = SharedUserReference(
      id: opsManagerId,
      fullName: 'Omar Mostafa',
    );

    final cleaners = <SharedCleaner>[
      SharedCleaner(
        id: 'user-cleaner-1',
        fullName: 'Ahmed Ali',
        email: 'ahmed.ali@cleanops.test',
        phone: '+20 100 111 1111',
        role: 'TEAM_MEMBER',
        accountStatus: 'ACTIVE',
        authProvider: 'LOCAL',
        companyId: companyId,
        teamId: teamId,
        approvedAt: date.subtract(const Duration(days: 28)),
      ),
      SharedCleaner(
        id: 'user-cleaner-2',
        fullName: 'Mona Hassan',
        email: 'mona.hassan@cleanops.test',
        phone: '+20 100 222 2222',
        role: 'TEAM_MEMBER',
        accountStatus: 'ACTIVE',
        authProvider: 'LOCAL',
        companyId: companyId,
        teamId: teamId,
        approvedAt: date.subtract(const Duration(days: 27)),
      ),
      SharedCleaner(
        id: 'user-cleaner-3',
        fullName: 'Karam Nabil',
        email: 'karam.nabil@cleanops.test',
        phone: '+20 100 333 3333',
        role: 'TEAM_MEMBER',
        accountStatus: 'ACTIVE',
        authProvider: 'GOOGLE',
        companyId: companyId,
        teamId: teamId,
        approvedAt: date.subtract(const Duration(days: 26)),
      ),
    ];

    const beforeNasr = 'assets/images/figma/citizen_report_nasr.png';
    const beforeMakram = 'assets/images/figma/citizen_report_makram.png';
    const beforeTahrir = 'assets/images/figma/citizen_report_tahrir.png';

    final reports = <SharedReport>[
      SharedReport(
        id: 'report-dispatch-analyzed',
        status: ReportStatus.analyzed,
        beforePhotoUrl: beforeNasr,
        location: location('Al-Nasr Rd, near school gate'),
        createdAt: date.subtract(const Duration(hours: 2)),
        category: 'Organic/Trash',
        severityLevel: SeverityLevel.medium,
        severityScore: 5.6,
        priority: Priority.high,
      ),
      SharedReport(
        id: 'report-dispatch-pending-ai',
        status: ReportStatus.pendingAi,
        beforePhotoUrl: beforeMakram,
        location: location('Makram Ebeid St, Block 7', longitude: 31.3482),
        createdAt: date.subtract(const Duration(hours: 1)),
      ),
      SharedReport(
        id: 'report-dispatch-reopened',
        status: ReportStatus.reopened,
        beforePhotoUrl: beforeTahrir,
        location: location('El-Tahrir Side Street', longitude: 31.3255),
        createdAt: date.subtract(const Duration(hours: 3)),
        category: 'Plastic',
        severityLevel: SeverityLevel.low,
        severityScore: 2.4,
        priority: Priority.normal,
      ),
      SharedReport(
        id: 'report-assigned',
        status: ReportStatus.assigned,
        beforePhotoUrl: beforeNasr,
        location: location('Nasr City, Block 12'),
        createdAt: date.subtract(const Duration(hours: 4)),
        category: 'Paper/Cardboard',
        severityLevel: SeverityLevel.medium,
        severityScore: 5.1,
        priority: Priority.normal,
      ),
      SharedReport(
        id: 'report-in-progress-fresh',
        status: ReportStatus.inProgress,
        beforePhotoUrl: beforeMakram,
        location: location('Makram Ebeid St, Block 3', longitude: 31.3482),
        createdAt: date.subtract(const Duration(hours: 5)),
        category: 'Plastic',
        severityLevel: SeverityLevel.high,
        severityScore: 7.2,
        priority: Priority.urgent,
      ),
      SharedReport(
        id: 'report-in-progress-rework',
        status: ReportStatus.inProgress,
        beforePhotoUrl: beforeTahrir,
        location: location('El-Tahrir Side Street, Lane 4', longitude: 31.3255),
        createdAt: date.subtract(const Duration(hours: 8)),
        category: 'Organic/Trash',
        severityLevel: SeverityLevel.medium,
        severityScore: 5.6,
        priority: Priority.high,
      ),
      SharedReport(
        id: 'report-pending-review',
        status: ReportStatus.pendingReview,
        beforePhotoUrl: beforeNasr,
        location: location('Al-Nasr Rd, near metro'),
        createdAt: date.subtract(const Duration(hours: 10)),
        category: 'Paper/Cardboard',
        severityLevel: SeverityLevel.low,
        severityScore: 3.0,
        priority: Priority.normal,
      ),
      SharedReport(
        id: 'report-completed',
        status: ReportStatus.resolved,
        beforePhotoUrl: beforeMakram,
        location: location('Makram Ebeid St, Block 9', longitude: 31.3482),
        createdAt: date.subtract(const Duration(days: 1, hours: 3)),
        category: 'Plastic',
        severityLevel: SeverityLevel.high,
        severityScore: 8.1,
        priority: Priority.urgent,
      ),
      SharedReport(
        id: 'report-cancelled-assignment',
        status: ReportStatus.analyzed,
        beforePhotoUrl: beforeTahrir,
        location: location(
          'El-Tahrir Side Street, Block 2',
          longitude: 31.3255,
        ),
        createdAt: date.subtract(const Duration(days: 2, hours: 2)),
        category: 'Organic/Trash',
        severityLevel: SeverityLevel.medium,
        severityScore: 4.8,
        priority: Priority.normal,
      ),
    ];

    final reportById = {for (final report in reports) report.id: report};

    SharedAssignment assignment({
      required String id,
      required String reportId,
      required AssignmentStatus status,
      required DateTime assignedAt,
      String? instructions,
      DateTime? startedAt,
      DateTime? completedAt,
    }) {
      return SharedAssignment(
        id: id,
        reportId: reportId,
        report: reportById[reportId]!,
        teamId: teamId,
        team: team,
        operationsManager: manager,
        status: status,
        instructions: instructions,
        assignedAt: assignedAt,
        startedAt: startedAt,
        completedAt: completedAt,
      );
    }

    final assignments = <SharedAssignment>[
      assignment(
        id: 'assignment-assigned',
        reportId: 'report-assigned',
        status: AssignmentStatus.assigned,
        assignedAt: date.subtract(const Duration(hours: 3, minutes: 30)),
        instructions: 'Collect waste near the school gate.',
      ),
      assignment(
        id: 'assignment-in-progress',
        reportId: 'report-in-progress-fresh',
        status: AssignmentStatus.inProgress,
        assignedAt: date.subtract(const Duration(hours: 4, minutes: 30)),
        startedAt: date.subtract(const Duration(hours: 4)),
        instructions: 'Clear the blocked sidewalk.',
      ),
      assignment(
        id: 'assignment-rework',
        reportId: 'report-in-progress-rework',
        status: AssignmentStatus.inProgress,
        assignedAt: date.subtract(const Duration(hours: 7, minutes: 30)),
        startedAt: date.subtract(const Duration(hours: 7)),
        instructions: 'Sweep the full lane before resubmitting.',
      ),
      assignment(
        id: 'assignment-pending-review',
        reportId: 'report-pending-review',
        status: AssignmentStatus.pendingReview,
        assignedAt: date.subtract(const Duration(hours: 9)),
        startedAt: date.subtract(const Duration(hours: 8, minutes: 30)),
        instructions: 'Empty the bin and clean the surrounding area.',
      ),
      assignment(
        id: 'assignment-completed',
        reportId: 'report-completed',
        status: AssignmentStatus.completed,
        assignedAt: date.subtract(const Duration(days: 1, hours: 2)),
        startedAt: date.subtract(const Duration(days: 1, hours: 1)),
        completedAt: date.subtract(const Duration(days: 1)),
        instructions: 'Remove the accumulated plastic waste.',
      ),
      assignment(
        id: 'assignment-cancelled',
        reportId: 'report-cancelled-assignment',
        status: AssignmentStatus.cancelled,
        assignedAt: date.subtract(const Duration(days: 2, hours: 1)),
        instructions: 'Initial dispatch later cancelled by Operations.',
      ),
    ];

    final proofs = <SharedProof>[
      SharedProof(
        id: 'proof-pending',
        assignmentId: 'assignment-pending-review',
        reportId: 'report-pending-review',
        beforePhotoUrl: beforeNasr,
        photoUrl: 'assets/images/mock/mock_proof_pending_after.png',
        reviewStatus: ProofReviewStatus.pending,
        submittedAt: date.subtract(const Duration(hours: 8)),
        submittedById: 'user-cleaner-1',
        completionNotes: 'Bin emptied and the nearby litter collected.',
      ),
      SharedProof(
        id: 'proof-approved',
        assignmentId: 'assignment-completed',
        reportId: 'report-completed',
        beforePhotoUrl: beforeMakram,
        photoUrl: 'assets/images/mock/mock_proof_approved_after.png',
        reviewStatus: ProofReviewStatus.approved,
        submittedAt: date.subtract(const Duration(days: 1, hours: 1)),
        submittedById: 'user-cleaner-2',
        completionNotes: 'Plastic waste removed and sorted.',
        reviewedAt: date.subtract(const Duration(days: 1)),
        reviewedById: opsManagerId,
      ),
      SharedProof(
        id: 'proof-rejected',
        assignmentId: 'assignment-rework',
        reportId: 'report-in-progress-rework',
        beforePhotoUrl: beforeTahrir,
        photoUrl: 'assets/images/mock/mock_proof_rejected_after.png',
        reviewStatus: ProofReviewStatus.rejected,
        submittedAt: date.subtract(const Duration(hours: 6)),
        submittedById: 'user-cleaner-3',
        completionNotes: 'First cleanup pass.',
        rejectionReason: 'Please collect the litter left near the gate.',
        reviewedAt: date.subtract(const Duration(hours: 5, minutes: 30)),
        reviewedById: opsManagerId,
      ),
    ];

    final backupTeam = SharedTeam(
      id: 'team-b',
      companyId: companyId,
      opsManagerId: 'user-ops-manager-b',
      name: 'Team B',
      maxMembers: 5,
      active: true,
      activeCleanersCount: 1,
      createdAt: date.subtract(const Duration(days: 25)),
    );
    final backupArea = SharedArea(
      id: 'area-backup',
      companyId: companyId,
      teamId: backupTeam.id,
      name: 'Nasr City Backup',
      zoneCode: 'NC-02',
      centerLatitude: 30.0570,
      centerLongitude: 31.3350,
      coverageRadiusKm: 3.0,
      active: true,
    );

    return SharedAssignmentMockDataSource(
      areas: [area, if (includeBackupArea) backupArea],
      teams: [team, if (includeBackupArea) backupTeam],
      cleaners: [
        ...cleaners,
        if (includeBackupArea)
          SharedCleaner(
            id: 'user-cleaner-b',
            fullName: 'Demo Cleaner B',
            email: 'cleaner-b@cleanops.test',
            role: 'TEAM_MEMBER',
            accountStatus: 'ACTIVE',
            authProvider: 'LOCAL',
            companyId: companyId,
            teamId: backupTeam.id,
          ),
      ],
      managers: [
        manager,
        if (includeBackupArea)
          const SharedUserReference(
            id: 'user-ops-manager-b',
            fullName: 'Demo Manager B',
          ),
      ],
      reports: reports,
      assignments: assignments,
      proofs: proofs,
      activeCompanyIds: [companyId],
      retryAssessments: const {
        'report-dispatch-pending-ai': (
          category: 'Plastic',
          severityLevel: SeverityLevel.medium,
          severityScore: 5.2,
          priority: Priority.normal,
        ),
      },
      rerouteFailurePoint: rerouteFailurePoint,
      proofReviewFailurePoint: proofReviewFailurePoint,
    );
  }

  final Map<String, SharedArea> _areas;
  final Map<String, SharedTeam> _teams;
  final Map<String, SharedCleaner> _cleaners;
  final Map<String, SharedUserReference> _managers;
  Map<String, SharedReport> _reports;
  Map<String, SharedAssignment> _assignments;
  Map<String, SharedProof> _proofs;
  final Set<String> _activeCompanyIds;
  final Map<String, SharedMockAiAssessment> _retryAssessments;
  final SharedRerouteFailurePoint? rerouteFailurePoint;
  final SharedProofReviewFailurePoint? proofReviewFailurePoint;

  Iterable<SharedArea> get areas => _areas.values;
  Iterable<SharedTeam> get teams => _teams.values;
  Iterable<SharedCleaner> get cleaners => _cleaners.values;
  Iterable<SharedUserReference> get managers => _managers.values;
  Iterable<SharedReport> get reports => _reports.values;
  Iterable<SharedAssignment> get assignments => _assignments.values;
  Iterable<SharedProof> get proofs => _proofs.values;

  SharedArea? findArea(String id) => _areas[id];
  SharedTeam? findTeam(String id) => _teams[id];
  SharedCleaner? findCleaner(String id) => _cleaners[id];
  SharedUserReference? findManager(String id) => _managers[id];
  SharedReport? findReport(String id) => _reports[id];
  SharedAssignment? findAssignment(String id) => _assignments[id];
  SharedProof? findProof(String id) => _proofs[id];
  bool isCompanyActive(String id) => _activeCompanyIds.contains(id);
  SharedMockAiAssessment? retryAssessment(String reportId) =>
      _retryAssessments[reportId];

  void saveReport(SharedReport report) => _reports[report.id] = report;
  void saveAssignment(SharedAssignment assignment) =>
      _assignments[assignment.id] = assignment;
  void saveProof(SharedProof proof) => _proofs[proof.id] = proof;

  void replaceSnapshot({
    required Iterable<SharedArea> areas,
    required Iterable<SharedTeam> teams,
    required Iterable<SharedCleaner> cleaners,
    required Iterable<SharedUserReference> managers,
    required Iterable<SharedReport> reports,
    required Iterable<SharedAssignment> assignments,
    required Iterable<SharedProof> proofs,
    required Iterable<String> activeCompanyIds,
  }) {
    _areas
      ..clear()
      ..addEntries(areas.map((item) => MapEntry(item.id, item)));
    _teams
      ..clear()
      ..addEntries(teams.map((item) => MapEntry(item.id, item)));
    _cleaners
      ..clear()
      ..addEntries(cleaners.map((item) => MapEntry(item.id, item)));
    _managers
      ..clear()
      ..addEntries(managers.map((item) => MapEntry(item.id, item)));
    _reports = {for (final item in reports) item.id: item};
    _assignments = {for (final item in assignments) item.id: item};
    _proofs = {for (final item in proofs) item.id: item};
    _activeCompanyIds
      ..clear()
      ..addAll(activeCompanyIds);
  }

  void clear() {
    _areas.clear();
    _teams.clear();
    _cleaners.clear();
    _managers.clear();
    _reports = <String, SharedReport>{};
    _assignments = <String, SharedAssignment>{};
    _proofs = <String, SharedProof>{};
    _activeCompanyIds.clear();
  }

  /// Stages proof, assignment and report changes before publishing any of them.
  void commitProofReview({
    required SharedProof proof,
    required SharedAssignment assignment,
    required SharedReport report,
  }) {
    final currentProof = _proofs[proof.id];
    final currentAssignment = _assignments[assignment.id];
    if (currentProof == null ||
        currentProof.reviewStatus != ProofReviewStatus.pending ||
        currentAssignment == null ||
        currentAssignment.status != AssignmentStatus.pendingReview ||
        proof.assignmentId != assignment.id ||
        proof.reportId != assignment.reportId ||
        report.id != assignment.reportId) {
      throw StateError('Proof review records changed before commit.');
    }
    final approved = proof.reviewStatus == ProofReviewStatus.approved;
    final expectedAssignment = approved
        ? AssignmentStatus.completed
        : AssignmentStatus.inProgress;
    final expectedReport = approved
        ? ReportStatus.resolved
        : ReportStatus.inProgress;
    if ((!approved && proof.reviewStatus != ProofReviewStatus.rejected) ||
        assignment.status != expectedAssignment ||
        report.status != expectedReport) {
      throw StateError('Proof review records have inconsistent statuses.');
    }

    final stagedProofs = Map<String, SharedProof>.of(_proofs);
    if (proofReviewFailurePoint == SharedProofReviewFailurePoint.updateProof) {
      throw StateError('Injected proof update failure.');
    }
    stagedProofs[proof.id] = proof;

    final stagedAssignments = Map<String, SharedAssignment>.of(_assignments);
    if (proofReviewFailurePoint ==
        SharedProofReviewFailurePoint.updateAssignment) {
      throw StateError('Injected assignment update failure.');
    }
    stagedAssignments[assignment.id] = assignment;

    final stagedReports = Map<String, SharedReport>.of(_reports);
    if (proofReviewFailurePoint == SharedProofReviewFailurePoint.updateReport) {
      throw StateError('Injected report update failure.');
    }
    stagedReports[report.id] = report;

    _proofs = stagedProofs;
    _assignments = stagedAssignments;
    _reports = stagedReports;
  }

  /// Stages the complete reroute in new maps and publishes both maps only
  /// after every validation and failure-injection point has passed.
  void commitReroute({
    required SharedAssignment cancelledAssignment,
    required SharedAssignment replacementAssignment,
    required SharedReport updatedReport,
  }) {
    final current = _assignments[cancelledAssignment.id];
    if (current == null ||
        (current.status != AssignmentStatus.assigned &&
            current.status != AssignmentStatus.inProgress)) {
      throw StateError('The assignment changed before re-route commit.');
    }
    if (replacementAssignment.id == cancelledAssignment.id ||
        _assignments.containsKey(replacementAssignment.id)) {
      throw StateError('Replacement assignment ID already exists.');
    }
    if (current.reportId != cancelledAssignment.reportId ||
        current.teamId != cancelledAssignment.teamId ||
        current.operationsManager.id !=
            cancelledAssignment.operationsManager.id) {
      throw StateError('The assignment changed before re-route commit.');
    }
    if (cancelledAssignment.reportId != replacementAssignment.reportId ||
        replacementAssignment.reportId != updatedReport.id) {
      throw StateError('Re-route records must reference the same report.');
    }
    final replacementTeam = _teams[replacementAssignment.teamId];
    final targetArea = _areas[updatedReport.location.areaId];
    if (replacementAssignment.status != AssignmentStatus.assigned ||
        replacementTeam == null ||
        !replacementTeam.active ||
        replacementTeam.id == cancelledAssignment.teamId ||
        replacementTeam.id != replacementAssignment.team.id ||
        replacementTeam.opsManagerId !=
            replacementAssignment.operationsManager.id ||
        targetArea == null ||
        !targetArea.active ||
        targetArea.teamId != replacementTeam.id ||
        targetArea.companyId != replacementTeam.companyId ||
        updatedReport.status != ReportStatus.assigned) {
      throw StateError(
        'The replacement assignment and report are inconsistent.',
      );
    }

    final stagedAssignments = Map<String, SharedAssignment>.of(_assignments)
      ..[cancelledAssignment.id] = cancelledAssignment;
    if (rerouteFailurePoint ==
        SharedRerouteFailurePoint.createReplacementAssignment) {
      throw StateError('Injected replacement-assignment creation failure.');
    }
    stagedAssignments[replacementAssignment.id] = replacementAssignment;

    if (rerouteFailurePoint == SharedRerouteFailurePoint.updateReport) {
      throw StateError('Injected report update failure.');
    }
    final stagedReports = Map<String, SharedReport>.of(_reports)
      ..[updatedReport.id] = updatedReport;

    // No await or observer callback occurs between these synchronous swaps.
    _assignments = stagedAssignments;
    _reports = stagedReports;
  }
}
