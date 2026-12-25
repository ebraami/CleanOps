import 'package:clean_ops/shared/domain/models/shared_models.dart';

sealed class OpsAssignmentsState {
  const OpsAssignmentsState();
}

final class OpsAssignmentsLoading extends OpsAssignmentsState {
  const OpsAssignmentsLoading();
}

final class OpsAssignmentsFailure extends OpsAssignmentsState {
  const OpsAssignmentsFailure(this.message);
  final String message;
}

enum AssignmentAction { cancel, approve, reject }

final class OpsAssignmentsReady extends OpsAssignmentsState {
  const OpsAssignmentsReady({
    required this.managerId,
    required this.assignments,
    this.filter,
    this.action,
    this.busyId,
    this.error,
    this.errorAction,
  });
  final String managerId;
  final List<SharedAssignment> assignments;
  final AssignmentStatus? filter;
  final AssignmentAction? action;
  final String? busyId;
  final String? error;
  final AssignmentAction? errorAction;

  List<SharedAssignment> get visible => filter == null
      ? assignments
      : assignments.where((item) => item.status == filter).toList();
}
