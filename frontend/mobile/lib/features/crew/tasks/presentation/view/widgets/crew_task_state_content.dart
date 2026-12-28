import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/citizen/new_report/data/services/photo_picker_service.dart';
import 'package:clean_ops/features/crew/tasks/presentation/cubit/crew_task_detail_state.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/crew_task_detail_info.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/crew_proof_widgets.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/crew_proof_status_widgets.dart';
import 'package:clean_ops/shared/domain/models/field_enums.dart';
import 'package:flutter/material.dart';

class CrewTaskStateContent extends StatelessWidget {
  const CrewTaskStateContent({
    required this.state,
    required this.onStart,
    required this.onPick,
    required this.onRetake,
    required this.onNotesChanged,
    required this.onSubmit,
    this.onRetryUpload,
    super.key,
  });

  final CrewTaskDetailState state;
  final Future<bool> Function() onStart;
  final Future<bool> Function(PhotoSource source) onPick;
  final VoidCallback onRetake;
  final Future<bool> Function()? onRetryUpload;
  final ValueChanged<String> onNotesChanged;
  final Future<bool> Function() onSubmit;

  @override
  Widget build(BuildContext context) {
    final assignment = state.assignment!;
    final proof = state.latestProof;
    return switch (assignment.status) {
      AssignmentStatus.assigned => FilledButton(
        onPressed: state.isBusy ? null : onStart,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.orange,
          minimumSize: const Size.fromHeight(58),
        ),
        child: Text(
          state.phase == CrewDetailPhase.starting
              ? 'Starting…'
              : 'Start Cleanup',
        ),
      ),
      AssignmentStatus.inProgress => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (proof?.reviewStatus == ProofReviewStatus.rejected) ...[
            CrewReworkBanner(reason: proof?.rejectionReason),
            const SizedBox(height: 12),
          ],
          CrewProofUploader(
            beforePhoto: assignment.report.beforePhotoUrl,
            photoPath: state.selectedPhotoPath,
            notes: state.completionNotes,
            busy: state.isBusy,
            submitting: state.phase == CrewDetailPhase.submitting,
            pickingPhoto: state.phase == CrewDetailPhase.photoPicking,
            isUploading: state.isUploading,
            uploadProgress: state.uploadProgress,
            uploadError: state.uploadError,
            isUploaded: state.isUploadReady,
            fileSizeBytes: state.selectedPhotoBytes,
            pickerError: state.pickerError,
            onPick: onPick,
            onRetake: onRetake,
            onRetryUpload: onRetryUpload,
            onNotesChanged: onNotesChanged,
            onSubmit: onSubmit,
          ),
        ],
      ),
      AssignmentStatus.pendingReview =>
        proof == null
            ? const _StatusMessage(
                message: 'Submitted proof is not available yet.',
              )
            : CrewSubmittedProofCard(proof: proof, readOnly: false),
      AssignmentStatus.completed =>
        proof == null
            ? const _StatusMessage(message: 'Cleanup completed', success: true)
            : CrewSubmittedProofCard(proof: proof, readOnly: true),
      AssignmentStatus.cancelled => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const CrewCancelledBanner(),
          if (proof != null &&
              proof.reviewStatus != ProofReviewStatus.rejected) ...[
            const SizedBox(height: 12),
            CrewSubmittedProofCard(proof: proof, readOnly: true),
          ],
        ],
      ),
    };
  }
}

class _StatusMessage extends StatelessWidget {
  const _StatusMessage({required this.message, this.success = false});
  final String message;
  final bool success;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: success ? AppColors.successFill : AppColors.errorFill,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(
      message,
      style: TextStyle(
        color: success ? AppColors.successTitle : AppColors.error,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
