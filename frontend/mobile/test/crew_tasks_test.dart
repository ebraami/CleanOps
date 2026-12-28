import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/citizen/new_report/data/services/photo_picker_service.dart';
import 'package:clean_ops/features/crew/tasks/presentation/cubit/crew_context.dart';
import 'package:clean_ops/features/crew/tasks/presentation/cubit/crew_task_detail_cubit.dart';
import 'package:clean_ops/features/crew/tasks/presentation/cubit/crew_task_detail_state.dart';
import 'package:clean_ops/features/crew/tasks/presentation/cubit/crew_task_queue_cubit.dart';
import 'package:clean_ops/features/crew/tasks/presentation/cubit/crew_task_queue_state.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/crew_task_detail_view.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/crew_task_queue_view.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/crew_photo_viewer.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/crew_task_queue_widgets.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/crew_task_card.dart';
import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/core/routing/auth_session_navigator.dart';
import 'package:clean_ops/core/widgets/clean_ops_map_picker.dart';
import 'package:clean_ops/shared/data/datasources/shared_assignment_mock_data_source.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:clean_ops/shared/domain/models/field_enums.dart';
import 'package:clean_ops/shared/domain/models/shared_assignment.dart';
import 'package:clean_ops/shared/domain/models/shared_cleaner.dart';
import 'package:clean_ops/shared/domain/models/shared_proof.dart';
import 'package:clean_ops/shared/domain/models/shared_team.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'test_session_helper.dart';
import 'dart:convert';
import 'dart:typed_data';

CitizenUserModel _user({
  String id = 'user-cleaner-1',
  String? teamId = 'team-a',
  String role = 'TEAM_MEMBER',
  String accountStatus = 'ACTIVE',
  String? companyId = 'company-cleanops',
}) => CitizenUserModel(
  id: id,
  fullName: 'Ahmed Ali',
  email: 'ahmed@example.test',
  authProvider: 'LOCAL',
  role: role,
  accountStatus: accountStatus,
  teamId: teamId,
  companyId: companyId,
);

SharedAssignmentRepository _repository() => SharedAssignmentRepository(
  SharedAssignmentMockDataSource.seeded(),
  clock: () => DateTime(2026, 12, 22, 10),
);

class _FakePhotoPicker implements PhotoPickerService {
  final List<PhotoSource> requestedSources = [];
  String? nextPath = '/tmp/crew-after.jpg';
  PhotoPickerFailure? nextFailure;

  @override
  Future<String?> pickPhoto(PhotoSource source) async {
    requestedSources.add(source);
    if (nextFailure != null) throw nextFailure!;
    return nextPath;
  }
}

class _FlakyRepository extends SharedAssignmentRepository {
  _FlakyRepository() : super(SharedAssignmentMockDataSource.seeded());
  bool failAssignments = true;
  bool inactiveCleaner = false;
  bool inactiveTeam = false;

  @override
  List<SharedAssignment> assignments({
    AssignmentStatus? status,
    String? teamId,
    String? operationsManagerId,
  }) {
    if (failAssignments) throw StateError('Fixture load failure');
    return super.assignments(
      status: status,
      teamId: teamId,
      operationsManagerId: operationsManagerId,
    );
  }

  @override
  List<SharedCleaner> cleaners({String? teamId}) {
    final values = super.cleaners(teamId: teamId);
    if (!inactiveCleaner) return values;
    return values
        .map(
          (cleaner) => cleaner.id == 'user-cleaner-1'
              ? cleaner.copyWith(accountStatus: 'INACTIVE')
              : cleaner,
        )
        .toList(growable: false);
  }

  @override
  SharedTeam? teamById(String id) {
    final team = super.teamById(id);
    return inactiveTeam && team?.id == 'team-a'
        ? team!.copyWith(active: false)
        : team;
  }
}

class _ProofSaveFailureDataSource extends SharedAssignmentMockDataSource {
  _ProofSaveFailureDataSource(SharedAssignmentMockDataSource fixture)
    : super(
        areas: fixture.areas,
        teams: fixture.teams,
        cleaners: fixture.cleaners,
        managers: fixture.managers,
        reports: fixture.reports,
        assignments: fixture.assignments,
        proofs: fixture.proofs,
        activeCompanyIds: const ['company-cleanops'],
      );

  bool failProofSave = true;

  @override
  void saveProof(SharedProof proof) {
    if (failProofSave) throw StateError('Mock proof store is unavailable');
    super.saveProof(proof);
  }
}

class _RefreshStateRepository extends SharedAssignmentRepository {
  _RefreshStateRepository() : super(SharedAssignmentMockDataSource.seeded());

  bool throwOnRead = false;
  bool returnMissing = false;
  bool returnOtherTeam = false;

  @override
  SharedAssignment? assignmentById(String id) {
    if (throwOnRead) throw StateError('Mock assignment read failed');
    if (returnMissing) return null;
    final assignment = super.assignmentById(id);
    if (returnOtherTeam && assignment != null) {
      return assignment.copyWith(teamId: 'team-b');
    }
    return assignment;
  }
}

class _ContextCountingRepository extends SharedAssignmentRepository {
  _ContextCountingRepository() : super(SharedAssignmentMockDataSource.seeded());

  int cleanerReads = 0;

  @override
  List<SharedCleaner> cleaners({String? teamId}) {
    cleanerReads++;
    return super.cleaners(teamId: teamId);
  }
}

