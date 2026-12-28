import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_image.dart';
import 'package:clean_ops/features/ops/assignments/presentation/cubit/ops_assignments_cubit.dart';
import 'package:clean_ops/features/ops/assignments/presentation/cubit/ops_assignments_state.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/proof_photo.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/reject_proof_sheet.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ProofReviewPanel extends StatefulWidget {
  const ProofReviewPanel({
    required this.assignment,
    required this.state,
    super.key,
  });

  final SharedAssignment assignment;
  final OpsAssignmentsReady state;

  @override
  State<ProofReviewPanel> createState() => _ProofReviewPanelState();
}

class _ProofReviewPanelState extends State<ProofReviewPanel> {
  static const _unavailableSubmitter = 'Field crew member unavailable';
  final _reviewNotes = TextEditingController();

  @override
  void dispose() {
    _reviewNotes.dispose();
    super.dispose();
  }

  String _submittedAt(BuildContext context, DateTime value) {
    final localizations = MaterialLocalizations.of(context);
    final date = localizations.formatMediumDate(value);
    final time = localizations.formatTimeOfDay(TimeOfDay.fromDateTime(value));
    return '$date · $time';
  }

  Future<void> _approve(
    BuildContext context,
    OpsAssignmentsCubit cubit,
    SharedProof proof,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: AppColors.modalOverlay,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Approve Cleanup Proof?'),
        content: const Text(
          'Approving will mark this assignment Completed and resolve the citizen report.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.success,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final succeeded = await cubit.review(
      widget.assignment.id,
      proof.id,
      approve: true,
      reviewNotes: _reviewNotes.text,
    );
    if (!succeeded || !context.mounted) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    cubit.selectFilter(null);
    if (navigator.canPop()) navigator.pop();
    messenger?.showSnackBar(
      const SnackBar(content: Text('Cleanup approved and report resolved.')),
    );
  }

  Future<void> _reject(
    BuildContext context,
    OpsAssignmentsCubit cubit,
    SharedProof proof,
  ) async {
    cubit.clearError();
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: RejectProofSheet(
          assignmentId: widget.assignment.id,
          proofId: proof.id,
        ),
      ),
    );
    if (!cubit.isClosed) cubit.clearError();
  }

  @override
  Widget build(BuildContext context) {
    final proof = widget.assignment.proofs
        .where((item) => item.reviewStatus == ProofReviewStatus.pending)
        .firstOrNull;
    if (proof == null) return const Text('No pending proof available.');

    final cubit = context.read<OpsAssignmentsCubit>();
    final busy = widget.state.action != null;
    final cleaner = cubit.cleanerById(proof.submittedById);
    final submitterName = cleaner?.fullName.trim().isNotEmpty == true
        ? cleaner!.fullName
        : (proof.submittedByName?.trim().isNotEmpty == true
              ? proof.submittedByName!.trim()
              : _unavailableSubmitter);
    final submittedAt = _submittedAt(context, proof.submittedAt);
    final completionNotes = proof.completionNotes?.trim();
    final isLivePhoto =
        CitizenImage.isNetworkUrl(proof.beforePhotoUrl) ||
        CitizenImage.isNetworkUrl(proof.afterPhotoUrl);
    final roleLabel = cleaner?.role == 'TEAM_MEMBER'
        ? 'Team Member'
        : cleaner?.role;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Proof Review', style: AppTextStyles.secondaryButton),
        if (!isLivePhoto) ...[
          const SizedBox(height: 12),
          Semantics(
            label: 'Mock data notice',
            child: const Card(
              color: AppColors.sky,
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Mock preview · Images are illustrative, not verified cleanup evidence.',
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ProofPhoto(
                source: proof.beforePhotoUrl,
                label: 'BEFORE',
                caption: 'Original citizen report photo',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ProofPhoto(
                source: proof.afterPhotoUrl,
                label: 'AFTER',
                caption: '$submitterName · $submittedAt',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _SubmittedByCard(
          name: submitterName,
          role: roleLabel,
          teamName: widget.assignment.team.name,
          submittedAt: submittedAt,
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Crew completion notes', style: AppTextStyles.caption),
                const SizedBox(height: 6),
                Text(
                  completionNotes != null && completionNotes.isNotEmpty
                      ? completionNotes
                      : 'No completion notes',
                ),
                const SizedBox(height: 10),
                Text('Submitted · $submittedAt', style: AppTextStyles.caption),
              ],
            ),
          ),
        ),
        if (proof.hasAiAudit) ...[
          const SizedBox(height: 12),
          _AiCleanupAuditCard(proof: proof),
        ],
        const SizedBox(height: 12),
        TextField(
          controller: _reviewNotes,
          enabled: !busy,
          maxLength: 5000,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Review notes (optional)',
            hintText: 'Add an optional note about this review',
            alignLabelWithHint: true,
            border: OutlineInputBorder(),
          ),
        ),
        if (widget.state.error != null &&
            widget.state.errorAction == AssignmentAction.approve) ...[
          const SizedBox(height: 8),
          Text(
            widget.state.error!,
            style: const TextStyle(color: AppColors.errorTitle),
          ),
        ],
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.success,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(50),
          ),
          onPressed: busy ? null : () => _approve(context, cubit, proof),
          child: Text(
            widget.state.action == AssignmentAction.approve &&
                    widget.state.busyId == widget.assignment.id
                ? 'Approving…'
                : 'Approve Cleanup',
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.errorTitle,
            side: const BorderSide(color: AppColors.errorTitle),
            minimumSize: const Size.fromHeight(50),
          ),
          onPressed: busy ? null : () => _reject(context, cubit, proof),
          child: const Text('Reject & Rework'),
        ),
        const SizedBox(height: 8),
        Text(
          'Approving completes the assignment and resolves the report.',
          textAlign: TextAlign.center,
          style: AppTextStyles.caption,
        ),
      ],
    );
  }
}

