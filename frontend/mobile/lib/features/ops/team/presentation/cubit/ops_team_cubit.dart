import 'dart:async';

import 'package:clean_ops/features/ops/team/presentation/cubit/ops_team_state.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_state.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class OpsTeamCubit extends Cubit<OpsTeamState> {
  OpsTeamCubit(this._repository, {this.operationsManagerId})
    : super(const OpsTeamLoading()) {
    _subscription = _repository.stateChanges.listen((_) => _refreshFromStore());
  }

  final SharedAssignmentRepository _repository;
  final String? operationsManagerId;
  late final StreamSubscription<SharedAssignmentState> _subscription;

  Future<void> load() async {
    if (isClosed) return;
    if (!_repository.hasRemote) {
      _refreshFromStore();
      return;
    }
    if (state is! OpsTeamReady) {
      emit(const OpsTeamLoading());
    }
    try {
      await _repository.refreshFromRemote();
      if (!isClosed) _refreshFromStore();
    } catch (_) {
      if (!isClosed) {
        emit(
          const OpsTeamFailure(
            'Unable to load your team and area. Please try again.',
          ),
        );
      }
    }
  }

  void _refreshFromStore() {
    if (isClosed) return;
    try {
      final effectiveManagerId =
          operationsManagerId ?? _repository.currentUser?.id;
      SharedTeam? team;
      for (final candidate in _repository.teams()) {
        if (candidate.active &&
            (effectiveManagerId == null ||
                candidate.opsManagerId == effectiveManagerId)) {
          team = candidate;
          break;
        }
      }
      if (team == null) {
        emit(const OpsTeamEmpty());
        return;
      }
      SharedArea? area;
      for (final candidate in _repository.areas()) {
        if (candidate.active &&
            candidate.teamId == team.id &&
            candidate.companyId == team.companyId) {
          area = candidate;
          break;
        }
      }
      if (area == null) {
        emit(const OpsTeamEmpty());
        return;
      }
      final cleaners = _repository
          .cleaners(teamId: team.id)
          .where(
            (cleaner) =>
                cleaner.companyId == team!.companyId &&
                cleaner.role == 'TEAM_MEMBER',
          )
          .toList();
      emit(
        OpsTeamReady(
          team: team,
          area: area,
          cleaners: List.unmodifiable(cleaners),
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(
        const OpsTeamFailure(
          'Unable to load your team and area. Please try again.',
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
