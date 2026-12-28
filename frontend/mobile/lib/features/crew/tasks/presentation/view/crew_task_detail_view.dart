import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/citizen/new_report/data/services/photo_picker_service.dart';
import 'package:clean_ops/features/crew/tasks/presentation/cubit/crew_task_detail_cubit.dart';
import 'package:clean_ops/features/crew/tasks/presentation/cubit/crew_task_detail_state.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/crew_task_state_content.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/crew_task_detail_info.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/crew_task_detail_messages.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';

class CrewTaskDetailView extends StatelessWidget {
  const CrewTaskDetailView({
    required this.repository,
    required this.photoPickerService,
    required this.user,
    required this.assignmentId,
    this.tileProvider,
    super.key,
  });

  final SharedAssignmentRepository repository;
  final PhotoPickerService photoPickerService;
  final CitizenUserModel? user;
  final String assignmentId;
  final TileProvider? tileProvider;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => CrewTaskDetailCubit(
      repository: repository,
      photoPickerService: photoPickerService,
      user: user,
      assignmentId: assignmentId,
    ),
    child: _CrewTaskDetailBody(tileProvider: tileProvider),
  );
}

class _CrewTaskDetailBody extends StatelessWidget {
  const _CrewTaskDetailBody({this.tileProvider});
  final TileProvider? tileProvider;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.authGradientBottom,
    appBar: AppBar(
      backgroundColor: Colors.white,
      foregroundColor: AppColors.navy,
      title: const Text('Task Details'),
      elevation: 0,
    ),
    body: SafeArea(
      top: false,
      child: BlocBuilder<CrewTaskDetailCubit, CrewTaskDetailState>(
        builder: (context, state) => PopScope(
          canPop: !state.isBusy,
          child: _buildBody(context, state),
        ),
      ),
    ),
  );

  Widget _buildBody(BuildContext context, CrewTaskDetailState state) {
    if (state.status == CrewDetailStatus.invalidCrewContext) {
      return const CrewDetailMessage(
        title: 'Crew account is not configured',
        message:
            'This account is not linked to an active cleaner and valid team.',
        icon: Icons.link_off,
      );
    }
    if (state.status == CrewDetailStatus.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.status == CrewDetailStatus.notFound ||
        state.status == CrewDetailStatus.invalidTeamAccess) {
      return CrewDetailMessage(
        title: 'Task unavailable',
        message:
            state.message ??
            'This cleanup task is not available for your team.',
        icon: state.status == CrewDetailStatus.invalidTeamAccess
            ? Icons.lock_outline
            : Icons.assignment_late_outlined,
      );
    }
    if (state.status == CrewDetailStatus.error) {
      return CrewDetailMessage(
        title: 'Unable to load task',
        message: state.message ?? 'Task details could not be loaded.',
        icon: Icons.error_outline,
        onRetry: context.read<CrewTaskDetailCubit>().load,
      );
    }

    final assignment = state.assignment!;
    return RefreshIndicator(
      color: AppColors.orange,
      onRefresh: context.read<CrewTaskDetailCubit>().load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
        children: [
        Row(
          children: [
            Expanded(
              child: Text(
                assignment.report.location.addressText ??
                    assignment.report.location.areaName,
                style: const TextStyle(
                  color: AppColors.navy,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            CrewStatusPill(status: assignment.status),
          ],
        ),
        const SizedBox(height: 14),
        CrewIncidentPhoto(source: assignment.report.beforePhotoUrl),
        if (assignment.report.description?.trim().isNotEmpty == true) ...[
          const SizedBox(height: 8),
          Text(
            assignment.report.description!.trim(),
            style: const TextStyle(color: AppColors.bodyText, fontSize: 13),
          ),
        ],
        const SizedBox(height: 12),
        CrewTaskLocationCard(
          assignment: assignment,
          area: state.area,
          tileProvider: tileProvider,
        ),
        CrewTaskAiSummary(assignment: assignment),
        CrewTaskInstructionsCard(instructions: assignment.instructions),
        CrewTaskTimeline(assignment: assignment),
        if (state.message != null) ...[
          CrewTaskInlineError(message: state.message!),
          const SizedBox(height: 10),
        ],
        CrewTaskStateContent(
          state: state,
          onStart: context.read<CrewTaskDetailCubit>().startCleanup,
          onPick: context.read<CrewTaskDetailCubit>().pickPhoto,
          onRetake: context.read<CrewTaskDetailCubit>().retake,
          onRetryUpload: context.read<CrewTaskDetailCubit>().retryUpload,
          onNotesChanged: context
              .read<CrewTaskDetailCubit>()
              .updateCompletionNotes,
          onSubmit: context.read<CrewTaskDetailCubit>().submitProof,
        ),
      ],
      ),
    );
  }
}
