import 'package:clean_ops/features/ops/assignments/presentation/cubit/ops_assignments_cubit.dart';
import 'package:clean_ops/features/ops/assignments/presentation/cubit/ops_assignments_state.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/ops_assignments_view.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/assignment_detail_view.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/proof_photo.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/reject_proof_sheet.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignment_relative_time.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignment_status_badge.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignment_empty_state.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignment_loading_state.dart';
import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_image.dart';
import 'package:clean_ops/shared/data/datasources/shared_assignment_mock_data_source.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_state.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

class _FailOnceAssignmentsRepository extends SharedAssignmentRepository {
  _FailOnceAssignmentsRepository([SharedAssignmentMockDataSource? source])
    : super(source ?? SharedAssignmentMockDataSource.seeded());

  bool _shouldFail = true;

  @override
  List<SharedAssignment> assignments({
    AssignmentStatus? status,
    String? teamId,
    String? operationsManagerId,
  }) {
    if (_shouldFail) {
      _shouldFail = false;
      throw StateError('Injected list failure');
    }
    return super.assignments(
      status: status,
      teamId: teamId,
      operationsManagerId: operationsManagerId,
    );
  }
}

class _FailOnceReviewRepository extends SharedAssignmentRepository {
  _FailOnceReviewRepository(this.failureDecision)
    : super(SharedAssignmentMockDataSource.seeded());

  final ProofReviewStatus failureDecision;
  bool _shouldFail = true;

  @override
  SharedProof reviewProof({
    required String proofId,
    required ProofReviewStatus decision,
    required String reviewedById,
    String? reviewNotes,
    String? rejectionReason,
    DateTime? at,
  }) {
    if (_shouldFail && decision == failureDecision) {
      _shouldFail = false;
      throw StateError('Injected review failure');
    }
    return super.reviewProof(
      proofId: proofId,
      decision: decision,
      reviewedById: reviewedById,
      reviewNotes: reviewNotes,
      rejectionReason: rejectionReason,
      at: at,
    );
  }
}

Future<void> _openPendingProofReview(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Pending Review'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ChoiceChip, 'Pending Review'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Review Proof'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Review Proof'));
  await tester.pumpAndSettle();
}

