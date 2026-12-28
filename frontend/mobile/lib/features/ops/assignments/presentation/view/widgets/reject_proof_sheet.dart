import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/ops/assignments/presentation/cubit/ops_assignments_cubit.dart';
import 'package:clean_ops/features/ops/assignments/presentation/cubit/ops_assignments_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class RejectProofSheet extends StatefulWidget {
  const RejectProofSheet({
    required this.assignmentId,
    required this.proofId,
    super.key,
  });

  final String assignmentId;
  final String proofId;

  @override
  State<RejectProofSheet> createState() => _RejectProofSheetState();
}

class _RejectProofSheetState extends State<RejectProofSheet> {
  final _form = GlobalKey<FormState>();
  final _notes = TextEditingController();

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<OpsAssignmentsCubit, OpsAssignmentsState>(
    builder: (context, state) {
      final ready = state is OpsAssignmentsReady;
      final busy = ready && state.action != null;
      return PopScope(
        canPop: !busy,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              24,
              20,
              24,
              24 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Reject & Rework',
                          style: AppTextStyles.modalTitle,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close rejection form',
                        onPressed: busy
                            ? null
                            : () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'The assignment and report return to In Progress so the field crew can redo the cleanup.',
                    style: AppTextStyles.modalBody,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _notes,
                    enabled: ready && !busy,
                    maxLength: 5000,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Reason for rejection (required)',
                      hintText: 'Describe what needs to be corrected',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'A rejection reason is required'
                        : null,
                  ),
                  if (ready &&
                      state.error != null &&
                      (state.errorAction == null ||
                          state.errorAction == AssignmentAction.reject)) ...[
                    const SizedBox(height: 8),
                    Text(state.error!, style: AppTextStyles.helperError),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.error,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(50),
                    ),
                    onPressed: !ready || busy
                        ? null
                        : () async {
                            if (!_form.currentState!.validate()) return;
                            final success = await context
                                .read<OpsAssignmentsCubit>()
                                .review(
                                  widget.assignmentId,
                                  widget.proofId,
                                  approve: false,
                                  rejectionReason: _notes.text,
                                );
                            if (success && context.mounted) {
                              Navigator.of(context).pop();
                            }
                          },
                    child: Text(busy ? 'Submitting…' : 'Reject & Rework'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                    onPressed: busy ? null : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
