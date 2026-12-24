import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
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
    final succeeded = await cubit.review(
      widget.assignment.id,
      proof.id,
      approve: true,
      reviewNotes: _reviewNotes.text,
    );
    if (!succeeded || !context.mounted) return;

    // The existing list route shares this Cubit. Reset its filter before
    // returning so the completed assignment is visible in All Assignments.
    cubit.selectFilter(null);
    Navigator.of(context).pop();
  }

  Future<void> _reject(
    BuildContext context,
    OpsAssignmentsCubit cubit,
    SharedProof proof,
  ) async {
    cubit.clearError();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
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
        : _unavailableSubmitter;
    final submittedAt = _submittedAt(context, proof.submittedAt);
    final completionNotes = proof.completionNotes?.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Proof Review', style: AppTextStyles.secondaryButton),
        const SizedBox(height: 12),
        Semantics(
          label: 'Mock data notice',
          child: Card(
            color: AppColors.sky,
            child: const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'Mock preview · Images are illustrative, not verified cleanup evidence.',
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ProofPhoto(
                source: proof.beforePhotoUrl,
                label: 'BEFORE',
                caption: '$submitterName · $submittedAt',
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
          role: cleaner?.role,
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
        const SizedBox(height: 12),
        TextField(
          controller: _reviewNotes,
          enabled: !busy,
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
          ),
          onPressed: busy ? null : () => _approve(context, cubit, proof),
          child: Text(
            widget.state.action == AssignmentAction.approve &&
                    widget.state.busyId == widget.assignment.id
                ? 'Approving…'
                : 'Approve Cleanup',
          ),
        ),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.errorTitle,
            side: const BorderSide(color: AppColors.errorTitle),
          ),
          onPressed: busy ? null : () => _reject(context, cubit, proof),
          child: const Text('Reject & Rework'),
        ),
        const SizedBox(height: 8),
        Text(
          'Approving completes the Assignment and marks the Report RESOLVED.',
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