Future<void> _pinchAndPan(WidgetTester tester) async {
  final viewer = tester.widget<InteractiveViewer>(
    find.byType(InteractiveViewer),
  );
  final controller = viewer.transformationController!;
  final center = tester.getCenter(find.byType(InteractiveViewer));
  final first = await tester.startGesture(center - const Offset(45, 0));
  final second = await tester.startGesture(
    center + const Offset(45, 0),
    pointer: 2,
  );
  await first.moveTo(center - const Offset(85, 0));
  await second.moveTo(center + const Offset(85, 0));
  await tester.pump();
  expect(controller.value.getMaxScaleOnAxis(), greaterThan(1));

  final beforePan = controller.value.getTranslation();
  await first.moveBy(const Offset(18, 12));
  await second.moveBy(const Offset(18, 12));
  await tester.pump();
  final afterPan = controller.value.getTranslation();
  expect(afterPan.x, isNot(closeTo(beforePan.x, 0.1)));
  expect(afterPan.y, isNot(closeTo(beforePan.y, 0.1)));
  await first.up();
  await second.up();
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  SharedAssignmentRepository repository({bool backup = true}) {
    final repo = SharedAssignmentRepository(
      SharedAssignmentMockDataSource.seeded(includeBackupArea: backup),
      clock: () => DateTime(2026, 12, 21, 12),
    );
    addTearDown(repo.dispose);
    return repo;
  }

  testWidgets('each proof has a distinct bundled AFTER asset', (tester) async {
    final repo = repository();
    final proofs = [
      repo.proofById('proof-pending')!,
      repo.proofById('proof-approved')!,
      repo.proofById('proof-rejected')!,
    ];
    expect(proofs.map((proof) => proof.afterPhotoUrl).toSet(), hasLength(3));
    for (final proof in proofs) {
      expect(proof.beforePhotoUrl, isNotEmpty);
      expect(proof.afterPhotoUrl, isNot(proof.beforePhotoUrl));
      final data = await rootBundle.load(proof.afterPhotoUrl);
      expect(data.lengthInBytes, greaterThan(0));
    }
  });

  test('relative assignment time handles past and future dates', () {
    final now = DateTime(2026, 12, 21, 12);
    expect(
      formatAssignmentRelativeTime(
        now.subtract(const Duration(hours: 2)),
        now: now,
      ),
      '2 hours ago',
    );
    expect(
      formatAssignmentRelativeTime(now.add(const Duration(hours: 2)), now: now),
      'in 2 hours',
    );
    expect(
      formatAssignmentRelativeTime(
        now.add(const Duration(seconds: 10)),
        now: now,
      ),
      'in less than a minute',
    );
  });

  testWidgets('assignment status badges use each Figma status color', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              AssignmentStatusBadge(status: AssignmentStatus.assigned),
              AssignmentStatusBadge(status: AssignmentStatus.inProgress),
              AssignmentStatusBadge(status: AssignmentStatus.pendingReview),
              AssignmentStatusBadge(status: AssignmentStatus.completed),
              AssignmentStatusBadge(status: AssignmentStatus.cancelled),
            ],
          ),
        ),
      ),
    );
    final pendingText = find.text('Pending Review');
    final pendingContainer = tester.widget<Container>(
      find.ancestor(of: pendingText, matching: find.byType(Container)).first,
    );
    final decoration = pendingContainer.decoration! as BoxDecoration;
    expect(decoration.color, const Color(0xFFEEEDFD));
    expect(decoration.border!.top.color, const Color(0xFF6366F1));
    expect(find.text('Assigned'), findsOneWidget);
    expect(find.text('In Progress'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('Cancelled'), findsOneWidget);
  });

  testWidgets('empty state names the selected filter and explains the queue', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AssignmentEmptyState(filter: AssignmentStatus.cancelled),
        ),
      ),
    );
    expect(find.text('No Cancelled assignments'), findsOneWidget);
    expect(
      find.text('Assignments with this status will show up here.'),
      findsOneWidget,
    );
  });

  testWidgets('relative timestamp refreshes and its timer is disposed', (
    tester,
  ) async {
    final start = DateTime(2026, 12, 21, 12);
    var now = start;
    final assignedAt = start.subtract(const Duration(seconds: 55));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AssignmentRelativeTime(value: assignedAt, now: () => now),
        ),
      ),
    );
    expect(find.text('Just now'), findsOneWidget);
    now = start.add(const Duration(minutes: 1));
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('1 minute ago'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(minutes: 2));
    expect(tester.takeException(), isNull);
  });

  test(
    'filters follow shared changes and approval resolves the report',
    () async {
      final repo = repository();
      final cubit = OpsAssignmentsCubit(repo, mockActionDelay: Duration.zero)
        ..load();
      addTearDown(cubit.close);
      for (final status in OpsAssignmentsView.filters) {
        cubit.selectFilter(status);
        final state = cubit.state as OpsAssignmentsReady;
        expect(
          state.visible.every(
            (item) => status == null || item.status == status,
          ),
          isTrue,
        );
        expect(
          state.visible,
          hasLength(
            repo
                .assignments(
                  status: status,
                  operationsManagerId: state.managerId,
                )
                .length,
          ),
        );
      }
      cubit.selectFilter(AssignmentStatus.pendingReview);
      expect(
        await cubit.review(
          'assignment-pending-review',
          'proof-pending',
          approve: true,
        ),
        isTrue,
      );
      expect(
        repo.assignmentById('assignment-pending-review')!.status,
        AssignmentStatus.completed,
      );
      expect(
        repo.reportById('report-pending-review')!.status,
        ReportStatus.resolved,
      );
      expect(
        repo.proofById('proof-pending')!.reviewStatus,
        ProofReviewStatus.approved,
      );
      expect(repo.proofById('proof-pending')!.reviewNotes, isNull);
      expect((cubit.state as OpsAssignmentsReady).visible, isEmpty);
    },
  );

  test(
    'cancel reroutes or leaves all data unchanged when no backup exists',
    () async {
      final repo = repository();
      final cubit = OpsAssignmentsCubit(repo, mockActionDelay: Duration.zero)
        ..load();
      addTearDown(cubit.close);
      final assignmentCount = repo.assignments().length;
      expect(await cubit.cancel('assignment-assigned'), isTrue);
      expect(repo.assignments(), hasLength(assignmentCount + 1));
      expect(
        repo.assignmentById('assignment-assigned')!.status,
        AssignmentStatus.cancelled,
      );
      expect(
        repo.reportById('report-assigned')!.location.areaId,
        'area-backup',
      );
      expect(repo.reportById('report-assigned')!.status, ReportStatus.assigned);
      final replacement = repo
          .assignments()
          .where((item) => item.reportId == 'report-assigned')
          .singleWhere((item) => item.status == AssignmentStatus.assigned);
      expect(replacement.teamId, 'team-b');
      expect(replacement.operationsManager.id, 'user-ops-manager-b');

      final noBackup = repository(backup: false);
      final other = OpsAssignmentsCubit(
        noBackup,
        mockActionDelay: Duration.zero,
      )..load();
      addTearDown(other.close);
      final before = noBackup.state;
      expect(await other.cancel('assignment-assigned'), isFalse);
      expect(noBackup.state, same(before));
      expect((other.state as OpsAssignmentsReady).error, noSecondTeamMessage);
    },
  );

  test(
    'replacement assignment is shared with the paired backup manager',
    () async {
      final repo = repository();
      final originalManager = OpsAssignmentsCubit(
        repo,
        operationsManagerId: 'user-ops-manager',
        mockActionDelay: Duration.zero,
      )..load();
      final backupManager = OpsAssignmentsCubit(
        repo,
        operationsManagerId: 'user-ops-manager-b',
        mockActionDelay: Duration.zero,
      )..load();
      addTearDown(originalManager.close);
      addTearDown(backupManager.close);

      expect(await originalManager.cancel('assignment-assigned'), isTrue);
      await pumpEventQueue();
      final oldState = originalManager.state as OpsAssignmentsReady;
      final newState = backupManager.state as OpsAssignmentsReady;
      expect(
        oldState.assignments
            .singleWhere((item) => item.id == 'assignment-assigned')
            .status,
        AssignmentStatus.cancelled,
      );
      expect(
        newState.assignments.where(
          (item) =>
              item.reportId == 'report-assigned' &&
              item.status == AssignmentStatus.assigned,
        ),
        hasLength(1),
      );
      expect(await originalManager.cancel('assignment-assigned'), isFalse);
      expect(
        repo.assignments().where((item) => item.reportId == 'report-assigned'),
        hasLength(2),
      );
    },
  );

  test(
    'completed and cancelled assignments reject direct cubit actions',
    () async {
      final repo = repository();
      final cubit = OpsAssignmentsCubit(repo, mockActionDelay: Duration.zero)
        ..load();
      addTearDown(cubit.close);
      final before = repo.state;

      expect(await cubit.cancel('assignment-completed'), isFalse);
      expect(await cubit.cancel('assignment-cancelled'), isFalse);
      expect(
        await cubit.review(
          'assignment-completed',
          'proof-approved',
          approve: true,
        ),
        isFalse,
      );
      expect(repo.state, same(before));
    },
  );

  test('list failure is visible and retry loads the assignments', () async {
    final repo = _FailOnceAssignmentsRepository();
    addTearDown(repo.dispose);
    final cubit = OpsAssignmentsCubit(repo, mockActionDelay: Duration.zero);
    addTearDown(cubit.close);

    cubit.load();
    expect(cubit.state, isA<OpsAssignmentsFailure>());
    cubit.load();
    expect(cubit.state, isA<OpsAssignmentsReady>());
    expect((cubit.state as OpsAssignmentsReady).assignments, isNotEmpty);
  });

  test('retry may successfully load an empty queue', () async {
    final seed = SharedAssignmentMockDataSource.seeded();
    final repo = _FailOnceAssignmentsRepository(
      SharedAssignmentMockDataSource(
        areas: seed.areas,
        teams: seed.teams,
        cleaners: seed.cleaners,
        managers: seed.managers,
        reports: seed.reports,
        assignments: const [],
        proofs: seed.proofs,
        activeCompanyIds: const ['company-cleanops'],
      ),
    );
    addTearDown(repo.dispose);
    final cubit = OpsAssignmentsCubit(repo, mockActionDelay: Duration.zero);
    addTearDown(cubit.close);

    cubit.load();
    expect(cubit.state, isA<OpsAssignmentsFailure>());
    cubit.load();
    expect(cubit.state, isA<OpsAssignmentsReady>());
    expect((cubit.state as OpsAssignmentsReady).visible, isEmpty);
  });

  testWidgets('list failure Retry button renders the loaded queue', (
    tester,
  ) async {
    final repo = _FailOnceAssignmentsRepository();
    addTearDown(repo.dispose);
    await tester.pumpWidget(
      MaterialApp(home: OpsAssignmentsView(repository: repo)),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Assignments could not be loaded. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(
      find.text('Assignments could not be loaded. Please try again.'),
      findsNothing,
    );
    expect(find.text('Nasr City, Block 12'), findsOneWidget);
  });

  testWidgets('empty list shows an empty state for every selected filter', (
    tester,
  ) async {
    final seed = SharedAssignmentMockDataSource.seeded();
    final repo = SharedAssignmentRepository(
      SharedAssignmentMockDataSource(
        areas: seed.areas,
        teams: seed.teams,
        cleaners: seed.cleaners,
        managers: seed.managers,
        reports: seed.reports,
        assignments: const [],
        proofs: seed.proofs,
        activeCompanyIds: const ['company-cleanops'],
      ),
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(
      MaterialApp(home: OpsAssignmentsView(repository: repo)),
    );
    await tester.pumpAndSettle();
    expect(find.text('No assignments yet'), findsOneWidget);

    for (final status
        in OpsAssignmentsView.filters.whereType<AssignmentStatus>()) {
      final label = status.displayLabel;
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, label));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, label));
      await tester.pumpAndSettle();
      expect(find.text('No $label assignments'), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  test('rejection requires notes and preserves the proof history', () async {
    final repo = repository();
    final cubit = OpsAssignmentsCubit(repo, mockActionDelay: Duration.zero)
      ..load();
    addTearDown(cubit.close);
    final before = repo.state;
    expect(
      await cubit.review(
        'assignment-pending-review',
        'proof-pending',
        approve: false,
        rejectionReason: '  ',
      ),
      isFalse,
    );
    expect(repo.state, same(before));
    expect(
      await cubit.review(
        'assignment-pending-review',
        'proof-pending',
        approve: false,
        rejectionReason: 'Sweep gate',
      ),
      isTrue,
    );
    expect(repo.proofById('proof-pending')!.rejectionReason, 'Sweep gate');
    expect(repo.proofById('proof-pending')!.reviewNotes, isNull);
    expect(
      repo.proofById('proof-pending')!.reviewStatus,
      ProofReviewStatus.rejected,
    );
    expect(
      repo.assignmentById('assignment-pending-review')!.status,
      AssignmentStatus.inProgress,
    );
    expect(
      repo.reportById('report-pending-review')!.status,
      ReportStatus.inProgress,
    );
    expect(
      await cubit.review(
        'assignment-pending-review',
        'proof-pending',
        approve: true,
      ),
      isFalse,
    );
  });

  test('a running proof review cannot be submitted twice', () async {
    final repo = repository();
    final cubit = OpsAssignmentsCubit(
      repo,
      mockActionDelay: const Duration(milliseconds: 20),
    )..load();
    addTearDown(cubit.close);
    final changes = <SharedAssignmentState>[];
    final subscription = repo.stateChanges.listen(changes.add);
    addTearDown(subscription.cancel);

    final first = cubit.review(
      'assignment-pending-review',
      'proof-pending',
      approve: true,
    );
    final duplicate = await cubit.review(
      'assignment-pending-review',
      'proof-pending',
      approve: true,
    );

    expect(duplicate, isFalse);
    expect(await first, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(changes, hasLength(1));
    expect(
      repo.proofById('proof-pending')!.reviewStatus,
      ProofReviewStatus.approved,
    );
  });

  test('a running rejection cannot be submitted twice', () async {
    final repo = repository();
    final cubit = OpsAssignmentsCubit(
      repo,
      mockActionDelay: const Duration(milliseconds: 20),
    )..load();
    addTearDown(cubit.close);
    final changes = <SharedAssignmentState>[];
    final subscription = repo.stateChanges.listen(changes.add);
    addTearDown(subscription.cancel);

    final first = cubit.review(
      'assignment-pending-review',
      'proof-pending',
      approve: false,
      rejectionReason: 'Sweep the gate',
    );
    final duplicate = await cubit.review(
      'assignment-pending-review',
      'proof-pending',
      approve: false,
      rejectionReason: 'Sweep the gate again',
    );

    expect(duplicate, isFalse);
    expect(await first, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(changes, hasLength(1));
    expect(repo.proofById('proof-pending')!.rejectionReason, 'Sweep the gate');
  });

  testWidgets('completed and cancelled detail states expose no actions', (
    tester,
  ) async {
    final repo = repository();
    await tester.pumpWidget(
      MaterialApp(home: OpsAssignmentsView(repository: repo)),
    );
    await tester.pumpAndSettle();

    for (final entry in <(String, String)>[
      ('Completed', 'Makram Ebeid St, Block 9'),
      ('Cancelled', 'El-Tahrir Side Street, Block 2'),
    ]) {
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, entry.$1));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, entry.$1));
      await tester.pumpAndSettle();
      await tester.tap(find.text(entry.$2));
      await tester.pumpAndSettle();
      expect(find.text('Assignment Details'), findsOneWidget);
      expect(find.text('Cancel & Re-route'), findsNothing);
      expect(find.text('Proof Review'), findsNothing);
      expect(find.text('Approve Cleanup'), findsNothing);
      expect(find.text('Reject & Rework'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('approve failure keeps review notes and allows a retry', (
    tester,
  ) async {
    final repo = _FailOnceReviewRepository(ProofReviewStatus.approved);
    addTearDown(repo.dispose);
    await tester.pumpWidget(
      MaterialApp(home: OpsAssignmentsView(repository: repo)),
    );
    await _openPendingProofReview(tester);
    await tester.ensureVisible(find.text('Approve Cleanup'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Keep these notes');
    await tester.tap(find.text('Approve Cleanup'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
    await tester.pumpAndSettle();

    expect(
      find.text('The operation could not be completed. Please try again.'),
      findsOneWidget,
    );
    expect(find.byType(AssignmentDetailView), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Keep these notes',
    );
    expect(
      repo.proofById('proof-pending')!.reviewStatus,
      ProofReviewStatus.pending,
    );
    expect(
      repo.assignmentById('assignment-pending-review')!.status,
      AssignmentStatus.pendingReview,
    );

    await tester.tap(find.text('Approve Cleanup'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
    await tester.pumpAndSettle();
    expect(repo.proofById('proof-pending')!.reviewNotes, 'Keep these notes');
    expect(
      repo.proofById('proof-pending')!.reviewStatus,
      ProofReviewStatus.approved,
    );
  });

  testWidgets('reject failure keeps the sheet and reason for retry', (
    tester,
  ) async {
    final repo = _FailOnceReviewRepository(ProofReviewStatus.rejected);
    addTearDown(repo.dispose);
    await tester.pumpWidget(
      MaterialApp(home: OpsAssignmentsView(repository: repo)),
    );
    await _openPendingProofReview(tester);
    await tester.ensureVisible(find.text('Reject & Rework').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reject & Rework').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Leave no litter');
    await tester.tap(find.widgetWithText(FilledButton, 'Reject & Rework'));
    await tester.pumpAndSettle();

    expect(
      find.text('The operation could not be completed. Please try again.'),
      findsOneWidget,
    );
    expect(find.byType(RejectProofSheet), findsOneWidget);
    expect(
      tester.widget<TextFormField>(find.byType(TextFormField)).controller!.text,
      'Leave no litter',
    );
    expect(
      repo.proofById('proof-pending')!.reviewStatus,
      ProofReviewStatus.pending,
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Reject & Rework'));
    await tester.pumpAndSettle();
    final proof = repo.proofById('proof-pending')!;
    expect(proof.rejectionReason, 'Leave no litter');
    expect(proof.reviewNotes, isNull);
    expect(find.byType(RejectProofSheet), findsNothing);
    expect(find.text('Rework required · Leave no litter'), findsOneWidget);
  });

  testWidgets(
    'missing proof submitter uses the explicit unavailable fallback',
    (tester) async {
      final seed = SharedAssignmentMockDataSource.seeded();
      final repo = SharedAssignmentRepository(
        SharedAssignmentMockDataSource(
          areas: seed.areas,
          teams: seed.teams,
          cleaners: seed.cleaners.where(
            (cleaner) => cleaner.id != 'user-cleaner-1',
          ),
          managers: seed.managers,
          reports: seed.reports,
          assignments: seed.assignments,
          proofs: seed.proofs,
          activeCompanyIds: const ['company-cleanops'],
        ),
      );
      addTearDown(repo.dispose);
      await tester.pumpWidget(
        MaterialApp(home: OpsAssignmentsView(repository: repo)),
      );
      await _openPendingProofReview(tester);

      expect(find.text('Field crew member unavailable'), findsOneWidget);
      expect(find.text('Cancel & Re-route'), findsNothing);
      expect(find.text('Approve Cleanup'), findsOneWidget);
    },
  );

  testWidgets(
    'proof review validates rejection and opens local photo fullscreen',
    (tester) async {
      final repo = repository();
      await tester.pumpWidget(
        MaterialApp(home: OpsAssignmentsView(repository: repo)),
      );
      expect(find.bySemanticsLabel('Loading assignments'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AssignmentLoadingState),
          matching: find.byType(Container),
        ),
        findsNWidgets(5),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Pending Review'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Al-Nasr Rd, near metro'));
      await tester.pumpAndSettle();
      expect(find.text('Cancel & Re-route'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('BEFORE'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('AFTER'), findsOneWidget);
      expect(find.text('Submitted By'), findsOneWidget);
      expect(find.text('Ahmed Ali'), findsOneWidget);
      expect(find.text('Team Member · Team A'), findsOneWidget);
      expect(find.text('Crew completion notes'), findsOneWidget);
      expect(
        find.text('Bin emptied and the nearby litter collected.'),
        findsOneWidget,
      );
      expect(find.textContaining('Submitted · '), findsOneWidget);
      expect(find.text('Review notes (optional)'), findsOneWidget);
      expect(find.text('Approve Cleanup'), findsOneWidget);
      final previews = find.descendant(
        of: find.byType(ProofPhoto),
        matching: find.byType(CitizenImage),
      );
      expect(previews, findsNWidgets(2));
      for (final image in tester.widgetList<CitizenImage>(previews)) {
        expect(image.fit, BoxFit.contain);
      }
      expect(
        find.text(
          'Mock preview · Images are illustrative, not verified cleanup evidence.',
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(find.byType(ProofPhoto).first);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(ProofPhoto).first,
          matching: find.byType(InkWell),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(find.text('BEFORE'), findsOneWidget);
      expect(
        tester
            .widget<InteractiveViewer>(find.byType(InteractiveViewer))
            .maxScale,
        4,
      );
      expect(
        tester
            .widget<CitizenImage>(
              find.descendant(
                of: find.byType(InteractiveViewer),
                matching: find.byType(CitizenImage),
              ),
            )
            .fit,
        BoxFit.contain,
      );
      await _pinchAndPan(tester);
      await tester.tap(find.byTooltip('Close photo'));
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsNothing);
      await tester.ensureVisible(find.byType(ProofPhoto).last);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(ProofPhoto).last,
          matching: find.byType(InkWell),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(find.text('AFTER'), findsOneWidget);
      expect(find.textContaining('Ahmed Ali · '), findsOneWidget);
      expect(find.text('Pinch to zoom · Tap to close'), findsOneWidget);
      expect(
        tester
            .widget<CitizenImage>(
              find.descendant(
                of: find.byType(InteractiveViewer),
                matching: find.byType(CitizenImage),
              ),
            )
            .fit,
        BoxFit.contain,
      );
      await _pinchAndPan(tester);
      await tester.tap(find.byType(GestureDetector).last);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Reject & Rework'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Reject & Rework').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reject & Rework'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Reject & Rework').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Reject & Rework'));
      await tester.pumpAndSettle();
      expect(find.text('A rejection reason is required'), findsOneWidget);
      expect(
        repo.proofById('proof-pending')!.reviewStatus,
        ProofReviewStatus.pending,
      );
      await tester.enterText(find.byType(TextFormField), '   ');
      await tester.ensureVisible(find.text('Reject & Rework').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reject & Rework').last);
      await tester.pumpAndSettle();
      expect(find.text('A rejection reason is required'), findsOneWidget);
      expect(
        repo.proofById('proof-pending')!.reviewStatus,
        ProofReviewStatus.pending,
      );
      await tester.enterText(find.byType(TextFormField), 'Clean the gate');
      await tester.tap(find.widgetWithText(FilledButton, 'Reject & Rework'));
      await tester.pumpAndSettle();
      expect(
        repo.proofById('proof-pending')!.rejectionReason,
        'Clean the gate',
      );
      expect(find.text('Rework required · Clean the gate'), findsOneWidget);
      expect(find.text('In Progress'), findsOneWidget);
      expect(find.text('Proof Review'), findsNothing);
      expect(find.text('Cancel & Re-route'), findsOneWidget);
    },
  );

  testWidgets('cancel confirmation surfaces no-coverage conflict', (
    tester,
  ) async {
    final repo = repository(backup: false);
    await tester.pumpWidget(
      MaterialApp(home: OpsAssignmentsView(repository: repo)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Assigned'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nasr City, Block 12'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel & Re-route'));
    await tester.pumpAndSettle();
    expect(find.text('Cancel & Re-route?'), findsOneWidget);
    expect(find.textContaining('re-routes the report to the next eligible'), findsOneWidget);
    await tester.tap(find.text('Keep Assignment'));
    await tester.pumpAndSettle();
    expect(
      repo.assignmentById('assignment-assigned')!.status,
      AssignmentStatus.assigned,
    );
    await tester.tap(find.text('Cancel & Re-route'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cancel & Re-route'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(noSecondTeamMessage),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(noSecondTeamMessage), findsOneWidget);
    expect(find.text('Update Conflict'), findsOneWidget);
    expect(
      repo.assignmentById('assignment-assigned')!.status,
      AssignmentStatus.assigned,
    );
  });

  testWidgets(
    'approval saves optional review notes and updates the shared report',
    (tester) async {
      final repo = repository();
      await tester.pumpWidget(
        MaterialApp(home: OpsAssignmentsView(repository: repo)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Pending Review'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Al-Nasr Rd, near metro'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Approve Cleanup'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Approve Cleanup'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        'Reviewed the cleanup and photos.',
      );
      await tester.tap(find.text('Approve Cleanup'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
      await tester.pump();
      expect(find.text('Approving…'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Approving…'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Reject & Rework'),
            )
            .onPressed,
        isNull,
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(
        repo.proofById('proof-pending')!.reviewStatus,
        ProofReviewStatus.approved,
      );
      expect(
        repo.proofById('proof-pending')!.reviewNotes,
        'Reviewed the cleanup and photos.',
      );
      expect(
        repo.reportById('report-pending-review')!.status,
        ReportStatus.resolved,
      );
      expect(find.text('Assignment Detail'), findsNothing);
      expect(find.text('Assignments'), findsOneWidget);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'All'))
            .selected,
        isTrue,
      );
      expect(find.text('Al-Nasr Rd, near metro'), findsOneWidget);
    },
  );

  testWidgets(
    'list header, empty, loading skeleton and detail summary match states',
    (tester) async {
      final repo = repository();
      await tester.pumpWidget(
        MaterialApp(home: OpsAssignmentsView(repository: repo)),
      );
      expect(find.text('Assignments'), findsOneWidget);
      expect(find.text('Nasr City — Team A'), findsOneWidget);
      expect(find.bySemanticsLabel('Loading assignments'), findsOneWidget);
      expect(find.byType(AssignmentRelativeTime), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('ASSIGNMENTS QUEUE'), findsNothing);
      final pendingCard = find
          .ancestor(
            of: find.text('Pending Review').last,
            matching: find.byType(Card),
          )
          .first;
      final photo = find.descendant(
        of: pendingCard,
        matching: find.byType(CitizenImage),
      );
      expect(tester.widget<CitizenImage>(photo).width, 64);
      expect(find.text('Review Proof'), findsOneWidget);

      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Cancelled'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Cancelled'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Cancelled'))
            .selected,
        isTrue,
      );
      expect(
        find.text('Initial dispatch later cancelled by Operations.'),
        findsOneWidget,
      );

      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Assigned'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Assigned'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nasr City, Block 12'));
      await tester.pumpAndSettle();
      expect(find.text('Assignment Details'), findsOneWidget);
      expect(find.text('Nasr City · NC-01'), findsOneWidget);
      expect(find.text('Not started yet'), findsOneWidget);
      expect(find.text('ASSIGNMENT'), findsOneWidget);
    },
  );

  testWidgets('Review Proof opens the matching pending review detail', (
    tester,
  ) async {
    final repo = repository();
    await tester.pumpWidget(
      MaterialApp(home: OpsAssignmentsView(repository: repo)),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Review Proof'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review Proof'));
    await tester.pumpAndSettle();
    final detail = tester.widget<AssignmentDetailView>(
      find.byType(AssignmentDetailView),
    );
    expect(detail.assignmentId, 'assignment-pending-review');
    expect(find.text('Proof Review'), findsOneWidget);
    expect(find.text('Ahmed Ali'), findsOneWidget);
  });

  testWidgets(
    'in progress detail shows started time and assignment instructions',
    (tester) async {
      final repo = repository();
      await tester.pumpWidget(
        MaterialApp(home: OpsAssignmentsView(repository: repo)),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.widgetWithText(ChoiceChip, 'In Progress'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'In Progress'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Makram Ebeid St, Block 3'));
      await tester.pumpAndSettle();
      expect(find.text('Assignment Details'), findsOneWidget);
      expect(find.text('Started at'), findsOneWidget);
      expect(find.text('Clear the blocked sidewalk.'), findsOneWidget);
      expect(find.text('Cancel & Re-route'), findsOneWidget);
    },
  );

  testWidgets('assignment list remains usable on narrow large-text viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = repository();
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
        child: MaterialApp(home: OpsAssignmentsView(repository: repo)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Assignments'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Review Proof'),
      180,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Review Proof'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'local AFTER opens fullscreen, remote https renders, and blank stays unavailable',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 160,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ProofPhoto(
                      source: 'assets/images/figma/citizen_report_nasr.png',
                      label: 'AFTER',
                    ),
                    ProofPhoto(
                      source: 'https://mock.cleanops.invalid/after.jpg',
                      label: 'REMOTE',
                    ),
                    ProofPhoto(source: '', label: 'EMPTY'),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('EMPTY photo unavailable'), findsOneWidget);
      expect(find.byType(CitizenImage), findsNWidgets(2));
      await tester.tap(find.byType(InkWell).first);
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
    },
  );
}