class _SubmittedByCard extends StatelessWidget {
  const _SubmittedByCard({
    required this.name,
    required this.role,
    required this.teamName,
    required this.submittedAt,
  });

  final String name;
  final String? role;
  final String teamName;
  final String submittedAt;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const CircleAvatar(child: Icon(Icons.person_outline)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Submitted By', style: AppTextStyles.caption),
                const SizedBox(height: 4),
                Text(name, style: AppTextStyles.secondaryButton),
                Text(
                  [
                    if (role?.trim().isNotEmpty == true) role!,
                    teamName,
                  ].join(' · '),
                ),
                Text(submittedAt, style: AppTextStyles.caption),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _AiCleanupAuditCard extends StatelessWidget {
  const _AiCleanupAuditCard({required this.proof});

  final SharedProof proof;

  @override
  Widget build(BuildContext context) {
    final cleared = proof.aiCleared;
    final duplicate = proof.aiDuplicateSuspect == true;
    final blurry = proof.aiBlurWarning == true;
    final bg = duplicate || cleared == false
        ? AppColors.amberFill
        : AppColors.successFill;
    final fg = duplicate || cleared == false
        ? AppColors.amberTitle
        : AppColors.successTitle;
    return Card(
      color: bg,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  duplicate || cleared == false
                      ? Icons.warning_amber_rounded
                      : Icons.verified_outlined,
                  size: 18,
                  color: fg,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    cleared == true
                        ? 'AI Cleanup Check: Appears Cleared'
                        : (cleared == false
                              ? 'AI Cleanup Check: Needs Manual Review'
                              : 'AI Cleanup Check'),
                    style: AppTextStyles.badge.copyWith(color: fg, fontSize: 12.5),
                  ),
                ),
              ],
            ),
            if (proof.aiAuditSummary?.trim().isNotEmpty == true) ...[
              const SizedBox(height: 6),
              Text(
                proof.aiAuditSummary!.trim(),
                style: AppTextStyles.caption.copyWith(color: fg),
              ),
            ],
            if (proof.aiAfterScore != null) ...[
              const SizedBox(height: 4),
              Text(
                'Residual waste score: ${proof.aiAfterScore!.toStringAsFixed(2)}',
                style: AppTextStyles.caption.copyWith(color: fg),
              ),
            ],
            if (duplicate) ...[
              const SizedBox(height: 4),
              Text(
                'Warning: After photo looks very similar to before photo.',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.errorTitle,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (blurry) ...[
              const SizedBox(height: 4),
              Text(
                'Note: Photo may be blurry — inspect carefully.',
                style: AppTextStyles.caption.copyWith(color: fg),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
