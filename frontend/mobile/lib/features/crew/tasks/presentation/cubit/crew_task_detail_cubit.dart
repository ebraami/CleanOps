import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/citizen/new_report/data/services/photo_picker_service.dart';
import 'package:clean_ops/features/crew/tasks/presentation/cubit/crew_context.dart';
import 'package:clean_ops/features/crew/tasks/presentation/cubit/crew_task_detail_state.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:clean_ops/shared/domain/models/field_enums.dart';

class CrewTaskDetailCubit extends Cubit<CrewTaskDetailState> {
  factory CrewTaskDetailCubit({
    required SharedAssignmentRepository repository,
    required PhotoPickerService photoPickerService,
    required CitizenUserModel? user,
    required String assignmentId,
  }) {
    final context = repository.hasRemote
        ? null
        : CrewContext.resolve(user, repository);
    return CrewTaskDetailCubit._(
      repository: repository,
      photoPickerService: photoPickerService,
      initialUser: user,
      context: context,
      assignmentId: assignmentId,
    );
  }

  CrewTaskDetailCubit._({
    required SharedAssignmentRepository repository,
    required PhotoPickerService photoPickerService,
    required CitizenUserModel? initialUser,
    required CrewContext? context,
    required String assignmentId,
  }) : _repository = repository,
       _photoPickerService = photoPickerService,
       _initialUser = initialUser,
       _assignmentId = assignmentId,
       _context = context,
       super(
         CrewTaskDetailState(
           status: (!repository.hasRemote && context == null)
               ? CrewDetailStatus.invalidCrewContext
               : CrewDetailStatus.loading,
           context: context,
           message: (!repository.hasRemote && context == null)
               ? _unconfiguredMessage
               : null,
         ),
       ) {
    if (repository.hasRemote || _context != null) {
      _subscription = _repository.stateChanges.listen((_) => _refresh());
      unawaited(load());
    }
  }

  static const _unconfiguredMessage =
      'Crew account is not configured. This account is not linked to an active cleaner and valid team.';
  final SharedAssignmentRepository _repository;
  final PhotoPickerService _photoPickerService;
  final CitizenUserModel? _initialUser;
  final String _assignmentId;
  CrewContext? _context;
  StreamSubscription<Object?>? _subscription;

  Future<void> load() async {
    if (isClosed) return;
    if (!_repository.hasRemote && _context == null) return;

    emit(state.copyWith(status: CrewDetailStatus.loading, message: null));
    if (_repository.hasRemote) {
      try {
        await _repository.refreshFromRemote(
          currentUser: _repository.currentUser ?? _initialUser,
        );
      } catch (_) {
        if (!isClosed) {
          emit(
            state.copyWith(
              status: CrewDetailStatus.error,
              message: 'Task details could not be loaded. Please try again.',
            ),
          );
        }
        return;
      }
      if (isClosed) return;
      _context = CrewContext.resolve(
        _repository.currentUser ?? _initialUser,
        _repository,
      );
      if (_context == null) {
        emit(
          state.copyWith(
            status: CrewDetailStatus.invalidCrewContext,
            context: null,
            message: _unconfiguredMessage,
          ),
        );
        return;
      }
      _refresh();
      return;
    }

    await Future<void>.delayed(Duration.zero);
    if (!isClosed) _refresh();
  }

