import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/company_staff.dart';
import '../../data/models/company_team.dart';
import '../../data/repositories/company_manager_repository.dart';
import '../../data/repositories/mock_company_manager_repository.dart';
import 'company_staff_state.dart';

class CompanyStaffCubit extends Cubit<CompanyStaffState> {
  CompanyStaffCubit(this._repository) : super(const CompanyStaffState());

  final CompanyManagerRepository _repository;

  StreamSubscription<void>? _changesSubscription;

  Future<void> loadStaff() async {
    emit(
      state.copyWith(
        status: CompanyStaffViewStatus.loading,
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
        _repository.getStaff(),
        _repository.getTeams(),
      ]);
      if (isClosed) return;

      final staff = results[0] as List<CompanyStaff>;
      final teams = results[1] as List<CompanyTeam>;

      emit(
        state.copyWith(
          status: CompanyStaffViewStatus.success,
          staff: staff,
          teams: teams,
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      _emitFailure(error);
    }
  }

  void selectTeam(String? teamId) {
    emit(
      state.copyWith(
        selectedTeamId: teamId,
        clearSelectedTeam: teamId == null,
        clearError: true,
      ),
    );
  }

  Future<void> approveStaff(String staffId) async {
    final matchingStaff = state.staff.where((item) => item.id == staffId);

    if (matchingStaff.isEmpty) {
      emit(
        state.copyWith(
          errorCode: 'NOT_FOUND',
          errorMessage: 'Staff member was not found.',
        ),
      );
      return;
    }

    final member = matchingStaff.first;
    String? teamId;

    if (member.role == CompanyStaffRole.teamMember) {
      teamId = state.selectedTeamId;

      if (teamId == null) {
        emit(
          state.copyWith(
            errorCode: 'VALIDATION_ERROR',
            errorMessage: 'Please select a team before approving this member.',
          ),
        );
        return;
      }
    }

    emit(
      state.copyWith(
        isProcessing: true,
        processingStaffId: staffId,
        clearError: true,
        clearSuccessMessage: true,
      ),
    );

    try {
      await _repository.approveStaff(staffId: staffId, teamId: teamId);

      await _loadData();
      if (isClosed) return;

      emit(
        state.copyWith(
          isProcessing: false,
          clearProcessingStaffId: true,
          clearSelectedTeam: true,
          successMessage: 'Staff member approved successfully.',
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      _emitFailure(error);
    }
  }

  Future<void> rejectStaff(String staffId) async {
    emit(
      state.copyWith(
        isProcessing: true,
        processingStaffId: staffId,
        clearError: true,
        clearSuccessMessage: true,
      ),
    );

    try {
      await _repository.rejectStaff(staffId);

      await _loadData();
      if (isClosed) return;

      emit(
        state.copyWith(
          isProcessing: false,
          clearProcessingStaffId: true,
          clearSelectedTeam: true,
          successMessage: 'Staff application rejected successfully.',
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      _emitFailure(error);
    }
  }

  Future<bool> updateStaff({
    required String staffId,
    String? teamId,
    CompanyStaffStatus? status,
    required String successMessage,
  }) async {
    if (isClosed || state.isProcessing) return false;
    emit(
      state.copyWith(
        isProcessing: true,
        processingStaffId: staffId,
        clearError: true,
        clearSuccessMessage: true,
      ),
    );
    try {
      await _repository.updateStaff(
        staffId: staffId,
        teamId: teamId,
        status: status,
      );
      await _loadData();
      if (isClosed) return true;
      emit(
        state.copyWith(
          isProcessing: false,
          clearProcessingStaffId: true,
          clearSelectedTeam: true,
          successMessage: successMessage,
          clearError: true,
        ),
      );
      return true;
    } catch (error) {
      if (!isClosed) _emitFailure(error);
      return false;
    }
  }

  void clearMessages() {
    emit(state.copyWith(clearError: true, clearSuccessMessage: true));
  }

  void _listenToChanges() {
    if (_changesSubscription != null) return;

    _changesSubscription = _repository.watchChanges().listen(
      (_) => _refreshStaff(),
      onError: (Object error) => _emitFailure(error),
    );
  }

  Future<void> _refreshStaff() async {
    await _loadData();
  }

  Future<void> refresh() async {
    await _loadData();
  }

  void _emitFailure(Object error) {
    if (isClosed) return;
    final code = error is CompanyManagerException ? error.code : 'UNKNOWN';

    final message = error is CompanyManagerException
        ? error.message
        : error.toString();

    emit(
      state.copyWith(
        status: state.staff.isEmpty
            ? CompanyStaffViewStatus.failure
            : CompanyStaffViewStatus.success,
        isProcessing: false,
        clearProcessingStaffId: true,
        errorCode: code,
        errorMessage: message,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _changesSubscription?.cancel();
    await super.close();
  }
}
