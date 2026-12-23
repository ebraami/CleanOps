import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/ops/assignments/presentation/cubit/ops_assignments_cubit.dart';
import 'package:clean_ops/features/ops/assignments/presentation/cubit/ops_assignments_state.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignments_header.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignment_loading_state.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignments_queue.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/assignment_detail_view.dart';
import 'package:clean_ops/features/ops/shared/presentation/widgets/ops_load_failure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class OpsAssignmentsView extends StatelessWidget {
  const OpsAssignmentsView({
    required this.repository,
    this.operationsManagerId,
    this.initialFilter,
    this.navigationRequest,
    super.key,
  });
  final SharedAssignmentRepository repository;
  final String? operationsManagerId;
  final AssignmentStatus? initialFilter;
  final Map<String, String>? navigationRequest;

  static const filters = <AssignmentStatus?>[
    null,
    AssignmentStatus.assigned,
    AssignmentStatus.inProgress,
    AssignmentStatus.pendingReview,
    AssignmentStatus.completed,
    AssignmentStatus.cancelled,
  ];

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => OpsAssignmentsCubit(
      repository,
      operationsManagerId: operationsManagerId,
      initialFilter: initialFilter,
    ),
    child: _AssignmentsNavigation(
      initialFilter: initialFilter,
      request: navigationRequest,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Builder(
                builder: (context) {
                  final cubit = context.read<OpsAssignmentsCubit>();
                  return AssignmentsHeader(
                    team: cubit.managerTeam,
                    area: cubit.areaForTeam,
                  );
                },
              ),
              Expanded(
                child: BlocBuilder<OpsAssignmentsCubit, OpsAssignmentsState>(
                  builder: (context, state) {
                    if (state is OpsAssignmentsLoading) {
                      return const AssignmentLoadingState();
                    }
                    if (state is OpsAssignmentsFailure) {
                      return OpsLoadFailure(
                        message: state.message,
                        onRetry: context.read<OpsAssignmentsCubit>().load,
                      );
                    }
                    return AssignmentsQueue(
                      state: state as OpsAssignmentsReady,
                      filters: filters,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Handles a route request using the tab's existing Cubit and detail screen.
class _AssignmentsNavigation extends StatefulWidget {
  const _AssignmentsNavigation({
    required this.initialFilter,
    required this.request,
    required this.child,
  });

  final AssignmentStatus? initialFilter;
  final Map<String, String>? request;
  final Widget child;

  @override
  State<_AssignmentsNavigation> createState() => _AssignmentsNavigationState();
}

class _AssignmentsNavigationState extends State<_AssignmentsNavigation> {
  Map<String, String>? _lastHandledRequest;
  @override
  void initState() {
    super.initState();
    _scheduleRequest();
  }

  @override
  void didUpdateWidget(covariant _AssignmentsNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.request, widget.request) ||
        oldWidget.initialFilter != widget.initialFilter) {
      _scheduleRequest();
    }
  }

  void _scheduleRequest() {
    final request = widget.request;
    final filter = widget.initialFilter;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !identical(request, widget.request) ||
          filter != widget.initialFilter) {
        return;
      }
      final cubit = context.read<OpsAssignmentsCubit>();
      if (cubit.isClosed) {
        return;
      }
      if (cubit.state is OpsAssignmentsLoading) cubit.load();
      final id = request?['assignmentId'];
      final reportId = request?['reportId'];
      if (id == null || reportId == null) {
        if (filter != null) cubit.selectFilter(filter);
        return;
      }
      if (identical(_lastHandledRequest, request)) return;
      if (filter != null) cubit.selectFilter(filter);
      final state = cubit.state;
      final assignment = state is OpsAssignmentsReady
          ? state.assignments
                .where((item) => item.id == id && item.reportId == reportId)
                .firstOrNull
          : null;
      if (assignment == null) {
        _lastHandledRequest = request;
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('Assignment not found for this report.'),
          ),
        );
        return;
      }
      _lastHandledRequest = request;
      final navigator = Navigator.of(context);
      navigator.popUntil((route) => route.isFirst);
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => BlocProvider.value(
            value: cubit,
            child: AssignmentDetailView(assignmentId: assignment.id),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