  Future<bool> startCleanup() async {
    final assignment = state.assignment;
    final ctx = _context;
    if (isClosed ||
        ctx == null ||
        assignment == null ||
        assignment.teamId != ctx.team.id ||
        assignment.status != AssignmentStatus.assigned ||
        state.action != null) {
      return false;
    }
    emit(state.copyWith(action: CrewDetailAction.starting, message: null));
    try {
      await Future<void>.delayed(Duration.zero);
      if (isClosed) return false;
      final current = _repository.assignmentById(_assignmentId);
      if (current == null ||
          current.teamId != ctx.team.id ||
          current.status != AssignmentStatus.assigned) {
        throw StateError('Task is no longer available to start.');
      }
      if (_repository.hasRemote) {
        await _repository.startAssignmentAsync(_assignmentId);
      } else {
        _repository.startAssignment(_assignmentId);
      }
      _refresh();
      return true;
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            action: null,
            message: 'Cleanup could not be started. Please try again.',
          ),
        );
      }
      return false;
    }
  }

  Future<bool> pickPhoto(PhotoSource source) async {
    final assignment = state.assignment;
    final ctx = _context;
    if (isClosed ||
        ctx == null ||
        assignment == null ||
        assignment.teamId != ctx.team.id ||
        assignment.status != AssignmentStatus.inProgress ||
        state.action != null) {
      return false;
    }
    emit(
      state.copyWith(action: CrewDetailAction.pickingPhoto, pickerError: null),
    );
    try {
      final path = await _photoPickerService.pickPhoto(source);
      if (isClosed) return false;
      emit(
        state.copyWith(
          action: null,
          selectedPhotoPath: path ?? state.selectedPhotoPath,
          pickerError: null,
        ),
      );
      return path != null;
    } on PhotoPickerFailure catch (error) {
      if (!isClosed) {
        emit(state.copyWith(action: null, pickerError: error.message));
      }
      return false;
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            action: null,
            pickerError: 'The selected photo source could not be opened.',
          ),
        );
      }
      return false;
    }
  }

  void updateCompletionNotes(String value) {
    if (isClosed || !_canEditProof || state.action != null) return;
    emit(state.copyWith(completionNotes: value));
  }

  void retake() {
    if (isClosed || !_canEditProof || state.action != null) return;
    emit(state.copyWith(selectedPhotoPath: null, pickerError: null));
  }

  bool get _canEditProof {
    final ctx = _context;
    return ctx != null &&
        state.assignment?.teamId == ctx.team.id &&
        state.assignment?.status == AssignmentStatus.inProgress;
  }

  Future<bool> submitProof() async {
    final assignment = state.assignment;
    final ctx = _context;
    final path = state.selectedPhotoPath;
    if (isClosed ||
        !_canEditProof ||
        ctx == null ||
        assignment == null ||
        path == null ||
        path.trim().isEmpty ||
        state.action != null) {
      return false;
    }
    emit(state.copyWith(action: CrewDetailAction.submitting, message: null));
    try {
      await Future<void>.delayed(Duration.zero);
      if (isClosed) return false;
      final current = _repository.assignmentById(_assignmentId);
      if (current == null ||
          current.teamId != ctx.team.id ||
          current.status != AssignmentStatus.inProgress) {
        throw StateError('Task is no longer available for proof submission.');
      }
      if (_repository.hasRemote) {
        await _repository.submitProofAsync(
          assignmentId: _assignmentId,
          photoPathOrUrl: path,
          submittedById: ctx.cleaner.id,
          completionNotes: state.completionNotes,
        );
      } else {
        _repository.submitProof(
          assignmentId: _assignmentId,
          photoUrl: path,
          submittedById: ctx.cleaner.id,
          completionNotes: state.completionNotes,
        );
      }
      _refresh();
      return true;
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            action: null,
            message:
                'Cleanup proof could not be submitted. Your photo and notes are still here.',
          ),
        );
      }
      return false;
    }
  }

  void _refresh() {
    final ctx = _context;
    if (isClosed || ctx == null) return;
    try {
      final assignment = _repository.assignmentById(_assignmentId);
      if (assignment == null) {
        emit(
          state.copyWith(
            status: CrewDetailStatus.notFound,
            assignment: null,
            area: null,
            proofs: const [],
            selectedPhotoPath: null,
            completionNotes: '',
            action: null,
            pickerError: null,
            message: 'This cleanup task is not available for your team.',
          ),
        );
        return;
      }
      if (assignment.teamId != ctx.team.id) {
        emit(
          state.copyWith(
            status: CrewDetailStatus.invalidTeamAccess,
            assignment: null,
            area: null,
            proofs: const [],
            selectedPhotoPath: null,
            completionNotes: '',
            action: null,
            pickerError: null,
            message: 'This task is assigned to a different team.',
          ),
        );
        return;
      }
      emit(
        state.copyWith(
          status: CrewDetailStatus.loaded,
          assignment: assignment,
          area: _repository.areaById(assignment.report.location.areaId),
          proofs: _repository.proofs(assignmentId: assignment.id),
          action: null,
          message: null,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: CrewDetailStatus.error,
          assignment: null,
          area: null,
          proofs: const [],
          selectedPhotoPath: null,
          completionNotes: '',
          action: null,
          pickerError: null,
          message: 'Task details could not be loaded. Please try again.',
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
