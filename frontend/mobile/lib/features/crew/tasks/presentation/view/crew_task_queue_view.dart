import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/crew/tasks/presentation/cubit/crew_task_queue_cubit.dart';
import 'package:clean_ops/features/crew/tasks/presentation/cubit/crew_task_queue_state.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/crew_task_card.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/crew_task_queue_widgets.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/crew_task_summary_widgets.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/crew_task_status_widgets.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:clean_ops/shared/domain/models/field_enums.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class CrewTaskQueueView extends StatelessWidget {
  const CrewTaskQueueView({
    required this.repository,
    required this.user,
    super.key,
  });
  final SharedAssignmentRepository repository;
  final CitizenUserModel? user;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => CrewTaskQueueCubit(repository: repository, user: user),
    child: _CrewTaskQueueBody(user: user),
  );
}

class _CrewTaskQueueBody extends StatelessWidget {
  const _CrewTaskQueueBody({required this.user});
  final CitizenUserModel? user;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.authGradientBottom,
    body: SafeArea(
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, AppColors.authGradientBottom],
          ),
        ),
        child: BlocBuilder<CrewTaskQueueCubit, CrewTaskQueueState>(
          builder: (context, state) {
            if (state.status == CrewQueueStatus.invalidCrewContext) {
              return CrewQueueMessagePage(
                message: state.message!,
                icon: Icons.link_off,
              );
            }
            return RefreshIndicator(
              color: AppColors.orange,
              onRefresh: context.read<CrewTaskQueueCubit>().load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
                children: [
                  CrewTaskQueueHeader(
                    firstName: state.context != null
                        ? _firstName(state.context!.cleaner.fullName)
                        : _firstName(user?.fullName ?? ''),
                    teamName: state.context?.team.name ?? 'Loading team…',
                  ),
                  const SizedBox(height: 20),
                  if (state.status == CrewQueueStatus.loading)
                    const CrewTaskLoading()
                  else if (state.status == CrewQueueStatus.error)
                    CrewQueueRetryMessage(
                      message: state.message ?? 'Tasks could not be loaded.',
                      onRetry: context.read<CrewTaskQueueCubit>().load,
                    )
                  else ...[
                    CrewTaskCounters(
                      assigned: state.count(AssignmentStatus.assigned),
                      inProgress: state.count(AssignmentStatus.inProgress),
                      pendingReview: state.count(
                        AssignmentStatus.pendingReview,
                      ),
                    ),
                    const SizedBox(height: 18),
                    CrewTaskFilterBar(
                      selected: state.filter,
                      onSelected: context
                          .read<CrewTaskQueueCubit>()
                          .selectFilter,
                    ),
                    const SizedBox(height: 16),
                    if (state.visibleTasks.isEmpty)
                      const CrewTaskEmptyState()
                    else
                      for (final task in state.visibleTasks) ...[
                        CrewTaskCard(
                          assignment: task,
                          onTap: () async {
                            await context.push(
                              '/crew/tasks/${Uri.encodeComponent(task.id)}',
                              extra: user,
                            );
                            if (context.mounted) {
                              context.read<CrewTaskQueueCubit>().load();
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                      ],
                  ],
                ],
              ),
            );
          },
        ),
      ),
    ),
  );

  String _firstName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.split(RegExp(r'\s+')).first;
  }
}
