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
    final context = repository.hasRemote
        ? null
        : CrewContext.resolve(user, repository);
    return CrewTaskQueueCubit._(
      repository: repository,
      initialUser: user,
      context: context,
    );
  }

  CrewTaskQueueCubit._({
    required SharedAssignmentRepository repository,
    required CitizenUserModel? initialUser,
    required CrewContext? context,
  }) : _repository = repository,
       _initialUser = initialUser,
       _context = context,
       super(
         CrewTaskQueueState(
           status: (!repository.hasRemote && context == null)
               ? CrewQueueStatus.invalidCrewContext
               : CrewQueueStatus.loading,
           context: context,
           message: (!repository.hasRemote && context == null)
               ? _unconfiguredMessage
               : null,
         ),
       ) {
    if (repository.hasRemote || _context != null) {
      _subscription = _repository.stateChanges.listen((_) => _refresh());
      unawaited(load());
    }
  }

  static const _unconfiguredMessage =
      'Crew account is not configured. This account is not linked to an active cleaner and valid team.';

  final SharedAssignmentRepository _repository;
  final CitizenUserModel? _initialUser;
  CrewContext? _context;
  StreamSubscription<Object?>? _subscription;

  Future<void> load() async {
    if (isClosed) return;
    if (!_repository.hasRemote && _context == null) return;

    emit(state.copyWith(status: CrewQueueStatus.loading, message: null));
    if (_repository.hasRemote) {
      try {
        await _repository.refreshFromRemote(
          currentUser: _repository.currentUser ?? _initialUser,
        );
      } catch (_) {
        if (!isClosed) {
          emit(
            state.copyWith(
              status: CrewQueueStatus.error,
              message: 'Tasks could not be loaded. Please try again.',
            ),
          );
        }
        return;
      }
      if (isClosed) return;
      _context = CrewContext.resolve(
        _repository.currentUser ?? _initialUser,
        _repository,
      );
      if (_context == null) {
        emit(
          state.copyWith(
            status: CrewQueueStatus.invalidCrewContext,
            context: null,
            message: _unconfiguredMessage,
          ),
        );
        return;
      }
      _refresh();
      return;
    }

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
    final ctx = _context;
    if (isClosed || ctx == null) return;
    try {
      final tasks =
          _repository
              .assignments(teamId: ctx.team.id)
              .toList(growable: true)
            ..sort((a, b) => b.assignedAt.compareTo(a.assignedAt));
      emit(
        state.copyWith(
          status: tasks.isEmpty
              ? CrewQueueStatus.empty
              : CrewQueueStatus.loaded,
          tasks: List.unmodifiable(tasks),
          context: ctx,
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
