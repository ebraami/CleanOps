import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/crew/tasks/presentation/cubit/crew_context.dart';
import 'package:clean_ops/features/crew/tasks/presentation/cubit/crew_task_queue_state.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:clean_ops/shared/domain/models/field_enums.dart';

class CrewTaskQueueCubit extends Cubit<CrewTaskQueueState> {
  factory CrewTaskQueueCubit({
    required SharedAssignmentRepository repository,
    required CitizenUserModel? user,
  }) {
    final context = CrewContext.resolve(user, repository);
    return CrewTaskQueueCubit._(repository: repository, context: context);
  }

  CrewTaskQueueCubit._({
    required SharedAssignmentRepository repository,
    required CrewContext? context,
  }) : _repository = repository,
       _context = context,
       super(
         CrewTaskQueueState(
           status: context == null
               ? CrewQueueStatus.invalidCrewContext
               : CrewQueueStatus.loading,
           context: context,
           message: context == null ? _unconfiguredMessage : null,
         ),
       ) {
    if (_context != null) {
      _subscription = _repository.stateChanges.listen((_) => _refresh());
      unawaited(load());
    }
  }

  static const _unconfiguredMessage =
      'Crew account is not configured. This account is not linked to an active cleaner and valid team.';

  final SharedAssignmentRepository _repository;
  final CrewContext? _context;
  StreamSubscription<Object?>? _subscription;

  Future<void> load() async {
    if (isClosed || _context == null) return;
    emit(state.copyWith(status: CrewQueueStatus.loading, message: null));
    await Future<void>.delayed(Duration.zero);
    if (isClosed) return;
    _refresh();
  }

  void selectFilter(AssignmentStatus? filter) {
    if (isClosed ||
        (state.status != CrewQueueStatus.loaded &&
            state.status != CrewQueueStatus.empty)) {
      return;
    }
    final next = state.copyWith(filter: filter);
    emit(
      next.copyWith(
        status: next.visibleTasks.isEmpty
            ? CrewQueueStatus.empty
            : CrewQueueStatus.loaded,
      ),
    );
  }

  void _refresh() {
    if (isClosed || _context == null) return;
    try {
      final tasks =
          _repository
              .assignments(teamId: _context.team.id)
              .toList(growable: true)
            ..sort((a, b) => b.assignedAt.compareTo(a.assignedAt));
      emit(
        state.copyWith(
          status: tasks.isEmpty
              ? CrewQueueStatus.empty
              : CrewQueueStatus.loaded,
          tasks: List.unmodifiable(tasks),
          context: _context,
          message: null,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: CrewQueueStatus.error,
          message: 'Tasks could not be loaded. Please try again.',
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
