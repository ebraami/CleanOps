import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/ops/assignments/presentation/cubit/ops_assignments_cubit.dart';
import 'package:clean_ops/features/ops/assignments/presentation/cubit/ops_assignments_state.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/assignment_detail_view.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignment_card.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignment_empty_state.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignments_filter_bar.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class AssignmentsQueue extends StatelessWidget {
  const AssignmentsQueue({
    required this.state,
    required this.filters,
    super.key,
  });

  final OpsAssignmentsReady state;
  final List<AssignmentStatus?> filters;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<OpsAssignmentsCubit>();
    return Column(
      children: [
        AssignmentsFilterBar(
          filters: filters,
          selected: state.filter,
          onSelected: cubit.selectFilter,
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.orange,
            onRefresh: cubit.load,
            child: state.visible.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    children: [AssignmentEmptyState(filter: state.filter)],
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                    itemCount: state.visible.length,
                    itemBuilder: (context, index) {
                      final assignment = state.visible[index];
                      return AssignmentCard(
                        assignment: assignment,
                        onTap: () {
                          cubit.clearError();
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => BlocProvider.value(
                                value: cubit,
                                child: AssignmentDetailView(
                                  assignmentId: assignment.id,
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}
