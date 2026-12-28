import 'package:clean_ops/features/crew/tasks/presentation/cubit/crew_context.dart';
import 'package:clean_ops/shared/domain/models/shared_assignment.dart';
import 'package:clean_ops/shared/domain/models/shared_proof.dart';
import 'package:clean_ops/shared/domain/models/field_enums.dart';
import 'package:clean_ops/shared/domain/models/shared_area.dart';

enum CrewDetailStatus {
  loading,
  loaded,
  notFound,
  error,
  invalidCrewContext,
  invalidTeamAccess,
}

enum CrewDetailAction { starting, pickingPhoto, uploading, submitting }

enum CrewDetailPhase {
  loading,
  error,
  invalidCrewContext,
  invalidTeamAccess,
  assigned,
  starting,
  inProgress,
  photoPicking,
  photoSelected,
  submitting,
  reworkRequired,
  pendingReview,
  completed,
  cancelled,
}

class CrewTaskDetailState {
  const CrewTaskDetailState({
    required this.status,
    this.context,
    this.assignment,
    this.area,
    this.proofs = const [],
    this.selectedPhotoPath,
    this.uploadedPhotoUrl,
    this.selectedPhotoBytes,
    this.uploadProgress,
    this.uploadError,
    this.completionNotes = '',
    this.action,
    this.message,
    this.pickerError,
  });

  final CrewDetailStatus status;
  final CrewContext? context;
  final SharedAssignment? assignment;
  final SharedArea? area;
  final List<SharedProof> proofs;
  final String? selectedPhotoPath;
  final String? uploadedPhotoUrl;
  final int? selectedPhotoBytes;
  final double? uploadProgress;
  final String? uploadError;
  final String completionNotes;
  final CrewDetailAction? action;
  final String? message;
  final String? pickerError;

  SharedProof? get latestProof {
    if (proofs.isEmpty) return null;
    return proofs.reduce(
      (a, b) => a.submittedAt.isAfter(b.submittedAt) ? a : b,
    );
  }

  bool get isBusy => action != null;

  bool get isUploading => action == CrewDetailAction.uploading;

  bool get isUploadReady =>
      uploadedPhotoUrl != null && uploadedPhotoUrl!.trim().isNotEmpty;

  CrewDetailPhase get phase {
    if (status == CrewDetailStatus.loading) return CrewDetailPhase.loading;
    if (status == CrewDetailStatus.error) return CrewDetailPhase.error;
    if (status == CrewDetailStatus.invalidCrewContext) {
      return CrewDetailPhase.invalidCrewContext;
    }
    if (status == CrewDetailStatus.invalidTeamAccess) {
      return CrewDetailPhase.invalidTeamAccess;
    }
    if (status == CrewDetailStatus.notFound) return CrewDetailPhase.error;
    return switch (action) {
      CrewDetailAction.starting => CrewDetailPhase.starting,
      CrewDetailAction.pickingPhoto => CrewDetailPhase.photoPicking,
      CrewDetailAction.uploading => CrewDetailPhase.photoSelected,
      CrewDetailAction.submitting => CrewDetailPhase.submitting,
      null => _loadedPhase,
    };
  }

  CrewDetailPhase get _loadedPhase {
    final current = assignment?.status;
    if (current == AssignmentStatus.assigned) return CrewDetailPhase.assigned;
    if (current == AssignmentStatus.pendingReview) {
      return CrewDetailPhase.pendingReview;
    }
    if (current == AssignmentStatus.completed) return CrewDetailPhase.completed;
    if (current == AssignmentStatus.cancelled) return CrewDetailPhase.cancelled;
    if (latestProof?.reviewStatus == ProofReviewStatus.rejected) {
      return CrewDetailPhase.reworkRequired;
    }
    if (selectedPhotoPath != null) return CrewDetailPhase.photoSelected;
    return CrewDetailPhase.inProgress;
  }

  CrewTaskDetailState copyWith({
    CrewDetailStatus? status,
    CrewContext? context,
    Object? assignment = _unchanged,
    Object? area = _unchanged,
    List<SharedProof>? proofs,
    Object? selectedPhotoPath = _unchanged,
    Object? uploadedPhotoUrl = _unchanged,
    Object? selectedPhotoBytes = _unchanged,
    Object? uploadProgress = _unchanged,
    Object? uploadError = _unchanged,
    String? completionNotes,
    Object? action = _unchanged,
    Object? message = _unchanged,
    Object? pickerError = _unchanged,
  }) => CrewTaskDetailState(
    status: status ?? this.status,
    context: context ?? this.context,
    assignment: identical(assignment, _unchanged)
        ? this.assignment
        : assignment as SharedAssignment?,
    area: identical(area, _unchanged) ? this.area : area as SharedArea?,
    proofs: proofs ?? this.proofs,
    selectedPhotoPath: identical(selectedPhotoPath, _unchanged)
        ? this.selectedPhotoPath
        : selectedPhotoPath as String?,
    uploadedPhotoUrl: identical(uploadedPhotoUrl, _unchanged)
        ? this.uploadedPhotoUrl
        : uploadedPhotoUrl as String?,
    selectedPhotoBytes: identical(selectedPhotoBytes, _unchanged)
        ? this.selectedPhotoBytes
        : selectedPhotoBytes as int?,
    uploadProgress: identical(uploadProgress, _unchanged)
        ? this.uploadProgress
        : uploadProgress as double?,
    uploadError: identical(uploadError, _unchanged)
        ? this.uploadError
        : uploadError as String?,
    completionNotes: completionNotes ?? this.completionNotes,
    action: identical(action, _unchanged)
        ? this.action
        : action as CrewDetailAction?,
    message: identical(message, _unchanged) ? this.message : message as String?,
    pickerError: identical(pickerError, _unchanged)
        ? this.pickerError
        : pickerError as String?,
  );

  static const Object _unchanged = Object();
}
