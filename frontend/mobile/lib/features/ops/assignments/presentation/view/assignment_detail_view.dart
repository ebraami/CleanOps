import 'package:clean_ops/features/ops/assignments/presentation/cubit/ops_assignments_cubit.dart';
import 'package:clean_ops/features/ops/assignments/presentation/cubit/ops_assignments_state.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignment_conflict_banner.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/proof_photo.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/proof_review_panel.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignment_report_summary.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/cancel_reroute_dialog.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignment_information.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignment_rework_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class AssignmentDetailView extends StatelessWidget {
  const AssignmentDetailView({required this.assignmentId, super.key});
  final String assignmentId;

  Future<void> _cancel(BuildContext context) async {
    final cubit = context.read<OpsAssignmentsCubit>();
    cubit.clearError();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const CancelRerouteDialog(),
    );
    if (confirmed != true || cubit.isClosed) return;
    final succeeded = await cubit.cancel(assignmentId);
    if (succeeded && context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Assignment cancelled and re-routed.')),
      );
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Assignment Details')),
    body: BlocBuilder<OpsAssignmentsCubit, OpsAssignmentsState>(
      builder: (context, state) {
        if (state is! OpsAssignmentsReady) {
          return const Center(child: Text('Assignments unavailable'));
        }
        final assignment = state.assignments
            .where((item) => item.id == assignmentId)
            .firstOrNull;
        if (assignment == null) {
          return const Center(child: Text('Assignment not found'));
        }
        final canCancel =
            assignment.status == AssignmentStatus.assigned ||
            assignment.status == AssignmentStatus.inProgress;
        final rejectedProofs =
            assignment.proofs
                .where(
                  (proof) =>
                      proof.reviewStatus == ProofReviewStatus.rejected &&
                      proof.rejectionReason?.trim().isNotEmpty == true,
                )
                .toList()
              ..sort(
                (a, b) => (b.reviewedAt ?? b.submittedAt).compareTo(
                  a.reviewedAt ?? a.submittedAt,
                ),
              );
        final cubit = context.read<OpsAssignmentsCubit>();
        final area = cubit.areaById(assignment.report.location.areaId);
        final completedProof = assignment.proofs
            .where((proof) => proof.reviewStatus == ProofReviewStatus.approved)
            .firstOrNull;
        return SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
            AssignmentReportSummary(
              report: assignment.report,
              status: assignment.status,
              zoneCode: area?.zoneCode,
            ),
            const SizedBox(height: 12),
            AssignmentInformation(assignment: assignment),
            if (assignment.status == AssignmentStatus.inProgress &&
                rejectedProofs.isNotEmpty) ...[
              const SizedBox(height: 16),
              AssignmentReworkNotice(
                notes: rejectedProofs.first.rejectionReason,
              ),
            ],
            if (state.error == noSecondTeamMessage &&
                (state.errorAction == null ||
                    state.errorAction == AssignmentAction.cancel)) ...[
              const SizedBox(height: 12),
              AssignmentConflictBanner(message: state.error!),
            ] else if (state.error != null &&
                (state.errorAction == null ||
                    state.errorAction == AssignmentAction.cancel)) ...[
              const SizedBox(height: 12),
              Text(state.error!, style: const TextStyle(color: Colors.red)),
            ],
            if (canCancel) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: state.action == null ? () => _cancel(context) : null,
                child: Text(
                  state.action == AssignmentAction.cancel &&
                          state.busyId == assignment.id
                      ? 'Cancelling…'
                      : 'Cancel & Re-route',
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Re-routes the report to the 2nd optimal active Team & Area.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (assignment.status == AssignmentStatus.pendingReview) ...[
              const SizedBox(height: 20),
              ProofReviewPanel(
                key: ValueKey('proof_review_${assignment.id}'),
                assignment: assignment,
                state: state,
              ),
            ],
            if (assignment.status == AssignmentStatus.completed &&
                completedProof != null) ...[
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Approved Cleanup Proof',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ProofPhoto(
                              source: completedProof.beforePhotoUrl,
                              label: 'BEFORE',
                              caption: 'Original citizen report photo',
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ProofPhoto(
                              source: completedProof.afterPhotoUrl,
                              label: 'AFTER',
                              caption: 'Approved cleanup proof',
                            ),
                          ),
                        ],
                      ),
                      if (completedProof.completionNotes?.trim().isNotEmpty ==
                          true) ...[
                        const SizedBox(height: 12),
                        Text(completedProof.completionNotes!),
                      ],
                      if (completedProof.reviewNotes?.trim().isNotEmpty ==
                          true) ...[
                        const SizedBox(height: 8),
                        Text('Review note: ${completedProof.reviewNotes!}'),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
          ),
        );
      },
    ),
  );
}