class _TestTileProvider extends TileProvider {
  static final Uint8List _pixel = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  );
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(_pixel);
}

Future<void> _pumpDetail(
  WidgetTester tester, {
  required SharedAssignmentRepository repository,
  required String assignmentId,
  _FakePhotoPicker? picker,
  CitizenUserModel? user,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: CrewTaskDetailView(
        repository: repository,
        photoPickerService: picker ?? _FakePhotoPicker(),
        user: user ?? _user(),
        assignmentId: assignmentId,
        tileProvider: _TestTileProvider(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _scrollDetailTo(WidgetTester tester, Finder target) async {
  final scrollable = find
      .byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      )
      .first;
  await tester.scrollUntilVisible(target, 180, scrollable: scrollable);
  await tester.pump();
}

Future<void> _scrollQueueTo(WidgetTester tester, Finder target) async {
  final scrollable = find
      .byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      )
      .first;
  await tester.scrollUntilVisible(target, 180, scrollable: scrollable);
  await tester.pump();
}

Future<void> _revealQueueFilter(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.widgetWithText(ChoiceChip, label));
  await tester.pumpAndSettle();
}

void main() {
  group('Crew identity validation', () {
    test('requires exact active cleaner and matching active team', () {
      final repository = _repository();
      addTearDown(repository.dispose);

      expect(CrewContext.resolve(_user(), repository), isNotNull);
      expect(
        CrewContext.resolve(_user(id: 'unknown-user'), repository),
        isNull,
      );
      expect(CrewContext.resolve(_user(teamId: null), repository), isNull);
      expect(
        CrewContext.resolve(_user(role: 'OPERATIONS_MANAGER'), repository),
        isNull,
      );
      expect(
        CrewContext.resolve(
          _user(accountStatus: 'PENDING_APPROVAL'),
          repository,
        ),
        isNull,
      );
      expect(
        CrewContext.resolve(
          _user(id: 'user-cleaner-b', teamId: 'team-a'),
          repository,
        ),
        isNull,
      );
      final inactiveCleaner = _FlakyRepository()..inactiveCleaner = true;
      final inactiveTeam = _FlakyRepository()..inactiveTeam = true;
      addTearDown(inactiveCleaner.dispose);
      addTearDown(inactiveTeam.dispose);
      expect(CrewContext.resolve(_user(), inactiveCleaner), isNull);
      expect(CrewContext.resolve(_user(), inactiveTeam), isNull);
    });

    test('unmatched user receives no queue data or detail actions', () async {
      final repository = _repository();
      addTearDown(repository.dispose);
      final picker = _FakePhotoPicker();
      final queue = CrewTaskQueueCubit(
        repository: repository,
        user: _user(id: 'auth-id-without-cleaner'),
      );
      final detail = CrewTaskDetailCubit(
        repository: repository,
        photoPickerService: picker,
        user: _user(id: 'auth-id-without-cleaner'),
        assignmentId: 'assignment-assigned',
      );
      addTearDown(queue.close);
      addTearDown(detail.close);

      expect(queue.state.status, CrewQueueStatus.invalidCrewContext);
      expect(queue.state.tasks, isEmpty);
      expect(queue.state.message, contains('Crew account is not configured'));
      expect(detail.state.status, CrewDetailStatus.invalidCrewContext);
      expect(await detail.startCleanup(), isFalse);
      expect(await detail.submitProof(), isFalse);
      expect(picker.requestedSources, isEmpty);
      final noIdentity = CrewTaskQueueCubit(repository: repository, user: null);
      addTearDown(noIdentity.close);
      expect(noIdentity.state.status, CrewQueueStatus.invalidCrewContext);
    });
  });

  group('Crew task queue', () {
    test(
      'resolves CrewContext once for the lifetime of the queue Cubit',
      () async {
        final repository = _ContextCountingRepository();
        addTearDown(repository.dispose);
        final cubit = CrewTaskQueueCubit(repository: repository, user: _user());
        addTearDown(cubit.close);
        expect(repository.cleanerReads, 1);
        await Future<void>.delayed(Duration.zero);
        expect(repository.cleanerReads, 1);
      },
    );

    test(
      'loads only team assignments and computes counters for the team',
      () async {
        final repository = _repository();
        addTearDown(repository.dispose);
        final cubit = CrewTaskQueueCubit(repository: repository, user: _user());
        addTearDown(cubit.close);
        expect(cubit.state.status, CrewQueueStatus.loading);
        await Future<void>.delayed(Duration.zero);

        expect(cubit.state.status, CrewQueueStatus.loaded);
        expect(cubit.state.tasks, hasLength(6));
        expect(
          cubit.state.tasks.every((task) => task.teamId == 'team-a'),
          isTrue,
        );
        expect(cubit.state.count(AssignmentStatus.assigned), 1);
        expect(cubit.state.count(AssignmentStatus.inProgress), 2);
        expect(cubit.state.count(AssignmentStatus.pendingReview), 1);
      },
    );

    test(
      'all six filters select only their matching status and preserve selection',
      () async {
        final repository = _repository();
        addTearDown(repository.dispose);
        final cubit = CrewTaskQueueCubit(repository: repository, user: _user());
        addTearDown(cubit.close);
        await Future<void>.delayed(Duration.zero);

        cubit.selectFilter(AssignmentStatus.assigned);
        expect(
          cubit.state.visibleTasks.map((task) => task.status),
          everyElement(AssignmentStatus.assigned),
        );
        cubit.selectFilter(AssignmentStatus.inProgress);
        expect(cubit.state.visibleTasks, hasLength(2));
        cubit.selectFilter(AssignmentStatus.pendingReview);
        expect(cubit.state.visibleTasks.single.id, 'assignment-pending-review');
        cubit.selectFilter(AssignmentStatus.completed);
        expect(cubit.state.visibleTasks.single.id, 'assignment-completed');
        cubit.selectFilter(AssignmentStatus.cancelled);
        expect(cubit.state.visibleTasks.single.id, 'assignment-cancelled');
        cubit.selectFilter(null);
        expect(cubit.state.visibleTasks, hasLength(6));
      },
    );

    test(
      'repository changes refresh current queue without losing selected filter',
      () async {
        final repository = _repository();
        addTearDown(repository.dispose);
        final cubit = CrewTaskQueueCubit(repository: repository, user: _user());
        addTearDown(cubit.close);
        await Future<void>.delayed(Duration.zero);
        cubit.selectFilter(AssignmentStatus.inProgress);

        repository.startAssignment('assignment-assigned');
        await Future<void>.delayed(Duration.zero);

        expect(cubit.state.filter, AssignmentStatus.inProgress);
        expect(
          cubit.state.visibleTasks.map((task) => task.id),
          contains('assignment-assigned'),
        );
        expect(cubit.state.count(AssignmentStatus.assigned), 0);
      },
    );

    test(
      'team without tasks has empty state data, never another team tasks',
      () async {
        final repository = _repository();
        addTearDown(repository.dispose);
        final cubit = CrewTaskQueueCubit(
          repository: repository,
          user: _user(id: 'user-cleaner-b', teamId: 'team-b'),
        );
        addTearDown(cubit.close);
        await Future<void>.delayed(Duration.zero);

        expect(cubit.state.status, CrewQueueStatus.empty);
        expect(cubit.state.tasks, isEmpty);
        expect(cubit.state.visibleTasks, isEmpty);
        cubit.selectFilter(AssignmentStatus.cancelled);
        expect(cubit.state.status, CrewQueueStatus.empty);
        expect(cubit.state.isFilteredEmpty, isTrue);
      },
    );

    test('load failure retries to loaded queue', () async {
      final repository = _FlakyRepository();
      addTearDown(repository.dispose);
      final cubit = CrewTaskQueueCubit(repository: repository, user: _user());
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.status, CrewQueueStatus.error);

      repository.failAssignments = false;
      await cubit.load();
      expect(cubit.state.status, CrewQueueStatus.loaded);
      expect(cubit.state.tasks, hasLength(6));
    });
  });

  group('Crew task details and proof', () {
    test('starts an assigned task once and updates shared state', () async {
      final repository = _repository();
      addTearDown(repository.dispose);
      final cubit = CrewTaskDetailCubit(
        repository: repository,
        photoPickerService: _FakePhotoPicker(),
        user: _user(),
        assignmentId: 'assignment-assigned',
      );
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);

      final start = cubit.startCleanup();
      expect(cubit.state.phase, CrewDetailPhase.starting);
      final result = await start;
      expect(result, isTrue);
      expect(cubit.state.assignment?.status, AssignmentStatus.inProgress);
      expect(
        repository.assignmentById('assignment-assigned')?.startedAt,
        isNotNull,
      );
      expect(await cubit.startCleanup(), isFalse);
    });

    test('cannot open another team task or mutate final statuses', () async {
      final repository = _repository();
      addTearDown(repository.dispose);
      final picker = _FakePhotoPicker();
      final otherTeam = CrewTaskDetailCubit(
        repository: repository,
        photoPickerService: picker,
        user: _user(id: 'user-cleaner-b', teamId: 'team-b'),
        assignmentId: 'assignment-assigned',
      );
      final completed = CrewTaskDetailCubit(
        repository: repository,
        photoPickerService: picker,
        user: _user(),
        assignmentId: 'assignment-completed',
      );
      final cancelled = CrewTaskDetailCubit(
        repository: repository,
        photoPickerService: picker,
        user: _user(),
        assignmentId: 'assignment-cancelled',
      );
      addTearDown(otherTeam.close);
      addTearDown(completed.close);
      addTearDown(cancelled.close);
      await Future<void>.delayed(Duration.zero);

      expect(otherTeam.state.status, CrewDetailStatus.invalidTeamAccess);
      expect(completed.state.assignment?.status, AssignmentStatus.completed);
      expect(cancelled.state.assignment?.status, AssignmentStatus.cancelled);
      expect(await completed.startCleanup(), isFalse);
      expect(await completed.submitProof(), isFalse);
      expect(await cancelled.startCleanup(), isFalse);
      expect(await cancelled.submitProof(), isFalse);
      expect(picker.requestedSources, isEmpty);
    });

    test(
      'missing task, Pending Review and final states expose no Crew actions',
      () async {
        final repository = _repository();
        addTearDown(repository.dispose);
        final picker = _FakePhotoPicker();
        final missing = CrewTaskDetailCubit(
          repository: repository,
          photoPickerService: picker,
          user: _user(),
          assignmentId: 'missing-assignment',
        );
        final pending = CrewTaskDetailCubit(
          repository: repository,
          photoPickerService: picker,
          user: _user(),
          assignmentId: 'assignment-pending-review',
        );
        addTearDown(missing.close);
        addTearDown(pending.close);
        await Future<void>.delayed(Duration.zero);

        expect(missing.state.status, CrewDetailStatus.notFound);
        expect(pending.state.phase, CrewDetailPhase.pendingReview);
        expect(await pending.startCleanup(), isFalse);
        expect(await pending.pickPhoto(PhotoSource.camera), isFalse);
        expect(await pending.submitProof(), isFalse);
        expect(picker.requestedSources, isEmpty);
      },
    );

    test(
      'camera and gallery use actual picker API; cancel preserves prior selection',
      () async {
        final repository = _repository();
        addTearDown(repository.dispose);
        final picker = _FakePhotoPicker();
        final cubit = CrewTaskDetailCubit(
          repository: repository,
          photoPickerService: picker,
          user: _user(),
          assignmentId: 'assignment-in-progress',
        );
        addTearDown(cubit.close);
        await Future<void>.delayed(Duration.zero);

        expect(await cubit.pickPhoto(PhotoSource.camera), isTrue);
        expect(cubit.state.selectedPhotoPath, '/tmp/crew-after.jpg');
        picker.nextPath = null;
        expect(await cubit.pickPhoto(PhotoSource.gallery), isFalse);
        expect(picker.requestedSources, [
          PhotoSource.camera,
          PhotoSource.gallery,
        ]);
        expect(cubit.state.selectedPhotoPath, '/tmp/crew-after.jpg');
        cubit.retake();
        expect(cubit.state.selectedPhotoPath, isNull);
      },
    );

    test('picker failure is shown and can be retried', () async {
      final repository = _repository();
      addTearDown(repository.dispose);
      final picker = _FakePhotoPicker()
        ..nextFailure = const PhotoPickerFailure('Gallery permission denied.');
      final cubit = CrewTaskDetailCubit(
        repository: repository,
        photoPickerService: picker,
        user: _user(),
        assignmentId: 'assignment-in-progress',
      );
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);

      expect(await cubit.pickPhoto(PhotoSource.gallery), isFalse);
      expect(cubit.state.pickerError, 'Gallery permission denied.');
      picker.nextFailure = null;
      expect(await cubit.pickPhoto(PhotoSource.gallery), isTrue);
      expect(cubit.state.pickerError, isNull);
    });

    test(
      'submission needs a photo, stores local proof and optional notes, then locks',
      () async {
        final repository = _repository();
        addTearDown(repository.dispose);
        final picker = _FakePhotoPicker();
        final cubit = CrewTaskDetailCubit(
          repository: repository,
          photoPickerService: picker,
          user: _user(),
          assignmentId: 'assignment-in-progress',
        );
        addTearDown(cubit.close);
        await Future<void>.delayed(Duration.zero);

        expect(await cubit.submitProof(), isFalse);
        cubit.updateCompletionNotes('Sweep the full sidewalk.');
        await cubit.pickPhoto(PhotoSource.camera);
        final submitted = await cubit.submitProof();
        expect(submitted, isTrue);
        expect(cubit.state.assignment?.status, AssignmentStatus.pendingReview);
        expect(cubit.state.latestProof?.photoUrl, '/tmp/crew-after.jpg');
        expect(cubit.state.latestProof?.submittedById, 'user-cleaner-1');
        expect(
          cubit.state.latestProof?.completionNotes,
          'Sweep the full sidewalk.',
        );
        expect(await cubit.submitProof(), isFalse);
      },
    );

    test(
      'submit repository failure keeps local proof inputs and can retry',
      () async {
        final source = _ProofSaveFailureDataSource(
          SharedAssignmentMockDataSource.seeded(),
        );
        final repository = SharedAssignmentRepository(source);
        addTearDown(repository.dispose);
        final picker = _FakePhotoPicker();
        final cubit = CrewTaskDetailCubit(
          repository: repository,
          photoPickerService: picker,
          user: _user(),
          assignmentId: 'assignment-in-progress',
        );
        addTearDown(cubit.close);
        await Future<void>.delayed(Duration.zero);

        cubit.updateCompletionNotes('Keep the cleanup notes for retry.');
        await cubit.pickPhoto(PhotoSource.gallery);
        final failed = await cubit.submitProof();

        expect(failed, isFalse);
        expect(cubit.state.action, isNull);
        expect(cubit.state.selectedPhotoPath, '/tmp/crew-after.jpg');
        expect(
          cubit.state.completionNotes,
          'Keep the cleanup notes for retry.',
        );
        expect(cubit.state.assignment?.status, AssignmentStatus.inProgress);
        expect(cubit.state.message, contains('could not be submitted'));
        expect(
          repository.proofs(assignmentId: 'assignment-in-progress'),
          isEmpty,
        );
        expect(
          repository.assignmentById('assignment-in-progress')?.status,
          AssignmentStatus.inProgress,
        );

        source.failProofSave = false;
        final retried = await cubit.submitProof();
        expect(retried, isTrue);
        expect(cubit.state.action, isNull);
        expect(cubit.state.assignment?.status, AssignmentStatus.pendingReview);
        expect(
          repository.proofs(assignmentId: 'assignment-in-progress'),
          hasLength(1),
        );
        expect(
          cubit.state.latestProof?.completionNotes,
          cubit.state.completionNotes,
        );
      },
    );

    test(
      'error, missing, and cross-team refreshes clear previous task data',
      () async {
        for (final mode in ['error', 'missing', 'other team']) {
          final repository = _RefreshStateRepository();
          addTearDown(repository.dispose);
          final picker = _FakePhotoPicker();
          final cubit = CrewTaskDetailCubit(
            repository: repository,
            photoPickerService: picker,
            user: _user(id: 'user-cleaner-3'),
            assignmentId: 'assignment-rework',
          );
          addTearDown(cubit.close);
          await Future<void>.delayed(Duration.zero);
          expect(cubit.state.assignment, isNotNull);
          expect(cubit.state.area, isNotNull);
          expect(cubit.state.proofs, isNotEmpty);
          cubit.updateCompletionNotes('Previous task-specific note.');
          await cubit.pickPhoto(PhotoSource.camera);
          expect(cubit.state.selectedPhotoPath, isNotNull);
          expect(cubit.state.completionNotes, isNotEmpty);

          if (mode == 'error') repository.throwOnRead = true;
          if (mode == 'missing') repository.returnMissing = true;
          if (mode == 'other team') repository.returnOtherTeam = true;
          await cubit.load();

          expect(cubit.state.context?.user.id, 'user-cleaner-3');
          expect(cubit.state.assignment, isNull);
          expect(cubit.state.area, isNull);
          expect(cubit.state.proofs, isEmpty);
          expect(cubit.state.selectedPhotoPath, isNull);
          expect(cubit.state.completionNotes, isEmpty);
          expect(cubit.state.action, isNull);
          expect(cubit.state.message, isNotEmpty);
          expect(
            cubit.state.status,
            mode == 'error'
                ? CrewDetailStatus.error
                : mode == 'missing'
                ? CrewDetailStatus.notFound
                : CrewDetailStatus.invalidTeamAccess,
          );
        }
      },
    );

    test(
      'rework displays Operations rejection reason and accepts a new proof',
      () async {
        final repository = _repository();
        addTearDown(repository.dispose);
        final picker = _FakePhotoPicker();
        final cubit = CrewTaskDetailCubit(
          repository: repository,
          photoPickerService: picker,
          user: _user(id: 'user-cleaner-3'),
          assignmentId: 'assignment-rework',
        );
        addTearDown(cubit.close);
        await Future<void>.delayed(Duration.zero);

        expect(cubit.state.assignment?.status, AssignmentStatus.inProgress);
        expect(
          cubit.state.latestProof?.rejectionReason,
          'Please collect the litter left near the gate.',
        );
        await cubit.pickPhoto(PhotoSource.gallery);
        expect(await cubit.submitProof(), isTrue);
        expect(cubit.state.assignment?.status, AssignmentStatus.pendingReview);
        expect(
          cubit.state.latestProof?.reviewStatus,
          ProofReviewStatus.pending,
        );
        expect(cubit.state.latestProof?.rejectionReason, isNull);
      },
    );
  });

  group('Crew task widget states', () {
    testWidgets('queue renders loading, loaded counters, filters, and tasks', (
      tester,
    ) async {
      final repository = _repository();
      addTearDown(repository.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: CrewTaskQueueView(repository: repository, user: _user()),
        ),
      );
      expect(find.byType(CrewTaskLoading), findsOneWidget);
      await tester.pumpAndSettle();

      expect(find.text('Assigned'), findsOneWidget);
      expect(find.text('In Progress'), findsWidgets);
      expect(find.text('Pending Review'), findsWidgets);
      expect(find.widgetWithText(ChoiceChip, 'ASSIGNED'), findsOneWidget);
      final teamTasks = repository.assignments(teamId: 'team-a');
      expect(teamTasks, hasLength(6));
      for (final task in teamTasks) {
        final address =
            task.report.location.addressText ?? task.report.location.areaName;
        await _scrollQueueTo(tester, find.text(address));
        expect(find.text(address), findsOneWidget);
      }
    });

    testWidgets('queue renders Empty and filtered empty states', (
      tester,
    ) async {
      final repository = _repository();
      addTearDown(repository.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: CrewTaskQueueView(
            repository: repository,
            user: _user(id: 'user-cleaner-b', teamId: 'team-b'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('No cleanup assignments in your queue right now.'),
        findsOneWidget,
      );
      await _revealQueueFilter(tester, 'CANCELLED');
      await tester.tap(find.widgetWithText(ChoiceChip, 'CANCELLED'));
      await tester.pumpAndSettle();
      expect(
        find.text('No cleanup assignments in your queue right now.'),
        findsOneWidget,
      );
    });

    testWidgets('queue renders Error and Retry reloads task data', (
      tester,
    ) async {
      final repository = _FlakyRepository();
      addTearDown(repository.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: CrewTaskQueueView(repository: repository, user: _user()),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Tasks could not be loaded. Please try again.'),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);

      repository.failAssignments = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      final teamTasks = repository.assignments(teamId: 'team-a');
      expect(teamTasks, hasLength(6));
      for (final task in teamTasks) {
        final address =
            task.report.location.addressText ?? task.report.location.areaName;
        await _scrollQueueTo(tester, find.text(address));
        expect(find.text(address), findsOneWidget);
      }
    });

    testWidgets('invalid crew context exposes no task cards or actions', (
      tester,
    ) async {
      final repository = _repository();
      addTearDown(repository.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: CrewTaskQueueView(
            repository: repository,
            user: _user(id: 'unmapped-team-member'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Crew account is not configured'), findsOneWidget);
      expect(find.byType(CrewTaskCard), findsNothing);
      expect(find.text('Start Cleanup'), findsNothing);
      expect(find.text('Submit Cleanup Proof'), findsNothing);
    });

    testWidgets('ASSIGNED detail exposes Start Cleanup', (tester) async {
      final repository = _repository();
      addTearDown(repository.dispose);
      await _pumpDetail(
        tester,
        repository: repository,
        assignmentId: 'assignment-assigned',
      );
      await _scrollDetailTo(tester, find.text('Start Cleanup'));
      expect(find.text('Start Cleanup'), findsOneWidget);
    });

    testWidgets('IN_PROGRESS detail shows BEFORE and source actions', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final repository = _repository();
      addTearDown(repository.dispose);
      await _pumpDetail(
        tester,
        repository: repository,
        assignmentId: 'assignment-in-progress',
      );
      final beforePhoto = find.byType(CrewPhotoViewer);
      expect(beforePhoto, findsOneWidget);
      expect(tester.widget<CrewPhotoViewer>(beforePhoto).label, 'BEFORE');
      expect(
        find.bySemanticsLabel(RegExp(r'BEFORE\s+cleanup photo')),
        findsOneWidget,
      );
      await _scrollDetailTo(tester, find.text('Camera'));
      expect(find.text('AFTER photo'), findsOneWidget);
      expect(find.text('Camera'), findsOneWidget);
      expect(find.text('Gallery'), findsOneWidget);
      final submit = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Submit Cleanup Proof'),
      );
      expect(submit.onPressed, isNull);
      semantics.dispose();
    });

    testWidgets('REWORK_REQUIRED shows the exact rejection reason', (
      tester,
    ) async {
      final repository = _repository();
      addTearDown(repository.dispose);
      await _pumpDetail(
        tester,
        repository: repository,
        assignmentId: 'assignment-rework',
        user: _user(id: 'user-cleaner-3'),
      );
      await _scrollDetailTo(tester, find.text('Camera'));
      expect(find.text('Rework Required'), findsOneWidget);
      expect(
        find.text('Please collect the litter left near the gate.'),
        findsOneWidget,
      );
      expect(find.text('Camera'), findsOneWidget);
      expect(find.text('Gallery'), findsOneWidget);
    });

    testWidgets('PENDING_REVIEW shows proof and no editing controls', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final repository = _repository();
      addTearDown(repository.dispose);
      await _pumpDetail(
        tester,
        repository: repository,
        assignmentId: 'assignment-pending-review',
      );
      await _scrollDetailTo(
        tester,
        find.text('Awaiting Operations Manager review'),
      );
      expect(find.text('Awaiting Operations Manager review'), findsOneWidget);
      final photos = find.byType(CrewPhotoViewer);
      expect(photos, findsOneWidget);
      expect(tester.widget<CrewPhotoViewer>(photos.last).label, 'AFTER');
      expect(
        find.bySemanticsLabel(RegExp(r'AFTER\s+cleanup photo')),
        findsOneWidget,
      );
      expect(find.text('Camera'), findsNothing);
      expect(find.text('Gallery'), findsNothing);
      expect(find.text('Retake'), findsNothing);
      expect(find.text('Submit Cleanup Proof'), findsNothing);
      expect(find.text('Start Cleanup'), findsNothing);
      semantics.dispose();
    });

    testWidgets('COMPLETED displays proof and review as read-only', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final repository = _repository();
      addTearDown(repository.dispose);
      await _pumpDetail(
        tester,
        repository: repository,
        assignmentId: 'assignment-completed',
      );
      await _scrollDetailTo(tester, find.textContaining('Reviewed'));
      final photos = find.byType(CrewPhotoViewer);
      expect(photos, findsOneWidget);
      expect(tester.widget<CrewPhotoViewer>(photos.last).label, 'AFTER');
      expect(
        find.bySemanticsLabel(RegExp(r'AFTER\s+cleanup photo')),
        findsOneWidget,
      );
      expect(find.textContaining('Reviewed'), findsOneWidget);
      expect(find.text('Camera'), findsNothing);
      expect(find.text('Gallery'), findsNothing);
      expect(find.text('Retake'), findsNothing);
      expect(find.text('Submit Cleanup Proof'), findsNothing);
      semantics.dispose();
    });

    testWidgets('CANCELLED shows cancellation without mutable actions', (
      tester,
    ) async {
      final repository = _repository();
      addTearDown(repository.dispose);
      await _pumpDetail(
        tester,
        repository: repository,
        assignmentId: 'assignment-cancelled',
      );
      await _scrollDetailTo(tester, find.text('Cancelled by Operations'));
      expect(find.text('Cancelled by Operations'), findsOneWidget);
      expect(find.text('Start Cleanup'), findsNothing);
      expect(find.text('Camera'), findsNothing);
      expect(find.text('Gallery'), findsNothing);
      expect(find.text('Retake'), findsNothing);
      expect(find.text('Submit Cleanup Proof'), findsNothing);
    });

    testWidgets('Camera and Gallery buttons call their matching sources', (
      tester,
    ) async {
      final repository = _repository();
      addTearDown(repository.dispose);
      final picker = _FakePhotoPicker();
      await _pumpDetail(
        tester,
        repository: repository,
        assignmentId: 'assignment-in-progress',
        picker: picker,
      );
      await _scrollDetailTo(tester, find.text('Camera'));
      await tester.tap(find.text('Camera'));
      await tester.pumpAndSettle();
      expect(picker.requestedSources, [PhotoSource.camera]);
      expect(find.text('Retake'), findsOneWidget);

      await tester.tap(find.text('Retake'));
      await tester.pumpAndSettle();
      await _scrollDetailTo(tester, find.text('Gallery'));
      await tester.tap(find.text('Gallery'));
      await tester.pumpAndSettle();
      expect(picker.requestedSources, [
        PhotoSource.camera,
        PhotoSource.gallery,
      ]);
    });

    testWidgets(
      'Submit stays disabled without a photo and duplicate taps save once',
      (tester) async {
        final repository = _repository();
        addTearDown(repository.dispose);
        final picker = _FakePhotoPicker();
        await _pumpDetail(
          tester,
          repository: repository,
          assignmentId: 'assignment-in-progress',
          picker: picker,
        );
        await _scrollDetailTo(tester, find.text('Submit Cleanup Proof'));
        final submitFinder = find.widgetWithText(
          FilledButton,
          'Submit Cleanup Proof',
        );
        expect(tester.widget<FilledButton>(submitFinder).onPressed, isNull);

        await _scrollDetailTo(tester, find.text('Camera'));
        await tester.tap(find.text('Camera'));
        await tester.pumpAndSettle();
        await _scrollDetailTo(tester, submitFinder);
        final callback = tester.widget<FilledButton>(submitFinder).onPressed!;
        callback();
        callback();
        await tester.pumpAndSettle();
        expect(
          repository.proofs(assignmentId: 'assignment-in-progress'),
          hasLength(1),
        );
        expect(
          repository.assignmentById('assignment-in-progress')?.status,
          AssignmentStatus.pendingReview,
        );
      },
    );
  });

  group('Crew task widgets and navigation', () {
    testWidgets(
      'photo viewer keeps its requested height inside an unbounded ListView',
      (tester) async {
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ListView(
                children: [
                  CrewPhotoViewer(
                    source: 'assets/images/figma/citizen_report_nasr.png',
                    label: 'BEFORE',
                    height: 190,
                  ),
                  CrewPhotoViewer(
                    source: 'assets/images/figma/citizen_report_makram.png',
                    label: 'AFTER',
                    height: 122,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final photos = find.byType(CrewPhotoViewer);
        expect(photos, findsNWidgets(2));
        expect(tester.widget<CrewPhotoViewer>(photos.at(0)).label, 'BEFORE');
        expect(tester.getSize(photos.at(0)).height, 190);
        final beforeSemantic = find.bySemanticsLabel(
          RegExp(r'BEFORE\s+cleanup photo'),
        );
        expect(beforeSemantic, findsOneWidget);
        expect(tester.getSize(beforeSemantic).height, 190);
        expect(tester.widget<CrewPhotoViewer>(photos.at(1)).label, 'AFTER');
        expect(tester.getSize(photos.at(1)).height, 122);
        final afterSemantic = find.bySemanticsLabel(
          RegExp(r'AFTER\s+cleanup photo'),
        );
        expect(afterSemantic, findsOneWidget);
        expect(tester.getSize(afterSemantic).height, 122);
        semantics.dispose();
      },
    );

    testWidgets(
      'Crew route enters the real Router and preserves user identity',
      (tester) async {
        configureDependencies();
        final mockRepo = SharedAssignmentRepository(
          SharedAssignmentMockDataSource.seeded(),
        );
        await getIt.unregister<SharedAssignmentRepository>();
        getIt.registerSingleton<SharedAssignmentRepository>(mockRepo);
        addTearDown(() async {
          await getIt.reset();
          mockRepo.dispose();
        });

        final user = _user();
        final destination = AuthSessionNavigator.resolve(user);
        expect(destination.route, AppRouter.kCrewTasksView);

        addTearDown(installTestSessionToken());
        final router = AppRouter.router
          ..go(AppRouter.kCrewTasksView, extra: user);
        await tester.pumpWidget(MaterialApp.router(routerConfig: router));
        await tester.pumpAndSettle();
        final queue = tester.widget<CrewTaskQueueView>(
          find.byType(CrewTaskQueueView),
        );
        expect(identical(queue.user, user), isTrue);
        expect(find.byType(CrewTaskCard), findsWidgets);

        final firstTask = find.byType(CrewTaskCard).first;
        await tester.ensureVisible(firstTask);
        await tester.pumpAndSettle();
        final expectedAssignmentId = tester
            .widget<CrewTaskCard>(firstTask)
            .assignment
            .id;
        final firstTaskAddress = tester
            .widget<CrewTaskCard>(firstTask)
            .assignment
            .report
            .location
            .addressText!;
        final addressFinder = find.text(firstTaskAddress).first;
        await tester.ensureVisible(addressFinder);
        await tester.pumpAndSettle();
        final taskTapTarget = find.descendant(
          of: firstTask,
          matching: find.byType(InkWell),
        );
        await tester.tap(taskTapTarget);
        await tester.pumpAndSettle();
        expect(find.byType(CrewTaskDetailView), findsOneWidget);
        final details = tester.widget<CrewTaskDetailView>(
          find.byType(CrewTaskDetailView),
        );
        expect(details.assignmentId, expectedAssignmentId);
        expect(identical(details.user, user), isTrue);
      },
    );

    testWidgets(
      'unmapped TEAM_MEMBER route shows configured-account state only',
      (tester) async {
        configureDependencies();
        final mockRepo = SharedAssignmentRepository(
          SharedAssignmentMockDataSource.seeded(),
        );
        await getIt.unregister<SharedAssignmentRepository>();
        getIt.registerSingleton<SharedAssignmentRepository>(mockRepo);
        addTearDown(() async {
          await getIt.reset();
          mockRepo.dispose();
        });

        final user = _user(id: 'unmapped-team-member');
        addTearDown(installTestSessionToken());
        final router = AppRouter.router
          ..go(AppRouter.kCrewTasksView, extra: user);
        await tester.pumpWidget(MaterialApp.router(routerConfig: router));
        await tester.pumpAndSettle();

        expect(find.text('Crew account is not configured'), findsOneWidget);
        expect(find.byType(CrewTaskCard), findsNothing);
        expect(find.text('Start Cleanup'), findsNothing);
        expect(find.text('Submit Cleanup Proof'), findsNothing);
      },
    );

    testWidgets('detail back returns to the same filtered queue', (
      tester,
    ) async {
      final repository = _repository();
      addTearDown(repository.dispose);
      final user = _user();
      final router = GoRouter(
        initialLocation: '/crew/tasks',
        routes: [
          GoRoute(
            path: '/crew/tasks',
            builder: (context, state) =>
                CrewTaskQueueView(repository: repository, user: user),
            routes: [
              GoRoute(
                path: ':id',
                builder: (context, state) => CrewTaskDetailView(
                  repository: repository,
                  photoPickerService: _FakePhotoPicker(),
                  user: user,
                  assignmentId: state.pathParameters['id']!,
                  tileProvider: _TestTileProvider(),
                ),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      await _revealQueueFilter(tester, 'CANCELLED');
      await tester.tap(find.widgetWithText(ChoiceChip, 'CANCELLED'));
      await tester.pumpAndSettle();
      expect(find.text('El-Tahrir Side Street, Block 2'), findsOneWidget);
      await tester.tap(find.text('El-Tahrir Side Street, Block 2'));
      await tester.pumpAndSettle();
      await _scrollDetailTo(tester, find.text('Cancelled by Operations'));
      expect(find.text('Cancelled by Operations'), findsOneWidget);
      final map = tester.widget<CleanOpsMapPreview>(
        find.byType(CleanOpsMapPreview),
      );
      expect(map.latitude, closeTo(30.0567, 0.00001));
      expect(map.longitude, closeTo(31.3255, 0.00001));

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ChoiceChip, 'CANCELLED'), findsOneWidget);
      expect(find.text('El-Tahrir Side Street, Block 2'), findsOneWidget);
      expect(find.text('Nasr City, Block 12'), findsNothing);
    });

    testWidgets('before and after open independent fullscreen viewers', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                Expanded(
                  child: CrewPhotoViewer(
                    source: 'assets/images/figma/citizen_report_nasr.png',
                    label: 'BEFORE',
                    height: 100,
                  ),
                ),
                Expanded(
                  child: CrewPhotoViewer(
                    source: 'assets/images/figma/citizen_report_makram.png',
                    label: 'AFTER',
                    height: 100,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final beforeSemantic = find.bySemanticsLabel(
        RegExp(r'BEFORE\s+cleanup photo'),
      );
      final afterSemantic = find.bySemanticsLabel(
        RegExp(r'AFTER\s+cleanup photo'),
      );
      expect(beforeSemantic, findsOneWidget);
      expect(afterSemantic, findsOneWidget);
      await tester.tap(beforeSemantic);
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(
        find.descendant(of: find.byType(Dialog), matching: find.text('BEFORE')),
        findsOneWidget,
      );
      final viewerCenter = tester.getCenter(find.byType(InteractiveViewer));
      final interactiveViewer = find.byType(InteractiveViewer);
      final transform = find.descendant(
        of: interactiveViewer,
        matching: find.byType(Transform),
      );
      final transformBefore = tester
          .widget<Transform>(transform.first)
          .transform
          .clone();
      final firstPointer = await tester.createGesture(pointer: 1);
      final secondPointer = await tester.createGesture(pointer: 2);
      await firstPointer.down(viewerCenter - const Offset(20, 0));
      await secondPointer.down(viewerCenter + const Offset(20, 0));
      await tester.pump();
      await firstPointer.moveTo(viewerCenter - const Offset(42, 0));
      await secondPointer.moveTo(viewerCenter + const Offset(42, 0));
      await tester.pump();
      await firstPointer.up();
      await secondPointer.up();
      await tester.pumpAndSettle();
      await tester.drag(find.byType(InteractiveViewer), const Offset(35, 20));
      await tester.pumpAndSettle();
      final transformAfter = tester
          .widget<Transform>(transform.first)
          .transform;
      final scaleBefore = transformBefore.getMaxScaleOnAxis();
      final scaleAfter = transformAfter.getMaxScaleOnAxis();
      expect(scaleBefore, closeTo(1.0, 0.001));
      expect(scaleAfter, closeTo(2.1, 0.05));
      expect(
        transformAfter.entry(0, 3),
        isNot(closeTo(transformBefore.entry(0, 3), 0.001)),
      );
      expect(transformAfter.storage, isNot(equals(transformBefore.storage)));
      await tester.tap(find.byTooltip('Close image'));
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsNothing);

      await tester.tap(afterSemantic);
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(
        find.descendant(of: find.byType(Dialog), matching: find.text('AFTER')),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });
}
