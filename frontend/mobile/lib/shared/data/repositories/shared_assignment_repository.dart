import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/shared/data/datasources/shared_assignment_mock_data_source.dart';
import 'package:clean_ops/shared/data/datasources/shared_assignment_remote_data_source.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_conflict_exception.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_state.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/services.dart';

const _dispatchableReportStatuses = <ReportStatus>{
  ReportStatus.analyzed,
  ReportStatus.pendingAi,
  ReportStatus.reopened,
};

const _activeAssignmentStatuses = <AssignmentStatus>{
  AssignmentStatus.assigned,
  AssignmentStatus.inProgress,
  AssignmentStatus.pendingReview,
};

/// Single source of truth for Assignment and Proof data shared by MOB-3B and MOB-3C.
class SharedAssignmentRepository {
  SharedAssignmentRepository(
    this._source, {
    DateTime Function()? clock,
    SharedAssignmentRemoteDataSource? remoteDataSource,
    Future<Uint8List> Function(String assetPath)? assetLoader,
  }) : _clock = clock ?? DateTime.now,
       _remoteDataSource = remoteDataSource,
       _assetLoader = assetLoader ?? _loadBundledAsset {
    _state = _buildState();
  }

  final SharedAssignmentMockDataSource _source;
  final DateTime Function() _clock;
  final SharedAssignmentRemoteDataSource? _remoteDataSource;
  final Future<Uint8List> Function(String assetPath) _assetLoader;
  CitizenUserModel? _currentUser;

  final _changes = StreamController<void>.broadcast();
  final _stateChanges = StreamController<SharedAssignmentState>.broadcast();

  late SharedAssignmentState _state;
  int _nextAssignmentId = 1;
  int _nextProofId = 1;

  bool get hasRemote => _remoteDataSource != null;
  CitizenUserModel? get currentUser => _currentUser;
  SharedAssignmentState get state => _state;
  SharedAssignmentState get snapshot => _state;

  Future<SharedAssignmentState> refreshFromRemote({
    CitizenUserModel? currentUser,
  }) async {
    final remote = _remoteDataSource;
    if (remote == null) return _state;

    final snapshot = await remote.fetchSnapshot(
      currentUser: currentUser ?? _currentUser,
    );
    _currentUser = snapshot.user;
    _source.replaceSnapshot(
      areas: snapshot.areas,
      teams: snapshot.teams,
      cleaners: snapshot.cleaners,
      managers: snapshot.managers,
      reports: snapshot.reports,
      assignments: snapshot.assignments,
      proofs: snapshot.proofs,
      activeCompanyIds: snapshot.activeCompanyIds,
    );
    _publish();
    return _state;
  }

  void clearRemoteCache({bool notify = false}) {
    _currentUser = null;
    if (_remoteDataSource != null) {
      _source.clear();
      _state = _buildState();
      if (notify) {
        if (!_changes.isClosed) _changes.add(null);
        if (!_stateChanges.isClosed) _stateChanges.add(_state);
      }
    }
  }

  /// Mirrors the existing citizen repositories' notification pattern.
  Stream<void> get changes => _changes.stream;

  /// Emits the new immutable snapshot after every committed mutation.
  Stream<SharedAssignmentState> get stateChanges => _stateChanges.stream;

  void dispose() {
    unawaited(_changes.close());
    unawaited(_stateChanges.close());
  }

  List<SharedArea> areas() => state.areas;

  List<SharedTeam> teams() => state.teams;

  List<SharedCleaner> cleaners({String? teamId}) => teamId == null
      ? state.cleaners
      : List.unmodifiable(
          state.cleaners.where((cleaner) => cleaner.teamId == teamId),
        );

  List<SharedReport> reports({ReportStatus? status, String? areaId}) {
    return List.unmodifiable(
      state.reports.where(
        (report) =>
            (status == null || report.status == status) &&
            (areaId == null || report.location.areaId == areaId),
      ),
    );
  }

  List<SharedAssignment> assignments({
    AssignmentStatus? status,
    String? teamId,
    String? operationsManagerId,
  }) {
    return List.unmodifiable(
      state.assignments.where(
        (assignment) =>
            (status == null || assignment.status == status) &&
            (teamId == null || assignment.teamId == teamId) &&
            (operationsManagerId == null ||
                assignment.operationsManager.id == operationsManagerId),
      ),
    );
  }

