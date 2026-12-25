import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/shared/data/datasources/shared_assignment_mock_data_source.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_conflict_exception.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter_test/flutter_test.dart';

SharedAssignmentRepository buildRepository() {
  return SharedAssignmentRepository(
    SharedAssignmentMockDataSource.seeded(),
    clock: () => DateTime(2026, 12, 21, 12),
  );
}

SharedAssignmentMockDataSource copySource(
  SharedAssignmentMockDataSource source, {
  Iterable<SharedArea>? areas,
  Iterable<SharedTeam>? teams,
  Iterable<SharedCleaner>? cleaners,
  Iterable<SharedUserReference>? managers,
  Iterable<SharedAssignment>? assignments,
  Iterable<SharedProof>? proofs,
  Iterable<String> activeCompanyIds = const ['company-cleanops'],
  SharedRerouteFailurePoint? rerouteFailurePoint,
  SharedProofReviewFailurePoint? proofReviewFailurePoint,
}) {
  return SharedAssignmentMockDataSource(
    areas: areas ?? source.areas,
    teams: teams ?? source.teams,
    cleaners: cleaners ?? source.cleaners,
    managers: managers ?? source.managers,
    reports: source.reports,
    assignments: assignments ?? source.assignments,
    proofs: proofs ?? source.proofs,
    activeCompanyIds: activeCompanyIds,
    rerouteFailurePoint: rerouteFailurePoint,
    proofReviewFailurePoint: proofReviewFailurePoint,
  );
}

SharedAssignmentMockDataSource routingSource({
  bool includeCloserArea = false,
  bool otherCompanyActive = true,
}) {
  final seed = SharedAssignmentMockDataSource.seeded();
  final backup = seed.teams.firstWhere((item) => item.id == 'team-b');
  final backupArea = seed.areas.firstWhere((item) => item.id == 'area-backup');
  final backupCleaner = seed.cleaners.firstWhere(
    (item) => item.teamId == backup.id,
  );
  final closerTeam = backup.copyWith(
    id: 'team-c',
    companyId: 'company-cleanops',
    opsManagerId: 'user-ops-manager-c',
    name: 'Team C',
  );
  final closerArea = backupArea.copyWith(
    id: 'area-closer',
    companyId: 'company-cleanops',
    teamId: closerTeam.id,
    centerLatitude: 30.0567,
    centerLongitude: 31.3308,
  );
  return copySource(
    seed,
    teams: [
      for (final team in seed.teams)
        if (team.id == backup.id)
          team.copyWith(companyId: 'company-other')
        else
          team,
      if (includeCloserArea) closerTeam,
    ],
    areas: [
      for (final area in seed.areas)
        if (area.id == backupArea.id)
          area.copyWith(companyId: 'company-other')
        else
          area,
      if (includeCloserArea) closerArea,
    ],
    cleaners: [
      for (final cleaner in seed.cleaners)
        if (cleaner.id == backupCleaner.id)
          cleaner.copyWith(companyId: 'company-other')
        else
          cleaner,
      if (includeCloserArea)
        backupCleaner.copyWith(id: 'user-cleaner-c', teamId: closerTeam.id),
    ],
    managers: [
      ...seed.managers,
      if (includeCloserArea)
        const SharedUserReference(
          id: 'user-ops-manager-c',
          fullName: 'Demo Manager C',
        ),
    ],
    activeCompanyIds: [
      'company-cleanops',
      if (otherCompanyActive) 'company-other',
    ],
  );
}

Future<int> countStateChanges(
  SharedAssignmentRepository repository,
  void Function() action,
) async {
  var count = 0;
  final subscription = repository.stateChanges.listen((_) => count++);
  action();
  await pumpEventQueue();
  await subscription.cancel();
  return count;
}

class _OpsConsumer {
  const _OpsConsumer(this.repository);

  final SharedAssignmentRepository repository;

  int get pendingReviewCount =>
      repository.assignments(status: AssignmentStatus.pendingReview).length;
}

class _CrewConsumer {
  const _CrewConsumer(this.repository);

  final SharedAssignmentRepository repository;

  List<SharedAssignment> get myTasks =>
      repository.assignments(teamId: 'team-a');
}

