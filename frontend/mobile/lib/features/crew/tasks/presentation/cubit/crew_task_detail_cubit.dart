import 'dart:async';
import 'dart:io';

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
  String? _lastRejectedProofId;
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
      if (path == null) {
        emit(state.copyWith(action: null, pickerError: null));
        return false;
      }
      int? fileSize;
      if (_repository.hasRemote &&
          !path.startsWith('assets/') &&
          !path.startsWith('packages/')) {
        try {
          final f = File(path);
          if (f.existsSync()) fileSize = f.lengthSync();
        } catch (_) {}
      }
      if (!_repository.hasRemote) {
        emit(
          state.copyWith(
            action: null,
            selectedPhotoPath: path,
            uploadedPhotoUrl: path,
            selectedPhotoBytes: fileSize,
            uploadProgress: 1.0,
            uploadError: null,
            pickerError: null,
          ),
        );
        return true;
      }
      emit(
        state.copyWith(
          action: CrewDetailAction.uploading,
          selectedPhotoPath: path,
          uploadedPhotoUrl: null,
          selectedPhotoBytes: fileSize,
          uploadProgress: 0.0,
          uploadError: null,
          pickerError: null,
        ),
      );
      return await _uploadSelectedPhoto(path);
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

  Future<bool> retryUpload() async {
    final path = state.selectedPhotoPath;
    if (isClosed || !_canEditProof || path == null || state.action != null) {
      return false;
    }
    emit(
      state.copyWith(
        action: CrewDetailAction.uploading,
        uploadProgress: 0.0,
        uploadError: null,
      ),
    );
    return _uploadSelectedPhoto(path);
  }

  Future<bool> _uploadSelectedPhoto(String path) async {
    try {
      final remoteUrl = await _repository.uploadAfterPhotoAsync(
        assignmentId: _assignmentId,
        photoPathOrUrl: path,
        onSendProgress: (sent, total) {
          if (isClosed || total <= 0) return;
          emit(state.copyWith(uploadProgress: (sent / total).clamp(0.0, 1.0)));
        },
      );
      if (isClosed) return false;
      emit(
        state.copyWith(
          action: null,
          uploadedPhotoUrl: remoteUrl,
          uploadProgress: 1.0,
          uploadError: null,
        ),
      );
      return true;
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            action: null,
            uploadedPhotoUrl: null,
            uploadProgress: null,
            uploadError: 'Photo upload failed. Please check your connection and retry.',
          ),
        );
      }
      return false;
    }
  }

  void updateCompletionNotes(String value) {
    if (isClosed ||
        !_canEditProof ||
        (state.action != null && state.action != CrewDetailAction.uploading)) {
      return;
    }
    emit(state.copyWith(completionNotes: value));
  }

  void retake() {
    if (isClosed || !_canEditProof || state.action != null) return;
    emit(
      state.copyWith(
        selectedPhotoPath: null,
        uploadedPhotoUrl: null,
        selectedPhotoBytes: null,
        uploadProgress: null,
        uploadError: null,
        pickerError: null,
      ),
    );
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
    final photoRef = _repository.hasRemote
        ? state.uploadedPhotoUrl
        : (state.uploadedPhotoUrl ?? state.selectedPhotoPath);
    if (isClosed ||
        !_canEditProof ||
        ctx == null ||
        assignment == null ||
        photoRef == null ||
        photoRef.trim().isEmpty ||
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
          photoPathOrUrl: photoRef,
          submittedById: ctx.cleaner.id,
          completionNotes: state.completionNotes,
        );
      } else {
        _repository.submitProof(
          assignmentId: _assignmentId,
          photoUrl: photoRef,
          submittedById: ctx.cleaner.id,
          completionNotes: state.completionNotes,
        );
      }
      emit(state.copyWith(action: null));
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
      final proofs = _repository.proofs(assignmentId: assignment.id);
      final latestProof = proofs.isEmpty
          ? null
          : proofs.reduce(
              (a, b) => a.submittedAt.isAfter(b.submittedAt) ? a : b,
            );
      final enteredRework =
          assignment.status == AssignmentStatus.inProgress &&
          latestProof?.reviewStatus == ProofReviewStatus.rejected &&
          latestProof?.id != _lastRejectedProofId;
      if (enteredRework) {
        _lastRejectedProofId = latestProof?.id;
      }
      // Preserve in-flight action guard during background broadcasts (#140).
      emit(
        state.copyWith(
          status: CrewDetailStatus.loaded,
          assignment: assignment,
          area: _repository.areaById(assignment.report.location.areaId),
          proofs: proofs,
          selectedPhotoPath: enteredRework ? null : state.selectedPhotoPath,
          uploadedPhotoUrl: enteredRework ? null : state.uploadedPhotoUrl,
          selectedPhotoBytes: enteredRework ? null : state.selectedPhotoBytes,
          uploadProgress: enteredRework ? null : state.uploadProgress,
          uploadError: enteredRework ? null : state.uploadError,
          completionNotes: enteredRework ? '' : state.completionNotes,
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