  List<SharedProof> proofs({
    String? assignmentId,
    ProofReviewStatus? reviewStatus,
  }) {
    return List.unmodifiable(
      state.proofs.where(
        (proof) =>
            (assignmentId == null || proof.assignmentId == assignmentId) &&
            (reviewStatus == null || proof.reviewStatus == reviewStatus),
      ),
    );
  }

  SharedArea? areaById(String id) {
    for (final area in state.areas) {
      if (area.id == id) return area;
    }
    return null;
  }

  SharedTeam? teamById(String id) {
    for (final team in state.teams) {
      if (team.id == id) return team;
    }
    return null;
  }

  SharedReport? reportById(String id) {
    for (final report in state.reports) {
      if (report.id == id) return report;
    }
    return null;
  }

  SharedAssignment? assignmentById(String id) {
    for (final assignment in state.assignments) {
      if (assignment.id == id) return assignment;
    }
    return null;
  }

  SharedProof? proofById(String id) {
    for (final proof in state.proofs) {
      if (proof.id == id) return proof;
    }
    return null;
  }

  Future<SharedReport> retryAiAnalysisAsync({
    required String reportId,
    required String operationsManagerId,
  }) async {
    final remote = _remoteDataSource;
    if (remote == null) {
      return retryAiAnalysis(
        reportId: reportId,
        operationsManagerId: operationsManagerId,
      );
    }
    final updated = await remote.retryAiAnalysis(reportId);
    await refreshFromRemote(currentUser: _currentUser);
    return reportById(reportId) ?? updated;
  }

  Future<SharedAssignment> dispatchReportAsync({
    required String reportId,
    required String teamId,
    required String operationsManagerId,
    String? instructions,
  }) async {
    final remote = _remoteDataSource;
    if (remote == null) {
      return dispatchReport(
        reportId: reportId,
        teamId: teamId,
        operationsManagerId: operationsManagerId,
        instructions: instructions,
      );
    }
    final created = await remote.dispatchReport(
      reportId: reportId,
      teamId: teamId,
      instructions: instructions,
    );
    await refreshFromRemote(currentUser: _currentUser);
    return assignmentById(created.id) ?? created;
  }

  Future<SharedAssignment> startAssignmentAsync(String assignmentId) async {
    final remote = _remoteDataSource;
    if (remote == null) return startAssignment(assignmentId);
    final started = await remote.startAssignment(assignmentId);
    await refreshFromRemote(currentUser: _currentUser);
    return assignmentById(assignmentId) ?? started;
  }

  Future<SharedAssignment> cancelAssignmentAsync(String assignmentId) async {
    final remote = _remoteDataSource;
    if (remote == null) return cancelAssignment(assignmentId);
    final cancelled = await remote.cancelAssignment(assignmentId);
    await refreshFromRemote(currentUser: _currentUser);
    return assignmentById(assignmentId) ?? cancelled;
  }

  Future<SharedProof> submitProofAsync({
    required String assignmentId,
    required String photoPathOrUrl,
    required String submittedById,
    String? completionNotes,
  }) async {
    final remote = _remoteDataSource;
    if (remote == null) {
      return submitProof(
        assignmentId: assignmentId,
        photoUrl: photoPathOrUrl,
        submittedById: submittedById,
        completionNotes: completionNotes,
      );
    }
    final resolvedPhotoUrl = await _resolveAfterPhotoUrl(
      remote,
      assignmentId: assignmentId,
      photoPathOrUrl: photoPathOrUrl,
    );
    final proof = await remote.submitProof(
      assignmentId: assignmentId,
      photoUrl: resolvedPhotoUrl,
      completionNotes: completionNotes,
    );
    await refreshFromRemote(currentUser: _currentUser);
    return proofById(proof.id) ?? proof;
  }

  Future<SharedProof> reviewProofAsync({
    required String proofId,
    required ProofReviewStatus decision,
    required String reviewedById,
    String? reviewNotes,
    String? rejectionReason,
  }) async {
    final remote = _remoteDataSource;
    if (remote == null) {
      return reviewProof(
        proofId: proofId,
        decision: decision,
        reviewedById: reviewedById,
        reviewNotes: reviewNotes,
        rejectionReason: rejectionReason,
      );
    }
    final approved = decision == ProofReviewStatus.approved;
    final reviewed = await remote.reviewProof(
      proofId: proofId,
      approve: approved,
      reviewNotes: reviewNotes,
      rejectionReason: rejectionReason,
    );
    await refreshFromRemote(currentUser: _currentUser);
    return proofById(proofId) ?? reviewed;
  }

