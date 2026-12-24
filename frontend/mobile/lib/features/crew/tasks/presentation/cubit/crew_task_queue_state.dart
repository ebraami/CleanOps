import 'package:clean_ops/shared/domain/models/shared_assignment.dart';
import 'package:clean_ops/shared/domain/models/field_enums.dart';
import 'package:clean_ops/features/crew/tasks/presentation/cubit/crew_context.dart';

enum CrewQueueStatus { loading, loaded, empty, error, invalidCrewContext }

class CrewTaskQueueState {
  const CrewTaskQueueState({
    required this.status,
    this.context,
    this.tasks = const [],
    this.filter,
    this.message,
  });

  final CrewQueueStatus status;
  final CrewContext? context;
  final List<SharedAssignment> tasks;
  final AssignmentStatus? filter;
  final String? message;

  List<SharedAssignment> get visibleTasks => filter == null
      ? tasks
      : tasks.where((task) => task.status == filter).toList(growable: false);

  int count(AssignmentStatus status) =>
      tasks.where((task) => task.status == status).length;

  bool get isFilteredEmpty => status == CrewQueueStatus.empty && filter != null;

  CrewTaskQueueState copyWith({
    CrewQueueStatus? status,
    CrewContext? context,
    List<SharedAssignment>? tasks,
    Object? filter = _unchanged,
    Object? message = _unchanged,
  }) => CrewTaskQueueState(
    status: status ?? this.status,
    context: context ?? this.context,
    tasks: tasks ?? this.tasks,
    filter: identical(filter, _unchanged)
        ? this.filter
        : filter as AssignmentStatus?,
    message: identical(message, _unchanged) ? this.message : message as String?,
  );

  static const Object _unchanged = Object();
}
