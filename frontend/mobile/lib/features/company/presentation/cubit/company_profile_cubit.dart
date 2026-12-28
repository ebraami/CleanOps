import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/company_profile.dart';
import '../../data/repositories/company_manager_repository.dart';
import '../../data/repositories/mock_company_manager_repository.dart';
import 'company_profile_state.dart';

class CompanyProfileCubit extends Cubit<CompanyProfileState> {
  CompanyProfileCubit(this._repository) : super(const CompanyProfileState());

  final CompanyManagerRepository _repository;

  StreamSubscription<void>? _changesSubscription;

  Future<void> loadProfile() async {
    emit(
      state.copyWith(
        status: CompanyProfileStatus.loading,
        clearError: true,
        clearSuccessMessage: true,
      ),
    );

    try {
      final profile = await _repository.getCompanyProfile();
      if (isClosed) return;

      emit(
        state.copyWith(
          status: CompanyProfileStatus.success,
          profile: profile,
          clearError: true,
        ),
      );

      _listenToChanges();
    } catch (error) {
      if (isClosed) return;
      _emitFailure(error);
    }
  }

  Future<void> updateProfile(CompanyProfile profile) async {
    emit(
      state.copyWith(
        isSaving: true,
        clearError: true,
        clearSuccessMessage: true,
      ),
    );

    try {
      await _repository.updateCompanyProfile(profile);

      final updatedProfile = await _repository.getCompanyProfile();
      if (isClosed) return;

      emit(
        state.copyWith(
          status: CompanyProfileStatus.success,
          profile: updatedProfile,
          isSaving: false,
          successMessage: 'Company profile updated successfully.',
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      _emitFailure(error, isSaving: false);
    }
  }

  Future<void> regenerateInviteCode() async {
    emit(
      state.copyWith(
        isRegeneratingInviteCode: true,
        clearError: true,
        clearSuccessMessage: true,
      ),
    );

    try {
      final inviteCode = await _repository.regenerateInviteCode();
      if (isClosed) return;
      final currentProfile = state.profile;

      if (currentProfile == null) {
        final profile = await _repository.getCompanyProfile();
        if (isClosed) return;

        emit(
          state.copyWith(
            status: CompanyProfileStatus.success,
            profile: profile,
            isRegeneratingInviteCode: false,
            successMessage: 'Invite code regenerated successfully.',
            clearError: true,
          ),
        );
        _listenToChanges();
        return;
      }

      emit(
        state.copyWith(
          profile: currentProfile.copyWith(inviteCode: inviteCode),
          isRegeneratingInviteCode: false,
          successMessage: 'Invite code regenerated successfully.',
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      _emitFailure(error, isRegeneratingInviteCode: false);
    }
  }

  void clearMessages() {
    emit(state.copyWith(clearError: true, clearSuccessMessage: true));
  }

  void _listenToChanges() {
    if (_changesSubscription != null) return;

    _changesSubscription = _repository.watchChanges().listen(
      (_) => _refreshProfile(),
      onError: (Object error) => _emitFailure(error),
    );
  }

  Future<void> _refreshProfile() async {
    try {
      final profile = await _repository.getCompanyProfile();
      if (isClosed) return;

      emit(
        state.copyWith(
          status: CompanyProfileStatus.success,
          profile: profile,
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      _emitFailure(error);
    }
  }

  void _emitFailure(
    Object error, {
    bool? isSaving,
    bool? isRegeneratingInviteCode,
  }) {
    if (isClosed) return;
    final code = error is CompanyManagerException ? error.code : 'UNKNOWN';

    final message = error is CompanyManagerException
        ? error.message
        : error.toString();

    emit(
      state.copyWith(
        status: state.profile == null
            ? CompanyProfileStatus.failure
            : CompanyProfileStatus.success,
        isSaving: isSaving ?? false,
        isRegeneratingInviteCode: isRegeneratingInviteCode ?? false,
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