  Future<String> uploadAfterPhotoAsync({
    required String assignmentId,
    required String photoPathOrUrl,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    final remote = _remoteDataSource;
    if (remote == null) return photoPathOrUrl;
    return _resolveAfterPhotoUrl(
      remote,
      assignmentId: assignmentId,
      photoPathOrUrl: photoPathOrUrl,
      onSendProgress: onSendProgress,
    );
  }

  Future<String> _resolveAfterPhotoUrl(
    SharedAssignmentRemoteDataSource remote, {
    required String assignmentId,
    required String photoPathOrUrl,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    final trimmed = photoPathOrUrl.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(photoPathOrUrl, 'photoPathOrUrl');
    }
    if (trimmed.startsWith('https://') || trimmed.startsWith('http://')) {
      return trimmed;
    }
    final Uint8List bytes;
    if (trimmed.startsWith('assets/') || trimmed.startsWith('packages/')) {
      bytes = await _assetLoader(trimmed);
    } else {
      bytes = await File(trimmed).readAsBytes();
    }
    final lower = trimmed.toLowerCase();
    final contentType = (lower.endsWith('.jpg') || lower.endsWith('.jpeg'))
        ? 'image/jpeg'
        : (lower.endsWith('.webp') ? 'image/webp' : 'image/png');
    return remote.uploadAssignmentAfterPhotoBytes(
      bytes,
      assignmentId: assignmentId,
      contentType: contentType,
      onSendProgress: onSendProgress,
    );
  }

  static Future<Uint8List> _loadBundledAsset(String assetPath) async {
    final data = await rootBundle.load(assetPath);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  /// Retry a pending analysis using the fixture's optional mock result.
  /// Without a result the report stays PENDING_AI, as on a failed analysis.
  SharedReport retryAiAnalysis({
    required String reportId,
    required String operationsManagerId,
  }) {
    final report = _requireReport(reportId);
    final area = _source.findArea(report.location.areaId);
    final team = area == null ? null : _source.findTeam(area.teamId);
    if (team == null || team.opsManagerId != operationsManagerId) {
      throw ArgumentError.value(operationsManagerId, 'operationsManagerId');
    }
    if (report.status != ReportStatus.pendingAi) {
      throw const SharedAssignmentConflictException(
        SharedConflictReason.invalidReportStatus,
        'Only PENDING_AI reports can be retried',
      );
    }
    final assessment = _source.retryAssessment(reportId);
    if (assessment == null) return report;
    final analyzed = report.copyWith(
      status: ReportStatus.analyzed,
      category: assessment.category,
      severityLevel: assessment.severityLevel,
      severityScore: assessment.severityScore,
      priority: assessment.priority,
    );
    _source.saveReport(analyzed);
    _publish();
    return analyzed;
  }

  /// Ops dispatch: ANALYZED / PENDING_AI / REOPENED -> ASSIGNED.
  SharedAssignment dispatchReport({
    required String reportId,
    required String teamId,
    required String operationsManagerId,
    String? instructions,
    DateTime? at,
  }) {
    final report = _requireReport(reportId);
    final team = _requireTeam(teamId);
    if (!team.active) {
      throw ArgumentError.value(teamId, 'teamId', 'Team must be active');
    }
    if (team.opsManagerId != operationsManagerId) {
      throw ArgumentError.value(
        operationsManagerId,
        'operationsManagerId',
        'Dispatch team is not paired with this manager',
      );
    }
    final area = _source.findArea(report.location.areaId);
    if (area == null || !area.active || area.teamId != team.id) {
      throw ArgumentError.value(
        reportId,
        'reportId',
        'Report is outside the paired active area',
      );
    }
    if (state.assignments.any(
      (assignment) =>
          assignment.reportId == reportId &&
          _activeAssignmentStatuses.contains(assignment.status),
    )) {
      throw const SharedAssignmentConflictException(
        SharedConflictReason.activeAssignment,
        'This report already has an active assignment',
      );
    }
    if (!_dispatchableReportStatuses.contains(report.status)) {
      throw SharedAssignmentConflictException(
        SharedConflictReason.invalidReportStatus,
        'Only ANALYZED, PENDING_AI, or REOPENED reports can be dispatched',
      );
    }

    final assignment = SharedAssignment(
      id: _newAssignmentId(),
      reportId: reportId,
      report: report,
      teamId: teamId,
      team: team,
      operationsManager: _requireManager(operationsManagerId),
      status: AssignmentStatus.assigned,
      instructions: _trimToNull(instructions),
      assignedAt: at ?? _clock(),
    );

    _source.saveAssignment(assignment);
    _source.saveReport(report.copyWith(status: ReportStatus.assigned));
    _publish();
    return _withCurrentRelations(assignment);
  }

  /// Crew Start Cleanup: ASSIGNED -> IN_PROGRESS.
  SharedAssignment startAssignment(String assignmentId, {DateTime? at}) {
    final assignment = _requireAssignment(assignmentId);
    if (assignment.status != AssignmentStatus.assigned) {
      throw const SharedAssignmentConflictException(
        SharedConflictReason.invalidAssignmentStatus,
        'Only ASSIGNED work can be started',
      );
    }

    final started = assignment.copyWith(
      status: AssignmentStatus.inProgress,
      startedAt: at ?? _clock(),
    );
    _source.saveAssignment(started);
    _source.saveReport(
      _requireReport(
        assignment.reportId,
      ).copyWith(status: ReportStatus.inProgress),
    );
    _publish();
    return _withCurrentRelations(started);
  }

  /// Atomically cancels the old assignment and routes its report to the next
  /// eligible team with a replacement assignment.
  SharedAssignment cancelAssignment(String assignmentId) {
    final assignment = _requireAssignment(assignmentId);
    if (assignment.status != AssignmentStatus.assigned &&
        assignment.status != AssignmentStatus.inProgress) {
      throw const SharedAssignmentConflictException(
        SharedConflictReason.invalidAssignmentStatus,
        'Only ASSIGNED or IN_PROGRESS assignments can be cancelled',
      );
    }

    final report = _requireReport(assignment.reportId);
    if (state.assignments.any(
      (item) =>
          item.id != assignment.id &&
          item.reportId == report.id &&
          _activeAssignmentStatuses.contains(item.status),
    )) {
      throw const SharedAssignmentConflictException(
        SharedConflictReason.activeAssignment,
        'This report already has another active assignment',
      );
    }
    final cancelledTeams = {
      assignment.teamId,
      for (final previous in state.assignments)
        if (previous.reportId == report.id &&
            previous.status == AssignmentStatus.cancelled)
          previous.teamId,
    };
    final candidates =
        state.areas.where((area) {
          final team = _source.findTeam(area.teamId);
          return area.active &&
              team != null &&
              team.active &&
              team.companyId == area.companyId &&
              _source.findManager(team.opsManagerId) != null &&
              _source.isCompanyActive(area.companyId) &&
              !cancelledTeams.contains(team.id) &&
              _distanceKm(area, report.location) <= area.coverageRadiusKm;
        }).toList()..sort((a, b) {
          final distance = _roundedDistanceKm(
            a,
            report.location,
          ).compareTo(_roundedDistanceKm(b, report.location));
          if (distance != 0) return distance;
          if (a.zoneCode == null && b.zoneCode != null) return 1;
          if (a.zoneCode != null && b.zoneCode == null) return -1;
          final zone = (b.zoneCode ?? '').compareTo(a.zoneCode ?? '');
          return zone != 0 ? zone : a.id.compareTo(b.id);
        });
    if (candidates.isEmpty) {
      throw const SharedAssignmentConflictException(
        SharedConflictReason.noSecondTeamCoverage,
        'No second active Team covers this location',
      );
    }
    final backup = candidates.first;
    final backupTeam = _requireTeam(backup.teamId);
    final backupManager = _requireManager(backupTeam.opsManagerId);
    final location = report.location.copyWith(
      areaId: backup.id,
      areaName: backup.name,
    );
    final reroutedReport = report.copyWith(
      status: ReportStatus.assigned,
      location: location,
    );
    final cancelled = assignment.copyWith(status: AssignmentStatus.cancelled);
    final (replacementId, nextAssignmentId) = _previewAssignmentId();
    final replacement = SharedAssignment(
      id: replacementId,
      reportId: report.id,
      report: reroutedReport,
      teamId: backupTeam.id,
      team: backupTeam,
      operationsManager: backupManager,
      status: AssignmentStatus.assigned,
      instructions: assignment.instructions,
      assignedAt: _clock(),
    );

    _source.commitReroute(
      cancelledAssignment: cancelled,
      replacementAssignment: replacement,
      updatedReport: reroutedReport,
    );
    _nextAssignmentId = nextAssignmentId;
    _publish();
    return _withCurrentRelations(cancelled);
  }

  /// Crew Submit Proof: IN_PROGRESS -> PENDING_REVIEW, adds a PENDING proof.
  SharedProof submitProof({
    required String assignmentId,
    required String photoUrl,
    required String submittedById,
    String? completionNotes,
    DateTime? at,
  }) {
    final assignment = _requireAssignment(assignmentId);
    final cleaner = _source.findCleaner(submittedById);
    if (cleaner == null ||
        cleaner.teamId != assignment.teamId ||
        cleaner.role != 'TEAM_MEMBER' ||
        cleaner.accountStatus != 'ACTIVE') {
      throw ArgumentError.value(
        submittedById,
        'submittedById',
        'Cleaner must be active on the assigned team',
      );
    }
    if (state.proofs.any(
      (proof) =>
          proof.assignmentId == assignmentId &&
          proof.reviewStatus == ProofReviewStatus.pending,
    )) {
      throw const SharedAssignmentConflictException(
        SharedConflictReason.pendingProofExists,
        'A proof is already awaiting review',
      );
    }
    if (assignment.status != AssignmentStatus.inProgress) {
      throw const SharedAssignmentConflictException(
        SharedConflictReason.invalidAssignmentStatus,
        'Proofs can only be submitted for IN_PROGRESS assignments',
      );
    }
    final trimmedPhotoUrl = photoUrl.trim();
    if (trimmedPhotoUrl.isEmpty) {
      throw ArgumentError.value(photoUrl, 'photoUrl', 'Photo URL is required');
    }

    final report = _requireReport(assignment.reportId);
    final proof = SharedProof(
      id: _newProofId(),
      assignmentId: assignmentId,
      reportId: report.id,
      beforePhotoUrl: report.beforePhotoUrl,
      photoUrl: trimmedPhotoUrl,
      reviewStatus: ProofReviewStatus.pending,
      submittedAt: at ?? _clock(),
      submittedById: submittedById,
      completionNotes: _trimToNull(completionNotes),
    );

    _source.saveProof(proof);
    _source.saveAssignment(
      assignment.copyWith(status: AssignmentStatus.pendingReview),
    );
    _source.saveReport(report.copyWith(status: ReportStatus.pendingReview));
    _publish();
    return proof;
  }

  /// Ops Proof Review: APPROVED -> COMPLETED / RESOLVED,
  /// REJECTED -> IN_PROGRESS (repeatable Crew resubmission).
  SharedProof reviewProof({
    required String proofId,
    required ProofReviewStatus decision,
    required String reviewedById,
    String? reviewNotes,
    String? rejectionReason,
    DateTime? at,
  }) {
    if (decision == ProofReviewStatus.pending) {
      throw ArgumentError.value(
        decision,
        'decision',
        'A proof review must be APPROVED or REJECTED',
      );
    }

    final proof = _requireProof(proofId);
    final assignment = _requireAssignment(proof.assignmentId);
    if (assignment.operationsManager.id != reviewedById) {
      throw ArgumentError.value(
        reviewedById,
        'reviewedById',
        'Reviewer must manage the assignment',
      );
    }
    if (proof.reviewStatus != ProofReviewStatus.pending ||
        assignment.status != AssignmentStatus.pendingReview ||
        proof.reportId != assignment.reportId ||
        _requireReport(assignment.reportId).status !=
            ReportStatus.pendingReview) {
      throw const SharedAssignmentConflictException(
        SharedConflictReason.invalidAssignmentStatus,
        'Only pending proofs can be reviewed',
      );
    }

    final now = at ?? _clock();
    final notes = _trimToNull(reviewNotes);
    final reason = _trimToNull(rejectionReason);
    final SharedProof reviewed;
    final SharedAssignment updatedAssignment;
    final SharedReport updatedReport;

    if (decision == ProofReviewStatus.rejected) {
      if (reason == null || reason.isEmpty) {
        throw ArgumentError.value(
          rejectionReason,
          'rejectionReason',
          'rejectionReason is required when rejecting proof',
        );
      }
      reviewed = proof.copyWith(
        reviewStatus: ProofReviewStatus.rejected,
        rejectionReason: reason,
        reviewedAt: now,
        reviewedById: reviewedById,
      );
      updatedAssignment = assignment.copyWith(
        status: AssignmentStatus.inProgress,
      );
      updatedReport = _requireReport(
        assignment.reportId,
      ).copyWith(status: ReportStatus.inProgress);
    } else {
      reviewed = proof.copyWith(
        reviewStatus: ProofReviewStatus.approved,
        reviewNotes: notes,
        reviewedAt: now,
        reviewedById: reviewedById,
      );
      updatedAssignment = assignment.copyWith(
        status: AssignmentStatus.completed,
        completedAt: now,
      );
      updatedReport = _requireReport(
        assignment.reportId,
      ).copyWith(status: ReportStatus.resolved);
    }

    _source.commitProofReview(
      proof: reviewed,
      assignment: updatedAssignment,
      report: updatedReport,
    );
    _publish();
    return reviewed;
  }

  SharedAssignment _withCurrentRelations(SharedAssignment assignment) {
    final report = _source.findReport(assignment.reportId);
    final team = _source.findTeam(assignment.teamId);
    final proofs =
        _source.proofs
            .where((proof) => proof.assignmentId == assignment.id)
            .toList()
          ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
    return assignment.copyWith(
      report: report ?? assignment.report,
      team: team ?? assignment.team,
      proofs: List.unmodifiable(proofs),
    );
  }

  SharedAssignmentState _buildState() {
    final assignments = _source.assignments.map(_withCurrentRelations).toList()
      ..sort((a, b) => b.assignedAt.compareTo(a.assignedAt));
    final reports = _source.reports.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final proofs = _source.proofs.toList()
      ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));

    return SharedAssignmentState(
      areas: List.unmodifiable(_source.areas.toList()),
      teams: List.unmodifiable(_source.teams.toList()),
      cleaners: List.unmodifiable(_source.cleaners.toList()),
      reports: reports,
      assignments: assignments,
      proofs: proofs,
    );
  }

