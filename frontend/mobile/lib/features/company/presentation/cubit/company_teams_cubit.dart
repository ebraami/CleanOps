import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:clean_ops/features/company/data/models/company_area.dart';
import 'package:clean_ops/features/company/data/models/company_staff.dart';
import 'package:clean_ops/features/company/data/models/company_team.dart';
import 'package:clean_ops/features/company/data/repositories/company_manager_repository.dart';
import 'package:clean_ops/features/company/data/repositories/mock_company_manager_repository.dart';

import 'company_teams_state.dart';

class CompanyTeamsCubit extends Cubit<CompanyTeamsState> {
  CompanyTeamsCubit(this._repository) : super(const CompanyTeamsState());

  final CompanyManagerRepository _repository;

  StreamSubscription<void>? _changesSubscription;

  Future<void> loadTeams() async {
    emit(
      state.copyWith(
        status: CompanyTeamsStatus.loading,
        clearError: true,
        clearSuccessMessage: true,
      ),
    );

    await _loadData();
    _listenToChanges();
  }

  Future<void> _loadData() async {
    try {
      final results = await Future.wait<Object>([
        _repository.getTeams(),
        _repository.getStaff(),
      ]);

      final teams = results[0] as List<CompanyTeam>;
      final staff = results[1] as List<CompanyStaff>;

      emit(
        state.copyWith(
          status: CompanyTeamsStatus.success,
          teams: teams,
          staff: staff,
          clearError: true,
        ),
      );
    } catch (error) {
      _emitFailure(error);
    }
  }

  void selectTeam(String? teamId) {
    emit(
      state.copyWith(
        selectedTeamId: teamId,
        clearSelectedTeam: teamId == null,
        clearError: true,
        clearSuccessMessage: true,
      ),
    );
  }

  Future<void> createTeam({
    required String name,
    required String operationsManagerId,
    required int maxMembers,
  }) async {
    if (state.isSaving) return;

    emit(
      state.copyWith(
        isSaving: true,
        clearError: true,
        clearSuccessMessage: true,
      ),
    );

    try {
      await _repository.createTeam(
        name: name,
        operationsManagerId: operationsManagerId,
        maxMembers: maxMembers,
      );

      await _loadData();

      emit(
        state.copyWith(
          isSaving: false,
          clearSelectedTeam: true,
          successMessage: 'Team created successfully.',
          clearError: true,
        ),
      );
    } catch (error) {
      _emitFailure(error, isSaving: false);
    }
  }

  Future<void> updateTeam({
    required String teamId,
    required String name,
    required String operationsManagerId,
    required int maxMembers,
  }) async {
    if (state.isSaving) return;

    emit(
      state.copyWith(
        isSaving: true,
        processingTeamId: teamId,
        clearError: true,
        clearSuccessMessage: true,
      ),
    );

    try {
      await _repository.updateTeam(
        teamId: teamId,
        name: name,
        operationsManagerId: operationsManagerId,
        maxMembers: maxMembers,
      );

      await _loadData();

      emit(
        state.copyWith(
          isSaving: false,
          clearProcessingTeamId: true,
          successMessage: 'Team updated successfully.',
          clearError: true,
        ),
      );
    } catch (error) {
      _emitFailure(error, isSaving: false, clearProcessingTeamId: true);
    }
  }

  Future<void> saveTeamArea({
    required String teamId,
    required CompanyArea area,
  }) async {
    if (state.isSaving) return;

    emit(
      state.copyWith(
        isSaving: true,
        processingTeamId: teamId,
        clearError: true,
        clearSuccessMessage: true,
      ),
    );

    try {
      await _repository.saveTeamArea(teamId: teamId, area: area);

      await _loadData();

      emit(
        state.copyWith(
          isSaving: false,
          clearProcessingTeamId: true,
          successMessage: 'Service area saved successfully.',
          clearError: true,
        ),
      );
    } catch (error) {
      _emitFailure(error, isSaving: false, clearProcessingTeamId: true);
    }
  }

  Future<void> activateTeam(String teamId) async {
    if (state.isActivating) return;

    emit(
      state.copyWith(
        isActivating: true,
        processingTeamId: teamId,
        clearError: true,
        clearSuccessMessage: true,
      ),
    );

    try {
      await _repository.activateTeam(teamId);

      await _loadData();

      emit(
        state.copyWith(
          isActivating: false,
          clearProcessingTeamId: true,
          successMessage: 'Team activated successfully.',
          clearError: true,
        ),
      );
    } catch (error) {
      _emitFailure(error, isActivating: false, clearProcessingTeamId: true);
    }
  }

  void clearMessages() {
    emit(state.copyWith(clearError: true, clearSuccessMessage: true));
  }

  void _listenToChanges() {
    if (_changesSubscription != null) return;

    _changesSubscription = _repository.watchChanges().listen((_) {
      if (!isClosed) {
        refresh();
      }
    });
  }

  Future<void> refresh() async {
    if (isClosed) return;
    await _loadData();
  }

  void _emitFailure(
    Object error, {
    bool? isSaving,
    bool? isActivating,
    bool clearProcessingTeamId = false,
  }) {
    final isRepositoryError = error is CompanyManagerException;

    emit(
      state.copyWith(
        status: state.teams.isEmpty
            ? CompanyTeamsStatus.failure
            : CompanyTeamsStatus.success,
        isSaving: isSaving,
        isActivating: isActivating,
        clearProcessingTeamId: clearProcessingTeamId,
        errorCode: isRepositoryError ? error.code : 'UNKNOWN_ERROR',
        errorMessage: isRepositoryError
            ? error.message
            : 'Something went wrong. Please try again.',
      ),
    );
  }

  @override
  Future<void> close() async {
    await _changesSubscription?.cancel();
    return super.close();
  }
}