void main() {
  late SharedAssignmentRepository repository;

  setUp(() {
    repository = buildRepository();
  });

  tearDown(() {
    repository.dispose();
  });

  test('models copy, compare by value and parse wire enums', () {
    final assignment = repository.assignmentById('assignment-assigned')!;
    final copiedAssignment = assignment.copyWith();
    expect(copiedAssignment, assignment);
    expect(
      assignment.copyWith(status: AssignmentStatus.inProgress),
      isNot(assignment),
    );
    expect(assignment.status, AssignmentStatus.assigned);

    final proof = repository.proofById('proof-pending')!;
    final copiedProof = proof.copyWith();
    expect(copiedProof, proof);
    expect(proof.afterPhotoUrl, proof.photoUrl);
    expect(
      proof.copyWith(reviewStatus: ProofReviewStatus.approved),
      isNot(proof),
    );

    final report = repository.reportById('report-dispatch-analyzed')!;
    expect(report.copyWith(category: null).category, isNull);
    expect(report.category, 'Organic/Trash');

    expect(
      AssignmentStatus.fromWireValue('IN_PROGRESS'),
      AssignmentStatus.inProgress,
    );
    expect(
      ProofReviewStatus.fromWireValue('REJECTED'),
      ProofReviewStatus.rejected,
    );
    expect(ReportStatus.fromWireValue('PENDING_AI'), ReportStatus.pendingAi);
  });

  test('proof review notes and rejection reason copy independently', () {
    final proof = repository.proofById('proof-rejected')!;
    expect(proof.reviewNotes, isNull);
    expect(
      proof.rejectionReason,
      'Please collect the litter left near the gate.',
    );
    final updated = proof.copyWith(reviewNotes: 'Reviewed photos');
    expect(updated.reviewNotes, 'Reviewed photos');
    expect(updated.rejectionReason, proof.rejectionReason);
    expect(updated.copyWith(rejectionReason: null).rejectionReason, isNull);
  });

  test('new IDs preserve records with existing local IDs', () {
    final seed = SharedAssignmentMockDataSource.seeded();
    final source = copySource(
      seed,
      assignments: seed.assignments.map(
        (item) => item.id == 'assignment-cancelled'
            ? item.copyWith(id: 'assignment-local-1')
            : item,
      ),
      proofs: seed.proofs.map(
        (item) => item.id == 'proof-approved'
            ? item.copyWith(id: 'proof-local-1')
            : item,
      ),
    );
    final local = SharedAssignmentRepository(source);
    addTearDown(local.dispose);
    final oldAssignment = local.assignmentById('assignment-local-1');
    final oldProof = local.proofById('proof-local-1');
    final dispatched = local.dispatchReport(
      reportId: 'report-dispatch-analyzed',
      teamId: 'team-a',
      operationsManagerId: 'user-ops-manager',
    );
    final submitted = local.submitProof(
      assignmentId: 'assignment-in-progress',
      photoUrl: 'mock-after.jpg',
      submittedById: 'user-cleaner-1',
    );
    expect(dispatched.id, 'assignment-local-2');
    expect(submitted.id, 'proof-local-2');
    expect(local.assignmentById('assignment-local-1'), oldAssignment);
    expect(local.proofById('proof-local-1'), oldProof);
    expect(
      local.assignments().map((item) => item.id).toSet(),
      hasLength(local.assignments().length),
    );
    expect(
      local.proofs().map((item) => item.id).toSet(),
      hasLength(local.proofs().length),
    );
    final cancelled = local.cancelAssignment('assignment-assigned');
    final replacement = local
        .assignments()
        .where((item) => item.reportId == cancelled.reportId)
        .singleWhere((item) => item.status == AssignmentStatus.assigned);
    expect(replacement.id, 'assignment-local-3');
    expect(local.assignmentById('assignment-local-1'), oldAssignment);
    expect(
      local.assignments().map((item) => item.id).toSet(),
      hasLength(local.assignments().length),
    );
  });

  test('seed timestamps follow report, assignment and proof order', () {
    for (final assignment in repository.assignments()) {
      expect(
        assignment.assignedAt.isBefore(assignment.report.createdAt),
        isFalse,
      );
      final started = assignment.startedAt;
      final completed = assignment.completedAt;
      if (started != null) {
        expect(started.isBefore(assignment.assignedAt), isFalse);
      }
      if (completed != null) {
        expect(started, isNotNull);
        expect(completed.isBefore(started!), isFalse);
      }
      for (final proof in assignment.proofs) {
        expect(started, isNotNull);
        expect(proof.submittedAt.isBefore(started!), isFalse);
        if (proof.reviewedAt != null) {
          expect(proof.reviewedAt!.isBefore(proof.submittedAt), isFalse);
        }
        if (completed != null &&
            proof.reviewStatus == ProofReviewStatus.approved) {
          expect(proof.reviewedAt, isNotNull);
          expect(completed.isBefore(proof.reviewedAt!), isFalse);
        }
      }
    }
  });

  test('seed covers every required state with consistent relations', () {
    expect(repository.assignments().map((item) => item.status).toSet(), {
      AssignmentStatus.assigned,
      AssignmentStatus.inProgress,
      AssignmentStatus.pendingReview,
      AssignmentStatus.completed,
      AssignmentStatus.cancelled,
    });
    expect(repository.proofs().map((item) => item.reviewStatus).toSet(), {
      ProofReviewStatus.pending,
      ProofReviewStatus.approved,
      ProofReviewStatus.rejected,
    });

    final area = repository.areaById('area-nasr')!;
    final team = repository.teamById('team-a')!;
    for (final assignment in repository.assignments()) {
      final report = repository.reportById(assignment.reportId)!;
      expect(assignment.report, report);
      expect(assignment.teamId, team.id);
      expect(assignment.team, team);
      expect(assignment.operationsManager.id, team.opsManagerId);
      expect(report.location.areaId, area.id);
      for (final proof in assignment.proofs) {
        expect(proof.assignmentId, assignment.id);
        expect(proof.reportId, assignment.reportId);
        expect(proof.beforePhotoUrl, report.beforePhotoUrl);
      }
    }

    expect(repository.cleaners(teamId: team.id), hasLength(3));
    expect(team.activeCleanersCount, 3);
    expect(team.maxMembers, greaterThanOrEqualTo(team.activeCleanersCount));
    expect(
      repository.cleaners().every((item) => item.accountStatus == 'ACTIVE'),
      isTrue,
    );

    for (final status in const [
      ReportStatus.analyzed,
      ReportStatus.pendingAi,
      ReportStatus.reopened,
    ]) {
      final dispatchable = repository.reports(status: status);
      expect(dispatchable, isNotEmpty);
      for (final report in dispatchable) {
        expect(
          repository.assignments().any(
            (assignment) =>
                assignment.reportId == report.id &&
                const {
                  AssignmentStatus.assigned,
                  AssignmentStatus.inProgress,
                  AssignmentStatus.pendingReview,
                }.contains(assignment.status),
          ),
          isFalse,
        );
      }
    }
  });

  test(
    'retry uses the seeded assessment and rejects already analyzed reports',
    () {
      final analyzed = repository.retryAiAnalysis(
        reportId: 'report-dispatch-pending-ai',
        operationsManagerId: 'user-ops-manager',
      );
      expect(analyzed.status, ReportStatus.analyzed);
      expect(analyzed.category, 'Plastic');
      expect(repository.reportById(analyzed.id), analyzed);
      expect(
        () => repository.retryAiAnalysis(
          reportId: analyzed.id,
          operationsManagerId: 'user-ops-manager',
        ),
        throwsA(isA<SharedAssignmentConflictException>()),
      );
    },
  );

  test('proofs must belong to the assigned team and manager', () {
    expect(
      () => repository.submitProof(
        assignmentId: 'assignment-in-progress',
        photoUrl: 'mock-after.jpg',
        submittedById: 'user-cleaner-b',
      ),
      throwsArgumentError,
    );
    expect(
      () => repository.reviewProof(
        proofId: 'proof-pending',
        decision: ProofReviewStatus.approved,
        reviewedById: 'user-ops-manager-b',
      ),
      throwsArgumentError,
    );
    expect(
      repository.proofById('proof-pending')!.reviewStatus,
      ProofReviewStatus.pending,
    );
    expect(
      repository.assignmentById('assignment-in-progress')!.status,
      AssignmentStatus.inProgress,
    );
  });

  test('dispatch and start follow the allowed transitions only', () {
    final dispatched = repository.dispatchReport(
      reportId: 'report-dispatch-analyzed',
      teamId: 'team-a',
      operationsManagerId: 'user-ops-manager',
      instructions: '  Collect waste near the school gate.  ',
    );
    expect(dispatched.status, AssignmentStatus.assigned);
    expect(dispatched.instructions, 'Collect waste near the school gate.');
    expect(dispatched.operationsManager.fullName, 'Omar Mostafa');
    expect(
      repository.reportById(dispatched.reportId)!.status,
      ReportStatus.assigned,
    );

    expect(
      () => repository.dispatchReport(
        reportId: 'report-dispatch-analyzed',
        teamId: 'team-a',
        operationsManagerId: 'user-ops-manager',
      ),
      throwsA(
        isA<SharedAssignmentConflictException>().having(
          (error) => error.reason,
          'reason',
          SharedConflictReason.activeAssignment,
        ),
      ),
    );

    final started = repository.startAssignment(dispatched.id);
    expect(started.status, AssignmentStatus.inProgress);
    expect(started.startedAt, isNotNull);
    expect(
      repository.reportById(started.reportId)!.status,
      ReportStatus.inProgress,
    );

    expect(
      () => repository.startAssignment(dispatched.id),
      throwsA(
        isA<SharedAssignmentConflictException>().having(
          (error) => error.reason,
          'reason',
          SharedConflictReason.invalidAssignmentStatus,
        ),
      ),
    );
  });

  test('proof submission and approval update the shared assignment', () async {
    final changeCount = await countStateChanges(repository, () {
      final proof = repository.submitProof(
        assignmentId: 'assignment-in-progress',
        photoUrl: '  assets/images/figma/citizen_report_tahrir.png  ',
        submittedById: 'user-cleaner-1',
        completionNotes: '  Sidewalk cleared.  ',
      );
      expect(proof.reviewStatus, ProofReviewStatus.pending);
      expect(proof.photoUrl, 'assets/images/figma/citizen_report_tahrir.png');
      expect(proof.completionNotes, 'Sidewalk cleared.');
    });

    expect(changeCount, 1);
    final pendingAssignment = repository.assignmentById(
      'assignment-in-progress',
    )!;
    expect(pendingAssignment.status, AssignmentStatus.pendingReview);
    expect(pendingAssignment.proofs, hasLength(1));
    expect(
      repository.reportById(pendingAssignment.reportId)!.status,
      ReportStatus.pendingReview,
    );

    expect(
      () => repository.submitProof(
        assignmentId: 'assignment-in-progress',
        photoUrl: 'assets/images/figma/citizen_report_tahrir.png',
        submittedById: 'user-cleaner-1',
      ),
      throwsA(
        isA<SharedAssignmentConflictException>().having(
          (error) => error.reason,
          'reason',
          SharedConflictReason.pendingProofExists,
        ),
      ),
    );

    final pendingProof = repository
        .proofs(
          assignmentId: 'assignment-in-progress',
          reviewStatus: ProofReviewStatus.pending,
        )
        .single;

    final reviewChangeCount = await countStateChanges(repository, () {
      final reviewed = repository.reviewProof(
        proofId: pendingProof.id,
        decision: ProofReviewStatus.approved,
        reviewedById: 'user-ops-manager',
      );
      expect(reviewed.reviewStatus, ProofReviewStatus.approved);
      expect(reviewed.reviewedAt, isNotNull);
    });
    expect(reviewChangeCount, 1);

    final approvedAssignment = repository.assignmentById(
      'assignment-in-progress',
    )!;
    expect(approvedAssignment.status, AssignmentStatus.completed);
    expect(approvedAssignment.completedAt, isNotNull);
    expect(
      repository.reportById(approvedAssignment.reportId)!.status,
      ReportStatus.resolved,
    );
    expect(
      repository.proofById(pendingProof.id)!.reviewStatus,
      ProofReviewStatus.approved,
    );

    expect(
      () => repository.reviewProof(
        proofId: pendingProof.id,
        decision: ProofReviewStatus.rejected,
        reviewedById: 'user-ops-manager',
        rejectionReason: 'Too late',
      ),
      throwsA(isA<SharedAssignmentConflictException>()),
    );
  });

  test(
    'rejection requires a reason and keeps the assignment in progress',
    () async {
      final newProof = repository.submitProof(
        assignmentId: 'assignment-rework',
        photoUrl: 'assets/images/figma/citizen_report_makram.png',
        submittedById: 'user-cleaner-2',
        completionNotes: 'Second pass',
      );
      expect(newProof.assignmentId, 'assignment-rework');

      expect(
        () => repository.reviewProof(
          proofId: newProof.id,
          decision: ProofReviewStatus.rejected,
          reviewedById: 'user-ops-manager',
          rejectionReason: '   ',
        ),
        throwsA(isA<ArgumentError>()),
      );

      final changeCount = await countStateChanges(repository, () {
        final rejected = repository.reviewProof(
          proofId: newProof.id,
          decision: ProofReviewStatus.rejected,
          reviewedById: 'user-ops-manager',
          rejectionReason: '  Litter remains near the gate.  ',
        );
        expect(rejected.reviewStatus, ProofReviewStatus.rejected);
        expect(rejected.rejectionReason, 'Litter remains near the gate.');
        expect(rejected.reviewNotes, isNull);
      });
      expect(changeCount, 1);

      final reworkAssignment = repository.assignmentById('assignment-rework')!;
      expect(reworkAssignment.status, AssignmentStatus.inProgress);
      expect(reworkAssignment.completedAt, isNull);
      expect(
        repository.reportById(reworkAssignment.reportId)!.status,
        ReportStatus.inProgress,
      );

      final resubmission = repository.submitProof(
        assignmentId: 'assignment-rework',
        photoUrl: 'assets/images/figma/citizen_report_nasr.png',
        submittedById: 'user-cleaner-2',
      );
      expect(resubmission.reviewStatus, ProofReviewStatus.pending);
    },
  );

  test(
    'approval stores optional review notes without clearing rejection reason',
    () {
      final seed = SharedAssignmentMockDataSource.seeded();
      final source = copySource(
        seed,
        proofs: seed.proofs.map(
          (proof) => proof.id == 'proof-pending'
              ? proof.copyWith(rejectionReason: 'previous reason')
              : proof,
        ),
      );
      final local = SharedAssignmentRepository(source);
      addTearDown(local.dispose);

      final approved = local.reviewProof(
        proofId: 'proof-pending',
        decision: ProofReviewStatus.approved,
        reviewedById: 'user-ops-manager',
        reviewNotes: '  Photos reviewed.  ',
      );
      expect(approved.reviewNotes, 'Photos reviewed.');
      expect(approved.rejectionReason, 'previous reason');

      final emptyNotesRepo = buildRepository();
      addTearDown(emptyNotesRepo.dispose);
      final approvedWithoutNotes = emptyNotesRepo.reviewProof(
        proofId: 'proof-pending',
        decision: ProofReviewStatus.approved,
        reviewedById: 'user-ops-manager',
        reviewNotes: '   ',
      );
      expect(approvedWithoutNotes.reviewNotes, isNull);
    },
  );

  test(
    'rejection stores its reason without replacing existing review notes',
    () {
      final seed = SharedAssignmentMockDataSource.seeded();
      final source = copySource(
        seed,
        proofs: seed.proofs.map(
          (proof) => proof.id == 'proof-pending'
              ? proof.copyWith(reviewNotes: 'separate review note')
              : proof,
        ),
      );
      final local = SharedAssignmentRepository(source);
      addTearDown(local.dispose);
      final rejected = local.reviewProof(
        proofId: 'proof-pending',
        decision: ProofReviewStatus.rejected,
        reviewedById: 'user-ops-manager',
        rejectionReason: '  Please sweep the gate.  ',
      );
      expect(rejected.reviewNotes, 'separate review note');
      expect(rejected.rejectionReason, 'Please sweep the gate.');
    },
  );

  test(
    'review commit failures never partially update proof assignment or report',
    () {
      for (final decision in [
        ProofReviewStatus.approved,
        ProofReviewStatus.rejected,
      ]) {
        for (final failurePoint in SharedProofReviewFailurePoint.values) {
          final local = SharedAssignmentRepository(
            SharedAssignmentMockDataSource.seeded(
              proofReviewFailurePoint: failurePoint,
            ),
          );
          addTearDown(local.dispose);
          final before = local.snapshot;
          expect(
            () => local.reviewProof(
              proofId: 'proof-pending',
              decision: decision,
              reviewedById: 'user-ops-manager',
              reviewNotes: 'Reviewer note',
              rejectionReason: 'Cleanup still required',
            ),
            throwsA(isA<StateError>()),
          );
          expect(local.snapshot, same(before));
          expect(
            local.proofById('proof-pending')!.reviewStatus,
            ProofReviewStatus.pending,
          );
          expect(
            local.assignmentById('assignment-pending-review')!.status,
            AssignmentStatus.pendingReview,
          );
          expect(
            local.reportById('report-pending-review')!.status,
            ReportStatus.pendingReview,
          );
        }
      }
    },
  );

  test('completed and cancelled assignments reject terminal actions', () {
    final before = repository.snapshot;
    expect(
      () => repository.cancelAssignment('assignment-completed'),
      throwsA(isA<SharedAssignmentConflictException>()),
    );
    expect(
      () => repository.cancelAssignment('assignment-cancelled'),
      throwsA(isA<SharedAssignmentConflictException>()),
    );
    expect(
      () => repository.reviewProof(
        proofId: 'proof-approved',
        decision: ProofReviewStatus.rejected,
        reviewedById: 'user-ops-manager',
        rejectionReason: 'Try again',
      ),
      throwsA(isA<SharedAssignmentConflictException>()),
    );
    expect(repository.snapshot, same(before));
  });

  test(
    'cancel creates a replacement assignment for the next covering team',
    () async {
      final changes = <void>[];
      final subscription = repository.changes.listen((_) => changes.add(null));

      final cancelled = repository.cancelAssignment('assignment-assigned');
      await pumpEventQueue();
      await subscription.cancel();

      expect(cancelled.status, AssignmentStatus.cancelled);
      expect(
        repository.reportById(cancelled.reportId)!.status,
        ReportStatus.assigned,
      );
      expect(
        repository.reportById(cancelled.reportId)!.location.areaId,
        'area-backup',
      );
      expect(repository.assignmentById(cancelled.id)!.teamId, 'team-a');
      final assignments = repository
          .assignments()
          .where((item) => item.reportId == cancelled.reportId)
          .toList();
      expect(assignments, hasLength(2));
      final replacement = assignments.singleWhere(
        (item) => item.status == AssignmentStatus.assigned,
      );
      expect(replacement.id, isNot(cancelled.id));
      expect(replacement.reportId, cancelled.reportId);
      expect(replacement.teamId, 'team-b');
      expect(replacement.team.id, 'team-b');
      expect(replacement.operationsManager.id, 'user-ops-manager-b');
      expect(replacement.report.location.areaId, 'area-backup');
      expect(replacement.instructions, cancelled.instructions);
      expect(changes, hasLength(1));

      expect(
        () => repository.cancelAssignment('assignment-assigned'),
        throwsA(
          isA<SharedAssignmentConflictException>().having(
            (error) => error.reason,
            'reason',
            SharedConflictReason.invalidAssignmentStatus,
          ),
        ),
      );
    },
  );

  test('cancel without a covering team leaves the assignment unchanged', () {
    final noBackup = SharedAssignmentRepository(
      SharedAssignmentMockDataSource.seeded(includeBackupArea: false),
    );
    addTearDown(noBackup.dispose);
    final before = noBackup.snapshot;
    expect(
      () => noBackup.cancelAssignment('assignment-assigned'),
      throwsA(
        isA<SharedAssignmentConflictException>().having(
          (error) => error.reason,
          'reason',
          SharedConflictReason.noSecondTeamCoverage,
        ),
      ),
    );
    expect(noBackup.snapshot, before);
    expect(
      noBackup.assignmentById('assignment-assigned')!.status,
      AssignmentStatus.assigned,
    );
    expect(
      noBackup.reportById('report-assigned')!.status,
      ReportStatus.assigned,
    );
  });

  test('reroute conflicts when another active assignment already exists', () {
    final seed = SharedAssignmentMockDataSource.seeded();
    final original = seed.assignments.firstWhere(
      (item) => item.id == 'assignment-assigned',
    );
    final local = SharedAssignmentRepository(
      copySource(
        seed,
        assignments: [
          ...seed.assignments,
          original.copyWith(id: 'assignment-duplicate'),
        ],
      ),
    );
    addTearDown(local.dispose);
    final before = local.snapshot;
    expect(
      () => local.cancelAssignment('assignment-assigned'),
      throwsA(
        isA<SharedAssignmentConflictException>().having(
          (error) => error.reason,
          'reason',
          SharedConflictReason.activeAssignment,
        ),
      ),
    );
    expect(local.snapshot, same(before));
    expect(local.reportById('report-assigned')!.location.areaId, 'area-nasr');
  });

  test('cancel can select an active team from another company', () {
    final local = SharedAssignmentRepository(routingSource());
    addTearDown(local.dispose);
    final cancelled = local.cancelAssignment('assignment-assigned');
    expect(cancelled.status, AssignmentStatus.cancelled);
    expect(
      local.reportById(cancelled.reportId)!.location.areaId,
      'area-backup',
    );
    expect(local.teamById('team-b')!.companyId, 'company-other');
    final replacement = local
        .assignments()
        .where((item) => item.reportId == cancelled.reportId)
        .singleWhere((item) => item.status == AssignmentStatus.assigned);
    expect(replacement.teamId, 'team-b');
    expect(replacement.operationsManager.id, 'user-ops-manager-b');
  });

  test('cancel selects the nearest eligible area among alternatives', () {
    final local = SharedAssignmentRepository(
      routingSource(includeCloserArea: true),
    );
    addTearDown(local.dispose);
    final cancelled = local.cancelAssignment('assignment-assigned');
    expect(
      local.reportById(cancelled.reportId)!.location.areaId,
      'area-closer',
    );
    final replacement = local
        .assignments()
        .where((item) => item.reportId == 'report-assigned')
        .singleWhere((item) => item.status == AssignmentStatus.assigned);
    expect(replacement.teamId, 'team-c');
  });

  test('reroute staging failures leave every original record unchanged', () {
    for (final failurePoint in SharedRerouteFailurePoint.values) {
      final local = SharedAssignmentRepository(
        SharedAssignmentMockDataSource.seeded(
          rerouteFailurePoint: failurePoint,
        ),
      );
      addTearDown(local.dispose);
      final before = local.snapshot;
      expect(
        () => local.cancelAssignment('assignment-assigned'),
        throwsA(isA<StateError>()),
      );
      expect(local.snapshot, same(before));
      expect(
        local.assignments().where((item) => item.reportId == 'report-assigned'),
        hasLength(1),
      );
      expect(
        local.assignmentById('assignment-assigned')!.status,
        AssignmentStatus.assigned,
      );
      expect(local.reportById('report-assigned')!.location.areaId, 'area-nasr');
      expect(
        local.reportById('report-assigned')!.status,
        ReportStatus.assigned,
      );
    }
  });

  test('inactive company cannot provide backup coverage', () {
    final local = SharedAssignmentRepository(
      routingSource(otherCompanyActive: false),
    );
    addTearDown(local.dispose);
    final before = local.snapshot;
    expect(
      () => local.cancelAssignment('assignment-assigned'),
      throwsA(
        isA<SharedAssignmentConflictException>().having(
          (error) => error.reason,
          'reason',
          SharedConflictReason.noSecondTeamCoverage,
        ),
      ),
    );
    expect(local.snapshot, before);
    expect(
      local.assignmentById('assignment-assigned')!.status,
      AssignmentStatus.assigned,
    );
    expect(local.reportById('report-assigned')!.location.areaId, 'area-nasr');
  });

  test(
    'DI registers one remote-backed repository instance shared by Ops and Crew consumers',
    () async {
      await getIt.reset();
      configureDependencies();
      configureDependencies();

      final diRepo = getIt<SharedAssignmentRepository>();
      expect(diRepo.hasRemote, isTrue);
      expect(identical(diRepo, getIt<SharedAssignmentRepository>()), isTrue);

      final sharedMockRepo = buildRepository();
      addTearDown(sharedMockRepo.dispose);

      final ops = _OpsConsumer(sharedMockRepo);
      final crew = _CrewConsumer(sharedMockRepo);

      expect(identical(ops.repository, crew.repository), isTrue);

      final before = crew.myTasks.length;
      ops.repository.dispatchReport(
        reportId: 'report-dispatch-reopened',
        teamId: 'team-a',
        operationsManagerId: 'user-ops-manager',
      );

      expect(crew.myTasks, hasLength(before + 1));
      expect(ops.pendingReviewCount, 1);

      await getIt.reset();
    },
  );
}