  void _publish() {
    _state = _buildState();
    if (!_changes.isClosed) _changes.add(null);
    if (!_stateChanges.isClosed) _stateChanges.add(_state);
  }

  String _newAssignmentId() {
    String id;
    do {
      id = 'assignment-local-${_nextAssignmentId++}';
    } while (_source.findAssignment(id) != null);
    return id;
  }

  (String, int) _previewAssignmentId() {
    var nextId = _nextAssignmentId;
    String id;
    do {
      id = 'assignment-local-${nextId++}';
    } while (_source.findAssignment(id) != null);
    return (id, nextId);
  }

  String _newProofId() {
    String id;
    do {
      id = 'proof-local-${_nextProofId++}';
    } while (_source.findProof(id) != null);
    return id;
  }

  SharedUserReference _requireManager(String id) =>
      _source.findManager(id) ??
      (throw StateError('Operations manager not found: $id'));

  SharedTeam _requireTeam(String id) =>
      _source.findTeam(id) ?? (throw StateError('Team not found: $id'));

  SharedReport _requireReport(String id) =>
      _source.findReport(id) ?? (throw StateError('Report not found: $id'));

  SharedAssignment _requireAssignment(String id) =>
      _source.findAssignment(id) ??
      (throw StateError('Assignment not found: $id'));

  SharedProof _requireProof(String id) =>
      _source.findProof(id) ?? (throw StateError('Proof not found: $id'));

  String? _trimToNull(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return value.trim();
  }

  double _roundedDistanceKm(SharedArea area, SharedLocation location) =>
      (_distanceKm(area, location) * 10000).round() / 10000;

  double _distanceKm(SharedArea area, SharedLocation location) {
    double radians(double degrees) => degrees * math.pi / 180;
    final lat1 = radians(area.centerLatitude);
    final lat2 = radians(location.latitude);
    final dLat = lat2 - lat1;
    final dLon = radians(location.longitude - area.centerLongitude);
    final h =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(dLon / 2), 2);
    final bounded = h.toDouble().clamp(0.0, 1.0);
    return 6371.0088 *
        2 *
        math.atan2(math.sqrt(bounded), math.sqrt(1 - bounded));
  }
}
